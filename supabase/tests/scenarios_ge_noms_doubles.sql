-- GE NOMS DOUBLES (V1-NOMS-DOUBLES, 29/11/2026) : detecter les noms en double sans jamais les corriger seul.
--   0. private.nom_a_verifier : les trois motifs, les cas propres, la casse, les accents, l'arabe.
--   1. Droits : la lecture n'est executable que par authenticated ; les aides privees par personne.
--   2. Lecture noms_a_verifier : refus sans capacite (tuteur : 42501), liste (eleve, tuteur, enseignant), exclusions
--      (compte propre, compte desactive, compte supprime), pagination par curseur, total.
--   3. Les noms legitimes sont signales, jamais corriges : la lecture n'ecrit rien.
--   4. Le geste existant corriger_identite corrige un nom signale (motif, journal avec ancien et nouveau nom) ;
--      un enseignant n'est pas corrigeable par lui (corrigeable faux, refus nomme).
--   5. Declencheur de creation d'un enfant : le nom du tuteur deja dans le prenom n'est pas ajoute deux fois ;
--      tous les autres cas sont laisses tels quels.
--   6. Le nom et le lien de chaque enfant : donnes par la famille, jamais supposes ; la demande ancienne est signalee
--      « nom_suppose » ; les lectures rendent le lien ; corriger_nom confirme ou corrige, avec motif, journal, rejeu.
--   Plus aucune correction automatique (N2) ; ajouter_enfant_famille exige le nom de l'enfant (N1) ; la liste ne
--   contient que des eleves et des tuteurs.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
-- Un echec leve 'GE-NOMS ROUGE : ...'. Donnees de test seulement.
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'GE-NOMS ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'GE-NOMS OK : %', p_label;
END $$;

CREATE FUNCTION pg_temp.moi(p_uid uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_j text := jsonb_build_object('app_metadata', jsonb_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
  PERFORM set_config('test.uid', p_uid::text, true);
  PERFORM set_config('request.jwt.claims', v_j, true);
  PERFORM set_config('test.jwt', v_j, true);
END $$;

CREATE FUNCTION pg_temp.refus_sql(p_sql text, p_etat text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'GE-NOMS ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF SQLSTATE <> p_etat THEN
      RAISE EXCEPTION 'GE-NOMS ROUGE : % (% au lieu de %)', p_label, SQLSTATE, p_etat;
    END IF;
  END;
  RAISE NOTICE 'GE-NOMS OK : %', p_label;
END $$;

CREATE FUNCTION pg_temp.set_nom_ajoute(p_id text) RETURNS void
LANGUAGE sql AS $$ SELECT set_config('test.ajoute', p_id, true) $$;
GRANT EXECUTE ON FUNCTION pg_temp.set_nom_ajoute(text) TO PUBLIC;

-- ---------------------------------------------------------------------------
-- 0. La fonction pure
-- ---------------------------------------------------------------------------
DO $pure$
BEGIN
  PERFORM pg_temp.vrai(private.nom_a_verifier('Amina', 'Test') = ARRAY[]::text[], 'un nom propre n''a aucun motif');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Mariama', 'Bah Bah') = ARRAY['mot_repete_dans_nom'], 'bah bah : mot repete dans le nom');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Mariama', 'BAH  bah') = ARRAY['mot_repete_dans_nom'], 'sans casse, espaces multiples');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Amina Diallo', 'Diallo') = ARRAY['nom_dans_prenom'], 'le nom finit le prenom');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Amina DIALLO', 'diallo') = ARRAY['nom_dans_prenom'], 'nom dans prenom sans casse');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Amélie Dupré', 'DUPRE') = ARRAY['nom_dans_prenom'], 'nom dans prenom sans accents');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Amina', 'Amina') = ARRAY[]::text[], 'un seul mot de prenom : aucun motif');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Karim Karim', 'Diallo') = ARRAY['mot_repete_dans_prenom'], 'mot repete dans le prenom');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Amina Bah', 'Bah Bah') = ARRAY['mot_repete_dans_nom', 'nom_dans_prenom'],
    'deux motifs ensemble (le cas de production)');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Mohamed Ali', 'Salah') = ARRAY[]::text[], 'deux mots de prenom differents : propre');
  PERFORM pg_temp.vrai(private.nom_a_verifier('محمد', 'محمّد محمد') = ARRAY['mot_repete_dans_nom'], 'arabe : voyelles breves ignorees');
  PERFORM pg_temp.vrai(private.nom_a_verifier(NULL, NULL) = ARRAY[]::text[], 'NULL : aucun motif');
  PERFORM pg_temp.vrai(private.nom_a_verifier('', '  ') = ARRAY[]::text[], 'vide : aucun motif');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Jean-Jean', 'Test') = ARRAY[]::text[], 'trait d''union : un seul mot');
END $pure$;

