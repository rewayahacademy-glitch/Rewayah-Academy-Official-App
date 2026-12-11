-- C1-FENETRE (directeur, 03/12/2026 : « LiveKit Cloud, ça coûte très cher. [...] Elle doit ouvrir 5 minutes
-- avant. Et fermer, peut-être 15 minutes, là c'est bon, maximum 15. Mais les 20 minutes avant, on ne permet
-- pas de rentrer dans la classe, mais tu dois permettre aux utilisateurs de tester leur caméra et leur
-- micro. »).
--
-- Fichier SANS aucun mot d'effacement (B5) : installable par le pilote tel quel.
--
-- Ce qui change, pour les cours d'une classe (`session_type` `standard` ou `child`) :
--   * la salle LiveKit (le jeton, donc la connexion payante) s'ouvre 5 minutes avant le debut, et plus
--     20 (constante de `private.salle_ouverture`, calcul pur sans aucune lecture : consigne 29 du 03/12) ;
--   * elle se ferme 15 minutes au plus apres la fin prevue : `grace_after_end_minutes` (15 en production,
--     inchange) est desormais borne de 0 a 15 ; une valeur plus grande est refusee par la base ;
--     ce lot refuse tout NOUVEAU jeton apres fin + 15 ; il ne coupe pas une salle occupee. A3 (« ne pas
--     couper l'enseignant ») est remplace par la decision du directeur du 03/12/2026 : la salle est coupee
--     a fin + 15, meme avec l'enseignant dedans, au meme moment que la fin du chrono ; voir le lot
--     FERMETURE-15 (branche claude/jolly-turing-urmofs-fermeture-15), qui fait la coupure ;
--   * `join_window_minutes` (20) et `sessions.join_opens_at` (debut - 20) NE changent PAS de valeur : ils
--     disent desormais quand s'ouvre l'AVANT-SALLE : a T-20, l'essai de la camera et du micro sur
--     l'appareil, sans aucune connexion a LiveKit ; le bouton « Rejoindre la salle » n'apparait qu'a T-5,
--     a l'ouverture de la salle (revue adverse finale du pilote, 04/12/2026, point 8). L'application lit
--     toujours la meme horloge ; seule la porte du jeton est plus etroite.
--   * DEUX SOURCES du chiffre 5 (revue du pilote, 04/12/2026, point 6) : `private.salle_ouverture` (ici, la
--     seule qui decide) et `seuilEntreeSalle` (lib/core/video/pre_vol.dart, qui ne sert qu'a dire l'heure sur
--     les cartes ; un test Dart la garde a 5 min). Le `join_opens_at_utc` (debut - 20) des horloges veut dire
--     « essai possible », jamais « entree ». Changer l'une impose de changer l'autre.
--
-- Entretiens et reunions (`entretien`, `reunion`) : rien ne change (leur ouverture reste
-- `coalesce(join_opens_at, debut - join_window_minutes)`) ; l'ordre du directeur vise la classe. A
-- trancher par lui s'il veut la meme regle pour les entretiens.
--
-- B1, lecteurs de la fenetre d'ouverture recenses (production, 03/12/2026, lecture seule) :
--   * portes qui refusent l'entree, retouchees ici par ancre (B4) pour lire `private.salle_ouverture`
--     (sur la ligne de `sessions` qu'elles ont deja lue : aucune lecture ajoutee) :
--       public.autoriser_jeton_video (et donc public.autoriser_jeton_video_eleve, qui l'appelle),
--       public.entrer_observation (visite d'un tuteur ou de la direction),
--       public.autoriser_geste_salle (gestes de l'enseignant sur un eleve),
--       public.motif_refus_salle (l'heure d'ouverture dite a l'ecran : « La salle ouvre a HH:MM ») ;
--   * lecteurs laisses tels quels, avec la raison :
--       public.horloge_classe, public.horloge_seance, public.cours_du_moment_mes_classes : l'horloge que
--         lit l'application ; son `join_opens_at_utc` (debut - 20) ouvre l'avant-salle, voulu ;
--       public.seance_a_rejoindre (concierge), public.materialiser_seances_groupe,
--         public.fixer_nouvelle_date_seance : creent la seance et posent `join_opens_at` (debut - 20) ;
--         creer la ligne a T-20 ne coute rien et permet l'avant-salle ;
--       public.etat_presence : « pas encore ouverte » avant debut - 20 ; entre T-20 et T-5 personne ne
--         peut etre connecte, l'etat reste juste ;
--       public.couper_visites_observation_echues, public.noter_sortie_app, private.presence_temps_reel :
--         lisent `grace_after_end_minutes` (15, inchange) ;
--       entretiens (planifier_entretien, reserver_creneau_entretien, mon_entretien,
--         private.candidature_geste_deplacer_entretien) : hors perimetre, voir plus haut ;
--   * Edge : `create-room-token` delegue a `autoriser_jeton_video` (aucune fenetre a lui) ;
--     `_shared/fermeture_salle.ts` lit `grace_after_end_minutes` ; `_shared/publication_differee.ts` n'a
--     qu'un commentaire (« vingt minutes ») mis a jour dans le meme lot.
--   * Dart : `lib/core/video/pre_vol.dart` (`seuilOuvertureSalle` = avant-salle, 20 ;
--     `seuilEntreeSalle` = 5, nouveau) ; la salle (`lib/features/salle/salle_page.dart`) montre l'avant-salle
--     quand le serveur repond `pas_encore_ouverte`.

-- ---------------------------------------------------------------------------
-- 0. Retouche d'une fonction par un passage ancre (B4, meme methode que 20261203100000).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  -- Rejouable : deja retouchee, rien a faire.
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'C1-FENETRE : ancre trouvee % fois dans %', v_n, p_fonction;
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  -- F86 : l'empreinte suit la nouvelle definition.
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. La fermeture : 15 minutes au plus apres la fin prevue (reglage existant, borne ici).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.salle_fenetre_valider()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v_n numeric;
BEGIN
  IF NEW.key IS DISTINCT FROM 'grace_after_end_minutes' THEN
    RETURN NEW;
  END IF;
  -- Directeur, 03/12/2026 : « fermer [...] maximum 15 ».
  IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number' THEN
    RAISE EXCEPTION 'reglage % : un nombre entier de minutes, de 0 a 15, est attendu', NEW.key
      USING ERRCODE = '22023';
  END IF;
  v_n := (NEW.value #>> '{}')::numeric;
  IF NOT coalesce(v_n = pg_catalog.trunc(v_n) AND v_n BETWEEN 0 AND 15, false) THEN
    RAISE EXCEPTION 'reglage % : un nombre entier de minutes, de 0 a 15, est attendu (decision du directeur du 03/12/2026)', NEW.key
      USING ERRCODE = '22023';
  END IF;
  NEW.value := pg_catalog.to_jsonb(v_n::integer);
  RETURN NEW;
END;
$function$;

DO $t$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger
                  WHERE tgname = 'app_config_salle_fenetre' AND tgrelid = 'public.app_config'::regclass) THEN
    CREATE TRIGGER app_config_salle_fenetre BEFORE INSERT OR UPDATE ON public.app_config
      FOR EACH ROW EXECUTE FUNCTION private.salle_fenetre_valider();
  END IF;
END;
$t$;

-- ---------------------------------------------------------------------------
-- 2. L'ouverture de la salle d'une seance, calculee a un seul endroit.
-- ---------------------------------------------------------------------------
-- Consigne 29 du directeur (03/12/2026 : « performance et optimisation BD ») : la porte du jeton est
-- l'appel le plus frequent ; ce calcul ne lit RIEN (ni table ni reglage). Il recoit les valeurs que chaque
-- porte a deja lues (sa ligne de `sessions`, sa `join_window_minutes`).
--
-- Cours d'une classe : la plus tardive de l'ouverture de l'avant-salle (`join_opens_at`, ou debut -
-- fenetre) et de debut - 5 minutes. Une `join_opens_at` avancee a la main n'ouvre donc plus une salle de
-- cours avant T-5. Les 5 minutes sont une constante : les changer demande une decision datee du directeur
-- et une migration (un reglage ajouterait une lecture a chaque jeton). Entretien, reunion : inchange.
CREATE OR REPLACE FUNCTION private.salle_ouverture(
  p_type text, p_debut timestamptz, p_join_opens_at timestamptz, p_fenetre_minutes integer)
RETURNS timestamptz
LANGUAGE sql
IMMUTABLE
PARALLEL SAFE
SET search_path = ''
AS $function$
  SELECT CASE
           WHEN p_type IN ('standard', 'child') THEN
             GREATEST(
               coalesce(p_join_opens_at, p_debut - pg_catalog.make_interval(mins => p_fenetre_minutes)),
               p_debut - pg_catalog.make_interval(mins => 5))
           ELSE
             coalesce(p_join_opens_at, p_debut - pg_catalog.make_interval(mins => p_fenetre_minutes))
         END;
$function$;

ALTER FUNCTION private.salle_ouverture(text, timestamptz, timestamptz, integer) OWNER TO postgres;
ALTER FUNCTION private.salle_fenetre_valider() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.salle_ouverture(text, timestamptz, timestamptz, integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.salle_fenetre_valider() FROM PUBLIC, anon, authenticated;
DO $agent$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.salle_ouverture(text, timestamptz, timestamptz, integer), private.salle_fenetre_valider() FROM agent_ro';
  END IF;
END;
$agent$;
COMMENT ON FUNCTION private.salle_ouverture(text, timestamptz, timestamptz, integer) IS
  'C1-FENETRE (directeur, 03/12/2026) : l''instant ou la salle LiveKit d''une seance s''ouvre. Cours : jamais avant debut - 5 minutes. Calcul pur, sans lecture. Lu par autoriser_jeton_video, entrer_observation, autoriser_geste_salle, motif_refus_salle.';

-- ---------------------------------------------------------------------------
-- 3. Les quatre portes lisent cette ouverture (B4 : par ancre, jamais une recopie).
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer(
  'public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure,
  'now() < coalesce(v_seance.join_opens_at, v_seance.started_at - make_interval(mins => v_fenetre))',
  'now() < private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre)');

SELECT pg_temp.remplacer(
  'public.entrer_observation(uuid,text)'::regprocedure,
  'now() < coalesce(v_seance.join_opens_at, v_seance.started_at - make_interval(mins => v_fenetre))',
  'now() < private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre)');

-- La visite refusee avant l'heure dit QUAND la salle ouvre (reprise du pilote, 03/12/2026) : le
-- client affiche « La salle ouvre a HH:MM », jamais « pas ouverte a cette heure » seul. Calcul pur
-- sur la ligne deja lue, aucune lecture ajoutee ; nul quand la seance est finie.
SELECT pg_temp.remplacer(
  'public.entrer_observation(uuid,text)'::regprocedure,
  E'return jsonb_build_object(\'autorise\', false, \'motif_refus\', \'hors_fenetre\');',
  E'return jsonb_build_object(\'autorise\', false, \'motif_refus\', \'hors_fenetre\',\n      \'ouverture_utc\', case when now() < private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre)\n        then private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre) end);');

SELECT pg_temp.remplacer(
  'public.autoriser_geste_salle(uuid,uuid,uuid,text)'::regprocedure,
  E'OR now() < coalesce(v_seance.join_opens_at,\n                         v_seance.started_at - make_interval(mins => v_fenetre))',
  'OR now() < private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre)');

-- motif_refus_salle lit une ligne partielle : la meme lecture rend aussi le type de seance.
SELECT pg_temp.remplacer(
  'public.motif_refus_salle(uuid,uuid,uuid)'::regprocedure,
  E'select s.id, s.status, s.started_at, s.ended_at, s.join_opens_at\n    into v_seance',
  E'select s.id, s.status, s.started_at, s.ended_at, s.join_opens_at, s.session_type\n    into v_seance');
SELECT pg_temp.remplacer(
  'public.motif_refus_salle(uuid,uuid,uuid)'::regprocedure,
  E'v_ouverture := coalesce(\n    v_seance.join_opens_at,\n    v_seance.started_at - make_interval(mins => v_fenetre)\n  );',
  'v_ouverture := private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre);');

-- Le commentaire qui disait « 20 min par defaut » dans la porte du jeton.
SELECT pg_temp.remplacer(
  'public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure,
  '-- La fenetre d''ouverture : configurable (D-13, 20 min par defaut), jusqu''a',
  '-- La fenetre d''ouverture (C1-FENETRE, 03/12/2026) : 5 min avant un cours (private.salle_ouverture), jusqu''a');

-- ---------------------------------------------------------------------------
-- 4. Controle apres pose.
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure,
      'public.entrer_observation(uuid,text)'::regprocedure,
      'public.autoriser_geste_salle(uuid,uuid,uuid,text)'::regprocedure,
      'public.motif_refus_salle(uuid,uuid,uuid)'::regprocedure] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f), 'private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre)') = 0 THEN
      RAISE EXCEPTION 'C1-FENETRE : % ne lit pas private.salle_ouverture', v_f;
    END IF;
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f), 'coalesce(v_seance.join_opens_at') > 0 THEN
      RAISE EXCEPTION 'C1-FENETRE : % garde une autre ouverture', v_f;
    END IF;
    IF NOT (SELECT p.prosecdef FROM pg_catalog.pg_proc p WHERE p.oid = v_f) THEN
      RAISE EXCEPTION 'C1-FENETRE : % n''est plus SECURITY DEFINER', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.entrer_observation(uuid,text)'::regprocedure), '''ouverture_utc''') = 0 THEN
    RAISE EXCEPTION 'C1-FENETRE : entrer_observation ne rend pas l''heure d''ouverture';
  END IF;
  IF public.app_config_int('grace_after_end_minutes', 15) NOT BETWEEN 0 AND 15 THEN
    RAISE EXCEPTION 'C1-FENETRE : fermeture hors bornes (%)', public.app_config_int('grace_after_end_minutes', 15);
  END IF;
  IF private.salle_ouverture('standard', '2026-12-03 10:00+00', '2026-12-03 09:40+00', 20) <> '2026-12-03 09:55+00'::timestamptz
     OR private.salle_ouverture('entretien', '2026-12-03 10:00+00', '2026-12-03 09:40+00', 20) <> '2026-12-03 09:40+00'::timestamptz THEN
    RAISE EXCEPTION 'C1-FENETRE : calcul de l''ouverture faux';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'private.salle_ouverture(text,timestamptz,timestamptz,integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.salle_ouverture(text,timestamptz,timestamptz,integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'C1-FENETRE : private.salle_ouverture ouverte aux clients';
  END IF;
END;
$postflight$;
