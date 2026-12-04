-- FERMETURE-15 (directeur, 03/12/2026) : la salle d'un cours ferme a la fin prevue plus le depassement
-- autorise, pour tous, enseignant compris ; le chrono et la coupure coincident.
--
-- Ses mots : « la fermeture ne marche pas. Les 15 minutes, on les atteint. Mais la salle continue. [...]
-- Il faut que le chrono et la coupure coincident. »
--
-- La decision de fermer vit dans la fonction Edge (`_shared/fermeture_salle.ts`, `deleteRoom` de LiveKit,
-- pour que la facturation s'arrete vraiment). Cette migration donne ce qui lui manquait en base :
--
-- 1. private.fermeture_salles_a_passer(maintenant) : vrai tant qu'un cours d'une classe (`standard`,
--    `child`, jamais un entretien ni une reunion) a une salle LiveKit et peut l'avoir encore ouverte : debut
--    dans moins d'une heure, fin prevue + depassement (`grace_after_end_minutes`) + 5 minutes pas encore
--    atteinte. Revue adverse du 04/12 (G) : la fenetre de douze heures faisait appeler la fonction Edge
--    chaque minute jusqu'a douze heures apres le dernier cours, ce qui defaisait IO-TACHE-MINUTE ; cinq
--    minutes apres la coupure laissent cinq passages pour fermer une salle (deleteRoom en echec compris).
--    Lecture seule, STABLE.
-- 2. La tache planifiee `observation-coupure` appelle la fonction Edge quand un tuteur observe (clause
--    d'origine, 20261105500000) OU quand cette fonction est vraie. Avant ce lot, sans tuteur en observation,
--    aucun passage n'avait lieu (lot FERMETURE-CRON, prevu le 11/11, jamais fait). La tache reste lancee par
--    `tache-minute` (20261126400000) : un passage par minute au plus, son etat (`active`) ne change pas.
--    La commande actuelle est controlee mot pour mot avant d'etre remplacee ; sinon, rien n'est modifie.
-- 3. Un index sur la fin prevue des cours (IF NOT EXISTS), pour que la lecture de chaque minute reste bornee.
-- 4. public.annoncer_fermeture_salle(room_name) : la fonction Edge l'appelle juste avant `deleteRoom`. Chaque
--    personne encore entree a la seance recoit un evenement `left` de source `server` (valeur deja permise
--    par session_events_source_vocabulaire, 0007), sur le modele de `quitter_salle` (source `user_action`).
--    SECURITY DEFINER, search_path vide, EXECUTE au seul service_role.
--    Revue finale du 04/12 (point 8) : la fonction Edge lui passe aussi les identites que LiveKit voit dans
--    la salle (`p_identites`, l'identite LiveKit EST le profile_id) ; chacune recoit sa sortie `server`, meme
--    sans entree inscrite en base (webhook `participant_joined` perdu), sauf si son dernier evenement est
--    deja une sortie du serveur (passage suivant apres un deleteRoom en echec). Une identite qui n'est pas
--    un profil est ignoree. La fonction n'a jamais ete installee en production (lue le 04/12) : sa
--    signature change ici, rien n'est supprime.
-- 5. Retouches par ancre (B4), un mot chacune :
--    - enregistrer_webhook_livekit : le `left` du webhook qui suit une sortie annoncee (`user_action`) OU une
--      fermeture annoncee (`server`) depuis moins de 30 s n'est pas ecrit (doublon) ;
--    - etat_presence : un dernier `left` de source `server` se lit `sortie`, comme `user_action`, jamais
--      `en_reconnexion` ni `deconnectee`.
--    Revue du pilote du 04/12 : le `left` du webhook qui suit une fermeture annoncee (`server`) n'est jamais
--    ecrit tant que la personne n'est pas rentree, meme longtemps apres (un `deleteRoom` en echec est
--    recommence au passage suivant, une minute plus tard) ; la regle des 30 s reste pour `user_action`.
-- 6. autoriser_jeton_video (revue du pilote du 04/12, point 6) : pour un cours, le jeton ne vit pas au-dela
--    de l'heure de la coupure (fin prevue + depassement) ; la reponse porte `fin_prevue_a` et `coupure_a`,
--    l'heure que l'application affiche (une seule source, servie pour la seance, sans dependre de la Classe).
-- 7. Arbitrage du pilote du 04/12 (ORCHESTRATION aed06218ff) : la salle vit sur [ouverture, coupure[ et
--    aucun jeton ne dure moins d'une seconde entiere. livekit-server-sdk 2.13.1 remplace un ttl de 0 par
--    six heures (`options?.ttl || defaultTTL`) : un ttl arrondi a 0 recreerait la salle apres deleteRoom.
--    - autoriser_jeton_video : refus si le jeton durerait moins d'une seconde (« salle fermee » pour un
--      cours, « quota d'observation atteint » pour le budget d'un tuteur presque epuise) ; `ttl_seconds`
--      est arrondi vers le bas (floor), jamais au-dela de `expire_le`, et vaut donc 1 au moins ;
--    - la porte dit partout la meme chose, `now() >= fin + depassement` : fermee (autoriser_jeton_video,
--      entrer_observation, autoriser_geste_salle, motif_refus_salle ; la fonction Edge de meme) ;
--    - revue adverse finale du 04/12 (point 9) : motif_refus_salle dit « terminee » des
--      `now() + 1 s >= fin + depassement`, la seconde ou autoriser_jeton_video refuse deja un jeton de
--      moins d'une seconde (« salle fermee ») : jamais un refus generique cette seconde-la.
--
-- REJOUABLE (revue du pilote du 04/12) : CREATE OR REPLACE, retouches qui se reconnaissent deja faites,
-- tache deja elargie laissee telle quelle. Rejouee deux fois de suite sur un Postgres nu.
--
-- Minutes de presence : inchangees. private.presence_temps_reel borne chaque presence a la fin prevue
-- (least(maintenant, fin prevue), ou la fin financiere bornee a fin + grace : PAIE-FENETRE, 20261124900000).
-- Une fermeture a fin + grace ne retire donc aucune minute comptee : l'evenement `left` du serveur tombe
-- apres la fin prevue.
--
-- Lecteurs recenses (B1) : session_events.source est lu par etat_presence (retouche ici), par
-- enregistrer_webhook_livekit (retouche ici) et par le compte des reconnexions d'etat_presence
-- (`source <> 'user_action'`, qui ne joue que pour un `left` suivi d'un `joined` : apres une fermeture,
-- personne ne rentre, la base ne signe plus de jeton). presence_mesure et presence_temps_reel ne lisent pas
-- la source.
--
-- MOTS D'EFFACEMENT : ZERO. Sans BEGIN ni COMMIT de premier niveau. Aucune donnee de personne modifiee par
-- l'installation : la seule ecriture de donnees a lieu plus tard, par la fonction Edge, a une fermeture.
-- Ne depend pas de C1 (#813) : le depassement est lu dans app_config (`grace_after_end_minutes`, 15 en
-- production, relu le 03/12/2026) ; C1 le borne de 0 a 15.

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_f pg_catalog.regprocedure, p_avant text, p_apres text, p_n integer)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_apres) > 0 THEN
    RETURN;  -- deja fait
  END IF;
  v_n := (pg_catalog.length(v_def)
          - pg_catalog.length(pg_catalog.replace(v_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'FERMETURE-15 : % : passage trouve % fois au lieu de %, rien n''est modifie : %',
      p_f, v_n, p_n, pg_catalog.left(p_avant, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_avant, p_apres);
END;
$function$;

-- ------------------------------------------------------------------
-- 1. Quand la tache doit passer
-- ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.fermeture_salles_a_passer(p_maintenant timestamptz)
RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1
      FROM public.sessions s
      JOIN public.session_video_route r ON r.session_id = s.id
     WHERE s.deleted_at IS NULL
       AND s.session_type IN ('standard', 'child')
       -- [debut - 1 h, fin + depassement + 5 min] ; le depassement est lu une fois,
       -- hors de la ligne, pour que l'index sur ended_at serve.
       AND s.ended_at >= p_maintenant - (
             SELECT pg_catalog.make_interval(mins => public.app_config_int('grace_after_end_minutes', 15) + 5))
       AND s.started_at <= p_maintenant + pg_catalog.make_interval(hours => 1)
  );
$function$;

REVOKE ALL ON FUNCTION private.fermeture_salles_a_passer(timestamptz) FROM PUBLIC;
REVOKE ALL ON FUNCTION private.fermeture_salles_a_passer(timestamptz) FROM anon;
REVOKE ALL ON FUNCTION private.fermeture_salles_a_passer(timestamptz) FROM authenticated;

COMMENT ON FUNCTION private.fermeture_salles_a_passer(timestamptz) IS
  'FERMETURE-15 (03/12/2026) : vrai tant qu''un cours d''une classe (standard, child) a une salle LiveKit et peut l''avoir encore ouverte (debut dans moins d''une heure, fin prevue + depassement + 5 minutes pas encore atteinte). Lu par la tache observation-coupure. Privee.';

-- ------------------------------------------------------------------
-- 3. L'index de la fin prevue des cours
-- ------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS sessions_fin_prevue_cours_idx
  ON public.sessions (ended_at)
  WHERE deleted_at IS NULL AND session_type IN ('standard', 'child');

-- ------------------------------------------------------------------
-- 4. La fermeture annoncee par le serveur
-- ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.annoncer_fermeture_salle(
  p_room_name text,
  p_identites text[] DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_seance uuid;
  v_n integer;
BEGIN
  IF p_room_name IS NULL OR p_room_name = '' THEN
    RETURN 0;
  END IF;
  SELECT r.session_id INTO v_seance
    FROM public.session_video_route r
    JOIN public.sessions s ON s.id = r.session_id
   WHERE r.room_name = p_room_name
     AND s.session_type IN ('standard', 'child');
  IF v_seance IS NULL THEN
    RETURN 0;  -- salle inconnue, entretien ou reunion : rien n'est ecrit
  END IF;

  -- Deux verifications au meme instant (tache, application, webhook) passent
  -- l'une apres l'autre : la seconde lit la sortie de la premiere et n'ecrit
  -- rien (revue du pilote du 04/12, point 5).
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('annoncer_fermeture_salle:' || v_seance::text, 0));

  -- Dans la salle que le serveur va fermer : chaque personne dont le dernier
  -- evenement d'entree ou de sortie est une entree, et chaque identite que
  -- LiveKit y voit (revue finale, point 8), meme sans entree inscrite, sauf
  -- si sa sortie du serveur est deja ecrite.
  WITH dernier AS (
    SELECT DISTINCT ON (e.profile_id) e.profile_id, e.event_type, e.source
      FROM public.session_events e
     WHERE e.session_id = v_seance
       AND e.event_type IN ('joined', 'left')
       AND e.profile_id IS NOT NULL
     ORDER BY e.profile_id, e.server_ts DESC, e.id DESC
  ),
  vus AS (
    SELECT DISTINCT p.id AS profile_id
      FROM pg_catalog.unnest(COALESCE(p_identites, ARRAY[]::text[])) AS i(identite)
      JOIN public.profiles p
        ON p.id = CASE
                    WHEN i.identite ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    THEN i.identite::uuid
                  END
  ),
  a_sortir AS (
    SELECT d.profile_id FROM dernier d WHERE d.event_type = 'joined'
    UNION
    SELECT v.profile_id
      FROM vus v
      LEFT JOIN dernier d ON d.profile_id = v.profile_id
     WHERE d.profile_id IS NULL
        OR NOT (d.event_type = 'left' AND d.source = 'server')
  )
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  SELECT v_seance, a.profile_id, 'left', pg_catalog.now(), 'server'
    FROM a_sortir a;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
END;
$function$;

REVOKE ALL ON FUNCTION public.annoncer_fermeture_salle(text, text[]) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.annoncer_fermeture_salle(text, text[]) FROM anon;
REVOKE ALL ON FUNCTION public.annoncer_fermeture_salle(text, text[]) FROM authenticated;
GRANT EXECUTE ON FUNCTION public.annoncer_fermeture_salle(text, text[]) TO service_role;

COMMENT ON FUNCTION public.annoncer_fermeture_salle(text, text[]) IS
  'FERMETURE-15 (03/12/2026) : appelee par la fonction Edge juste avant deleteRoom. Inscrit un evenement left de source server pour chaque personne encore entree a la seance et pour chaque identite que LiveKit voit dans la salle (p_identites), meme sans entree inscrite (cours seulement). Le webhook qui suit n''ecrit pas de doublon ; etat_presence lit sortie. Cle de service seule.';

-- ------------------------------------------------------------------
-- 5. Retouches par ancre
-- ------------------------------------------------------------------
SELECT pg_temp.remplacer(
  'public.enregistrer_webhook_livekit(text,text,text,uuid,timestamptz,jsonb)'::pg_catalog.regprocedure,
  $a$       and e.source = 'user_action'
       and e.server_ts > p_server_ts - interval '30 seconds'$a$,
  $a$       and ((e.source = 'user_action'
             and e.server_ts > p_server_ts - interval '30 seconds')
            -- FERMETURE-15 : une fermeture annoncee par le serveur vaut
            -- jusqu'a ce que la personne rentre.
            or (e.source = 'server'
                and not exists (select 1 from public.session_events j
                                 where j.session_id = v_session_id
                                   and j.profile_id = p_profile_id
                                   and j.event_type = 'joined'
                                   and j.server_ts > e.server_ts)))$a$,
  1);

SELECT pg_temp.remplacer(
  'public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure,
  $a$    v_expire := now() + make_interval(secs => v_ttl);
  end if;
$a$,
  $a$    v_expire := now() + make_interval(secs => v_ttl);
  end if;
  -- FERMETURE-15 (04/12/2026) : le jeton d'un cours ne vit pas au-dela de
  -- l'heure de la coupure ; LiveKit recreerait sinon la salle fermee a la
  -- connexion suivante.
  if v_seance.session_type in ('standard', 'child') then
    v_expire := least(v_expire, v_seance.ended_at + make_interval(mins => v_grace));
  end if;
  -- Arbitrage du 04/12 : aucun jeton de moins d'une seconde entiere (le SDK
  -- LiveKit ferait d'un ttl de 0 un jeton de six heures).
  if v_expire < now() + interval '1 second' then
    if v_role = 'guardian_observer'
       and v_expire < v_seance.ended_at + make_interval(mins => v_grace) then
      raise exception 'quota d''observation atteint : moins d''une seconde'
        using errcode = 'check_violation';
    end if;
    raise exception 'salle fermee' using errcode = 'check_violation';
  end if;
$a$,
  1);

SELECT pg_temp.remplacer(
  'public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure,
  $a$    'expire_le', v_expire,
$a$,
  $a$    'expire_le', v_expire,
    -- FERMETURE-15 : l'heure de la fin prevue et celle de la coupure, pour la
    -- seance ; l'application n'en invente aucune. Pas de coupure pour un
    -- entretien ni une reunion : le serveur ne les ferme pas.
    'fin_prevue_a', v_seance.ended_at,
    'coupure_a', case when v_seance.session_type in ('standard', 'child')
                      then v_seance.ended_at + make_interval(mins => v_grace) end,
$a$,
  1);

SELECT pg_temp.remplacer(
  'public.etat_presence(uuid,uuid)'::pg_catalog.regprocedure,
  $a$v_dernier_source = 'user_action'$a$,
  $a$v_dernier_source in ('user_action', 'server')$a$,
  1);

-- Arbitrage du 04/12 : la duree du jeton arrondie vers le bas, jamais au-dela
-- de expire_le ; la garde ci-dessus la tient a une seconde au moins.
SELECT pg_temp.remplacer(
  'public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure,
  $a$'ttl_seconds', extract(epoch from (v_expire - now()))::int,$a$,
  $a$'ttl_seconds', pg_catalog.floor(extract(epoch from (v_expire - now())))::int,$a$,
  1);

-- Arbitrage du 04/12 : la salle vit sur [ouverture, coupure[ ; a l'heure de la
-- coupure, toutes les portes disent fermee.
SELECT pg_temp.remplacer(
  'public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure,
  $a$now() > v_seance.ended_at + make_interval(mins => v_grace)$a$,
  $a$now() >= v_seance.ended_at + make_interval(mins => v_grace)$a$,
  1);
SELECT pg_temp.remplacer(
  'public.entrer_observation(uuid,text)'::pg_catalog.regprocedure,
  $a$now() > v_seance.ended_at + make_interval(mins => v_grace)$a$,
  $a$now() >= v_seance.ended_at + make_interval(mins => v_grace)$a$,
  1);
SELECT pg_temp.remplacer(
  'public.autoriser_geste_salle(uuid,uuid,uuid,text)'::pg_catalog.regprocedure,
  $a$now() > v_seance.ended_at + make_interval(mins => v_grace)$a$,
  $a$now() >= v_seance.ended_at + make_interval(mins => v_grace)$a$,
  1);
-- Revue adverse finale du 04/12 (point 9) : la derniere seconde avant la
-- coupure, autoriser_jeton_video refuse deja (« salle fermee », aucun jeton de
-- moins d'une seconde) ; le motif dit alors « terminee », comme la garde, et
-- jamais un refus generique.
SELECT pg_temp.remplacer(
  'public.motif_refus_salle(uuid,uuid,uuid)'::pg_catalog.regprocedure,
  $a$now() > v_seance.ended_at + make_interval(mins => v_grace)$a$,
  $a$now() + interval '1 second' >= v_seance.ended_at + make_interval(mins => v_grace)$a$,
  1);

-- L'empreinte F86 de chaque fonction retouchee suit sa definition (meme regle
-- que 20261105500000).
DO $empreinte$
DECLARE
  v_f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.etat_presence(uuid,uuid)',
    'public.autoriser_jeton_video(uuid,uuid,text,text)',
    'public.entrer_observation(uuid,text)',
    'public.autoriser_geste_salle(uuid,uuid,uuid,text)',
    'public.motif_refus_salle(uuid,uuid,uuid)',
    'public.enregistrer_webhook_livekit(text,text,text,uuid,timestamptz,jsonb)'
  ]::pg_catalog.regprocedure[] LOOP
    v_com := pg_catalog.obj_description(v_f, 'pg_proc');
    IF v_com ~ 'md5_functiondef=[0-9a-f]{32}' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
        pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9a-f]{32}',
          'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f))));
    END IF;
  END LOOP;
END;
$empreinte$;

-- ------------------------------------------------------------------
-- 2. La tache planifiee passe sur toutes les salles de cours
-- ------------------------------------------------------------------
DO $tache$
DECLARE
  v_job bigint;
  v_avant text;
  v_attendue text := $c$
      SELECT net.http_post(
        url := (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'observation_coupure_url'),
        headers := pg_catalog.jsonb_build_object(
          'Content-Type', 'application/json',
          'x-observation-secret', (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'observation_coupure_secret')),
        body := '{}'::jsonb)
      WHERE EXISTS (SELECT 1 FROM public.guardian_session_visit v
                     WHERE v.role = 'guardian_observer'
                       AND (v.left_at IS NULL
                            OR (v.fin_de_visite IN ('quota_atteint', 'revocation_serveur', 'seance_terminee')
                                AND v.left_at > pg_catalog.now() - pg_catalog.make_interval(mins => 3))))
        AND EXISTS (SELECT 1 FROM vault.decrypted_secrets WHERE name = 'observation_coupure_url')
        AND EXISTS (SELECT 1 FROM vault.decrypted_secrets WHERE name = 'observation_coupure_secret');
    $c$;
  v_nouvelle text := $c$
      SELECT net.http_post(
        url := (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'observation_coupure_url'),
        headers := pg_catalog.jsonb_build_object(
          'Content-Type', 'application/json',
          'x-observation-secret', (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'observation_coupure_secret')),
        body := '{}'::jsonb)
      WHERE (EXISTS (SELECT 1 FROM public.guardian_session_visit v
                      WHERE v.role = 'guardian_observer'
                        AND (v.left_at IS NULL
                             OR (v.fin_de_visite IN ('quota_atteint', 'revocation_serveur', 'seance_terminee')
                                 AND v.left_at > pg_catalog.now() - pg_catalog.make_interval(mins => 3))))
             OR private.fermeture_salles_a_passer(pg_catalog.now()))
        AND EXISTS (SELECT 1 FROM vault.decrypted_secrets WHERE name = 'observation_coupure_url')
        AND EXISTS (SELECT 1 FROM vault.decrypted_secrets WHERE name = 'observation_coupure_secret');
    $c$;
BEGIN
  -- Base sans pg_cron (CI, poste local) : rien a faire.
  IF pg_catalog.to_regnamespace('cron') IS NULL THEN
    RAISE NOTICE 'FERMETURE-15 : pg_cron absent, tache non retouchee';
    RETURN;
  END IF;
  EXECUTE 'SELECT jobid, command FROM cron.job WHERE jobname = $1' INTO v_job, v_avant USING 'observation-coupure';
  IF v_job IS NULL THEN
    RAISE EXCEPTION 'FERMETURE-15 : tache observation-coupure absente ; rien n''est modifie';
  END IF;
  IF v_avant = v_nouvelle THEN
    RETURN;  -- deja fait
  END IF;
  IF v_avant IS DISTINCT FROM v_attendue THEN
    RAISE EXCEPTION 'FERMETURE-15 : la commande actuelle n''est pas celle attendue (md5 %) ; rien n''est modifie',
      pg_catalog.md5(coalesce(v_avant, ''));
  END IF;
  -- Seule la commande change : l'etat (`active`) et le rythme restent ceux de la tache.
  EXECUTE 'SELECT cron.alter_job(job_id := $1, command := $2)' USING v_job, v_nouvelle;
END
$tache$;

-- ------------------------------------------------------------------
-- Controle final
-- ------------------------------------------------------------------
DO $postflight$
DECLARE
  v_a pg_catalog.regprocedure := 'public.annoncer_fermeture_salle(text, text[])'::pg_catalog.regprocedure;
  v_p pg_catalog.regprocedure := 'private.fermeture_salles_a_passer(timestamptz)'::pg_catalog.regprocedure;
  v_commande text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = v_a AND p.prosecdef
                    AND p.proconfig @> ARRAY['search_path=""']) THEN
    RAISE EXCEPTION 'FERMETURE-15 : annoncer_fermeture_salle sans DEFINER ou search_path';
  END IF;
  IF pg_catalog.has_function_privilege('anon', v_a, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', v_a, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', v_p, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', v_p, 'EXECUTE') THEN
    RAISE EXCEPTION 'FERMETURE-15 : fonction executable par un client';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro')
     AND pg_catalog.has_function_privilege('agent_ro', v_a, 'EXECUTE') THEN
    RAISE EXCEPTION 'FERMETURE-15 : annoncer_fermeture_salle executable par agent_ro';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_p), 'grace_after_end_minutes') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_p), 'hours => 12') > 0 THEN
    RAISE EXCEPTION 'FERMETURE-15 : la tache passe encore douze heures apres le dernier cours';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.enregistrer_webhook_livekit(text,text,text,uuid,timestamptz,jsonb)'::pg_catalog.regprocedure),
       $a$or (e.source = 'server'$a$) = 0 THEN
    RAISE EXCEPTION 'FERMETURE-15 : enregistrer_webhook_livekit non retouchee';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.etat_presence(uuid,uuid)'::pg_catalog.regprocedure),
       $a$v_dernier_source in ('user_action', 'server')$a$) = 0 THEN
    RAISE EXCEPTION 'FERMETURE-15 : etat_presence non retouchee';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure), $a$'coupure_a'$a$) = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure),
       $a$v_expire := least(v_expire, v_seance.ended_at$a$) = 0 THEN
    RAISE EXCEPTION 'FERMETURE-15 : autoriser_jeton_video non retouchee';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure),
       $a$v_expire < now() + interval '1 second'$a$) = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure),
       $a$pg_catalog.floor(extract(epoch from (v_expire - now())))::int$a$) = 0 THEN
    RAISE EXCEPTION 'FERMETURE-15 : jeton de moins d''une seconde encore possible';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.unnest(ARRAY[
               'public.autoriser_jeton_video(uuid,uuid,text,text)',
               'public.entrer_observation(uuid,text)',
               'public.autoriser_geste_salle(uuid,uuid,uuid,text)']::pg_catalog.regprocedure[]) f
              WHERE pg_catalog.strpos(pg_catalog.pg_get_functiondef(f),
                      $a$now() > v_seance.ended_at + make_interval(mins => v_grace)$a$) > 0
                 OR pg_catalog.strpos(pg_catalog.lower(pg_catalog.pg_get_functiondef(f)),
                      $a$now() >= v_seance.ended_at + make_interval(mins => v_grace)$a$) = 0) THEN
    RAISE EXCEPTION 'FERMETURE-15 : une porte dit encore ouverte a l''heure de la coupure';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.motif_refus_salle(uuid,uuid,uuid)'::pg_catalog.regprocedure),
       $a$now() > v_seance.ended_at + make_interval(mins => v_grace)$a$) > 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.motif_refus_salle(uuid,uuid,uuid)'::pg_catalog.regprocedure),
       $a$now() + interval '1 second' >= v_seance.ended_at + make_interval(mins => v_grace)$a$) = 0 THEN
    RAISE EXCEPTION 'FERMETURE-15 : motif_refus_salle ne dit pas « terminee » la derniere seconde';
  END IF;
  IF pg_catalog.to_regclass('public.sessions_fin_prevue_cours_idx') IS NULL THEN
    RAISE EXCEPTION 'FERMETURE-15 : index sessions_fin_prevue_cours_idx absent';
  END IF;
  IF pg_catalog.to_regclass('cron.job') IS NOT NULL THEN
    EXECUTE 'SELECT command FROM cron.job WHERE jobname = $1' INTO v_commande USING 'observation-coupure';
    IF pg_catalog.strpos(coalesce(v_commande, ''), 'private.fermeture_salles_a_passer') = 0 THEN
      RAISE EXCEPTION 'FERMETURE-15 : la tache observation-coupure ne passe pas sur toutes les salles';
    END IF;
  END IF;
END;
$postflight$;