-- auth.users et auth.identities au plus pres de Supabase (le stub n'a que quelques colonnes).
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS created_at timestamptz;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS updated_at timestamptz;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS instance_id uuid;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS aud varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS role varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS encrypted_password varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS raw_user_meta_data jsonb;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS confirmation_token varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS recovery_token varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change_token_new varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_sso_user boolean NOT NULL DEFAULT false;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_anonymous boolean NOT NULL DEFAULT false;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS confirmed_at timestamptz
  GENERATED ALWAYS AS (email_confirmed_at) STORED;
UPDATE auth.users SET created_at = now() WHERE created_at IS NULL;
CREATE TABLE IF NOT EXISTS auth.identities (
  provider_id text NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id),
  identity_data jsonb NOT NULL,
  provider text NOT NULL,
  last_sign_in_at timestamptz,
  created_at timestamptz,
  updated_at timestamptz,
  email text GENERATED ALWAYS AS (lower(identity_data ->> 'email')) STORED,
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY
);

-- ---------------------------------------------------------------------------
-- Fixtures : ce1000..-NN
-- ---------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT ('ce100000-0000-4000-8000-0000000000' || lpad(n::text, 2, '0'))::uuid, 'ge-noms-' || n || '@example.test'
  FROM unnest(ARRAY[1, 2, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21]) AS n;

INSERT INTO public.households (id, timezone, usage_inscription) VALUES
  ('ce1000ff-0000-4000-8000-000000000001', 'Europe/Paris', 'famille'),
  ('ce1000ff-0000-4000-8000-000000000002', 'Europe/Paris', 'famille'),
  ('ce1000ff-0000-4000-8000-000000000003', 'Europe/Paris', 'famille');

-- Un enseignant actif exige ses signatures : la garde est coupee le temps de la fixture (rien n'est teste dessus).
ALTER TABLE public.profiles DISABLE TRIGGER profiles_guard_teacher_activation_signatures;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  ('ce100000-0000-4000-8000-000000000001', 'GENA00000001', 'admin', NULL, 'Direction', 'Noms', 'active', 'male'),
  -- Tuteur au nom double (le cas de production), foyer 1
  ('ce100000-0000-4000-8000-000000000011', 'GENA00000011', 'guardian', 'ce1000ff-0000-4000-8000-000000000001', 'Mariama', 'Bah Bah', 'active', 'female'),
  -- Enfant : le nom est deja dans le prenom
  ('ce100000-0000-4000-8000-000000000012', 'GENA00000012', 'student', 'ce1000ff-0000-4000-8000-000000000001', 'Amina Bah', 'Bah', 'active', 'female'),
  -- Nom legitime : « Mohamed Mohamed » (signale, jamais corrige)
  ('ce100000-0000-4000-8000-000000000013', 'GENA00000013', 'student', 'ce1000ff-0000-4000-8000-000000000002', 'Mohamed Mohamed', 'Salah', 'active', 'male'),
  -- Propre : jamais liste
  ('ce100000-0000-4000-8000-000000000014', 'GENA00000014', 'student', 'ce1000ff-0000-4000-8000-000000000002', 'Sara', 'Test', 'active', 'female'),
  -- Enseignant au nom double : signale, non corrigeable par le geste des comptes
  ('ce100000-0000-4000-8000-000000000015', 'GENA00000015', 'teacher', NULL, 'Omar Sy', 'Sy', 'active', 'male'),
  -- Compte desactive et compte supprime : jamais listes
  ('ce100000-0000-4000-8000-000000000016', 'GENA00000016', 'student', 'ce1000ff-0000-4000-8000-000000000002', 'Zed Zed', 'Test', 'disabled', 'male'),
  ('ce100000-0000-4000-8000-000000000017', 'GENA00000017', 'student', 'ce1000ff-0000-4000-8000-000000000002', 'Nour Nour', 'Test', 'active', 'female'),
  -- Tuteur du foyer 3 (nom propre) et du foyer 2
  ('ce100000-0000-4000-8000-000000000018', 'GENA00000018', 'guardian', 'ce1000ff-0000-4000-8000-000000000003', 'Fatou', 'Test', 'active', 'female'),
  ('ce100000-0000-4000-8000-000000000019', 'GENA00000019', 'guardian', 'ce1000ff-0000-4000-8000-000000000002', 'Ibrahim', 'Seul', 'active', 'male');
ALTER TABLE public.profiles ENABLE TRIGGER profiles_guard_teacher_activation_signatures;
UPDATE public.profiles SET deleted_at = now() WHERE id = 'ce100000-0000-4000-8000-000000000017';
UPDATE public.households SET primary_guardian_id = 'ce100000-0000-4000-8000-000000000011' WHERE id = 'ce1000ff-0000-4000-8000-000000000001';
UPDATE public.households SET primary_guardian_id = 'ce100000-0000-4000-8000-000000000019' WHERE id = 'ce1000ff-0000-4000-8000-000000000002';
UPDATE public.households SET primary_guardian_id = 'ce100000-0000-4000-8000-000000000018' WHERE id = 'ce1000ff-0000-4000-8000-000000000003';

INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy) VALUES
  ('ce100000-0000-4000-8000-000000000012', 'minor', 'standard', 'allowed'),
  ('ce100000-0000-4000-8000-000000000013', 'minor', 'standard', 'allowed'),
  ('ce100000-0000-4000-8000-000000000014', 'minor', 'standard', 'allowed');

