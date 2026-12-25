-- CONTRAT DE L'ENSEIGNANT, CE QUE LES FAMILLES VOIENT DE LUI (migration 20261226399300, 25/12/2026) : l'article 20 dit ce que
-- montrent la page « Nos enseignants », sa fiche et ses classes.
-- 1. elle refuse d'écrire si la version d'avant n'est plus la dernière, ou si un texte n'est pas celui attendu ; 2. un passage
-- change, les trois annexes et le cadre religieux non ; 3. posée, elle ne demande rien, et la version d'avant se signe encore ;
-- 4. ce que l'enseignant lit, avant et après, dans les trois langues ; 5. ce qui était signé ne bouge pas ; 6. rejouée, elle ne
-- change rien.
-- À lancer depuis la racine du dépôt. Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('ens-photo-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
    (SELECT json_build_object('role', x.role, 'household_id', x.household_id) FROM public.profiles x WHERE x.id = p))::text, true);
END $$;
CREATE FUNCTION pg_temp.piece(p jsonb, p_piece text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT x ->> 'texte' FROM jsonb_array_elements(p -> 'pieces') x WHERE x ->> 'piece' = p_piece $$;
CREATE FUNCTION pg_temp.fois(p_texte text, p_phrase text) RETURNS integer LANGUAGE sql IMMUTABLE AS $$
  SELECT array_length(string_to_array(p_texte, p_phrase), 1) - 1 $$;
CREATE FUNCTION pg_temp.etat() RETURNS text LANGUAGE sql AS $$
  SELECT md5((SELECT jsonb_agg(to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v)::text
          || (SELECT jsonb_agg(to_jsonb(m) ORDER BY m.sorte, m.version, m.langue) FROM private.contrats_modeles m)::text) $$;
CREATE TEMP TABLE annexes (sorte text PRIMARY KEY, piece text);
INSERT INTO annexes VALUES ('teacher_conduct_code', 'conduite'), ('teacher_pay_conditions', 'remuneration'), ('recording_and_control_notice', 'information');
CREATE TEMP TABLE phrases (langue text PRIMARY KEY, avant text, apres text);
INSERT INTO phrases VALUES
  ('fr', 'Les familles de vos classes voient votre nom et votre photo. L''académie ne s''en sert pas pour sa publicité sans votre accord écrit.',
   'Dans l''application, les familles et les élèves voient votre prénom, l''initiale de votre nom et votre photo, sur la page « Nos enseignants » et dans vos classes. '
   'Votre fiche, sur cette page, montre aussi votre bio, vos langues, le pays de votre fuseau horaire, votre parcours coranique, '
   'les âges auxquels vous enseignez et votre expérience avec les débutants ; vous pouvez la relire à tout moment. '
   'L''académie ne publie rien de cela hors de l''application, et ne s''en sert pas pour sa publicité, sans votre accord écrit.'),
  ('en', 'Families in your classes can see your name and photo. We will not use either in our advertising without your written consent.',
   'In the app, families and students can see your first name, last initial and photo, on the "Our teachers" page and in your classes. '
   'Your profile on that page also shows your bio, your languages, the country of your time zone, your Quranic background, '
   'the ages you teach and your experience with beginners; you can read it at any time. '
   'We will not publish any of this outside the app, or use it in our advertising, without your written consent.'),
  ('ar', 'ويظهر اسم المعلم وصورته لأسر فصوله، ولا تستعملهما الأكاديمية في إعلاناتها إلا بموافقته المكتوبة.',
   'وترى الأسر والطلاب داخل التطبيق الاسم الأول للمعلم والحرف الأول من اسم عائلته وصورته، في صفحة «معلّمونا» وفي فصوله. '
   'وتتضمّن بطاقته في الصفحة نفسها نبذته التعريفية ولغاته وبلد منطقته الزمنية ومساره القرآني '
   'والفئات العمرية التي يدرّسها وخبرته في تعليم المبتدئين، وله أن يطّلع عليها متى شاء. '
   'ولا تنشر الأكاديمية شيئًا من ذلك خارج التطبيق، ولا تستعمله في إعلاناتها، إلا بموافقته المكتوبة.');

INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'ep-' || x || '@test.invalid' FROM unnest(ARRAY['adm', 'idris', 'bilal']) x;
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'EP-ADM-0001', 'admin', NULL, 'Direction', 'EP', 'active', 'male'),
  (pg_temp.u('idris'), 'EP-ENS-0001', 'teacher', NULL, 'Idris', 'Exemple', 'active', 'male'),
  (pg_temp.u('bilal'), 'EP-ENS-0002', 'teacher', NULL, 'Bilal', 'Exemple', 'active', 'male');
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana, pays_residence)
  SELECT pg_temp.u(x), ARRAY['francais'], 10, 'approved', 'Europe/Paris', 'SA' FROM unnest(ARRAY['idris', 'bilal']) x;
