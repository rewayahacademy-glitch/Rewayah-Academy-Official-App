-- H25 REMPLACEMENT, LES DEFAUTS QUI RESTENT (pilote, 18/12/2026). Suite de H23 (20261220300000), dont le compte rendu
-- laissait six defauts tels quels (docs/current/HARMONISATION-2026-12-17/H23-REMPLACEMENT-JUSTE.md, par. 0 point 8). Carte
-- des consequences et preuves : docs/current/HARMONISATION-2026-12-17/H25-REMPLACEMENT-SUITE.md.
--
-- Ce qui change, et rien d'autre :
--   1. Le remplacant retenu lit le jour et l'heure : sa notification "une seance vous est confiee" (portee
--      "remplacant", pose par le serveur ou par la direction qui le designe) porte "debut_local", l'heure de la
--      seance chez lui (private.seance_debut_local, H23). La phrase "maintenant" (portee "remplacant_maintenant",
--      seance commencee) reste sans date. Cloche, push et courriel de repli (H17) la lisent.
--   2. L'heure de La Mecque dite : quand l'enseignant n'a aucun fuseau enregistre, private.absence_fuseau prend celui
--      de La Mecque ; la notification porte alors "heure_mecque" (vrai), et la cloche, le push et le courriel le
--      disent ("19:00 a La Mecque"). Une seule definition : private.enseignant_heure_mecque. public.push_reserver
--      rend "heure_mecque" au travailleur du push.
--   3. "J'accepte" (public.prendre_remplacement) refuse une seance ou aucun eleve ne peut entrer, par la regle de
--      H18-BIS (private.seance_sans_eleve, lue telle quelle) : erreur nommee "RemplacementSansEleve", que l'ecran dit
--      en une phrase. H23 ne la propose plus ; le geste la refuse aussi.
--   4. La carte de la journee relit l'etat de l'absence depuis le serveur : public.mes_seances_enseignant_v gagne, en
--      DERNIERE position, "absence_etat" (titulaire seulement, seance non annulee) : "sans_eleve" (absence declaree,
--      aucun eleve ne peut entrer), "enregistree" (absence declaree), "remplacant_confirme" (remplacement pris ou
--      designe), sinon NULL. Corps de la vue recopie a l'identique de son installation par ELV-2-BIS (20261220400000,
--      md5 de pg_get_viewdef verifie).
--   5. Avant le geste, la verite : public.ma_seance_sans_eleve(seance) dit au titulaire, et a lui seul, si aucun eleve
--      ne peut entrer dans sa seance (la meme regle, private.seance_sans_eleve) ; l'ecran remplace alors "Un
--      remplacant sera recherche" par ce qui se passera vraiment. La vue (point 4) la lit aussi.
-- Rien ne change des regles decidees : rang par genre puis langue, fenetre, aucun courriel pour ces alertes hors repli.
--
-- Aucun mot d'effacement. Aucune donnee de personne ecrite. Sans BEGIN ni COMMIT de premier niveau. Rejouable. ASCII.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : H23 et ELV-2-BIS installees ; les corps remplaces sont ceux de la production apres H23 (md5 de
--    prosrc), ou deja ceux de ce lot ; les corps lus sont ceux de la production ; la vue est celle d'ELV-2-BIS.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('public.remplacements_seance') IS NULL
     OR pg_catalog.to_regclass('public.notifications') IS NULL
     OR pg_catalog.to_regclass('public.push_sortants') IS NULL
     OR pg_catalog.to_regclass('public.teacher_profiles') IS NULL
     OR pg_catalog.to_regprocedure('public.app_role()') IS NULL
     OR pg_catalog.to_regprocedure('public.app_account_valid()') IS NULL
     OR pg_catalog.to_regprocedure('private.remplacement_proposable(uuid,uuid)') IS NULL THEN
    RAISE EXCEPTION 'H25 : H23 (20261220300000) n''est pas installee, ou une table appelee manque';
  END IF;
  FOR v_attendu IN
    SELECT v.column1 AS f, v.column2 AS avant, v.column3 AS apres
      FROM (VALUES
        -- Lues, pas remplacees.
        ('private.seance_sans_eleve(uuid)',
         '0c5be2c9ccbf0766ab19caef32255556', '0c5be2c9ccbf0766ab19caef32255556'),
        ('private.absence_fuseau(uuid)',
         'a5511e2107dae5ba896b67ff910d82b5', 'a5511e2107dae5ba896b67ff910d82b5'),
        ('private.seance_debut_local(uuid,uuid)',
         '7a9c467ddc75507e81ddc36d998bb046', '7a9c467ddc75507e81ddc36d998bb046'),
        ('private.remplacement_proposable(uuid,uuid)',
         'e050bf2f4d5751f5f88bab3a57ee013c', 'e050bf2f4d5751f5f88bab3a57ee013c'),
        -- Remplacees (corps de H23).
        ('public.remplacements_seance_notifier_enseignants()',
         '210585c5fb481e836fedf17f076968e3', 'a0fa8b03800983d96b42aadee262401c'),
        ('public.prendre_remplacement(uuid,uuid)',
         '9108df1fd44faeae7c3ea77f4cd2d2cf', '9ab3d46134c9bd967c3acb6f8ce636de'),
        ('public.push_reserver(integer)',
         'eb3d560b2977dce94c3b5b01e7a3efaa', 'dec115f50c917bcb463e52e9d952422d')
      ) AS v
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_attendu.avant, v_attendu.apres) THEN
      RAISE EXCEPTION 'H25 preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_attendu.f, v_md5;
    END IF;
  END LOOP;
  -- La vue : un autre lot qui l'aurait changee entre-temps arrete l'installation (sinon ce CREATE OR REPLACE effacerait
  -- son travail).
  SELECT pg_catalog.md5(pg_catalog.pg_get_viewdef(c.oid, true)) INTO v_md5 FROM pg_catalog.pg_class c
   WHERE c.oid = pg_catalog.to_regclass('public.mes_seances_enseignant_v');
  IF v_md5 IS NULL OR v_md5 NOT IN ('c9ac9ab2e33e7ca4fbbeb4980b7f5875', '3cf2a649d3e611268640b6281abf4915') THEN
    RAISE EXCEPTION 'H25 preflight : definition inattendue de public.mes_seances_enseignant_v (md5 %), relire la '
                    'production', v_md5;
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. L'heure de La Mecque, faute de fuseau : vrai quand private.absence_fuseau (lue telle quelle) rend La Mecque sans
--    que l'enseignant ait enregistre ce fuseau (aucun fuseau, ou un fuseau illisible).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.enseignant_heure_mecque(p_enseignant uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.absence_fuseau(p_enseignant) = 'Asia/Riyadh'
     AND (SELECT tp.timezone_iana FROM public.teacher_profiles tp WHERE tp.profile_id = p_enseignant)
         IS DISTINCT FROM 'Asia/Riyadh';
