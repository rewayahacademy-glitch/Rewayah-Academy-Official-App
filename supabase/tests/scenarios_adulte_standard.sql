-- ADULTE-STANDARD-PAR-DEFAUT (R-05, migration 20261211100000) : l'adulte naît en affichage standard.
--   1. Le défaut de la colonne `student_profiles.interface_mode` est 'standard'.
--   2. Une fiche créée sans dire le mode est en 'standard'.
--   3. creer_profil_eleve_titulaire() (adulte pour soi-même) crée une fiche 'standard'.
--   4. creer_profil_enfant() suit toujours l'âge : 9 ans 'child', 17 ans 'standard'.
--   5. Aucune fiche existante n'est réécrite : un enfant 'child' posé avant reste 'child'.
-- Rejoué sur une base neuve, après stub_auth.sql et toutes les migrations. Tout est annulé à la fin.
-- Un échec lève 'ADULTE-STANDARD ROUGE : ...'. Données de test seulement, aucun nom réel.
BEGIN;
-- SCENARIOS-ROUGES (11/12/2026) : le stub d'Auth (stub_auth.sql) n'a pas auth.users.created_at, que le pas 4
-- ecrit (comme la vraie table d'Auth). Sur une base neuve, le scenario ne passait qu'apres un autre scenario qui
-- l'ajoute ; il l'ajoute lui-meme, comme scenarios_admission_fiches_auto.sql (annule a la fin).
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS created_at timestamptz;

INSERT INTO auth.users (id, email) VALUES
  ('ad500000-0000-4000-8000-000000000001', 'adulte-std-tuteur@example.test'),
  ('ad500000-0000-4000-8000-000000000002', 'adulte-std-sans-mode@example.test'),
  ('ad500000-0000-4000-8000-000000000003', 'adulte-std-enfant9@example.test'),
  ('ad500000-0000-4000-8000-000000000004', 'adulte-std-ado17@example.test'),
  ('ad500000-0000-4000-8000-000000000005', 'adulte-std-avant@example.test');

INSERT INTO public.households (id, timezone) VALUES
  ('ad500000-0000-4000-8000-000000000101', 'Europe/Paris');

INSERT INTO public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('ad500000-0000-4000-8000-000000000001', 'ADSTD-TUTEUR', 'guardian',
   'ad500000-0000-4000-8000-000000000101', 'Adulte', 'Titulaire', 'active'::public.account_status, 'female'),
  ('ad500000-0000-4000-8000-000000000002', 'ADSTD-SANSMODE', 'student',
   'ad500000-0000-4000-8000-000000000101', 'Sans', 'Mode', 'active'::public.account_status, 'male'),
  ('ad500000-0000-4000-8000-000000000005', 'ADSTD-AVANT', 'student',
   'ad500000-0000-4000-8000-000000000101', 'Enfant', 'Avant', 'active'::public.account_status, 'male');

UPDATE public.households
   SET primary_guardian_id = 'ad500000-0000-4000-8000-000000000001'
 WHERE id = 'ad500000-0000-4000-8000-000000000101';

-- 5. Une fiche enfant 'child' posée avant : elle ne bouge pas.
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode)
VALUES ('ad500000-0000-4000-8000-000000000005', 'minor', 'child');

-- 2. Une fiche créée sans dire le mode.
INSERT INTO public.student_profiles (profile_id, student_type)
VALUES ('ad500000-0000-4000-8000-000000000002', 'autonomous');