SELECT set_config('session_replication_role', 'origin', true);

-- 1. Les refus. On revient à la veille de la migration, puis on la rejoue dans chaque cas interdit.
SAVEPOINT posee;
SELECT set_config('session_replication_role', 'replica', true);
DELETE FROM private.contrats_versions WHERE sorte = 'teacher_service_contract' AND version = '2026-12-25';
DELETE FROM private.contrats_modeles WHERE sorte <> 'family_service_contract' AND version = '2026-12-25';
SELECT set_config('session_replication_role', 'origin', true);
SAVEPOINT veille;

UPDATE private.contrats_versions SET remplacee_le = now() WHERE sorte = 'teacher_service_contract' AND version = '2026-12-23';
\set ON_ERROR_STOP off
\i supabase/migrations/20261226399300_contrat_enseignant_prenom_et_photo.sql
\set echec :ERROR
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT veille;
SELECT pg_temp.vrai(:'echec' = 'true' AND :'LAST_ERROR_MESSAGE' LIKE '%n''est plus la derniere%', '1. la version d''avant est remplacée : refus');

INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES ('teacher_service_contract', '2026-12-24', '2026-11-07');
\set ON_ERROR_STOP off
\i supabase/migrations/20261226399300_contrat_enseignant_prenom_et_photo.sql
\set echec :ERROR
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT veille;
SELECT pg_temp.vrai(:'echec' = 'true' AND :'LAST_ERROR_MESSAGE' LIKE '%n''est plus la derniere%', '1. une version plus récente attend déjà : refus');

SELECT set_config('session_replication_role', 'replica', true);
UPDATE private.contrats_modeles SET corps = replace(corps, 'accord écrit', 'accord')
 WHERE sorte = 'teacher_service_contract' AND version = '2026-12-23' AND langue = 'fr';
SELECT set_config('session_replication_role', 'origin', true);
\set ON_ERROR_STOP off
\i supabase/migrations/20261226399300_contrat_enseignant_prenom_et_photo.sql
\set echec :ERROR
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT veille;
SELECT pg_temp.vrai(:'echec' = 'true' AND :'LAST_ERROR_MESSAGE' LIKE '%2026-12-23 (fr) n''est pas celui attendu%', '1. un autre texte : refus');

SELECT set_config('session_replication_role', 'replica', true);
UPDATE private.contrats_modeles SET corps = corps || ' ' WHERE sorte = 'teacher_pay_conditions' AND version = '2026-12-23' AND langue = 'ar';
SELECT set_config('session_replication_role', 'origin', true);
\set ON_ERROR_STOP off
\i supabase/migrations/20261226399300_contrat_enseignant_prenom_et_photo.sql
\set echec :ERROR
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT veille;
SELECT pg_temp.vrai(:'echec' = 'true' AND :'LAST_ERROR_MESSAGE' LIKE '%annexe%(teacher_pay_conditions ar)%', '1. une annexe d''un autre texte : refus');

-- La veille, sans rien d'interdit, la version d'avant en vigueur ou non : elle s'installe.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
\i supabase/migrations/20261226399300_contrat_enseignant_prenom_et_photo.sql
SELECT pg_temp.vrai((SELECT count(*) FROM private.contrats_modeles WHERE sorte <> 'family_service_contract' AND version = '2026-12-25') = 12
  AND (SELECT en_vigueur_le IS NOT NULL AND remplacee_le IS NULL FROM private.contrats_versions WHERE sorte = 'teacher_service_contract' AND version = '2026-12-23'),
  '1. la version d''avant en vigueur : elle pose les douze textes, et l''autre reste en vigueur');
ROLLBACK TO SAVEPOINT posee;