-- ---------------------------------------------------------------------------
-- 1. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
  v_r text;
BEGIN
  v_f := 'public.noms_a_verifier(text,integer)';
  PERFORM pg_temp.vrai(has_function_privilege('authenticated', v_f, 'EXECUTE')
    AND NOT has_function_privilege('anon', v_f, 'EXECUTE') AND NOT has_function_privilege('service_role', v_f, 'EXECUTE')
    AND NOT has_function_privilege('agent_ro', v_f, 'EXECUTE'), 'droits de ' || v_f);
  FOREACH v_f IN ARRAY ARRAY['private.nom_mots(text)', 'private.nom_a_verifier(text,text,boolean)',
                             'private.apprenants_nom_lien(uuid,jsonb)', 'private.ge_lien_json(uuid)'] LOOP
    FOREACH v_r IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      PERFORM pg_temp.vrai(NOT has_function_privilege(v_r, v_f, 'EXECUTE'), v_r || ' ne peut pas executer ' || v_f);
    END LOOP;
  END LOOP;
  PERFORM pg_temp.vrai((SELECT p.provolatile FROM pg_proc p WHERE p.oid = 'private.nom_a_verifier(text,text,boolean)'::regprocedure) = 'i',
    'nom_a_verifier est IMMUTABLE');
  PERFORM pg_temp.vrai((SELECT p.proconfig FROM pg_proc p WHERE p.oid = 'private.nom_a_verifier(text,text,boolean)'::regprocedure)
    @> ARRAY['search_path=""'], 'nom_a_verifier : search_path vide');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.gestes_catalogue g WHERE g.nom = 'noms_a_verifier'
                                 AND g.capacite = 'eleves.voir' AND g.lecture), 'la lecture est au catalogue des gestes');
END $droits$;

-- ---------------------------------------------------------------------------
-- 2. La lecture
-- ---------------------------------------------------------------------------
SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000011', 'guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus_sql('SELECT public.noms_a_verifier()', '42501', 'un tuteur ne lit pas la liste');
RESET ROLE;

SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
DO $lecture$
DECLARE
  v_r jsonb := public.noms_a_verifier();
  v_ids uuid[];
  v_p1 jsonb;
  v_p2 jsonb;
  v_vus uuid[] := ARRAY[]::uuid[];
  v_cur text;
  v_n integer := 0;
BEGIN
  SELECT array_agg((l ->> 'id')::uuid) INTO v_ids FROM jsonb_array_elements(v_r -> 'lignes') l;
  PERFORM pg_temp.vrai((v_r ->> 'total')::integer = 3, 'trois personnes signalees (tuteur, enfant, nom legitime)');
  PERFORM pg_temp.vrai('ce100000-0000-4000-8000-000000000011'::uuid = ANY (v_ids), 'le tuteur « Bah Bah » est liste');
  PERFORM pg_temp.vrai('ce100000-0000-4000-8000-000000000012'::uuid = ANY (v_ids), 'l''enfant « Amina Bah » est liste');
  PERFORM pg_temp.vrai('ce100000-0000-4000-8000-000000000013'::uuid = ANY (v_ids), 'le nom legitime « Mohamed Mohamed » est signale');
  PERFORM pg_temp.vrai(NOT 'ce100000-0000-4000-8000-000000000015'::uuid = ANY (v_ids),
    'un enseignant n''est pas liste : aucun geste ne le couvre, aucune ligne sans action');
  PERFORM pg_temp.vrai(NOT 'ce100000-0000-4000-8000-000000000014'::uuid = ANY (v_ids), 'un nom propre n''est pas liste');
  PERFORM pg_temp.vrai(NOT 'ce100000-0000-4000-8000-000000000016'::uuid = ANY (v_ids), 'un compte desactive n''est pas liste');
  PERFORM pg_temp.vrai(NOT 'ce100000-0000-4000-8000-000000000017'::uuid = ANY (v_ids), 'un compte supprime n''est pas liste');
  PERFORM pg_temp.vrai((SELECT (l -> 'motifs') = '["mot_repete_dans_nom"]'::jsonb FROM jsonb_array_elements(v_r -> 'lignes') l
                         WHERE l ->> 'id' = 'ce100000-0000-4000-8000-000000000011'), 'motif du tuteur');
  PERFORM pg_temp.vrai((SELECT (l ->> 'foyer') = 'ce1000ff-0000-4000-8000-000000000001' FROM jsonb_array_elements(v_r -> 'lignes') l
                         WHERE l ->> 'id' = 'ce100000-0000-4000-8000-000000000011'), 'le foyer est rendu');

  -- Pagination : pages de 3 puis de 1, toutes les personnes une fois, curseur nul a la fin.
  v_p1 := public.noms_a_verifier(NULL, 2);
  PERFORM pg_temp.vrai(jsonb_array_length(v_p1 -> 'lignes') = 2 AND v_p1 ->> 'suivant' IS NOT NULL
    AND (v_p1 ->> 'total')::integer = 3, 'page 1 : 2 lignes et un curseur');
  v_p2 := public.noms_a_verifier(v_p1 ->> 'suivant', 2);
  PERFORM pg_temp.vrai(jsonb_array_length(v_p2 -> 'lignes') = 1 AND v_p2 ->> 'suivant' IS NULL, 'page 2 : 1 ligne, pas de suite');
  SELECT array_agg((l ->> 'id')::uuid) INTO v_vus FROM (
    SELECT l FROM jsonb_array_elements(v_p1 -> 'lignes') l UNION ALL SELECT l FROM jsonb_array_elements(v_p2 -> 'lignes') l) s;
  PERFORM pg_temp.vrai(cardinality(v_vus) = 3 AND (SELECT count(DISTINCT x) FROM unnest(v_vus) x) = 3, 'aucune personne en double ni perdue');
  PERFORM pg_temp.vrai((public.noms_a_verifier(NULL, 1000) ->> 'taille')::integer = 100, 'la taille est bornee a 100');
  PERFORM pg_temp.refus_sql('SELECT public.noms_a_verifier(''pas-un-curseur'', 5)', '22023', 'un curseur illisible est refuse');