$function$;
COMMENT ON FUNCTION private.enseignant_heure_mecque(uuid) IS
  'H25 : vrai quand l''heure dite a l''enseignant (private.absence_fuseau, private.seance_debut_local) est celle de La '
  'Mecque faute de fuseau enregistre ; la notification porte alors heure_mecque et le texte le dit.';
REVOKE ALL ON FUNCTION private.enseignant_heure_mecque(uuid) FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Les destinataires (corps de H23, md5 verifie, recopie puis complete) : la proposition et "le remplacement est
--    attribue" disent quand l'heure est celle de La Mecque ; le remplacant retenu d'une seance a venir lit le jour et
--    l'heure. Rien d'autre ne change.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.remplacements_seance_notifier_enseignants()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v_portee text;
BEGIN
  IF NEW.evenement = 'absence_declaree' THEN
    -- H17 (18/12/2026) : une absence posee par le serveur (origine "auto", etape c de
    -- private.remplacement_auto_passer) est suivie, dans la meme transaction, du remplacement pris par l'enseignant
    -- pret. La proposer a l'equipe ("J'accepte") serait une fausse alerte pour une seance deja confiee : push, cloche
    -- et, depuis H15, courriel de repli a chaque enseignant sans push. Seule l'absence declaree par une personne
    -- (origine "manuelle") ouvre la proposition.
    IF NEW.origine = 'auto' THEN
      RETURN NEW;
    END IF;
    -- H23 : la proposition ne va qu'a qui peut la prendre (pas le titulaire, eligible, libre a l'heure de la seance),
    -- et a personne quand aucun eleve ne peut entrer (H18-BIS : la seance sera annulee a son heure, sans report).
    -- H25 : sans fuseau enregistre, l'heure dite est celle de La Mecque, et la notification le porte.
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    SELECT p.id, 'remplacement_propose',
           pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'session_id', NEW.session_id,
             'debut_local', private.seance_debut_local(NEW.session_id, p.id),
             'heure_mecque', CASE WHEN private.enseignant_heure_mecque(p.id) THEN true END)),
           '/enseignant/journee/remplacements'
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id
     WHERE p.role = 'teacher'
       AND p.id <> NEW.enseignant_titulaire_id
       AND p.account_status = 'active'
       AND p.deleted_at IS NULL
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND tp.deleted_at IS NULL
       AND tp.kyc_status = 'approved'
       AND private.remplacement_proposable(NEW.session_id, p.id);
    RETURN NEW;
  END IF;

  -- Pris ou designe. H23 : "le remplacement est attribue" ne va qu'aux enseignants a qui la seance avait ete
  -- proposee ; le remplacant a sa propre notification, ci-dessous (H17), jamais la phrase generale de l'equipe.
  INSERT INTO public.notifications (destinataire, evenement, params, destination)
  SELECT d.destinataire, 'remplacement_pris',
         pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'session_id', NEW.session_id,
           'debut_local', private.seance_debut_local(NEW.session_id, d.destinataire),
           'heure_mecque', CASE WHEN private.enseignant_heure_mecque(d.destinataire) THEN true END)),
         '/enseignant/journee/remplacements'
    FROM (SELECT DISTINCT n.destinataire
            FROM public.notifications n
           WHERE n.evenement IN ('remplacement_propose', 'remplacement_pre_alerte')
             AND n.params ->> 'session_id' = NEW.session_id::text) d
    JOIN public.profiles p ON p.id = d.destinataire
   WHERE p.role = 'teacher'
     AND p.deleted_at IS NULL
     AND d.destinataire <> NEW.enseignant_titulaire_id
     AND (NEW.enseignant_remplacant_id IS NULL OR d.destinataire <> NEW.enseignant_remplacant_id);
  -- H17 (18/12/2026) : le remplacant apprend que la seance lui est confiee. Avant ce lot, personne ne le lui disait
  -- quand le serveur decidait (echeance de la pre-alerte, fin de la fenetre de priorite) : l'ecran lui avait dit
  -- "Restez disponible". Portee "remplacant_maintenant" si la seance a commence (le push dit d'entrer dans la salle),
  -- "remplacant" sinon. Rien quand il a decide lui-meme dans son propre appel : son ecran le lui dit deja.
  -- H25 : une seance a venir dit son jour et son heure chez le remplacant (et La Mecque, faute de fuseau) ;
  -- "maintenant" reste sans date.
  IF NEW.enseignant_remplacant_id IS NOT NULL
     AND auth.uid() IS DISTINCT FROM NEW.enseignant_remplacant_id THEN
    SELECT CASE WHEN s.started_at <= pg_catalog.now() THEN 'remplacant_maintenant' ELSE 'remplacant' END
      INTO v_portee
      FROM public.sessions s
     WHERE s.id = NEW.session_id;
    v_portee := coalesce(v_portee, 'remplacant');
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES (NEW.enseignant_remplacant_id, 'remplacement_pris',
            pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
              'session_id', NEW.session_id,
              'portee', v_portee,
              'debut_local', CASE WHEN v_portee = 'remplacant'
                                  THEN private.seance_debut_local(NEW.session_id, NEW.enseignant_remplacant_id) END,
              'heure_mecque', CASE WHEN v_portee = 'remplacant'
                                        AND private.enseignant_heure_mecque(NEW.enseignant_remplacant_id)
                                   THEN true END)),
            '/enseignant/journee');
  END IF;
  -- H23 : la seance est confiee ; aucune proposition n'attend plus de geste, pas meme celle du remplacant.
  PERFORM private.remplacement_clore_propositions(NEW.session_id::text);
  RETURN NEW;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. "J'accepte" (corps de H23, md5 verifie, recopie) : une seance ou aucun eleve ne peut entrer ne se prend pas