-- 2. Ce qui est posé : un passage par langue, et rien d'autre. Les annexes et le cadre sont ceux d'aujourd'hui.
SELECT pg_temp.vrai((SELECT string_agg(version || CASE WHEN remplacee_le IS NOT NULL THEN ' remplacee' ELSE ' prete' END || ' ' || version_cadre, ', ' ORDER BY version)
    FROM private.contrats_versions WHERE sorte = 'teacher_service_contract')
  = '2026-12-22 remplacee 2026-11-07, 2026-12-23 prete 2026-11-07, 2026-12-25 prete 2026-11-07', '2. l''état des versions de l''enseignant');
SELECT pg_temp.vrai(count(*) = 3 AND bool_and(pg_temp.fois(a.corps, p.avant) = 1 AND n.corps = replace(a.corps, p.avant, p.apres)
      AND pg_temp.fois(n.corps, p.apres) = 1 AND pg_temp.fois(n.corps, p.avant) = 0 AND n.points = a.points),
    '2. un passage change dans chaque langue, et rien d''autre')
  FROM phrases p
  JOIN private.contrats_modeles a ON a.sorte = 'teacher_service_contract' AND a.version = '2026-12-23' AND a.langue = p.langue
  JOIN private.contrats_modeles n ON n.sorte = a.sorte AND n.version = '2026-12-25' AND n.langue = p.langue;
SELECT pg_temp.vrai(count(*) = 9 AND bool_and(n.corps = a.corps AND n.points = a.points), '2. les trois annexes sont recopiées sans changement')
  FROM annexes x
  JOIN private.contrats_modeles a ON a.sorte = x.sorte AND a.version = '2026-12-23'
  JOIN private.contrats_modeles n ON n.sorte = a.sorte AND n.version = '2026-12-25' AND n.langue = a.langue;
SELECT pg_temp.vrai((SELECT string_agg(version, ', ' ORDER BY version) FROM private.contrats_versions
   WHERE sorte = 'family_service_contract' AND remplacee_le IS NULL) = '2026-12-23, 2026-12-25', '2. le contrat de la famille ne bouge pas');

-- 3. La version d'avant est en vigueur. La nouvelle, posée, ne demande rien : on lit et on signe encore celle d'avant.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
SELECT pg_temp.vrai((SELECT v ->> 'version' FROM jsonb_array_elements(public.contrats_direction() -> 'versions') WITH ORDINALITY x(v, n)
   WHERE v ->> 'sorte' = 'teacher_service_contract' AND v ->> 'etat' = 'prete' ORDER BY n LIMIT 1) = '2026-12-25',
  '3. la première version à signer que la direction voit est la bonne');
SELECT pg_temp.vrai(bool_and(pg_temp.fois(pg_temp.piece(public.contrat_apercu('teacher_service_contract', '2026-12-25', p.langue), 'contrat'), p.apres) = 1),
  '3. la direction relit la phrase juste avant de signer') FROM phrases p;
SELECT pg_temp.qui(pg_temp.u('bilal'));
CREATE TEMP TABLE avant AS SELECT p.langue, public.contrat_lire(p.langue) AS lu FROM phrases p;
SELECT pg_temp.vrai(bool_and(a.lu ->> 'version' = '2026-12-23' AND a.lu ->> 'a_signer' = 'true'
      AND pg_temp.fois(pg_temp.piece(a.lu, 'contrat'), p.avant) = 1 AND pg_temp.fois(pg_temp.piece(a.lu, 'contrat'), p.apres) = 0),
    '3. avant : l''enseignant lit l''ancienne phrase') FROM avant a JOIN phrases p USING (langue);
SELECT pg_temp.qui(pg_temp.u('idris'));
SELECT set_config('t.s', public.contrat_signer('2026-12-23', 'ar', 'Idris Exemple', public.contrat_lire('ar') ->> 'empreinte', '{"religion": true}') ->> 'id', true);
SELECT set_config('t.signe', (SELECT to_jsonb(s)::text FROM private.contrats_signatures s WHERE s.id = current_setting('t.s')::uuid), true);

