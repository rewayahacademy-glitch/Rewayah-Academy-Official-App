-- REPRENDRE (24/12/2026), migrations 20261226400000 et 20261226400100 : la place lue et l'affichage suivent la personne ; chez
-- un parent, ceux de l'enfant, et la place dit « lu avec un parent » ; regarder n'écrit rien ; personne d'autre.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('4e9e0000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.egal(p_lu text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_lu IS DISTINCT FROM p_attendu THEN
    RAISE EXCEPTION 'REPRENDRE ROUGE : % (lu « % », attendu « % »)', p_label, p_lu, p_attendu;
  END IF;
  RAISE NOTICE 'ok : %', p_label;
END $$;
-- Joue p_sql comme p_qui ; rend la valeur, ou le code d'erreur.
CREATE FUNCTION pg_temp.comme(p_qui text, p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE r text; v_role text; v_foyer uuid;
BEGIN
  SELECT role::text, household_id INTO v_role, v_foyer FROM public.profiles WHERE id = pg_temp.u(p_qui);
  PERFORM set_config('request.jwt.claim.sub', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', pg_temp.u(p_qui), 'role', 'authenticated',
    'app_metadata', jsonb_strip_nulls(jsonb_build_object('role', v_role, 'household_id', v_foyer)))::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN EXECUTE p_sql INTO r; EXCEPTION WHEN OTHERS THEN r := SQLSTATE; END;
  RESET ROLE;
  RETURN r;
END $$;
-- Les documents : le Coran, la prière et les ablutions (livres de l'académie), un PDF.
CREATE FUNCTION pg_temp.doc(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT CASE p WHEN 'coran' THEN (SELECT id FROM public.library_resource WHERE resource_type = 'quran')
                WHEN 'priere' THEN 'c1a55e00-0000-4000-8000-000000000004'::uuid
                WHEN 'ablutions' THEN 'c1a55e00-0000-4000-8000-000000000003'::uuid
                ELSE pg_temp.u('700') END $$;
CREATE FUNCTION pg_temp.place(p_doc text, p_endroit text, p_age interval) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('ressource', pg_temp.doc(p_doc), 'le', now() - p_age, 'endroit', p_endroit) $$;
CREATE FUNCTION pg_temp.verset(p_sourate int, p_verset int, p_page int, p_age interval, p_zoom real DEFAULT NULL)
RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('ressource', pg_temp.doc('coran'), 'le', now() - p_age, 'sourate', p_sourate, 'verset', p_verset,
                            'page', p_page, 'zoom', p_zoom) $$;
-- Ce que rend la fonction, en une ligne : « priere:…|3|… coran:2:255 ».
CREATE FUNCTION pg_temp.lire(p_qui text, p_lecteur text DEFAULT NULL, p_places jsonb DEFAULT '[]') RETURNS text
LANGUAGE sql AS $$
  SELECT pg_temp.comme(p_qui, format($q$
    SELECT coalesce(string_agg(CASE (x ->> 'ressource')::uuid WHEN %L THEN 'coran' WHEN %L THEN 'priere' WHEN %L THEN 'ablutions'
             ELSE 'pdf' END || ':' || coalesce(x ->> 'endroit', (x ->> 'sourate') || ':' || (x ->> 'verset'), 'ouvert'), ' ' ORDER BY n), 'rien')
      FROM jsonb_array_elements(public.ma_lecture(%L::jsonb, NULL, NULL, %L) -> 'places') WITH ORDINALITY AS t(x, n) $q$,
    pg_temp.doc('coran'), pg_temp.doc('priere'), pg_temp.doc('ablutions'), p_places,
    CASE WHEN p_lecteur IS NOT NULL THEN pg_temp.u(p_lecteur) END)) $$;
-- Les documents dont la place dit « lu avec un parent ».
CREATE FUNCTION pg_temp.avec_parent(p_qui text, p_lecteur text DEFAULT NULL, p_places jsonb DEFAULT '[]') RETURNS text
LANGUAGE sql AS $$
  SELECT pg_temp.comme(p_qui, format($q$
    SELECT coalesce(string_agg(CASE (x ->> 'ressource')::uuid WHEN %L THEN 'coran' WHEN %L THEN 'priere' WHEN %L THEN 'ablutions'
             ELSE 'pdf' END, ' ' ORDER BY n), 'aucun')
      FROM jsonb_array_elements(public.ma_lecture(%L::jsonb, NULL, NULL, %L) -> 'places') WITH ORDINALITY AS t(x, n)
     WHERE x ->> 'avec_un_parent' = 'true' $q$,
    pg_temp.doc('coran'), pg_temp.doc('priere'), pg_temp.doc('ablutions'), p_places,
    CASE WHEN p_lecteur IS NOT NULL THEN pg_temp.u(p_lecteur) END)) $$;
CREATE FUNCTION pg_temp.champ(p_qui text, p_champ text, p_lecteur text DEFAULT NULL, p_mode text DEFAULT NULL, p_bib text DEFAULT NULL)
RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.comme(p_qui, format('SELECT public.ma_lecture(''[]'', %L, %L, %L) ->> %L', p_mode, p_bib,
    CASE WHEN p_lecteur IS NOT NULL THEN pg_temp.u(p_lecteur) END, p_champ)) $$;

SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'reprendre-' || x || '@test.invalid'
  FROM unnest(ARRAY['1','2','3','4','11','12','13','14','15','21','22']) x;
INSERT INTO public.households (id) VALUES (pg_temp.u('901')), (pg_temp.u('902'));
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, household_id) VALUES
  (pg_temp.u('1'), 'RP-T1', 'teacher', 'Enseignant', 'Rp', 'active', 'male', NULL),
  (pg_temp.u('2'), 'RP-A1', 'admin', 'Direction', 'Rp', 'active', 'male', NULL),
  (pg_temp.u('3'), 'RP-T2', 'teacher', 'Suspendu', 'Rp', 'disabled', 'male', NULL),
  (pg_temp.u('4'), 'RP-T3', 'teacher', 'Autre', 'Rp', 'active', 'female', NULL),
  (pg_temp.u('11'), 'RP-E1', 'student', 'Aicha', 'Rp', 'active', 'female', pg_temp.u('901')),
  (pg_temp.u('12'), 'RP-E2', 'student', 'Bilal', 'Rp', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('13'), 'RP-E3', 'student', 'Adulte', 'Rp', 'active', 'female', pg_temp.u('901')),
  (pg_temp.u('14'), 'RP-E4', 'student', 'Ailleurs', 'Rp', 'active', 'male', pg_temp.u('902')),
  (pg_temp.u('21'), 'RP-G1', 'guardian', 'Parent', 'Rp', 'active', 'female', pg_temp.u('901')),
  (pg_temp.u('22'), 'RP-G2', 'guardian', 'Etranger', 'Rp', 'active', 'male', pg_temp.u('902'))
ON CONFLICT (id) DO UPDATE SET role = excluded.role, account_status = excluded.account_status, gender = excluded.gender,
  household_id = excluded.household_id, first_name = excluded.first_name;
INSERT INTO public.student_profiles (profile_id, student_type, cohorte) VALUES
  (pg_temp.u('11'), 'minor', 'enfant_6_9'), (pg_temp.u('12'), 'minor', 'ado_14_17'),
  (pg_temp.u('13'), 'autonomous', 'adulte_18_plus'), (pg_temp.u('14'), 'minor', 'enfant_10_13')
ON CONFLICT (profile_id) DO UPDATE SET student_type = excluded.student_type, cohorte = excluded.cohorte;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.u('801'), pg_temp.u('1'), 'enfant', 5, 'Classe Rp', 1, 9, 'Europe/Paris');
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('801'), pg_temp.u('11')), (pg_temp.u('801'), pg_temp.u('12'));
SET LOCAL session_replication_role = origin;
-- Le Coran, les livres de l'académie, ouverts aux inscrits, et un PDF, copié sur la ligne du Coran.
SELECT app_private.library_semer_coran();
SELECT app_private.library_semer_livres_classe();
SET LOCAL session_replication_role = replica;
INSERT INTO public.resource_version (id, resource_id, numero_version, statut) VALUES (pg_temp.u('701'), pg_temp.u('700'), 1, 'publiee');
INSERT INTO public.library_resource (id, title, short_title, resource_type, access_policy, offline_policy, current_version_id)
SELECT pg_temp.u('700'), 'Un PDF', 'PDF', 'pdf', 'inscrits', r.offline_policy, pg_temp.u('701')
  FROM public.library_resource r WHERE r.id = pg_temp.doc('coran');
UPDATE public.library_resource SET access_policy = 'inscrits', archived_at = NULL WHERE id::text LIKE 'c1a55e00-%';
SET LOCAL session_replication_role = origin;

-- 1. Au départ, rien. La personne lit ; sa place se garde ; la plus récente d'abord.
SELECT pg_temp.egal(pg_temp.lire('11'), 'rien', 'au départ : aucune place');
SELECT pg_temp.egal(pg_temp.lire('11', NULL, jsonb_build_array(
  pg_temp.place('priere', 'priere|priere-enfants-h@a589b5a6|5|4|0|0', '3 hours'),
  pg_temp.place('ablutions', 'ablutions|ablutions-enfants-h@e358d53f|2|1|0|0', '2 hours'),
  pg_temp.verset(2, 255, 42, '1 hour', 1.4))),
  'coran:2:255 ablutions:ablutions|ablutions-enfants-h@e358d53f|2|1|0|0 priere:priere|priere-enfants-h@a589b5a6|5|4|0|0',
  'l''élève lit trois documents : trois places, la plus récente d''abord');
SELECT pg_temp.egal((SELECT count(*)::text FROM public.library_reading_position WHERE profile_id = pg_temp.u('11')
                        AND resource_id = pg_temp.doc('coran')), '0', 'le Coran d''un élève n''a qu''une place, celle d''avant');
SELECT pg_temp.egal((SELECT page_mushaf || ' ' || sourate || ':' || verset || ' ' || zoom_level FROM public.student_reading_position
                       WHERE student_profile_id = pg_temp.u('11')), '42 2:255 1.4', 'le Coran de l''élève : page, verset et taille');

-- 2. La lecture la plus récente gagne, quel que soit l'ordre d'arrivée.
SELECT pg_temp.egal(pg_temp.lire('11', NULL, jsonb_build_array(
  pg_temp.place('priere', 'priere|priere-enfants-h@a589b5a6|1|0|0|0', '5 hours'), pg_temp.verset(1, 1, 1, '5 hours'))),
  'coran:2:255 ablutions:ablutions|ablutions-enfants-h@e358d53f|2|1|0|0 priere:priere|priere-enfants-h@a589b5a6|5|4|0|0',
  'un appareil en retard n''efface pas une lecture plus récente');
SELECT pg_temp.egal(pg_temp.lire('11', NULL, jsonb_build_array(
  pg_temp.place('priere', 'priere|priere-enfants-h@a589b5a6|8|7|0|0', '-5 years'),
  pg_temp.place('priere', 'priere|priere-enfants-h@a589b5a6|6|5|0|0', '30 minutes'))),
  'priere:priere|priere-enfants-h@a589b5a6|8|7|0|0 coran:2:255 ablutions:ablutions|ablutions-enfants-h@e358d53f|2|1|0|0',
  'de deux places d''un même livre, la plus récente');
SELECT pg_temp.egal((SELECT bool_and(vue_le <= now())::text FROM public.library_reading_position WHERE profile_id = pg_temp.u('11')),
  'true', 'une horloge en avance est ramenée à maintenant : elle ne bloque pas l''avenir');

-- 3. Le parent. La place de l'enfant est la même des deux côtés ; « Moi » a la sienne.
SELECT pg_temp.egal(pg_temp.lire('21'), 'rien', 'le parent, pour lui-même : aucune place');
SELECT pg_temp.egal(pg_temp.lire('21', '11'),
  'priere:priere|priere-enfants-h@a589b5a6|8|7|0|0 coran:2:255 ablutions:ablutions|ablutions-enfants-h@e358d53f|2|1|0|0',
  'le parent, avec Aïcha : les places d''Aïcha');
SELECT pg_temp.egal(split_part(pg_temp.lire('21', '12', jsonb_build_array(
  pg_temp.place('ablutions', 'ablutions|ablutions-adolescents-h|3|2|0|0', '1 minute'), pg_temp.verset(67, 1, 562, '2 minutes'))), ' ', 1),
  'ablutions:ablutions|ablutions-adolescents-h|3|2|0|0', 'le parent lit avec Bilal');
SELECT pg_temp.egal(pg_temp.lire('12'), 'ablutions:ablutions|ablutions-adolescents-h|3|2|0|0 coran:67:1',
  'Bilal, sur son compte, reprend là où ils se sont arrêtés');
SELECT pg_temp.egal(pg_temp.lire('21', NULL, jsonb_build_array(pg_temp.verset(18, 10, 294, '1 minute'))), 'coran:18:10',
  'le parent, pour lui-même : sa place dans le Coran se garde enfin');
SELECT pg_temp.egal(pg_temp.lire('12'), 'ablutions:ablutions|ablutions-adolescents-h|3|2|0|0 coran:67:1', 'celles de Bilal n''ont pas bougé');
UPDATE public.student_reading_position SET zoom_level = 2 WHERE student_profile_id = pg_temp.u('12');
SELECT pg_temp.lire('21', '12', jsonb_build_array(pg_temp.verset(67, 13, 563, '0 seconds')));
SELECT pg_temp.egal((SELECT verset || ' ' || zoom_level FROM public.student_reading_position WHERE student_profile_id = pg_temp.u('12')),
  '13 2', 'lire avec Bilal avance sa place et garde sa taille');
-- La rangée du parent, en une demande : chaque enfant mineur, sa dernière place et son âge ; pas l'adulte du foyer.
CREATE FUNCTION pg_temp.rangee(p_qui text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.comme(p_qui, $q$SELECT coalesce(string_agg((e ->> 'prenom') || ' ' || (e ->> 'age') || ' '
    || coalesce(e -> 'places' -> 0 ->> 'endroit', (e -> 'places' -> 0 ->> 'sourate') || ':' || (e -> 'places' -> 0 ->> 'verset'), 'rien'), ' ; ' ORDER BY n), 'personne')
    FROM jsonb_array_elements(public.ma_lecture() -> 'enfants') WITH ORDINALITY t(e, n)$q$) $$;
SELECT pg_temp.egal(pg_temp.rangee('21'), 'Aicha enfants priere|priere-enfants-h@a589b5a6|8|7|0|0 ; Bilal adolescents 67:13', 'la rangée du parent');
SELECT pg_temp.egal(pg_temp.rangee('11'), 'personne', 'un élève n''a pas de rangée');
SELECT pg_temp.egal(pg_temp.rangee('1'), 'personne', 'un enseignant non plus');
SELECT pg_temp.egal(pg_temp.comme('21', format('SELECT coalesce(public.ma_lecture(p_lecteur => %L) ->> ''enfants'', ''rien'')', pg_temp.u('11'))), 'rien',
  'avec Aïcha : sa lecture seule');

-- 3 bis. « Lu avec un parent » : la place le dit, tant que l'enfant n'a pas lu seul depuis.
CREATE FUNCTION pg_temp.classe(p_qui text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.comme(p_qui, format('SELECT coalesce((SELECT string_agg(right(x::text, 2), '' '') FROM unnest(public.coran_lu_avec_un_parent(%L)) x), ''personne'')',
    pg_temp.u('801'))) $$;
SELECT pg_temp.egal(pg_temp.avec_parent('12'), 'coran ablutions', 'Bilal lit sur sa carte : « lu avec un parent », dans les deux documents');
SELECT pg_temp.egal(pg_temp.avec_parent('21', '12'), 'coran ablutions', 'son parent lit la même phrase');
SELECT pg_temp.egal(pg_temp.avec_parent('21') || ' ' || pg_temp.avec_parent('11') || ' ' || pg_temp.avec_parent('21', '11'), 'aucun aucun aucun',
  'le parent pour lui-même, Aïcha qui a lu seule : rien de tel');
SELECT pg_temp.egal(pg_temp.classe('1'), '12', 'l''enseignant de la classe sait que la page de Bilal a été lue avec un parent');
SELECT pg_temp.egal(pg_temp.classe('4') || ' ' || pg_temp.classe('2') || ' ' || pg_temp.classe('21') || ' ' || pg_temp.classe('11') || ' ' || pg_temp.classe('3'),
  'personne personne personne personne personne', 'un autre enseignant, la direction, un parent, un élève, un compte suspendu : rien');
SELECT pg_temp.egal(pg_temp.avec_parent('12', NULL, jsonb_build_array(pg_temp.place('ablutions', 'ablutions|ablutions-adolescents-h|4|3|0|0', '-1 second'))), 'coran',
  'Bilal lit seul les ablutions : le mot tombe, celui du Coran reste');
SELECT pg_temp.lire('21', '11', (SELECT jsonb_agg(jsonb_build_object('ressource', resource_id, 'le', vue_le, 'endroit', section_id))
  FROM public.library_reading_position WHERE profile_id = pg_temp.u('11')));
SELECT pg_temp.egal(pg_temp.avec_parent('11'), 'aucun', 'le téléphone du parent renvoie une place qu''Aïcha avait lue seule : rien ne change');
SELECT pg_temp.lire('21', '12', jsonb_build_array(pg_temp.place('ablutions', 'ablutions|ablutions-adolescents-h|2|1|0|0', '1 day')));
SELECT pg_temp.egal(pg_temp.avec_parent('12'), 'coran', 'une vieille lecture avec le parent, arrivée en retard, ne dit rien');
SELECT pg_temp.comme('12', format('UPDATE public.student_reading_position SET verset = 14, updated_at = now() + interval ''1 second'' WHERE student_profile_id = %L RETURNING ''fait''', pg_temp.u('12')));
SELECT pg_temp.egal(pg_temp.avec_parent('12') || ' ' || pg_temp.classe('1'), 'aucun personne', 'une application d''avant écrit la page de Bilal, seul : le mot tombe aussi');
UPDATE public.student_reading_position SET verset = 13, updated_at = now() - interval '1 minute' WHERE student_profile_id = pg_temp.u('12');
SELECT pg_temp.lire('21', '12', jsonb_build_array(pg_temp.verset(67, 13, 563, '0 seconds'), pg_temp.place('ablutions', 'ablutions|ablutions-adolescents-h|3|2|0|0', '0 seconds')));
UPDATE public.library_reading_position SET section_id = 'ablutions|ablutions-adolescents-h|3|2|0|0' WHERE profile_id = pg_temp.u('12') AND resource_id = pg_temp.doc('ablutions');
UPDATE public.groupe_membres SET left_at = now(), left_by = pg_temp.u('2'), left_reason = 'essai' WHERE student_id = pg_temp.u('12');
SELECT pg_temp.egal(pg_temp.classe('1'), 'personne', 'Bilal a quitté la classe : son ancien enseignant n''en sait plus rien');

-- 4. Personne d'autre.
SELECT pg_temp.egal(pg_temp.lire('21', '13'), '42501', 'un adulte du foyer lit pour lui-même');
SELECT pg_temp.egal(pg_temp.lire('22', '11'), '42501', 'le parent d''un autre foyer : refusé');
SELECT pg_temp.egal(pg_temp.lire('21', '14'), '42501', 'l''enfant d''un autre foyer : refusé');
SELECT pg_temp.egal(pg_temp.lire('11', '12'), '42501', 'un frère ou une sœur : refusé');
SELECT pg_temp.egal(pg_temp.lire('1', '11'), '42501', 'l''enseignant : refusé');
SELECT pg_temp.egal(pg_temp.lire('2', '11'), '42501', 'la direction : refusée');
SELECT pg_temp.egal(pg_temp.lire('3'), '42501', 'un compte suspendu : refusé');
SELECT pg_temp.egal(pg_temp.comme('11', 'SELECT count(*) FROM private.lecture_affichages') || ' '
  || pg_temp.comme('1', 'SELECT count(*) FROM private.lecture_avec_un_parent'), '42501 42501', 'les deux tables ne se lisent pas directement');
UPDATE public.profiles SET deleted_at = now() WHERE id = pg_temp.u('12');
SELECT pg_temp.egal(pg_temp.lire('21', '12'), '42501', 'un profil retiré : refusé');
SELECT pg_temp.egal(pg_temp.rangee('21'), 'Aicha enfants priere|priere-enfants-h@a589b5a6|8|7|0|0', 'et il quitte la rangée');
UPDATE public.profiles SET deleted_at = NULL WHERE id = pg_temp.u('12');

-- 5. L'enseignant et la direction, pour eux-mêmes : les livres et le Coran.
SELECT pg_temp.egal(pg_temp.lire('1', NULL, jsonb_build_array(pg_temp.verset(2, 142, 22, '1 hour'),
  pg_temp.place('priere', 'priere|priere-adultes-h|3|2|0|0', '2 hours'))), 'coran:2:142 priere:priere|priere-adultes-h|3|2|0|0',
  'l''enseignant : sa place à lui');
SELECT pg_temp.egal(pg_temp.lire('2', NULL, jsonb_build_array(pg_temp.verset(1, 5, 1, '1 hour'))), 'coran:1:5', 'la direction aussi');

-- 6. Ce qui ne se garde pas.
SELECT pg_temp.egal(pg_temp.lire('13', NULL, jsonb_build_array(
  pg_temp.verset(2, 287, 49, '0 seconds'), pg_temp.verset(115, 1, 604, '0 seconds'), pg_temp.verset(2, 10, 605, '0 seconds'),
  pg_temp.place('priere', 'un mot écrit à la main', '0 seconds'), pg_temp.place('coran', 'priere|priere-adultes-h|3|2|0|0', '0 seconds'),
  jsonb_build_object('ressource', pg_temp.doc('priere'), 'le', now(), 'sourate', 1, 'verset', 1),
  jsonb_build_object('ressource', pg_temp.doc('priere'), 'endroit', 'priere|priere-adultes-h|3|2|0|0'),
  pg_temp.place('priere', 'priere|priere-adultes-h@xyz|3|2|0|0', '0 seconds'),
  jsonb_build_object('ressource', pg_temp.u('999'), 'le', now()))), 'rien',
  'un verset, une page ou un document qui n''existe pas, un endroit illisible, une date absente : rien ne se garde');
SELECT pg_temp.egal(pg_temp.lire('1', NULL, jsonb_build_array(pg_temp.verset(2, 287, 49, '0 seconds'))),
  'coran:2:142 priere:priere|priere-adultes-h|3|2|0|0', 'chez l''enseignant non plus');
SELECT pg_temp.egal(pg_temp.lire('13', NULL, jsonb_build_array(pg_temp.place('pdf', NULL, '1 minute'))), 'pdf:ouvert',
  'un document qui s''ouvre ailleurs : on retient qu''il a été ouvert');
SELECT pg_temp.egal(pg_temp.lire('13', NULL, '{"page": 1}'), '22023', 'autre chose qu''une liste : refusé');
SELECT pg_temp.egal(pg_temp.lire('13', NULL, (SELECT jsonb_agg(pg_temp.place('priere', NULL, '1 hour')) FROM generate_series(1, 51))),
  '22023', 'plus de cinquante places d''un coup : refusé');

-- 7. Un livre fermé quitte la Bibliothèque : sa place attend.
UPDATE public.library_resource SET access_policy = 'admin' WHERE id = pg_temp.doc('ablutions');
SELECT pg_temp.egal(pg_temp.lire('11', NULL, jsonb_build_array(pg_temp.place('ablutions', 'ablutions|ablutions-enfants-h@e358d53f|9|8|0|0', '0 seconds'))),
  'priere:priere|priere-enfants-h@a589b5a6|8|7|0|0 coran:2:255', 'un livre fermé : ni montré, ni écrit');
UPDATE public.library_resource SET access_policy = 'inscrits' WHERE id = pg_temp.doc('ablutions');
SELECT pg_temp.egal(split_part(pg_temp.lire('11'), ' ', 3), 'ablutions:ablutions|ablutions-enfants-h@e358d53f|2|1|0|0',
  'rouvert : sa place l''attendait, telle qu''elle était');

-- 8. L'affichage : celui du livre suit le lecteur, la grille ou la liste suit la personne connectée.
SELECT pg_temp.egal(pg_temp.champ('12', 'age'), 'adolescents', 'à 14 ans, « 14 à 17 ans »');
SELECT pg_temp.egal(pg_temp.champ('11', 'age') || ' ' || pg_temp.champ('11', 'femme'), 'enfants true', 'une fille de 6 à 9 ans');
SELECT pg_temp.egal(pg_temp.champ('21', 'age', '12') || ' ' || pg_temp.champ('21', 'femme', '12'), 'adolescents false', 'chez le parent, l''âge de l''enfant');
SELECT pg_temp.egal(pg_temp.champ('13', 'age') || ' ' || pg_temp.champ('21', 'age') || ' ' || coalesce(pg_temp.champ('1', 'age'), 'rien'),
  'adultes adultes rien', 'un élève adulte, un parent ; d''un enseignant, rien n''est dit');
SELECT pg_temp.egal(coalesce(pg_temp.champ('11', 'mode'), 'rien'), 'rien', 'aucun choix encore');
SELECT pg_temp.egal(pg_temp.champ('21', 'mode', '11', 'adolescents|1|0', 'liste'), 'adolescents|1|0', 'le parent change l''affichage d''Aïcha');
SELECT pg_temp.egal(pg_temp.champ('11', 'mode') || ' ' || coalesce(pg_temp.champ('11', 'bibliotheque'), 'rien'), 'adolescents|1|0 rien',
  'Aïcha le retrouve ; la liste, elle, est au parent');
SELECT pg_temp.egal(coalesce(pg_temp.champ('21', 'mode'), 'rien') || ' ' || pg_temp.champ('21', 'bibliotheque') || ' ' || pg_temp.champ('21', 'bibliotheque', '12'),
  'rien liste liste', 'le parent garde sa liste, avec chaque enfant');
SELECT pg_temp.egal(pg_temp.champ('21', 'bibliotheque', NULL, 'adultes|0|1', 'grille') || ' ' || pg_temp.champ('21', 'mode'), 'grille adultes|0|1', 'il change d''avis');
SELECT pg_temp.egal(pg_temp.champ('11', 'mode', NULL, 'geants|1|0'), '22023', 'un affichage inconnu : refusé');
SELECT pg_temp.egal(pg_temp.champ('11', 'mode', NULL, NULL, 'mosaique'), '22023', 'une disposition inconnue : refusée');

-- 9. La copie des données d'un parent porte ses places et celles des siens ; un inconnu n'y trouve que les siennes.
SELECT pg_temp.egal(pg_temp.comme('21', $q$SELECT string_agg(right(x ->> 'profil_id', 2) || ' ' || (x ->> 'document') || ' '
    || coalesce(x ->> 'endroit', (x ->> 'sourate') || ':' || (x ->> 'verset'), 'ouvert'), ' ; ' ORDER BY right(x ->> 'profil_id', 2), x ->> 'document')
  FROM jsonb_array_elements(public.mes_donnees_export() -> 'places_de_lecture') x$q$), 
  '11 La prière priere|priere-enfants-h@a589b5a6|8|7|0|0 ; 11 Les ablutions ablutions|ablutions-enfants-h@e358d53f|2|1|0|0 ; '
  || '12 Les ablutions ablutions|ablutions-adolescents-h|3|2|0|0 ; 13 Un PDF ouvert ; 21 Le Coran 18:10', 'la copie des données du parent');
SELECT pg_temp.egal(pg_temp.comme('21', $q$SELECT string_agg(right(x ->> 'profil_id', 2) || ' ' || (x ->> 'document'), ' ; ' ORDER BY x ->> 'document')
  FROM jsonb_array_elements(public.mes_donnees_export() -> 'lectures_avec_un_parent') x$q$), '12 Le Coran ; 12 Les ablutions', 'et ce qui a été lu avec un parent');
SELECT pg_temp.egal(pg_temp.comme('22', $q$SELECT (jsonb_array_length(public.mes_donnees_export() -> 'places_de_lecture')
  + jsonb_array_length(public.mes_donnees_export() -> 'lectures_avec_un_parent'))::text$q$), '0',
  'rien de tout cela chez un autre foyer');
SELECT pg_temp.egal(pg_temp.comme('21', $q$SELECT (public.mes_donnees_export() ?& ARRAY['position_de_lecture', 'signets_moushaf'])::text$q$),
  'true', 'elle garde les rubriques d''avant');

-- 10. Regarder n'écrit rien : la même demande passe dans une base ouverte en lecture seule ; une place, elle, y est refusée.
CREATE FUNCTION pg_temp.en_lecture_seule(p_places jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.comme('21', format($q$SELECT set_config('transaction_read_only', 'on', true) || ' '
    || jsonb_array_length(public.ma_lecture(%L::jsonb, NULL, NULL, %L) -> 'places')$q$, p_places, pg_temp.u('11'))) $$;
SELECT pg_temp.egal(pg_temp.en_lecture_seule('[]'), 'on 3', 'ouvrir la Bibliothèque, ou la carte : rien ne s''écrit');
SELECT pg_temp.egal(pg_temp.en_lecture_seule(jsonb_build_array(pg_temp.place('priere', 'priere|priere-enfants-h|9|8|0|0', '0 seconds'))),
  '25006', 'lire une page s''écrit : l''essai voit bien une écriture');
ROLLBACK;

-- 11. Les droits.
BEGIN;
DO $droits$
DECLARE v text;
BEGIN
  IF has_function_privilege('anon', 'public.ma_lecture(jsonb,text,text,uuid)', 'EXECUTE')
     OR has_function_privilege('service_role', 'public.ma_lecture(jsonb,text,text,uuid)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated', 'public.ma_lecture(jsonb,text,text,uuid)', 'EXECUTE')
     OR has_function_privilege('anon', 'public.coran_lu_avec_un_parent(uuid)', 'EXECUTE')
     OR has_function_privilege('service_role', 'public.coran_lu_avec_un_parent(uuid)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated', 'public.coran_lu_avec_un_parent(uuid)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'private.lecture_lecteur(uuid)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'private.lecture_de(uuid)', 'EXECUTE')
     OR (SELECT count(*) FROM pg_class WHERE relrowsecurity
          AND oid IN ('private.lecture_affichages'::regclass, 'private.lecture_avec_un_parent'::regclass)) <> 2 THEN
    RAISE EXCEPTION 'REPRENDRE ROUGE : les droits';
  END IF;
END
$droits$;
ROLLBACK;