--    (private.seance_sans_eleve, la regle de H18-BIS). Rien d'autre ne change.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.prendre_remplacement(p_session_id uuid, p_cle_idempotence uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_session public.sessions%ROWTYPE;
  v_existing public.remplacements_seance%ROWTYPE;
  v_moi uuid := auth.uid();
  v_rang smallint;
  v_tete uuid;
  v_ouverture timestamptz;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_session_id IS NULL OR p_cle_idempotence IS NULL THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE acteur_id = v_moi AND cle_idempotence = p_cle_idempotence;
  IF FOUND THEN
    IF v_existing.session_id <> p_session_id OR v_existing.evenement <> 'remplacement_pris' THEN
      RAISE EXCEPTION 'CleIdempotenceDejaUtilisee' USING ERRCODE = '23505';
    END IF;
    RETURN jsonb_build_object('etat', 'acceptee', 'sessionId', p_session_id);
  END IF;
  SELECT * INTO v_session FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  -- A3 (31/10/2026) : une absence reste a prendre jusqu'a la fin prevue de
  -- la seance, seance prevue, en preparation ou deja ouverte.
  IF NOT FOUND OR v_session.deleted_at IS NOT NULL
     OR v_session.status NOT IN ('planned', 'preflight', 'in_progress')
     OR v_session.ended_at <= pg_catalog.now() OR v_session.groupe_id IS NULL THEN
    RETURN jsonb_build_object('etat', 'dejaPrise');
  END IF;
  -- REMPLACEMENT-TEMPS-REEL : toute l'equipe peut accepter ; le genre et la
  -- langue ne font que le rang.
  IF NOT private.remplacant_eligible_sans_genre(p_session_id, v_moi) THEN
    RETURN jsonb_build_object('etat', 'dejaPrise');
  END IF;
  -- Le titulaire ne prend jamais sa propre absence ; un enseignant n'est
  -- jamais pris pendant son propre cours (R12, memes refus que la direction).
  IF v_session.teacher_id = v_moi THEN
    RAISE EXCEPTION 'RemplacantIncompatible' USING ERRCODE = '22023';
  END IF;
  IF NOT private.remplacant_libre_a_l_heure(p_session_id, v_moi) THEN
    RAISE EXCEPTION 'RemplacantOccupe' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE session_id = p_session_id ORDER BY cree_le DESC, id DESC LIMIT 1;
  IF NOT FOUND OR v_existing.evenement <> 'absence_declaree' THEN
    IF FOUND AND v_existing.enseignant_remplacant_id = v_moi
       AND v_existing.evenement = 'remplacement_pris' THEN
      RETURN jsonb_build_object('etat', 'acceptee', 'sessionId', p_session_id);
    END IF;
    RETURN jsonb_build_object('etat', 'dejaPrise');
  END IF;
  -- H25 (18/12/2026) : une seance ou aucun eleve ne peut entrer n'est proposee a personne (H23) ; elle ne se prend pas
  -- non plus, depuis un ecran reste ouvert. La regle de H18-BIS, lue telle quelle.
  IF private.seance_sans_eleve(p_session_id) IS NOT NULL THEN
    RAISE EXCEPTION 'RemplacementSansEleve' USING ERRCODE = '22023';
  END IF;
  -- REMPLACEMENT-TEMPS-REEL (07/11/2026) : l'acceptation, avec son rang ; un
  -- second appel (fin du compte a rebours) n'ecrit rien de plus.
  v_rang := private.remplacement_rang(p_session_id, v_moi);
  INSERT INTO private.remplacements_acceptations
    (absence_id, session_id, enseignant_id, rang, cle_idempotence)
  VALUES (v_existing.id, p_session_id, v_moi, v_rang, p_cle_idempotence)
  ON CONFLICT (absence_id, enseignant_id) DO NOTHING;
  IF private.remplacement_choisir(v_existing.id) IS NOT NULL THEN
    SELECT * INTO v_existing FROM public.remplacements_seance
     WHERE session_id = p_session_id ORDER BY cree_le DESC, id DESC LIMIT 1;
    IF v_existing.enseignant_remplacant_id = v_moi THEN
      RETURN jsonb_build_object('etat', 'acceptee', 'sessionId', p_session_id);
    END IF;
    RETURN jsonb_build_object('etat', 'dejaPrise');
  END IF;
  -- En tete : celui que le choix retiendrait maintenant (HARMONISATION-A :
  -- l'ordre et la fenetre communs ; H23 : le meme ordre que le choix, parmi les
  -- seuls candidats).
  SELECT o.meilleur, o.fin_fenetre INTO v_tete, v_ouverture
    FROM private.remplacement_ordre_absence(v_existing.id) o;
  RETURN jsonb_build_object('etat', 'enAttente', 'sessionId', p_session_id,
    'finFenetre', v_ouverture,
    'enTete', v_tete = v_moi);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Le push (corps de H23, md5 verifie, recopie puis complete) : la ligne dit quand l'heure de la notification est
