-- HORAIRES-MINUTES-FIN (R-08-FIN, 11/12/2026) : scenarios de la migration 20261211230000_horaires_minutes_fin. Prenoms et noms
-- FICTIFS. Chaque cas est une sous-transaction annulee.
--  A. Le pilotage compte libres et occupes a la minute : un creneau 17:30-18:30 occupe 17:30 a 18:30 (une classe a 18:15 est
--     croisee, une a 18:30 non, une a 17:00 oui) ; une seance de 90 minutes demande aussi l'heure declaree suivante ; a l'heure
--     pleine, le compte d'avant.
--  B. pilotage_admin_page rend la meme chose que la vue "par horaire" (lister_classes), "minute" dans chaque ligne, l'id d'une
--     ligne a l'heure pleine inchange, "|minute" sinon ; l'empreinte F86 suit le corps.
--  C. Les creneaux d'une meme classe se comparent a la minute : 17:30 (45 minutes) et 18:00 se chevauchent (refus), 17:30 et 18:15 non.
--  D. enseignants_pour_classe et enseignants_pour_public : un creneau pris a 17:30 occupe l'heure declaree 18 (a l'heure pleine, il
--     ne l'occupait pas) ; "minute_local" dans creneaux_pris.
--  E. L'export des donnees d'un enseignant rend la minute de sa classe.
--  F. Le recouvrement a la minute et la fenetre hebdomadaire (aides), les droits.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans la migration.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE FUNCTION pg_temp.q(p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO r;
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;
CREATE FUNCTION pg_temp.redevenir(p_uid uuid, p_role text DEFAULT 'admin') RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_uid, 'role', 'authenticated',
      'app_metadata', pg_catalog.jsonb_build_object('role', p_role))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
