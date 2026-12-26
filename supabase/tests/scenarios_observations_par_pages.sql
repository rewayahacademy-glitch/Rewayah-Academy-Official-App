-- Les observations de la famille se lisent vingt séances à la fois (migration 20261226398945).
--  Une mère (m) a observé 47 séances de son aînée (e1) et 3 de sa cadette (e2) ; un père (q) les mêmes séances ; un contrôleur
--  (k) aussi. Classes : c1 (en cours), c2 (fermée).
--  1. page après page : les mêmes séances que l'ancienne lecture directe, sans trou ni doublon, la plus récente d'abord, y
--     compris quand deux séances ont la même première entrée au bord d'une page ;
--  2. chacun ses visites : ni celles de l'autre parent, ni celles du contrôleur, ni celles de l'autre enfant ;
--  3. les filtres cherchent partout (au-delà des 200 visites d'avant) et le total les suit ; les menus disent tout ;
--  4. la ligne : ses visites dans l'ordre, le nom d'une classe fermée, et ses champs, un par un ;
--  5. refusé : sans personne, sans enfant, curseur illisible ; anon et service_role n'exécutent rien ;
--  6. l'index est là ; la migration se rejoue.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'p', pg_temp.mk_ens('female', ARRAY['francais'], 'Une');
INSERT INTO ids SELECT 'e1', pg_temp.mk_eleve('Yasmine', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 'e2', pg_temp.mk_eleve('Mariam', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['m', 'q', 'k', 'fm', 'fq', 'c1', 'c2']) x;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i(x)) FROM unnest(ARRAY['m', 'q', 'k']) x;
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES
  (pg_temp.i('fm'), pg_temp.i('m'), 'Europe/Paris'), (pg_temp.i('fq'), pg_temp.i('q'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
  SELECT pg_temp.i(x.c), 'FXO' || pg_temp.alea(13), x.r::public.app_role, pg_temp.i(x.f), x.c, 'Fixture', 'active'
    FROM (VALUES ('m', 'guardian', 'fm'), ('q', 'guardian', 'fq'), ('k', 'controller', NULL)) x(c, r, f);
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, ended_at, ended_by, end_reason) VALUES
  (pg_temp.i('c1'), pg_temp.i('p'), 'enfant', 5, 'Classe en cours', 1, 18, 'Europe/Paris', NULL, NULL, NULL),
  (pg_temp.i('c2'), pg_temp.i('p'), 'enfant', 5, 'Classe fermée', 2, 18, 'Europe/Paris', now() - interval '60 days', pg_temp.i('p'), 'fin');

-- s1 : la plus récente. De s31 à s47 : la classe fermée. s20 et s21 commencent en même temps : le bord de la première page.
CREATE TEMP TABLE s AS
  SELECT n, gen_random_uuid() AS id, CASE WHEN n > 30 THEN 'c2' ELSE 'c1' END AS classe,
         date_trunc('hour', now()) - (CASE n WHEN 21 THEN 20 ELSE n END) * interval '3 days' AS debut
    FROM generate_series(1, 47) n;
GRANT SELECT ON s TO authenticated;
INSERT INTO public.sessions (id, teacher_id, groupe_id, session_type, started_at, ended_at, status)
  SELECT id, pg_temp.i('p'), pg_temp.i(classe), 'child', debut, debut + interval '1 hour', 'ended' FROM s;
CREATE FUNCTION pg_temp.visiter(p_n int, p_qui text, p_enfant text, p_rang int, p_minute int, p_duree int, p_role text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.guardian_session_visit (session_id, groupe_id, observateur_profile_id, role, enfant_profile_id, entered_at,
                                             left_at, visit_number, policy_version, fin_de_visite)
    SELECT s.id, pg_temp.i(s.classe), pg_temp.i(p_qui), p_role::public.participant_role, pg_temp.i(p_enfant),
           s.debut + p_minute * interval '1 minute', s.debut + (p_minute * 60 + p_duree) * interval '1 second', p_rang, 'a2',
           CASE WHEN p_duree IS NOT NULL THEN 'sortie_volontaire' END
      FROM s WHERE s.n = p_n $$;
-- L'aînée : une visite par séance, une seconde toutes les trois séances ; la seconde n'a pas de sortie aux séances 9 et 45.
SELECT pg_temp.visiter(n, 'm', 'e1', 1, 5, 120, 'guardian_observer') FROM generate_series(1, 47) n;
SELECT pg_temp.visiter(n, 'm', 'e1', 2, 20, CASE WHEN n IN (9, 45) THEN NULL ELSE 90 END, 'guardian_observer') FROM generate_series(3, 47, 3) n;
-- La cadette, dans trois des mêmes séances : la troisième visite de la mère ce jour-là.
SELECT pg_temp.visiter(n, 'm', 'e2', 3, 30, 60, 'guardian_observer') FROM generate_series(1, 3) n;
SELECT pg_temp.visiter(n, 'q', 'e1', 1, 7, 100, 'guardian_observer') FROM generate_series(1, 47) n;
SELECT pg_temp.visiter(n, 'k', 'e1', 1, 9, 100, 'masked_controller') FROM generate_series(1, 5) n;
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'app_metadata', json_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', coalesce(pg_temp.i(p_qui)::text, ''), true);
  PERFORM set_config('test.uid', coalesce(pg_temp.i(p_qui)::text, ''), true);
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('test.jwt', v, true);
END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % », attendu « % »)', p_label, p, p_attendu; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.page(p_qui text, p_enfant text, p_classe text DEFAULT NULL, p_depuis timestamptz DEFAULT NULL,
                             p_ouvertes boolean DEFAULT NULL, p_curseur text DEFAULT NULL, p_taille int DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, 'guardian');
  SET LOCAL ROLE authenticated;
  v := public.mes_observations_page(pg_temp.i(p_enfant), pg_temp.i(p_classe), p_depuis, p_ouvertes, p_curseur, p_taille);
  RESET ROLE;
  RETURN v;
END $$;
-- Les séances lues, page après page : « 1 2 3 … », une page par barre.
CREATE FUNCTION pg_temp.toutes(p_qui text, p_enfant text, p_classe text DEFAULT NULL, p_depuis timestamptz DEFAULT NULL,
                               p_ouvertes boolean DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_curseur text; v_texte text := '';
BEGIN
  LOOP
    v := pg_temp.page(p_qui, p_enfant, p_classe, p_depuis, p_ouvertes, v_curseur);
    v_texte := v_texte || coalesce((SELECT string_agg(s.n::text, ' ' ORDER BY l.rang)
                                      FROM jsonb_array_elements(v -> 'lignes') WITH ORDINALITY l(x, rang)
                                      JOIN s ON s.id = (l.x #>> '{visites,0,session_id}')::uuid), '');
    v_curseur := v ->> 'suivant';
    EXIT WHEN v_curseur IS NULL;
    v_texte := v_texte || ' | ';
  END LOOP;
  RETURN v_texte;
END $$;
-- La même liste, lue dans la table comme l'écran d'avant, avec les droits de la personne, sans sa coupe à 200.
CREATE FUNCTION pg_temp.directe(p_qui text, p_enfant text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui(p_qui, 'guardian');
  SET LOCAL ROLE authenticated;
  v := (SELECT string_agg(x.n::text, ' ' ORDER BY x.entree DESC, x.session_id DESC)
          FROM (SELECT v.session_id, s.n, min(v.entered_at) AS entree FROM public.guardian_session_visit v JOIN s ON s.id = v.session_id
                 WHERE v.role = 'guardian_observer' AND v.enfant_profile_id = pg_temp.i(p_enfant)
                 GROUP BY v.session_id, s.n) x);
  RESET ROLE;
  RETURN v;
END $$;

-- 1. Page après page.
SELECT pg_temp.egal(pg_temp.page('m', 'e1') ->> 'total', '47', '1a le total compte toutes les séances');
SELECT pg_temp.egal((SELECT count(*)::text FROM regexp_split_to_table(pg_temp.toutes('m', 'e1'), ' \| ')), '3', '1b trois pages : 20, 20 et 7');
SELECT pg_temp.egal(replace(pg_temp.toutes('m', 'e1'), ' | ', ' '), pg_temp.directe('m', 'e1'), '1c les mêmes séances que la lecture directe, dans l''ordre');
SELECT pg_temp.egal((SELECT string_agg(x, ' ' ORDER BY x::int) FROM regexp_split_to_table(replace(pg_temp.toutes('m', 'e1'), ' | ', ' '), ' ') x),
                    (SELECT string_agg(n::text, ' ' ORDER BY n) FROM s), '1d ni trou ni doublon, même quand deux séances ont la même heure au bord d''une page');
SELECT pg_temp.egal((SELECT jsonb_array_length(pg_temp.page('m', 'e1', NULL, NULL, NULL, NULL, 500) -> 'lignes')::text), '47', '1e la taille est bornée à cent');
SELECT pg_temp.egal(pg_temp.page('m', 'e1', NULL, NULL, NULL, NULL, 0) ->> 'taille', '1', '1f une taille de zéro rend une ligne');
SELECT pg_temp.egal(coalesce(pg_temp.page('m', 'e1', NULL, NULL, NULL, NULL, 47) ->> 'suivant', 'aucune'), 'aucune', '1g une dernière page pleine n''annonce pas de suite');

-- 2. Chacun ses visites.
SELECT pg_temp.egal(pg_temp.toutes('m', 'e2'), '1 2 3', '2a la cadette : ses trois séances');
SELECT pg_temp.egal((SELECT string_agg(DISTINCT (v ->> 'observateur_profile_id') || (v ->> 'role'), ',') FROM jsonb_array_elements(pg_temp.page('m', 'e1') -> 'lignes') l,
                            jsonb_array_elements(l -> 'visites') v), pg_temp.i('m') || 'guardian_observer', '2b aucune visite d''une autre personne');
SELECT pg_temp.egal((SELECT string_agg(DISTINCT v ->> 'enfant_profile_id', ',') FROM jsonb_array_elements(pg_temp.page('m', 'e2') -> 'lignes') l,
                            jsonb_array_elements(l -> 'visites') v), pg_temp.i('e2')::text, '2c ni d''un autre enfant');
SELECT pg_temp.egal(pg_temp.page('q', 'e2') ->> 'total', '0', '2d le père n''a rien observé de la cadette');
SELECT pg_temp.egal(pg_temp.page('k', 'e1') ->> 'total', '0', '2e une visite de contrôle n''est pas une observation de famille');

-- 3. Les filtres cherchent partout, et le total les suit.
SELECT pg_temp.egal(pg_temp.page('m', 'e1', 'c2') ->> 'total', '17', '3a la classe fermée');
SELECT pg_temp.egal(pg_temp.toutes('m', 'e1', 'c2'), '31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47', '3b ses séances, les plus anciennes comprises');
SELECT pg_temp.egal(pg_temp.toutes('m', 'e1', NULL, (SELECT debut + interval '5 minutes' FROM s WHERE n = 4)), '1 2 3 4', '3c depuis une date, première entrée comprise');
SELECT pg_temp.egal(pg_temp.toutes('m', 'e1', NULL, NULL, true), '9 45', '3d sortie non enregistrée');
SELECT pg_temp.egal(pg_temp.page('m', 'e1', NULL, NULL, false) ->> 'total', '45', '3e terminées');
SELECT pg_temp.egal(pg_temp.toutes('m', 'e1', 'c2', NULL, true), '45', '3f deux filtres ensemble');
SELECT pg_temp.egal((SELECT (x ->> 'terminees') || ' ' || (x ->> 'ouvertes') || ' ' || jsonb_path_query_array(x, '$.classes[*].nom') FROM pg_temp.page('m', 'e1', 'c1', NULL, true) x),
                    '45 2 ["Classe en cours", "Classe fermée"]', '3g les menus disent tout, quel que soit le filtre');

-- 4. La ligne.
SELECT pg_temp.egal((SELECT l ->> 'classe' FROM jsonb_array_elements(pg_temp.page('m', 'e1', 'c2') -> 'lignes') l LIMIT 1), 'Classe fermée', '4a une classe fermée garde son nom');
SELECT pg_temp.egal((SELECT string_agg((v ->> 'visit_number') || ':' || coalesce(v ->> 'duration_seconds', 'ouverte'), ' ' ORDER BY rang)
                       FROM jsonb_array_elements(pg_temp.page('m', 'e1', NULL, NULL, true) #> '{lignes,0,visites}') WITH ORDINALITY x(v, rang)),
                    '1:120 2:ouverte', '4b ses visites dans l''ordre, la durée écrite par le serveur');
SELECT pg_temp.egal((SELECT string_agg(DISTINCT k, ' ' ORDER BY k) FROM jsonb_array_elements(pg_temp.page('m', 'e1') -> 'lignes') l, jsonb_object_keys(l) k),
                    'classe visites', '4c une séance : sa classe et ses visites');
SELECT pg_temp.egal((SELECT string_agg(DISTINCT k, ' ' ORDER BY k) FROM jsonb_array_elements(pg_temp.page('m', 'e1') -> 'lignes') l,
                            jsonb_array_elements(l -> 'visites') v, jsonb_object_keys(v) k),
                    'duration_seconds enfant_profile_id entered_at fin_de_visite groupe_id id left_at observateur_profile_id policy_version role session_id visit_number',
                    '4d une visite : ce que la personne lisait déjà d''elle-même, rien de plus');

-- 5. Refus.
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql;
  RESET ROLE;
  RETURN 'aucun';
EXCEPTION WHEN OTHERS THEN RESET ROLE; RETURN SQLSTATE; END $$;
SELECT pg_temp.qui('m', 'guardian');
SELECT pg_temp.egal(pg_temp.refus('SELECT public.mes_observations_page(NULL)'), '22023', '5a sans enfant');
SELECT pg_temp.egal(pg_temp.refus($$SELECT public.mes_observations_page(gen_random_uuid(), p_curseur => 'pas un curseur')$$), '22023', '5b curseur illisible');
SELECT pg_temp.egal(pg_temp.refus($$SELECT public.mes_observations_page(gen_random_uuid(), p_curseur => private.ge_curseur_coder('demain peut-être', gen_random_uuid()))$$), '42501', '5c le curseur ne se fabrique pas');
SELECT pg_temp.qui('personne', 'guardian');
SELECT pg_temp.egal(pg_temp.refus('SELECT public.mes_observations_page(gen_random_uuid())'), '42501', '5d sans personne connectée');
SELECT pg_temp.egal((SELECT string_agg(r || ':' || has_function_privilege(r, 'public.mes_observations_page(uuid,uuid,timestamptz,boolean,text,integer)', 'EXECUTE'), ' ' ORDER BY r)
                       FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r), 'anon:false authenticated:true service_role:false', '5e une famille connectée, personne d''autre');

-- 6. L'index d'une personne, dans l'ordre de la lecture ; rejouer. On lit l'index lui-même : le chemin que Postgres choisit
-- sur une table presque vide change d'une base à l'autre.
SELECT pg_temp.egal((SELECT pg_get_indexdef(x.indexrelid) || CASE WHEN x.indisvalid THEN '' ELSE ' (invalide)' END
                       FROM pg_index x WHERE x.indexrelid = to_regclass('public.guardian_visit_observateur_idx')),
                    'CREATE INDEX guardian_visit_observateur_idx ON public.guardian_session_visit USING btree (observateur_profile_id, enfant_profile_id, entered_at DESC)',
                    '6a l''index d''une personne');
\ir ../migrations/20261226398945_observations_par_pages.sql
SELECT pg_temp.egal(pg_temp.page('m', 'e1') ->> 'total', '47', '6b rejouée');
ROLLBACK;