END $lecture$;
RESET ROLE;

-- 3. Rien n'a ete ecrit par la lecture : le nom legitime est intact.
DO $legitime$
BEGIN
  PERFORM pg_temp.vrai((SELECT first_name || ' ' || last_name FROM public.profiles WHERE id = 'ce100000-0000-4000-8000-000000000013')
    = 'Mohamed Mohamed Salah', 'le nom legitime est intact apres la lecture');
  PERFORM pg_temp.vrai((SELECT first_name || ' ' || last_name FROM public.profiles WHERE id = 'ce100000-0000-4000-8000-000000000011')
    = 'Mariama Bah Bah', 'le nom du tuteur n''est pas corrige seul');
END $legitime$;

-- ---------------------------------------------------------------------------
-- 4. Le geste existant
-- ---------------------------------------------------------------------------
SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
DO $geste$
DECLARE
  v_r jsonb;
  v_cle uuid := gen_random_uuid();
BEGIN
  v_r := public.corriger_identite('ce100000-0000-4000-8000-000000000011', NULL, 'Bah', NULL, NULL,
    'Le nom etait ecrit deux fois a l''inscription', v_cle);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean, 'le nom du tuteur est corrige par corriger_identite');
  PERFORM pg_temp.vrai((SELECT last_name FROM public.profiles WHERE id = 'ce100000-0000-4000-8000-000000000011') = 'Bah',
    'le nom est « Bah »');
  v_r := public.corriger_identite('ce100000-0000-4000-8000-000000000012', 'Amina', NULL, NULL, NULL, '', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'motif_requis', 'sans motif, la correction est refusee');
  v_r := public.corriger_identite('ce100000-0000-4000-8000-000000000012', 'Amina', NULL, NULL, NULL, 'Le nom etait dans le prenom', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean, 'le prenom de l''enfant est corrige');
  v_r := public.corriger_identite('ce100000-0000-4000-8000-000000000015', 'Omar', NULL, NULL, NULL, 'Test enseignant', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'etat_incompatible', 'un enseignant n''est pas corrigeable par ce geste');
  v_r := public.noms_a_verifier();
  PERFORM pg_temp.vrai((v_r ->> 'total')::integer = 1, 'apres correction, il ne reste que le nom legitime, signale et intact');
END $geste$;
RESET ROLE;
DO $trace$
BEGIN
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.corrections_comptes c
                                WHERE c.profile_id = 'ce100000-0000-4000-8000-000000000011' AND c.geste = 'corriger_identite'
                                  AND c.avant ->> 'nom' = 'Bah Bah' AND c.apres ->> 'nom' = 'Bah'),
    'l''ancien et le nouveau nom sont gardes');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal j
                                WHERE j.geste = 'corriger_identite' AND j.cible_id = 'ce100000-0000-4000-8000-000000000011'
                                  AND j.issue = 'fait' AND j.motif LIKE 'Le nom etait%'), 'le motif est journalise');
END $trace$;

-- ---------------------------------------------------------------------------
-- 5. Plus aucune correction automatique a la creation d'un enfant (regle N2)
-- ---------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT ('ce100000-0000-4000-8000-0000000001' || lpad(n::text, 2, '0'))::uuid, 'ge-noms-e' || n || '@example.test'
  FROM generate_series(1, 3) n;
-- Foyer 3 : tuteur « Test ». Un prenom qui finit par le nom du tuteur reste INTACT, et il est signale.
INSERT INTO public.profiles (id, role, household_id, first_name, last_name, account_status) VALUES
  ('ce100000-0000-4000-8000-000000000101', 'student', 'ce1000ff-0000-4000-8000-000000000003', 'Amina Test', 'Test', 'active'),
  ('ce100000-0000-4000-8000-000000000102', 'student', 'ce1000ff-0000-4000-8000-000000000003', 'Yusuf', 'Test', 'active'),
  ('ce100000-0000-4000-8000-000000000103', 'student', 'ce1000ff-0000-4000-8000-000000000003', 'Zoé TEST', 'Test', 'active');
