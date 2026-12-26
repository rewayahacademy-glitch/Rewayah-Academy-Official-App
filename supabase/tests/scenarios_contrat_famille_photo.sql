-- CONTRAT DE LA FAMILLE, LE PRÉNOM ET LA PHOTO (migrations 20261226398900 et 399000, 25/12/2026) : l'article 14 dit ce que les
-- élèves d'une classe voient les uns des autres : le prénom, la photo, et l'image de celui qui récite ou qui a la parole.
-- 1. elle refuse d'écrire si la version 2026-12-24 est en vigueur, signée, ou d'un autre texte ; 2. un passage change, et
-- rien d'autre ; 3. ce que la famille lit, avant et après, dans les trois langues ; 4. la page de la direction, restée
-- ouverte, ne signe plus une version remplacée ; 5. rejouées, elles ne changent rien.
-- À lancer depuis la racine du dépôt. Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('photo-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
    (SELECT json_build_object('role', x.role, 'household_id', x.household_id) FROM public.profiles x WHERE x.id = p))::text, true);
END $$;
-- Le code, l'indice, le numéro à lire et la phrase d'un refus.
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_detail text; v_indice text;
BEGIN EXECUTE p_sql; RETURN 'aucun';
EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_detail = PG_EXCEPTION_DETAIL, v_indice = PG_EXCEPTION_HINT;
  RETURN concat_ws('|', SQLSTATE, v_indice, v_detail, SQLERRM); END $$;
CREATE FUNCTION pg_temp.contrat(p jsonb) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT x ->> 'texte' FROM jsonb_array_elements(p -> 'pieces') x WHERE x ->> 'piece' = 'contrat' $$;
CREATE FUNCTION pg_temp.fois(p_texte text, p_phrase text) RETURNS integer LANGUAGE sql IMMUTABLE AS $$
  SELECT array_length(string_to_array(p_texte, p_phrase), 1) - 1 $$;
-- Toutes les versions et tous les textes, tels qu'ils sont.
CREATE FUNCTION pg_temp.etat() RETURNS text LANGUAGE sql AS $$
  SELECT md5((SELECT jsonb_agg(to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v)::text
          || (SELECT jsonb_agg(to_jsonb(m) ORDER BY m.sorte, m.version, m.langue) FROM private.contrats_modeles m)::text) $$;
CREATE TEMP TABLE phrases (langue text PRIMARY KEY, avant text, apres text);
INSERT INTO phrases VALUES
  ('fr', 'Les informations d''un enfant ne sont jamais publiques, ni montrées aux autres familles. Dans une classe, les élèves voient le prénom des autres.',
   'Les informations d''un enfant ne sont jamais publiques. Les autres familles ne les voient pas, sauf dans sa classe : '
   'les élèves y voient le prénom et la photo des autres, et l''image de celui qui récite ou qui a la parole.'),
  ('en', 'We never make a child''s information public or show it to other families. Within a class, students see one another''s first names.',
   'We never make a child''s information public. Other families do not see it, except in class, '
   'where students see one another''s first names and photos, and the live video of whoever is reciting or has the floor.'),
  ('ar', 'ولا تُنشر بيانات الطفل ولا تُعرض على أسر أخرى. ولا يرى طلاب الفصل من زملائهم إلا الاسم الأول.',
   'ولا تُنشر بيانات الطفل أبدًا. ولا تطّلع عليها أسر أخرى إلا في حدود فصله، '
   'حيث يرى الطلاب الاسم الأول لكل زميل وصورته، ويرون عبر الكاميرا من يتلو أو من أُعطي الكلمة.');

INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'ph-' || x || '@test.invalid' FROM unnest(ARRAY['adm', 'mere', 'e1']) x;
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES (pg_temp.u('f'), pg_temp.u('mere'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'PH-ADM-0001', 'admin', NULL, 'Direction', 'PH', 'active', 'male'),
  (pg_temp.u('mere'), 'PH-TUT-0001', 'guardian', pg_temp.u('f'), 'Amina', 'Exemple', 'active', 'female'),
  (pg_temp.u('e1'), 'PH-ELV-0001', 'student', pg_temp.u('f'), 'Nour', 'Exemple', 'active', 'female');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode) VALUES (pg_temp.u('e1'), 'minor', 'child');
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, issue, source) VALUES
  (pg_temp.u('c'), 'famille', pg_temp.u('mere'), 'female', 'Amina Exemple', 'confirmee', 'en_cours', 'lien_public');
SELECT set_config('session_replication_role', 'origin', true);

-- 1. Les refus. On revient à la veille de la migration, puis on la rejoue dans chaque cas interdit.
SAVEPOINT posee;
SELECT set_config('session_replication_role', 'replica', true);
DELETE FROM private.contrats_versions WHERE sorte = 'family_service_contract' AND version = '2026-12-25';
DELETE FROM private.contrats_modeles WHERE sorte = 'family_service_contract' AND version = '2026-12-25';
UPDATE private.contrats_versions SET remplacee_le = NULL WHERE sorte = 'family_service_contract' AND version = '2026-12-24';
SELECT set_config('session_replication_role', 'origin', true);
SAVEPOINT veille;

SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-24', 'Nom Essai', 'directeur');
\set ON_ERROR_STOP off
\i supabase/migrations/20261226399000_contrat_famille_prenom_et_photo.sql
\set echec :ERROR
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT veille;
SELECT pg_temp.vrai(:'echec' = 'true' AND :'LAST_ERROR_MESSAGE' LIKE '%n''est plus une version prete%', '1. la direction l''a signée : refus');

SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO private.contrats_signatures (profile_id, sorte, version, langue, nom, matricule, parties, chiffres, textes, empreintes, accords,
    academie_nom, academie_fonction, academie_signe_le)
VALUES (pg_temp.u('mere'), 'family_service_contract', '2026-12-24', 'fr', 'Amina Exemple', 'PH-TUT-0001', '{}', '{}', '{}', '{}', '{}',
    'Nom Essai', 'directeur', now());
SELECT set_config('session_replication_role', 'origin', true);
\set ON_ERROR_STOP off
\i supabase/migrations/20261226399000_contrat_famille_prenom_et_photo.sql
\set echec :ERROR
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT veille;
SELECT pg_temp.vrai(:'echec' = 'true' AND :'LAST_ERROR_MESSAGE' LIKE '%porte une signature%', '1. une famille l''a signée : refus');

SELECT set_config('session_replication_role', 'replica', true);
UPDATE private.contrats_modeles SET corps = replace(corps, 'reste due à l''élève', 'reste due')
 WHERE sorte = 'family_service_contract' AND version = '2026-12-24' AND langue = 'fr';
SELECT set_config('session_replication_role', 'origin', true);
\set ON_ERROR_STOP off
\i supabase/migrations/20261226399000_contrat_famille_prenom_et_photo.sql
\set echec :ERROR
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT veille;
SELECT pg_temp.vrai(:'echec' = 'true' AND :'LAST_ERROR_MESSAGE' LIKE '%2026-12-24 (fr) n''est pas celui attendu%', '1. un autre texte : refus');

-- La veille, sans rien d'interdit : elle s'installe.
\i supabase/migrations/20261226399000_contrat_famille_prenom_et_photo.sql
SELECT pg_temp.vrai((SELECT count(*) FROM private.contrats_modeles WHERE sorte = 'family_service_contract' AND version = '2026-12-25') = 3,
  '1. la veille, elle pose les trois langues');
ROLLBACK TO SAVEPOINT posee;

-- 2. Ce qui est posé : un passage par langue, et rien d'autre. La direction voit la bonne version, prête.
SELECT pg_temp.vrai((SELECT string_agg(version || CASE WHEN en_vigueur_le IS NOT NULL THEN ' en vigueur' WHEN remplacee_le IS NOT NULL
      THEN ' remplacee' ELSE ' prete' END, ', ' ORDER BY version) FROM private.contrats_versions WHERE sorte = 'family_service_contract')
  = '2026-12-22 remplacee, 2026-12-23 prete, 2026-12-24 remplacee, 2026-12-25 prete', '2. l''état des versions de la famille');
SELECT pg_temp.vrai((SELECT string_agg(version, ', ' ORDER BY version) FROM private.contrats_versions
   WHERE sorte = 'teacher_service_contract' AND remplacee_le IS NULL) = '2026-12-23, 2026-12-25', '2. le contrat de l''enseignant ne bouge pas');
SELECT pg_temp.vrai(count(*) = 3 AND bool_and(pg_temp.fois(a.corps, p.avant) = 1 AND n.corps = replace(a.corps, p.avant, p.apres)
      AND pg_temp.fois(n.corps, p.apres) = 1 AND pg_temp.fois(n.corps, p.avant) = 0 AND n.points = a.points),
    '2. un passage change dans chaque langue, et rien d''autre')
  FROM phrases p
  JOIN private.contrats_modeles a ON a.sorte = 'family_service_contract' AND a.version = '2026-12-24' AND a.langue = p.langue
  JOIN private.contrats_modeles n ON n.sorte = a.sorte AND n.version = '2026-12-25' AND n.langue = p.langue;
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai((SELECT v ->> 'version' FROM jsonb_array_elements(public.contrats_direction() -> 'versions') WITH ORDINALITY x(v, n)
   WHERE v ->> 'sorte' = 'family_service_contract' AND v ->> 'etat' = 'prete' ORDER BY n LIMIT 1) = '2026-12-25',
  '2. la première version à signer que la direction voit est la bonne');
SELECT pg_temp.vrai(bool_and(pg_temp.fois(pg_temp.contrat(public.contrat_apercu('family_service_contract', '2026-12-25', p.langue)), p.apres) = 1),
  '2. la direction relit la phrase juste avant de signer') FROM phrases p;