END $$;
-- Une classe sans enseignant (femmes), a l'heure, a la minute et de la duree donnees.
CREATE FUNCTION pg_temp.classe_sans_prof(p_jour integer, p_heure integer, p_minute integer, p_duree integer DEFAULT 60) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
         pg_catalog.format('{"type_public":"enfant","genre":"femmes","langue":"francais","creneaux":[{"jour":%s,"heure":%s,"minute":%s,"duree":%s}]}',
           p_jour, p_heure, p_minute, p_duree), 'classe sans enseignant', gen_random_uuid()));
  IF NOT (r ->> 'ok')::boolean THEN RAISE EXCEPTION 'creer_classe : %', r; END IF;
  RETURN (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
END $$;
CREATE FUNCTION pg_temp.affecter(p_classe uuid, p_ens uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q(pg_catalog.format('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)',
    p_classe, p_ens, 'affectation d''essai', gen_random_uuid())) $$;
-- Les enseignants libres (femmes) du pilotage, sur un horaire a la minute ; NULL si l'horaire n'a pas de ligne.
CREATE FUNCTION pg_temp.libres_f(p_jour integer, p_heure integer, p_minute integer) RETURNS integer LANGUAGE sql AS $$
  SELECT x.libres_f FROM private.cl_par_horaire_minutes() x
   WHERE x.type = 'enfant' AND x.jour = p_jour AND x.heure = p_heure AND x.minute = p_minute AND x.fuseau = 'Europe/Paris' $$;
CREATE FUNCTION pg_temp.erreur_creneaux(p_ens uuid, p_creneaux text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.q(pg_catalog.format(
    'SELECT to_jsonb(public.creer_classe_creneaux_admin(%L::uuid, %L, NULL, NULL::smallint, %L, %L::jsonb, %L))',
    p_ens, 'enfant', 'Europe/Paris', p_creneaux, 'femmes'));
  RETURN 'aucune erreur';
EXCEPTION WHEN OTHERS THEN
  RETURN SQLERRM;
END $$;

-- ===== A. Le pilotage compte libres et occupes a la minute
DO $cas$ DECLARE adm uuid; t uuid; c1 uuid; c2 uuid; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Minutes');
  PERFORM pg_temp.mk_dispo(t, ARRAY[1, 1, 1], ARRAY[17, 18, 19]);
  -- Libre de ses heures declarees : une classe a 17:30 (17:30-18:30) est couverte par les heures 17 et 18.
  c1 := pg_temp.classe_sans_prof(1, 17, 30);
  PERFORM pg_temp.verifier(pg_temp.libres_f(1, 17, 30) = 1, 'avant toute affectation, libre a 17:30 : ' || coalesce(pg_temp.libres_f(1, 17, 30)::text, 'rien'));
  -- Les trois horaires voisins, a creer avant l'affectation (une classe d'attente de plus par horaire).
  c2 := pg_temp.classe_sans_prof(1, 18, 15);
  PERFORM pg_temp.classe_sans_prof(1, 18, 30);
  PERFORM pg_temp.classe_sans_prof(1, 17, 0);
  PERFORM pg_temp.classe_sans_prof(1, 19, 0);
  PERFORM pg_temp.affecter(c1, t);
  PERFORM pg_temp.verifier((SELECT g.teacher_id = t FROM public.groupes g WHERE g.id = c1), 'la classe de 17:30 a son enseignante');
  PERFORM pg_temp.verifier(pg_temp.libres_f(1, 17, 30) = 0, 'elle occupe son propre horaire 17:30 : ' || coalesce(pg_temp.libres_f(1, 17, 30)::text, 'rien'));
  PERFORM pg_temp.verifier(pg_temp.libres_f(1, 18, 15) = 0,
    '18:15 (18:15-19:15) croise 17:30-18:30 : plus libre : ' || coalesce(pg_temp.libres_f(1, 18, 15)::text, 'rien'));
  PERFORM pg_temp.verifier(pg_temp.libres_f(1, 17, 0) = 0,
    '17:00 (17:00-18:00) croise 17:30-18:30 : plus libre : ' || coalesce(pg_temp.libres_f(1, 17, 0)::text, 'rien'));
  PERFORM pg_temp.verifier(pg_temp.libres_f(1, 18, 30) = 1,
    '18:30 (18:30-19:30) commence quand 17:30-18:30 finit : libre (couvert par 18 et 19) : ' || coalesce(pg_temp.libres_f(1, 18, 30)::text, 'rien'));
  PERFORM pg_temp.verifier(pg_temp.libres_f(1, 19, 0) = 1, '19:00 (19:00-20:00) est libre : ' || coalesce(pg_temp.libres_f(1, 19, 0)::text, 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A1-libres-occupes-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- Une seance de 90 minutes demande aussi l'heure declaree suivante ; a l'heure pleine et 60 minutes, le compte d'avant.
DO $cas$ DECLARE adm uuid; t uuid; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Longue');
  PERFORM pg_temp.mk_dispo(t, ARRAY[2], ARRAY[18]);
  PERFORM pg_temp.classe_sans_prof(2, 18, 0, 90);
  PERFORM pg_temp.classe_sans_prof(3, 18, 0, 60);
  PERFORM pg_temp.mk_dispo(t, ARRAY[3], ARRAY[18]);
  PERFORM pg_temp.verifier(pg_temp.libres_f(2, 18, 0) = 0, '90 minutes a 18:00 avec la seule case 18 : pas libre : ' || coalesce(pg_temp.libres_f(2, 18, 0)::text, 'rien'));
  PERFORM pg_temp.verifier(pg_temp.libres_f(3, 18, 0) = 1, '60 minutes a 18:00 avec la case 18 : libre, comme avant : ' || coalesce(pg_temp.libres_f(3, 18, 0)::text, 'rien'));
  PERFORM pg_temp.mk_dispo(t, ARRAY[2], ARRAY[19]);
  PERFORM pg_temp.verifier(pg_temp.libres_f(2, 18, 0) = 1, '90 minutes a 18:00 avec les cases 18 et 19 : libre : ' || coalesce(pg_temp.libres_f(2, 18, 0)::text, 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A2-duree-90-heure-pleine', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. pilotage_admin_page : meme source que la vue par horaire, minute dans chaque ligne
DO $cas$ DECLARE adm uuid; t uuid; c1 uuid; p jsonb; h jsonb; l0 jsonb; l1 jsonb; v_com text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Pilotage');
  PERFORM pg_temp.mk_dispo(t, ARRAY[4, 4], ARRAY[18, 19]);
  c1 := pg_temp.classe_sans_prof(4, 18, 30);
  PERFORM pg_temp.classe_sans_prof(4, 18, 0);
  p := pg_temp.q('SELECT public.pilotage_admin_page(1, 100, NULL, NULL, NULL, NULL, NULL)');
  h := pg_temp.q('SELECT public.lister_classes(''par_horaire'', NULL, ''{}''::jsonb, NULL, NULL, 100)');
  PERFORM pg_temp.verifier((p ->> 'total')::integer = (h ->> 'total')::integer AND (p ->> 'total')::integer >= 2,
    'meme nombre de lignes que la vue par horaire : ' || (p ->> 'total') || ' / ' || (h ->> 'total'));
  l0 := (SELECT x FROM pg_catalog.jsonb_array_elements(p -> 'lignes') x WHERE (x ->> 'jour')::integer = 4 AND (x ->> 'heure')::integer = 18 AND (x ->> 'minute')::integer = 0);
  l1 := (SELECT x FROM pg_catalog.jsonb_array_elements(p -> 'lignes') x WHERE (x ->> 'jour')::integer = 4 AND (x ->> 'heure')::integer = 18 AND (x ->> 'minute')::integer = 30);
  PERFORM pg_temp.verifier(l0 ->> 'id' = 'enfant|4|18|Europe/Paris' AND l1 ->> 'id' = 'enfant|4|18|Europe/Paris|30',
    'l''id d''une ligne a l''heure pleine ne change pas, "|30" a 18:30 : ' || coalesce(l0 ->> 'id', 'rien') || ' / ' || coalesce(l1 ->> 'id', 'rien'));
  PERFORM pg_temp.verifier((l0 -> 'par_genre' -> 1 ->> 'libres')::integer = 1 AND (l1 -> 'par_genre' -> 1 ->> 'libres')::integer = 1,
    'l''enseignante des heures 18 et 19 est libre a 18:00 et a 18:30 : ' || coalesce(l0 -> 'par_genre', 'null'::jsonb)::text || ' / ' || coalesce(l1 -> 'par_genre', 'null'::jsonb)::text);
  -- Une ligne de la page rend les memes comptes que la vue par horaire.
  PERFORM pg_temp.verifier(
    (SELECT (x -> 'par_genre') FROM pg_catalog.jsonb_array_elements(p -> 'lignes') x WHERE x ->> 'id' = 'enfant|4|18|Europe/Paris|30')
    = (SELECT jsonb_build_array(
         jsonb_build_object('genre', g -> 0 ->> 'genre', 'libres', g -> 0 -> 'libres', 'manquants', g -> 0 -> 'manquants'),
         jsonb_build_object('genre', g -> 1 ->> 'genre', 'libres', g -> 1 -> 'libres', 'manquants', g -> 1 -> 'manquants'))
         FROM (SELECT x -> 'parGenre' AS g FROM pg_catalog.jsonb_array_elements(h -> 'lignes') x WHERE x ->> 'id' = 'enfant|4|18|Europe/Paris|30') s),
    'la ligne 18:30 rend les memes libres et manquants que la vue par horaire');
  -- Un filtre sur l'heure garde les deux lignes (18:00 et 18:30).
  p := pg_temp.q('SELECT public.pilotage_admin_page(1, 100, NULL, 4, 18, NULL, NULL)');
  PERFORM pg_temp.verifier((p ->> 'total')::integer >= 2, 'filtre jour 4 et heure 18 : les deux lignes : ' || (p ->> 'total'));
  -- L'empreinte F86 suit le corps de la fonction.
  v_com := pg_catalog.obj_description('public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)'::regprocedure, 'pg_proc');
  PERFORM pg_temp.verifier(v_com LIKE '%md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef('public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)'::regprocedure)) || '%',
    'empreinte F86 de pilotage_admin_page a jour');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-pilotage-admin-page', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. Les creneaux d'une meme classe se comparent a la minute
DO $cas$ DECLARE adm uuid; t uuid; v_msg text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Propre');
  PERFORM pg_temp.mk_dispo(t, ARRAY[1, 1, 1, 1], ARRAY[16, 17, 18, 19]);
  -- 17:30-18:15 et 18:00-18:45 le meme jour : se chevauchent (a l'heure pleine, 17:00-17:45 et 18:00-18:45 ne se chevauchaient pas).
  v_msg := pg_temp.erreur_creneaux(t, '[{"jour":1,"heure":17,"minute":30,"duree":45},{"jour":1,"heure":18,"duree":45}]');
  PERFORM pg_temp.verifier(v_msg <> 'aucune erreur' AND v_msg LIKE 'chevauchement%', 'deux creneaux de la classe qui se croisent a la minute : refus (' || v_msg || ')');
  -- 17:30-18:15 et 18:15-19:00 : bout a bout, acceptes.
  v_msg := pg_temp.erreur_creneaux(t, '[{"jour":1,"heure":17,"minute":30,"duree":45},{"jour":1,"heure":18,"minute":15,"duree":45}]');
  PERFORM pg_temp.verifier(v_msg = 'aucune erreur', 'deux creneaux bout a bout : acceptes (' || v_msg || ')');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-creneaux-propres-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. enseignants_pour_classe et enseignants_pour_public lisent la minute des creneaux pris
DO $cas$ DECLARE adm uuid; t uuid; c1 uuid; c2 uuid; r record; v_libres integer[]; v_pris jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Propose');
  PERFORM pg_temp.mk_dispo(t, ARRAY[1, 1, 1, 1], ARRAY[17, 18, 19, 20]);
  c1 := pg_temp.classe_sans_prof(1, 17, 30);
  PERFORM pg_temp.affecter(c1, t);
  c2 := pg_temp.classe_sans_prof(1, 19, 0);
  -- La classe d'attente (lundi 19:00) : l'enseignante est proposee ; son creneau pris est a 17:30 ; la case 18 est occupee
  -- jusqu'a 18:30 (a l'heure pleine, la classe de 17:30 comptait 17:00-18:00 et la case 18 restait libre).
  SELECT e.* INTO r FROM public.enseignants_pour_classe(c2) e WHERE e.teacher_id = t;
  PERFORM pg_temp.verifier(r.teacher_id IS NOT NULL, 'l''enseignante est proposee pour la classe de 19:00');
  v_pris := r.creneaux_pris;
  PERFORM pg_temp.verifier(v_pris @> '[{"weekday":1,"hour_local":17,"minute_local":30}]'::jsonb,
    'enseignants_pour_classe : le creneau pris porte sa minute : ' || v_pris::text);
  v_libres := ARRAY(SELECT (x ->> 'hour_local')::integer FROM pg_catalog.jsonb_array_elements(r.creneaux_libres) x WHERE (x ->> 'weekday')::integer = 1 ORDER BY 1);
  PERFORM pg_temp.verifier(NOT (17 = ANY(v_libres)) AND NOT (18 = ANY(v_libres)) AND 19 = ANY(v_libres) AND 20 = ANY(v_libres),
    'enseignants_pour_classe : les cases 17 et 18 croisent 17:30-18:30, 19 et 20 sont libres : ' || v_libres::text);
  -- Le meme pour la proposition par public.
  SELECT e.* INTO r FROM public.enseignants_pour_public('enfant') e WHERE e.teacher_id = t;
  PERFORM pg_temp.verifier(r.teacher_id IS NOT NULL, 'l''enseignante est proposee pour le public enfant');
  PERFORM pg_temp.verifier(r.creneaux_pris @> '[{"weekday":1,"hour_local":17,"minute_local":30}]'::jsonb,
    'enseignants_pour_public : le creneau pris porte sa minute : ' || r.creneaux_pris::text);
  v_libres := ARRAY(SELECT (x ->> 'hour_local')::integer FROM pg_catalog.jsonb_array_elements(r.creneaux_libres) x WHERE (x ->> 'weekday')::integer = 1 ORDER BY 1);
  PERFORM pg_temp.verifier(NOT (17 = ANY(v_libres)) AND NOT (18 = ANY(v_libres)) AND 19 = ANY(v_libres) AND 20 = ANY(v_libres),
    'enseignants_pour_public : les cases 17 et 18 croisent 17:30-18:30, 19 et 20 sont libres : ' || v_libres::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-propositions-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. L'export des donnees d'un enseignant rend la minute de sa classe
DO $cas$ DECLARE adm uuid; t uuid; c1 uuid; j jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Export');
  PERFORM pg_temp.mk_dispo(t, ARRAY[5, 5], ARRAY[18, 19]);
  c1 := pg_temp.classe_sans_prof(5, 18, 30);
  PERFORM pg_temp.affecter(c1, t);
  PERFORM pg_temp.redevenir(t, 'teacher');
  j := pg_temp.q('SELECT public.mes_donnees_export()');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(j -> 'classes_enseignees') x
                                    WHERE x ->> 'classe_id' = c1::text AND (x ->> 'heure_locale')::integer = 18 AND (x ->> 'minute_locale')::integer = 30),
    'classes_enseignees : 18:30 avec sa minute : ' || coalesce((j -> 'classes_enseignees')::text, 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-export-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F. Les aides, et leurs droits
DO $cas$ BEGIN
  -- Le recouvrement a la minute : 17:30 (45) croise 18:00 (45) le meme jour ; 17:30 (45) ne croise pas 18:15 (45).
  PERFORM pg_temp.verifier(app_private.creneaux_recurrents_se_chevauchent_durees_minutes(1, 17, 30, 'Europe/Paris', 45, 1, 18, 0, 'Europe/Paris', 45),
    '17:30-18:15 croise 18:00-18:45');
  PERFORM pg_temp.verifier(NOT app_private.creneaux_recurrents_se_chevauchent_durees_minutes(1, 17, 30, 'Europe/Paris', 45, 1, 18, 15, 'Europe/Paris', 45),
    '17:30-18:15 ne croise pas 18:15-19:00');
  -- A la minute 0, la meme reponse que la fonction a huit arguments.
  PERFORM pg_temp.verifier(app_private.creneaux_recurrents_se_chevauchent_durees_minutes(1, 18, 0, 'Europe/Paris', 60, 1, 18, 0, 'Europe/London', 60)
                           = app_private.creneaux_recurrents_se_chevauchent_durees(1, 18, 'Europe/Paris', 60, 1, 18, 'Europe/London', 60)
                       AND app_private.creneaux_recurrents_se_chevauchent_durees_minutes(1, 18, 0, 'Europe/Paris', 90, 1, 19, 0, 'Europe/Paris', 60)
                           = app_private.creneaux_recurrents_se_chevauchent_durees(1, 18, 'Europe/Paris', 90, 1, 19, 'Europe/Paris', 60),
    'minute 0 : la meme reponse que la fonction a huit arguments');
  -- La fenetre : 18:30, 60 minutes, lundi 12/01/2026 a Paris = 17:30-18:30 UTC.
  PERFORM pg_temp.verifier(app_private.fenetre_hebdo_reference(1, 18, 30, 'Europe/Paris', date '2026-01-12', 60)
    = pg_catalog.tstzrange(timestamptz '2026-01-12 17:30+00', timestamptz '2026-01-12 18:30+00', '[)'),
    'fenetre hebdomadaire a la minute');
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'app_private.fenetre_hebdo_reference(integer,integer,integer,text,date,integer)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'app_private.fenetre_hebdo_reference(integer,integer,integer,text,date,integer)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'app_private.creneaux_recurrents_se_chevauchent_durees_minutes(integer,integer,integer,text,integer,integer,integer,integer,text,integer)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.cl_par_horaire_minutes()', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)', 'EXECUTE'),
    'droits : les aides sans client, le pilotage a authenticated seul');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('F-aides-droits', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'horaires_minutes_fin : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_horaires_minutes_fin : un cas est rouge'; END IF;
END $fin$;