DO $intact$
BEGIN
  PERFORM pg_temp.vrai((SELECT first_name FROM public.profiles WHERE id = 'ce100000-0000-4000-8000-000000000101') = 'Amina Test',
    'un prenom qui finit par le nom du tuteur reste intact');
  PERFORM pg_temp.vrai((SELECT first_name FROM public.profiles WHERE id = 'ce100000-0000-4000-8000-000000000103') = 'Zoé TEST',
    'sans casse ni accents : toujours intact');
  PERFORM pg_temp.vrai((SELECT first_name FROM public.profiles WHERE id = 'ce100000-0000-4000-8000-000000000102') = 'Yusuf',
    'un prenom propre est inchange');
  PERFORM pg_temp.vrai(private.nom_a_verifier('Amina Test', 'Test') = ARRAY['nom_dans_prenom'], 'et il est signale');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid = 'public.profiles'::regclass
                                    AND tgname = 'profiles_enfant_nom_double'),
    'aucun declencheur de correction sur les profils');
END $intact$;
SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
SELECT set_config('test.liste3', public.noms_a_verifier(NULL, 100)::text, true);
RESET ROLE;
DO $signale$
BEGIN
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(current_setting('test.liste3')::jsonb -> 'lignes') l
                                WHERE l ->> 'id' = 'ce100000-0000-4000-8000-000000000101'
                                  AND l -> 'motifs' ? 'nom_dans_prenom'), 'la liste signale « Amina Test »');
END $signale$;

-- ajouter_enfant_famille : le nom de l'enfant est obligatoire, jamais celui du titulaire (N1).
SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
DO $ajout$
DECLARE
  v_r jsonb;
  v_annee integer := extract(year FROM now())::integer;
BEGIN
  v_r := public.ajouter_enfant_famille('ce1000ff-0000-4000-8000-000000000003', 'Zed', NULL, 'male', v_annee - 8, NULL,
    'Sans nom', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'nom_enfant_requis', 'sans nom : nom_enfant_requis');
  v_r := public.ajouter_enfant_famille('ce1000ff-0000-4000-8000-000000000003', 'Zed', '   ', 'male', v_annee - 8, NULL,
    'Nom vide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'nom_enfant_requis', 'nom vide : nom_enfant_requis');
  v_r := public.ajouter_enfant_famille('ce1000ff-0000-4000-8000-000000000003', 'Zed', 'Ndiaye', 'male', v_annee - 8, NULL,
    'Un proche', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean, 'avec un nom : l''enfant est ajoute');
  PERFORM pg_temp.set_nom_ajoute((v_r -> 'donnees' ->> 'eleve'));
END $ajout$;
RESET ROLE;
DO $nom_ajoute$
BEGIN
  PERFORM pg_temp.vrai((SELECT last_name FROM public.profiles WHERE id = current_setting('test.ajoute')::uuid) = 'Ndiaye',
    'l''enfant ajoute porte le nom donne, pas celui du titulaire (« Test »)');
END $nom_ajoute$;

-- ---------------------------------------------------------------------------
-- 6. Le nom et le lien de chaque enfant, demandes a la famille (jamais supposes)
-- ---------------------------------------------------------------------------
INSERT INTO auth.users (id, email, created_at) VALUES
  ('ce100000-0000-4000-8000-000000000201', 'ge-noms-famille@example.test', now()),
  ('ce100000-0000-4000-8000-000000000202', 'ge-noms-lien@example.test', now());

-- La famille : un enfant au meme nom, une nièce a un autre nom, un enfant d'une demande ancienne (ni nom ni lien).
SELECT set_config('request.jwt.claims', '{}', true);
SELECT set_config('test.jwt', '{}', true);
SELECT set_config('request.jwt.claim.sub', 'ce100000-0000-4000-8000-000000000201', true);
SELECT set_config('test.uid', 'ce100000-0000-4000-8000-000000000201', true);
SET LOCAL ROLE authenticated;
SELECT public.inscrire_titulaire('famille', 'Fatou', 'Sow', 'female', 'Europe/Paris', false,
  '[{"prenom": "Amina", "nom": "Sow", "lien_titulaire": "parent", "age": 9, "genre": "female",
     "niveau": "lecture_lente", "objectif": "devenir_fluide", "moments": ["soir"], "langue": "francais"},
    {"prenom": "Binta", "nom": "Diop", "lien_titulaire": "oncle_tante", "age": 11, "genre": "female",
     "niveau": "lettres_avec_aide", "objectif": "indecis", "moments": ["matin"], "langue": "francais"},
    {"prenom": "Cheikh", "age": 12, "genre": "male", "niveau": "lettres_avec_aide",
     "objectif": "indecis", "moments": ["matin"], "langue": "francais"},
    {"prenom": "Idrissa", "nom": "Ba", "lien_titulaire": "autre", "lien_precision": "Fils d''une voisine",
     "age": 8, "genre": "male", "niveau": "lettres_avec_aide", "objectif": "indecis", "moments": ["matin"],
     "langue": "francais"}]'::jsonb);