--    celle de La Mecque ("heure_mecque").
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.push_reserver(p_lot integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_ids uuid[];
BEGIN
  -- Plus d'appareil actif : la ligne sort de la file, sans envoi.
  UPDATE public.push_sortants s
     SET statut = 'sans_appareil'
   WHERE s.statut = 'en_attente'
     AND NOT EXISTS (SELECT 1 FROM public.abonnements_push a
                      WHERE a.profile_id = s.destinataire AND a.retire_le IS NULL);

  WITH choisis AS (
    SELECT s.id FROM public.push_sortants s
     WHERE (s.statut = 'en_attente' AND s.prochaine_tentative <= pg_catalog.now())
        OR (s.statut = 'envoi' AND s.reserve_le < pg_catalog.now() - interval '10 minutes')
     -- H3 : une diffusion (annonce) passe apres toute alerte.
     ORDER BY (s.evenement = 'annonce_direction'), s.prochaine_tentative
     LIMIT LEAST(GREATEST(coalesce(p_lot, 20), 1), 100)
     FOR UPDATE SKIP LOCKED
  ), pris AS (
    UPDATE public.push_sortants s
       SET statut = 'envoi', reserve_le = pg_catalog.now(), tentatives = s.tentatives + 1
      FROM choisis WHERE s.id = choisis.id
    RETURNING s.id
  )
  SELECT pg_catalog.array_agg(pris.id) INTO v_ids FROM pris;

  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', s.id,
             'evenement', s.evenement,
             'portee', s.portee,
             'destination', s.destination,
             'tag', s.tag,
             'langue', coalesce(pr.langue_communication, 'fr'),
             -- H23 : l'heure de la seance chez la personne, quand la notification la porte.
             'debut_local', n0.params ->> 'debut_local',
             -- H25 : cette heure est celle de La Mecque, faute de fuseau enregistre.
             'heure_mecque', coalesce(n0.params -> 'heure_mecque' = 'true'::jsonb, false),
             -- Le nombre d'alertes ouvertes sous la meme etiquette.
             'nombre', CASE WHEN s.tag IS NULL THEN 1 ELSE GREATEST(1, (
               SELECT pg_catalog.count(*)::integer FROM public.notifications n
                 JOIN private.push_evenements e ON e.evenement = n.evenement
                WHERE n.destinataire = s.destinataire AND e.tag = s.tag
                  AND n.geste_requis AND n.geste_fait_le IS NULL AND n.ecartee_le IS NULL)) END,
             'abonnements', (
               SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                        'id', a.id, 'endpoint', a.endpoint, 'p256dh', a.p256dh, 'auth', a.auth)),
                      '[]'::jsonb)
                 FROM public.abonnements_push a
                WHERE a.profile_id = s.destinataire AND a.retire_le IS NULL
                  AND private.push_hote_autorise(a.endpoint)))
             ORDER BY (s.evenement = 'annonce_direction'), s.prochaine_tentative)
      FROM public.push_sortants s
      JOIN public.profiles pr ON pr.id = s.destinataire
      LEFT JOIN public.notifications n0 ON n0.id = s.notification_id
     WHERE s.id = ANY (v_ids)), '[]'::jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Avant le geste, la verite : le titulaire, et lui seul, lit si aucun eleve ne peut entrer dans sa seance (la regle
--    de H18-BIS). Tout autre appelant lit NULL. Lecture seule ; lue aussi par la vue (point 6), d'ou son droit
--    d'execution a tout role qui lit la vue (une fonction d'une vue s'execute avec les droits de qui lit la vue).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ma_seance_sans_eleve(p_session uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
           WHEN coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false)
                AND EXISTS (SELECT 1 FROM public.sessions s
                             WHERE s.id = p_session AND s.deleted_at IS NULL AND s.teacher_id = auth.uid())
           THEN private.seance_sans_eleve(p_session) IS NOT NULL
         END;