-- 3. Ce que la famille lit. Avant : la version en vigueur aujourd'hui, avec l'ancienne phrase.
SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(bool_and(x ->> 'version' = '2026-12-23' AND x ->> 'a_signer' = 'true'
      AND pg_temp.fois(pg_temp.contrat(x), p.avant) = 1 AND pg_temp.fois(pg_temp.contrat(x), p.apres) = 0),
    '3. avant : la famille lit l''ancienne phrase, et la version posée ne lui demande rien')
  FROM phrases p, LATERAL (SELECT public.contrat_lire(p.langue) AS x) r;

-- 4 (a). La direction signe depuis une page ouverte la veille : refus, avec le numéro à signer. Rien ne bouge, personne n'est
-- prévenu, et la famille lit toujours la version en vigueur.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT set_config('t.etat', pg_temp.etat() || (SELECT count(*) FROM public.notifications)::text, true);
SELECT pg_temp.vrai(pg_temp.refus($$SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-24', 'Nom Essai', 'directeur')$$)
  = 'PT409|version_remplacee|2026-12-25|Cette version a été remplacée. Rechargez la page et signez la version 2026-12-25.',
  '4. la version remplacée ne se signe plus, et la phrase dit laquelle signer');
SELECT pg_temp.vrai(pg_temp.etat() || (SELECT count(*) FROM public.notifications)::text = current_setting('t.etat'), '4. le refus n''écrit rien');
SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-25', 'Nom Essai', 'directeur');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(bool_and(x ->> 'version' = '2026-12-25' AND x ->> 'a_signer' = 'true'
      AND pg_temp.fois(pg_temp.contrat(x), p.apres) = 1 AND pg_temp.fois(pg_temp.contrat(x), p.avant) = 0
      AND pg_temp.contrat(x) !~ '\{[a-z_0-9]+\}'),
    '3. après : la famille lit la phrase juste, une seule fois, dans les trois langues')
  FROM phrases p, LATERAL (SELECT public.contrat_lire(p.langue) AS x) r;
-- Elle signe en arabe : son exemplaire garde la phrase juste, en arabe et en français.
SELECT set_config('t.signe', public.contrat_signer('2026-12-25', 'ar', 'Amina Exemple', public.contrat_lire('ar') ->> 'empreinte',
  '{"religion": true, "debut_immediat": false}') ->> 'id', true);
SELECT pg_temp.vrai(bool_and(pg_temp.fois(x #>> '{textes,0,texte}', p.apres) = 1 AND pg_temp.fois(x #>> '{textes,0,texte}', p.avant) = 0),
    '3. l''exemplaire signé garde la phrase juste')
  FROM phrases p, LATERAL (SELECT public.contrat_relire(current_setting('t.signe')::uuid, p.langue) AS x) r WHERE p.langue IN ('ar', 'fr');

-- 4 (b). La bonne version signée, la page d'avant dit qu'elle est déjà en vigueur, jamais de la signer encore.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai(pg_temp.refus($$SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-24', 'Nom Essai', 'directeur')$$)
  = 'PT409|version_remplacee|2026-12-25|Cette version a été remplacée. Rechargez la page : la version 2026-12-25 est déjà en vigueur.',
  '4. la bonne version est déjà signée : la phrase le dit');
INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES ('teacher_service_contract', '2027-02-01', '2026-11-07');
SELECT pg_temp.vrai(pg_temp.refus($$SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-22', 'Nom Essai', 'directeur')$$)
  LIKE 'PT409|version_remplacee|2027-02-01|%signez la version 2027-02-01.', '4. chaque contrat dit son propre numéro');
SELECT pg_temp.vrai(public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-25', 'Autre Nom', 'directeur') ? 'versions'
  AND (SELECT signataire_nom FROM private.contrats_versions WHERE sorte = 'family_service_contract' AND version = '2026-12-25') = 'Nom Essai',
  '4. deux touchers : la première signature reste la seule');

-- 5. Rejouées une fois la version signée des deux côtés : rien ne change.
SELECT set_config('t.etat', pg_temp.etat() || md5(pg_get_functiondef('public.contrat_mettre_en_vigueur(text,text,text,text)'::regprocedure)), true);
\i supabase/migrations/20261226398900_contrat_version_remplacee.sql
\i supabase/migrations/20261226399000_contrat_famille_prenom_et_photo.sql
SELECT pg_temp.vrai(pg_temp.etat() || md5(pg_get_functiondef('public.contrat_mettre_en_vigueur(text,text,text,text)'::regprocedure))
  = current_setting('t.etat'), '5. rejouées, elles ne changent ni un texte, ni une version, ni la fonction');
ROLLBACK;
\o
\echo 'CONTRAT FAMILLE PHOTO OK'