RESET ROLE;

DO $enregistre$
BEGIN
  PERFORM pg_temp.vrai((SELECT a.nom FROM public.candidature_apprenants a JOIN public.candidatures c ON c.id = a.candidature_id
                         WHERE c.profile_id = 'ce100000-0000-4000-8000-000000000201' AND a.prenom = 'Binta') = 'Diop',
    'le nom donne pour l''enfant est enregistre');
  PERFORM pg_temp.vrai((SELECT a.lien_titulaire FROM public.candidature_apprenants a JOIN public.candidatures c ON c.id = a.candidature_id
                         WHERE c.profile_id = 'ce100000-0000-4000-8000-000000000201' AND a.prenom = 'Binta') = 'oncle_tante',
    'le lien est enregistre');
  PERFORM pg_temp.vrai((SELECT a.lien_titulaire_precision FROM public.candidature_apprenants a JOIN public.candidatures c ON c.id = a.candidature_id
                         WHERE c.profile_id = 'ce100000-0000-4000-8000-000000000201' AND a.prenom = 'Idrissa') = 'Fils d''une voisine',
    'le lien « autre » garde sa precision');
  PERFORM pg_temp.vrai((SELECT a.nom IS NULL AND a.lien_titulaire IS NULL FROM public.candidature_apprenants a JOIN public.candidatures c ON c.id = a.candidature_id
                         WHERE c.profile_id = 'ce100000-0000-4000-8000-000000000201' AND a.prenom = 'Cheikh'),
    'une demande sans nom ni lien reste sans nom ni lien : rien n''est suppose');
END $enregistre$;

-- Un lien « autre » sans precision, un lien inconnu et un nom illisible sont refuses (rien n'est cree).
SELECT set_config('request.jwt.claim.sub', 'ce100000-0000-4000-8000-000000000202', true);
SELECT set_config('test.uid', 'ce100000-0000-4000-8000-000000000202', true);
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus_sql($$SELECT public.inscrire_titulaire('famille', 'Awa', 'Ly', 'female', 'Europe/Paris', false,
  '[{"prenom": "Omar", "nom": "Ly", "lien_titulaire": "autre", "age": 9, "genre": "male", "niveau": "lettres_avec_aide",
     "objectif": "indecis", "moments": ["soir"], "langue": "francais"}]'::jsonb)$$, '22023', 'un lien « autre » sans precision est refuse');
SELECT pg_temp.refus_sql($$SELECT public.inscrire_titulaire('famille', 'Awa', 'Ly', 'female', 'Europe/Paris', false,
  '[{"prenom": "Omar", "nom": "Ly", "lien_titulaire": "cousin_eloigne", "age": 9, "genre": "male", "niveau": "lettres_avec_aide",
     "objectif": "indecis", "moments": ["soir"], "langue": "francais"}]'::jsonb)$$, '22023', 'un lien inconnu est refuse');
SELECT pg_temp.refus_sql($$SELECT public.inscrire_titulaire('famille', 'Awa', 'Ly', 'female', 'Europe/Paris', false,
  '[{"prenom": "Omar", "nom": "L1", "lien_titulaire": "parent", "age": 9, "genre": "male", "niveau": "lettres_avec_aide",
     "objectif": "indecis", "moments": ["soir"], "langue": "francais"}]'::jsonb)$$, '22023', 'un nom avec un chiffre est refuse');
RESET ROLE;
DO $rien$
BEGIN
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = 'ce100000-0000-4000-8000-000000000202'),
    'un refus ne cree aucun profil');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'candidature_apprenants_lien_autre_precise'
                                     AND NOT convalidated), 'les contraintes sont valides');
END $rien$;
-- La contrainte de la table refuse aussi un lien « autre » ecrit sans precision, hors de la fonction.
SELECT pg_temp.refus_sql($$UPDATE public.candidature_apprenants SET lien_titulaire = 'autre', lien_titulaire_precision = NULL
  WHERE prenom = 'Binta'$$, '23514', 'la table refuse un lien « autre » sans precision');

-- La direction accepte la demande : les profils des enfants portent LEUR nom.
SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000001', 'admin');
DO $accepter$
DECLARE
  v_c public.candidatures;
  v_r jsonb;
BEGIN
  SELECT c.* INTO v_c FROM public.candidatures c WHERE c.profile_id = 'ce100000-0000-4000-8000-000000000201';
  v_r := public.accepter_admission(v_c.id, v_c.version, 'ge-noms-accepter-1');
  PERFORM pg_temp.vrai(v_r ? 'candidature', 'la demande est acceptee');
END $accepter$;
DO $profils$
DECLARE
  v_t uuid := 'ce100000-0000-4000-8000-000000000201';