$function$;
COMMENT ON FUNCTION public.ma_seance_sans_eleve(uuid) IS
  'H25 : vrai quand aucun eleve ne peut entrer dans la seance (private.seance_sans_eleve, H18-BIS), faux sinon ; NULL '
  'pour tout appelant qui n''est pas l''enseignant titulaire de la seance. Lue par la carte de la journee avant le '
  'geste "Je serai absent", et par public.mes_seances_enseignant_v (absence_etat).';
REVOKE ALL ON FUNCTION public.ma_seance_sans_eleve(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ma_seance_sans_eleve(uuid) TO authenticated, service_role, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. Les seances de l'enseignant (corps d'ELV-2-BIS recopie a l'identique) : l'etat de l'absence du titulaire, en
--    derniere position. Options (security_barrier) et droits inchanges : CREATE OR REPLACE les garde.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.mes_seances_enseignant_v WITH (security_barrier = true) AS
SELECT s.id AS session_id,
    s.started_at,
    s.ended_at,
    s.status,
    s.session_type,
    s.prayer_pause_minutes,
    s.groupe_id,
    g.libelle AS groupe_libelle,
    g.type_public,
    g.seuil_max,
    count(DISTINCT sp.profile_id) FILTER (WHERE sp.role = 'student'::participant_role AND sp.deleted_at IS NULL)::integer AS nb_participants,
    (EXISTS ( SELECT 1
           FROM lesson_reports lr
          WHERE lr.session_id = s.id AND lr.deleted_at IS NULL)) AS cahier_depose,
    cahier_semaine_depose(s.id) AS cahier_semaine_depose,
        CASE
            WHEN s.groupe_id IS NOT NULL AND (s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) THEN ( SELECT count(*)::integer AS count
               FROM sessions rg
              WHERE rg.groupe_id = s.groupe_id AND rg.deleted_at IS NULL AND (rg.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) AND ((ROW(rg.started_at, rg.id) <= ROW(s.started_at, s.id))))
            ELSE NULL::integer
        END AS seance_numero,
    CASE WHEN g.id IS NULL THEN NULL::text WHEN g.mixte THEN 'mixte' ELSE coalesce(g.genre_public, 'indetermine') END AS groupe_genre,
        CASE
            WHEN s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status]) THEN NULL::text
            WHEN (EXISTS ( SELECT 1
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)) THEN NULL::text
            WHEN g.nature_fermeture IS NOT NULL AND s.motif_annulation LIKE 'fermeture de la classe (%' AND strpos(s.motif_annulation, ') : ') > 0 THEN NULLIF(btrim(substr(s.motif_annulation, strpos(s.motif_annulation, ') : ') + 4)), '')
            ELSE NULLIF(btrim(s.motif_annulation), '')
        END AS motif_annulation,
        CASE
            WHEN s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status]) THEN NULL::text
            WHEN (EXISTS ( SELECT 1
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)) THEN ( SELECT sse.motif
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)
            WHEN g.nature_fermeture IS NOT NULL AND s.motif_annulation LIKE 'fermeture de la classe (%' THEN 'classe_fermee'::text
            ELSE NULL::text
        END AS motif_annulation_code,
        -- H25 : l'etat de l'absence du titulaire, lu sur le dernier evenement de la seance ; jamais pour le remplacant,
        -- jamais pour une seance annulee (son motif le dit).
        CASE
            WHEN s.teacher_id IS DISTINCT FROM auth.uid() OR (s.status = ANY (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) THEN NULL::text
            ELSE ( SELECT
                    CASE
                        WHEN r.evenement = 'absence_declaree'::text THEN
                        CASE
                            WHEN ma_seance_sans_eleve(s.id) THEN 'sans_eleve'::text
                            ELSE 'enregistree'::text
                        END
                        WHEN r.evenement = ANY (ARRAY['remplacement_pris'::text, 'remplacement_designe_admin'::text]) THEN 'remplacant_confirme'::text
                        ELSE NULL::text
                    END AS etat
               FROM remplacements_seance r
              WHERE r.session_id = s.id
              ORDER BY r.cree_le DESC, r.id DESC
             LIMIT 1)
        END AS absence_etat
   FROM sessions s
     LEFT JOIN groupes g ON g.id = s.groupe_id
     LEFT JOIN session_participants sp ON sp.session_id = s.id
  WHERE s.deleted_at IS NULL AND (s.teacher_id = auth.uid() OR (EXISTS ( SELECT 1
           FROM ( SELECT x.evenement,
                    x.enseignant_remplacant_id
                   FROM remplacements_seance x
                  WHERE x.session_id = s.id
                  ORDER BY x.cree_le DESC, x.id DESC
                 LIMIT 1) r
          WHERE (r.evenement = ANY (ARRAY['remplacement_pris'::text, 'remplacement_designe_admin'::text])) AND r.enseignant_remplacant_id = auth.uid())))
  GROUP BY s.id, s.started_at, s.ended_at, s.status, s.session_type, s.prayer_pause_minutes, s.groupe_id, g.libelle, g.type_public, g.seuil_max, g.id, g.mixte, g.genre_public;

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. Empreintes : un commentaire de fonction qui porte md5_functiondef (F86) suit le corps installe (meme bloc que H23).
-- ---------------------------------------------------------------------------------------------------------------------
DO $empreinte$
DECLARE
  v_f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.remplacements_seance_notifier_enseignants()'::pg_catalog.regprocedure,
    'public.prendre_remplacement(uuid,uuid)'::pg_catalog.regprocedure,
    'public.push_reserver(integer)'::pg_catalog.regprocedure
  ] LOOP
    v_com := pg_catalog.obj_description(v_f, 'pg_proc');
    IF v_com ~ 'md5_functiondef=[0-9a-f]{32}' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
        pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9a-f]{32}',
          'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f))));
    END IF;
  END LOOP;