DO $defaut$
BEGIN
  IF (SELECT pg_catalog.pg_get_expr(d.adbin, d.adrelid)
        FROM pg_catalog.pg_attrdef d
        JOIN pg_catalog.pg_attribute a ON a.attrelid = d.adrelid AND a.attnum = d.adnum
       WHERE d.adrelid = 'public.student_profiles'::regclass
         AND a.attname = 'interface_mode') NOT LIKE '''standard''%' THEN
    RAISE EXCEPTION 'ADULTE-STANDARD ROUGE : le défaut de interface_mode n''est pas standard';
  END IF;
  RAISE NOTICE 'ADULTE-STANDARD OK : le défaut de la colonne est standard';

  IF (SELECT interface_mode::text FROM public.student_profiles
       WHERE profile_id = 'ad500000-0000-4000-8000-000000000002') <> 'standard' THEN
    RAISE EXCEPTION 'ADULTE-STANDARD ROUGE : une fiche créée sans mode n''est pas en standard';
  END IF;
  RAISE NOTICE 'ADULTE-STANDARD OK : une fiche créée sans mode est en standard';

  IF (SELECT interface_mode::text FROM public.student_profiles
       WHERE profile_id = 'ad500000-0000-4000-8000-000000000005') <> 'child' THEN
    RAISE EXCEPTION 'ADULTE-STANDARD ROUGE : un mode posé explicitement a changé';
  END IF;
  RAISE NOTICE 'ADULTE-STANDARD OK : un mode posé explicitement reste tel quel (aucune donnée réécrite)';
END
$defaut$;

-- 3. L'adulte pour soi-même : le tuteur crée sa propre fiche d'élève.
SELECT set_config('request.jwt.claim.sub', 'ad500000-0000-4000-8000-000000000001', true);
SELECT set_config('request.jwt.claims',
  '{"sub":"ad500000-0000-4000-8000-000000000001","app_metadata":{"role":"guardian"}}', true);
SELECT set_config('test.uid', 'ad500000-0000-4000-8000-000000000001', true);
SELECT set_config('test.jwt',
  '{"sub":"ad500000-0000-4000-8000-000000000001","app_metadata":{"role":"guardian"}}', true);

SELECT public.creer_profil_eleve_titulaire();

DO $titulaire$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.student_profiles
     WHERE profile_id = 'ad500000-0000-4000-8000-000000000001'
       AND student_type = 'autonomous' AND interface_mode = 'standard') THEN
    RAISE EXCEPTION 'ADULTE-STANDARD ROUGE : la fiche de l''adulte pour soi-même n''est pas en standard';
  END IF;
  RAISE NOTICE 'ADULTE-STANDARD OK : l''adulte pour soi-même naît en standard';
END
$titulaire$;

-- 4. Les enfants suivent l'âge (comptes créés par la fonction serveur : child_of dans app_metadata).
UPDATE auth.users SET raw_app_meta_data = jsonb_build_object(
  'child_of', 'ad500000-0000-4000-8000-000000000001', 'gender', 'male'), created_at = now()
 WHERE id IN ('ad500000-0000-4000-8000-000000000003', 'ad500000-0000-4000-8000-000000000004');

SELECT public.creer_profil_enfant(
  'ad500000-0000-4000-8000-000000000003',
  'ad500000-0000-4000-8000-000000000001', 'Yanis', 'Autrenom', 9);
SELECT public.creer_profil_enfant(
  'ad500000-0000-4000-8000-000000000004',
  'ad500000-0000-4000-8000-000000000001', 'Nour', 'Autrenom', 17);

DO $enfants$
BEGIN
  IF (SELECT interface_mode::text FROM public.student_profiles
       WHERE profile_id = 'ad500000-0000-4000-8000-000000000003') <> 'child' THEN
    RAISE EXCEPTION 'ADULTE-STANDARD ROUGE : un enfant de 9 ans n''est plus en Interface guidée';
  END IF;
  IF (SELECT interface_mode::text FROM public.student_profiles
       WHERE profile_id = 'ad500000-0000-4000-8000-000000000004') <> 'standard' THEN
    RAISE EXCEPTION 'ADULTE-STANDARD ROUGE : un adolescent de 17 ans n''est pas en standard';
  END IF;
  RAISE NOTICE 'ADULTE-STANDARD OK : 9 ans en Interface guidée, 17 ans en standard (selon l''âge)';
END
$enfants$;

ROLLBACK;