BEGIN
  PERFORM pg_temp.vrai((SELECT p.last_name FROM public.profiles p JOIN public.candidature_apprenants a ON a.profil_eleve_id = p.id
                          WHERE a.prenom = 'Amina' AND p.household_id = (SELECT household_id FROM public.profiles WHERE id = v_t)) = 'Sow',
    'un enfant au meme nom : le nom donne');
  PERFORM pg_temp.vrai((SELECT p.last_name FROM public.profiles p JOIN public.candidature_apprenants a ON a.profil_eleve_id = p.id
                          WHERE a.prenom = 'Binta' AND p.household_id = (SELECT household_id FROM public.profiles WHERE id = v_t)) = 'Diop',
    'une niece a un autre nom : son nom, pas celui du titulaire');
  PERFORM pg_temp.vrai((SELECT p.last_name FROM public.profiles p JOIN public.candidature_apprenants a ON a.profil_eleve_id = p.id
                          WHERE a.prenom = 'Cheikh' AND p.household_id = (SELECT household_id FROM public.profiles WHERE id = v_t)) = 'Sow',
    'une demande ancienne : le profil est cree comme avant, avec le nom du titulaire');
END $profils$;

-- nom_suppose : seulement l'enfant de la demande ancienne. Les lectures sont faites en tant que direction, puis
-- relues apres le retour au role du test (les tables de la demande ne se lisent pas en tant que direction).
SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000001', 'admin');
SELECT set_config('test.cheikh', (SELECT a.profil_eleve_id::text FROM public.candidature_apprenants a WHERE a.prenom = 'Cheikh'), true);
SELECT set_config('test.binta', (SELECT a.profil_eleve_id::text FROM public.candidature_apprenants a WHERE a.prenom = 'Binta'), true);
SELECT set_config('test.foyer', (SELECT p.household_id::text FROM public.profiles p WHERE p.id = current_setting('test.binta')::uuid), true);
SET LOCAL ROLE authenticated;
SELECT set_config('test.liste', public.noms_a_verifier(NULL, 100)::text, true);
SELECT set_config('test.famille', public.lire_famille(current_setting('test.foyer')::uuid)::text, true);
SELECT set_config('test.dossier', public.dossier_eleve(current_setting('test.binta')::uuid)::text, true);
RESET ROLE;
DO $suppose$
DECLARE
  v_r jsonb := current_setting('test.liste')::jsonb;
  v_f jsonb := current_setting('test.famille')::jsonb;
  v_d jsonb := current_setting('test.dossier')::jsonb;
  v_cheikh text := current_setting('test.cheikh');
  v_binta text := current_setting('test.binta');
BEGIN
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(v_r -> 'lignes') l
                                WHERE l ->> 'id' = v_cheikh AND l -> 'motifs' ? 'nom_suppose'),
    'l''enfant d''une demande ancienne est signale « nom_suppose »');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v_r -> 'lignes') l
                                    JOIN public.candidature_apprenants a ON a.profil_eleve_id = (l ->> 'id')::uuid
                                   WHERE a.prenom IN ('Amina', 'Binta', 'Idrissa')),
    'les enfants dont la famille a donne le nom ne sont pas signales');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v_r -> 'lignes') l
                                    WHERE l ->> 'id' IN ('ce100000-0000-4000-8000-000000000014',
                                                         'ce100000-0000-4000-8000-000000000013')
                                      AND l -> 'motifs' ? 'nom_suppose'),
    'un eleve sans ligne de demande n''est pas signale « nom_suppose »');
  PERFORM pg_temp.vrai((SELECT e -> 'lien' ->> 'lien' FROM jsonb_array_elements(v_f -> 'enfants') e
                         WHERE e ->> 'id' = v_binta) = 'oncle_tante', 'lire_famille rend le lien de l''enfant');
  PERFORM pg_temp.vrai(NOT (SELECT (e -> 'lien' ->> 'nomConfirme')::boolean FROM jsonb_array_elements(v_f -> 'enfants') e
                             WHERE e ->> 'id' = v_cheikh), 'lire_famille dit que le nom de la demande ancienne n''est pas confirme');
  PERFORM pg_temp.vrai(v_d -> 'lien' ->> 'lien' = 'oncle_tante', 'dossier_eleve rend le lien');
END $suppose$;

-- mes_apprenants_demande, lu par la titulaire : le nom de chaque enfant et le lien.
SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000201', 'guardian');
SET LOCAL ROLE authenticated;
SELECT set_config('test.mes', public.mes_apprenants_demande()::text, true);
SELECT pg_temp.refus_sql('SELECT public.corriger_nom(''ce100000-0000-4000-8000-000000000014'', ''Sara'', ''Test'', ''Un motif'', gen_random_uuid())',
  '42501', 'un tuteur ne confirme pas un nom');
RESET ROLE;
DO $mes$
DECLARE
  v_m jsonb := current_setting('test.mes')::jsonb;