END
$empreinte$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. Postflight : les corps installes sont ceux de ce lot ; la vue finit par absence_etat, garde ses options et ses
--    droits ; les fonctions nouvelles ont exactement les droits voulus.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  FOR v_attendu IN
    SELECT v.column1 AS f, v.column2 AS apres
      FROM (VALUES
        ('private.enseignant_heure_mecque(uuid)', '409c6b57b668099b44415bc3699be604'),
        ('public.ma_seance_sans_eleve(uuid)', '6f3c4eab4e4160b4fdb1b40c66705569'),
        ('public.remplacements_seance_notifier_enseignants()', 'a0fa8b03800983d96b42aadee262401c'),
        ('public.prendre_remplacement(uuid,uuid)', '9ab3d46134c9bd967c3acb6f8ce636de'),
        ('public.push_reserver(integer)', 'dec115f50c917bcb463e52e9d952422d')
      ) AS v
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS DISTINCT FROM v_attendu.apres THEN
      RAISE EXCEPTION 'H25 postflight : % (md5 prosrc %) n''est pas le corps de ce lot', v_attendu.f, v_md5;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.md5(pg_catalog.pg_get_viewdef('public.mes_seances_enseignant_v'::pg_catalog.regclass, true)))
       IS DISTINCT FROM '3cf2a649d3e611268640b6281abf4915' THEN
    RAISE EXCEPTION 'H25 postflight : definition de public.mes_seances_enseignant_v inattendue apres installation';
  END IF;
  IF (SELECT pg_catalog.array_agg(a.attname::text ORDER BY a.attnum DESC)
        FROM pg_catalog.pg_attribute a
       WHERE a.attrelid = 'public.mes_seances_enseignant_v'::pg_catalog.regclass AND a.attnum > 0
         AND NOT a.attisdropped)[1:3]
     IS DISTINCT FROM ARRAY['absence_etat', 'motif_annulation_code', 'motif_annulation'] THEN
    RAISE EXCEPTION 'H25 postflight : public.mes_seances_enseignant_v ne finit pas par absence_etat';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                  WHERE c.oid = 'public.mes_seances_enseignant_v'::pg_catalog.regclass
                    AND 'security_barrier=true' = ANY (c.reloptions))
     OR pg_catalog.has_table_privilege('anon', 'public.mes_seances_enseignant_v', 'SELECT')
     OR NOT pg_catalog.has_table_privilege('authenticated', 'public.mes_seances_enseignant_v', 'SELECT') THEN
    RAISE EXCEPTION 'H25 postflight : options ou droits inattendus sur public.mes_seances_enseignant_v';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid IN ('public.remplacements_seance_notifier_enseignants()'::pg_catalog.regprocedure,
                              'public.prendre_remplacement(uuid,uuid)'::pg_catalog.regprocedure,
                              'public.push_reserver(integer)'::pg_catalog.regprocedure)
                AND coalesce(pg_catalog.obj_description(p.oid, 'pg_proc'), '') ~ 'md5_functiondef=[0-9a-f]{32}'
                AND pg_catalog.strpos(pg_catalog.obj_description(p.oid, 'pg_proc'),
                      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid))) = 0) THEN
    RAISE EXCEPTION 'H25 postflight : une empreinte F86 ne suit pas le corps installe';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'private.enseignant_heure_mecque(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.enseignant_heure_mecque(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.ma_seance_sans_eleve(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.prendre_remplacement(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.push_reserver(integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'public.push_reserver(integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H25 postflight : un droit d''execution est ouvert a un client';
  END IF;
  IF NOT pg_catalog.has_function_privilege('authenticated', 'public.ma_seance_sans_eleve(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('agent_ro', 'public.ma_seance_sans_eleve(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('service_role', 'public.ma_seance_sans_eleve(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.prendre_remplacement(uuid,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H25 postflight : un enseignant ne peut plus lire sa journee ou prendre un remplacement';
  END IF;
END
$postflight$;