-- 4. La direction signe la nouvelle. Chaque langue dit la phrase juste, une fois ; hors de cette phrase et du numéro, rien ne
-- change dans le contrat, et aucune annexe ne change.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-25', 'Nom Essai', 'directeur');
SELECT pg_temp.qui(pg_temp.u('bilal'));
CREATE TEMP TABLE apres AS SELECT p.langue, public.contrat_lire(p.langue) AS lu FROM phrases p;
SELECT pg_temp.vrai(bool_and(n.lu ->> 'version' = '2026-12-25' AND n.lu ->> 'a_signer' = 'true' AND jsonb_array_length(n.lu -> 'pieces') = 5
      AND pg_temp.fois(pg_temp.piece(n.lu, 'contrat'), p.apres) = 1 AND pg_temp.fois(pg_temp.piece(n.lu, 'contrat'), p.avant) = 0
      AND pg_temp.piece(n.lu, 'contrat') !~ '\{[a-z_0-9]+\}'
      AND pg_temp.fois(pg_temp.piece(n.lu, 'contrat'), '2026-12-25') = 3
      AND replace(replace(pg_temp.piece(n.lu, 'contrat'), p.apres, p.avant), '2026-12-25', '2026-12-23') = pg_temp.piece(a.lu, 'contrat')),
    '4. après : la phrase juste dans les trois langues, et rien d''autre que le numéro des annexes')
  FROM apres n JOIN avant a USING (langue) JOIN phrases p USING (langue);
SELECT pg_temp.vrai(bool_and(n.lu -> 'points' = a.lu -> 'points' AND pg_temp.piece(n.lu, 'cadre') = pg_temp.piece(a.lu, 'cadre')
      AND (SELECT bool_and(pg_temp.piece(n.lu, x.piece) = pg_temp.piece(a.lu, x.piece)) FROM annexes x)),
    '4. les annexes, le cadre et les points importants se lisent pareil') FROM apres n JOIN avant a USING (langue);
SELECT set_config('t.b', public.contrat_signer('2026-12-25', 'en', 'Bilal Exemple', public.contrat_lire('en') ->> 'empreinte', '{"religion": true}') ->> 'id', true);
SELECT pg_temp.vrai(bool_and(pg_temp.fois(x #>> '{textes,0,texte}', p.apres) = 1 AND pg_temp.fois(x #>> '{textes,0,texte}', p.avant) = 0),
    '4. l''exemplaire signé garde la phrase juste')
  FROM phrases p, LATERAL (SELECT public.contrat_relire(current_setting('t.b')::uuid, p.langue) AS x) r WHERE p.langue IN ('en', 'fr');

-- 5. Ce qui était signé ne bouge pas : il garde l'ancien texte, et la nouvelle version lui est demandée, une seule fois.
SELECT pg_temp.vrai((SELECT to_jsonb(s)::text FROM private.contrats_signatures s WHERE s.id = current_setting('t.s')::uuid) = current_setting('t.signe'),
  '5. la signature d''avant est intacte');
SELECT pg_temp.qui(pg_temp.u('idris'));
SELECT pg_temp.vrai(x ->> 'a_signer' = 'true' AND x ->> 'version' = '2026-12-25' AND x #>> '{signature,version}' = '2026-12-23' AND x #>> '{signature,etat}' = 'en_cours',
  '5. son contrat court toujours, la nouvelle version attend') FROM (SELECT public.contrat_lire('fr') AS x) r;
SELECT pg_temp.vrai(bool_and(pg_temp.fois(x #>> '{textes,0,texte}', p.avant) = 1), '5. son exemplaire garde le texte qu''il a signé')
  FROM phrases p, LATERAL (SELECT public.contrat_relire(current_setting('t.s')::uuid, p.langue) AS x) r WHERE p.langue IN ('ar', 'fr');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications n WHERE n.destinataire = pg_temp.u('idris') AND n.evenement = 'contrat_a_signer'
    AND n.geste_fait_le IS NULL AND n.ecartee_le IS NULL) = 1, '5. une seule demande ouverte');

-- 6. Rejouée, la version signée des deux côtés : rien ne change.
SELECT set_config('t.etat', pg_temp.etat(), true);
\i supabase/migrations/20261226399300_contrat_enseignant_prenom_et_photo.sql
SELECT pg_temp.vrai(pg_temp.etat() = current_setting('t.etat'), '6. rejouée, elle ne change ni un texte ni une version');
ROLLBACK;
\o
\echo 'CONTRAT ENSEIGNANT PHOTO OK'