BEGIN
  PERFORM pg_temp.vrai((SELECT e ->> 'nom' FROM jsonb_array_elements(v_m) e WHERE e ->> 'prenom' = 'Binta') = 'Diop',
    'mes_apprenants_demande rend le nom de l''enfant');
  PERFORM pg_temp.vrai((SELECT e ->> 'nom_famille' FROM jsonb_array_elements(v_m) e WHERE e ->> 'prenom' = 'Binta') = 'Diop',
    'le nom de famille de la reprise est celui de l''enfant, pas celui du titulaire');
  PERFORM pg_temp.vrai((SELECT e ->> 'lien_titulaire' FROM jsonb_array_elements(v_m) e WHERE e ->> 'prenom' = 'Binta') = 'oncle_tante',
    'mes_apprenants_demande rend le lien');
  PERFORM pg_temp.vrai((SELECT e ->> 'nom' FROM jsonb_array_elements(v_m) e WHERE e ->> 'prenom' = 'Cheikh') IS NULL
    AND (SELECT e ->> 'nom_famille' FROM jsonb_array_elements(v_m) e WHERE e ->> 'prenom' = 'Cheikh') = 'Sow',
    'une demande ancienne : nom vide, nom du titulaire pour la reprise');
END $mes$;

-- Le geste : confirmer, puis corriger, toujours avec un motif.
SELECT pg_temp.moi('ce100000-0000-4000-8000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
DO $confirmer$
DECLARE
  v_cheikh uuid;
  v_r jsonb;
  v_cle uuid := gen_random_uuid();
  v_binta uuid;
BEGIN
  v_cheikh := current_setting('test.cheikh')::uuid;
  v_binta := current_setting('test.binta')::uuid;
  v_r := public.corriger_nom(v_cheikh, 'Cheikh', 'Sow', '', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'motif_requis', 'sans motif, le geste est refuse');
  v_r := public.corriger_nom(v_cheikh, 'Cheikh', 'Sow', 'La famille confirme le nom Sow', v_cle);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r -> 'donnees' ->> 'confirme')::boolean, 'le nom est confirme');
  PERFORM pg_temp.vrai((public.corriger_nom(v_cheikh, 'Cheikh', 'Sow', 'La famille confirme le nom Sow', v_cle) ->> 'rejoue')::boolean,
    'meme cle : la reponse est rejouee');
  v_r := public.corriger_nom(v_cheikh, 'Cheikh', 'Sow', 'Encore', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'rien_a_changer', 'un nom deja confirme : rien a changer');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.noms_a_verifier(NULL, 100) -> 'lignes') l
                                    WHERE l ->> 'id' = v_cheikh::text), 'l''enfant confirme n''est plus signale');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.noms_a_verifier(NULL, 100) -> 'lignes') l
                                    WHERE l ->> 'id' = v_binta::text), 'l''enfant corrige n''est plus signale');
  -- Une correction : corriger_identite agit, le nom de la demande suit.
  v_r := public.corriger_nom(v_binta, 'Binta', 'Diop Ndiaye', 'Le nom complet de la famille', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND NOT (v_r -> 'donnees' ->> 'confirme')::boolean, 'le nom est corrige');
  v_r := public.corriger_nom('ce100000-0000-4000-8000-000000000015', 'Omar', 'Sy', 'Test enseignant', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'etat_incompatible', 'un enseignant n''est pas corrigeable');
END $confirmer$;
RESET ROLE;
DO $journal$
BEGIN
  PERFORM pg_temp.vrai((SELECT last_name FROM public.profiles WHERE id = current_setting('test.cheikh')::uuid) = 'Sow', 'confirmer ne change pas le nom');
  PERFORM pg_temp.vrai((SELECT last_name FROM public.profiles WHERE id = current_setting('test.binta')::uuid) = 'Diop Ndiaye', 'le profil porte le nouveau nom');
  PERFORM pg_temp.vrai((SELECT nom FROM public.candidature_apprenants WHERE prenom = 'Cheikh') = 'Sow', 'le nom de la demande est confirme');
  PERFORM pg_temp.vrai((SELECT nom FROM public.candidature_apprenants WHERE prenom = 'Binta') = 'Diop', 'la demande garde ce que la famille a ecrit');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'corriger_nom' AND j.issue = 'fait'
                                AND j.details -> 'avant' ->> 'nom' = 'Sow' AND j.details -> 'apres' ->> 'nom' = 'Sow'
                                AND j.motif LIKE 'La famille confirme%'), 'la confirmation est journalisee avec le motif');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'corriger_nom' AND j.issue = 'fait'
                                AND j.details -> 'avant' ->> 'nom' = 'Diop' AND j.details -> 'apres' ->> 'nom' = 'Diop Ndiaye'),
    'la correction est journalisee avec l''ancien et le nouveau nom');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.gestes_catalogue WHERE nom = 'corriger_nom' AND capacite = 'comptes.corriger'),
    'le geste est au catalogue');
  PERFORM pg_temp.vrai(has_function_privilege('authenticated', 'public.corriger_nom(uuid,text,text,text,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.corriger_nom(uuid,text,text,text,uuid)', 'EXECUTE'), 'droits de corriger_nom');
END $journal$;

ROLLBACK;
