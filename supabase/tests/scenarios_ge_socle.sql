-- Scenarios d'acceptation SQL de GE-SOCLE (20261210115000_ge_socle.sql), CONTRAT-V1 1.2 a 1.10.
-- Se rejoue sur un Postgres nu, apres stub_auth.sql et TOUTES les migrations. Tout se passe dans une transaction
-- annulee a la fin : aucune ligne ne reste. Chaque scenario echoue bruyamment.
-- Aucun nom reel : personnes fictives.

BEGIN;

-- Fixtures : une direction, un collaborateur, un enseignant, une famille (tuteur, enfant, adulte autonome) -------
INSERT INTO auth.users (id, email) VALUES
  ('9e000000-0000-0000-0000-000000000001', 'ge-admin@example.test'),
  ('9e000000-0000-0000-0000-000000000002', 'ge-associe@example.test'),
  ('9e000000-0000-0000-0000-000000000003', 'ge-prof@example.test'),
  ('9e000000-0000-0000-0000-000000000004', 'ge-tuteur@example.test'),
  ('9e000000-0000-0000-0000-000000000005', 'ge-enfant@example.test'),
  ('9e000000-0000-0000-0000-000000000006', 'ge-associe2@example.test'),
  ('9e000000-0000-0000-0000-000000000007', 'ge-prof2@example.test');
INSERT INTO public.households (id, timezone) VALUES
  ('9effffff-0000-0000-0000-00000000000a', 'Europe/Paris'),
  ('9effffff-0000-0000-0000-00000000000b', 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  ('9e000000-0000-0000-0000-000000000001', 'GE-ADMIN-000001', 'admin', '9effffff-0000-0000-0000-00000000000b', 'Nadia', 'Cherif', 'active', 'female'),
  ('9e000000-0000-0000-0000-000000000002', 'GE-ASSOC-000001', 'associe', '9effffff-0000-0000-0000-00000000000b', 'Karim', 'Benali', 'active', 'male'),
  ('9e000000-0000-0000-0000-000000000003', 'GE-TEACH-000001', 'accountant', '9effffff-0000-0000-0000-00000000000b', 'Omar', 'Sow', 'active', 'male'),
  ('9e000000-0000-0000-0000-000000000007', 'GE-TEACH-000002', 'teacher', '9effffff-0000-0000-0000-00000000000b', 'Ines', 'Diallo', 'disabled', 'female'),
  ('9e000000-0000-0000-0000-000000000004', 'GE-GUARD-000001', 'guardian', '9effffff-0000-0000-0000-00000000000a', 'Aminata', 'Sarr', 'active', 'female'),
  ('9e000000-0000-0000-0000-000000000005', 'GE-STUD-000001', 'student', '9effffff-0000-0000-0000-00000000000a', 'Yacine', 'Sarr', 'active', NULL),
  ('9e000000-0000-0000-0000-000000000006', 'GE-ASSOC-000002', 'associe', '9effffff-0000-0000-0000-00000000000b', 'Lina', 'Haddad', 'disabled', 'female');
UPDATE public.households SET primary_guardian_id = '9e000000-0000-0000-0000-000000000004'
 WHERE id = '9effffff-0000-0000-0000-00000000000a';
INSERT INTO public.student_profiles (profile_id, student_type) VALUES
  ('9e000000-0000-0000-0000-000000000005', 'minor');

-- Un geste d'essai, pour exercer les helpers (aucun geste reel n'existe dans le socle).
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('essai_agir', 'classes.placer', 'classes', 'Geste d''essai ouvert a un agent', '[]'::jsonb, false, 'agir', 'ESSAI'),
  ('essai_jamais', 'classes.placer', 'classes', 'Geste d''essai ferme a un agent', '[]'::jsonb, false, 'jamais', 'ESSAI'),
  ('essai_argent', 'argent.encaisser', 'argent', 'Geste d''essai d''argent', '[]'::jsonb, false, 'jamais', 'ESSAI');

-- Se faire passer pour une personne (ou pour personne).
CREATE FUNCTION pg_temp.moi(p_id uuid, p_role text) RETURNS void LANGUAGE sql AS $$
  SELECT set_config('test.uid', coalesce(p_id::text, ''), true),
         set_config('test.jwt', CASE WHEN p_id IS NULL THEN jsonb_build_object('role', p_role)::text
           ELSE jsonb_build_object('sub', p_id::text, 'role', 'authenticated',
                  'app_metadata', jsonb_build_object('role', p_role))::text END, true);
$$;
CREATE FUNCTION pg_temp.admin() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9e000000-0000-0000-0000-000000000001', 'admin') $$;
CREATE FUNCTION pg_temp.associe() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9e000000-0000-0000-0000-000000000002', 'associe') $$;
CREATE FUNCTION pg_temp.prof() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9e000000-0000-0000-0000-000000000003', 'accountant') $$;
CREATE FUNCTION pg_temp.tuteur() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9e000000-0000-0000-0000-000000000004', 'guardian') $$;

-- 1. Le catalogue : 42 capacites, 4 non delegables, le reglage de mixite est faux ---------------------------------
DO $s1$
BEGIN
  IF (SELECT count(*) FROM private.capacites_catalogue) <> 43 THEN RAISE EXCEPTION 'S1 : 43 capacites attendues'; END IF;
  IF (SELECT array_agg(code ORDER BY code) FROM private.capacites_catalogue WHERE NOT delegable)
     IS DISTINCT FROM ARRAY['equipe.capacites', 'equipe.notifications', 'messages.lire_litige', 'reglages.mixite_enfants'] THEN
    RAISE EXCEPTION 'S1 : les quatre capacites non delegables sont fausses';
  END IF;
  IF (SELECT count(*) FROM private.capacites_catalogue WHERE defaut_collaborateur) <> 15 THEN
    RAISE EXCEPTION 'S1 : 15 valeurs par defaut attendues';
  END IF;
  -- MIX-ACTIVER (20261210207400, 03/12/2026) : le reglage est allume apres toutes les migrations.
  IF NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'classes.mixite_enfants' AND value = 'true'::jsonb) THEN
    RAISE EXCEPTION 'S1 : classes.mixite_enfants doit etre vrai (MIX-ACTIVER)';
  END IF;
  RAISE NOTICE 'S1 ok : catalogue';
END
$s1$;

-- 2. Le super administrateur a tout ---------------------------------------------------------------------------
SELECT pg_temp.admin();
DO $s2$
DECLARE
  v jsonb;
BEGIN
  v := public.mes_capacites();
  IF NOT (v ->> 'superAdministrateur')::boolean OR v ->> 'role' <> 'admin' THEN RAISE EXCEPTION 'S2 : admin pas super administrateur'; END IF;
  IF jsonb_array_length(v -> 'capacites') <> 43 THEN RAISE EXCEPTION 'S2 : l''admin doit avoir les 43 capacites (%)', v; END IF;
  IF NOT private.a_capacite('equipe.capacites') OR NOT private.a_capacite('argent.rembourser') THEN RAISE EXCEPTION 'S2 : a_capacite faux pour l''admin'; END IF;
  IF private.a_capacite('capacite.inconnue') OR private.a_capacite(NULL) THEN RAISE EXCEPTION 'S2 : capacite inconnue ou NULL doit valoir faux'; END IF;
  RAISE NOTICE 'S2 ok : super administrateur';
END
$s2$;

-- 3. Un collaborateur a les valeurs par defaut, puis accorder et retirer changent a_capacite -------------------------
SELECT pg_temp.associe();
DO $s3a$
DECLARE
  v jsonb;
BEGIN
  v := public.mes_capacites();
  IF (v ->> 'superAdministrateur')::boolean OR jsonb_array_length(v -> 'capacites') <> 15 THEN RAISE EXCEPTION 'S3 : 15 capacites par defaut attendues (%)', v; END IF;
  IF NOT private.a_capacite('inscriptions.voir') OR NOT private.a_capacite('classes.placer') THEN RAISE EXCEPTION 'S3 : defaut manquant'; END IF;
  IF private.a_capacite('argent.encaisser') OR private.a_capacite('equipe.capacites') OR private.a_capacite('comptes.corriger') THEN
    RAISE EXCEPTION 'S3 : un collaborateur ne doit pas avoir ces capacites par defaut';
  END IF;
END
$s3a$;
-- Accorder.
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
VALUES ('9e000000-0000-0000-0000-000000000002', 'argent.encaisser', 'accordee', '9e000000-0000-0000-0000-000000000001', 'essai', gen_random_uuid());
-- Retirer une valeur par defaut.
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
VALUES ('9e000000-0000-0000-0000-000000000002', 'inscriptions.voir', 'retiree', '9e000000-0000-0000-0000-000000000001', 'essai', gen_random_uuid());
-- Une capacite non delegable accordee reste fausse.
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
VALUES ('9e000000-0000-0000-0000-000000000002', 'equipe.capacites', 'accordee', '9e000000-0000-0000-0000-000000000001', 'essai', gen_random_uuid());
DO $s3b$
BEGIN
  IF NOT private.a_capacite('argent.encaisser') THEN RAISE EXCEPTION 'S3 : accorder n''a pas change a_capacite'; END IF;
  IF private.a_capacite('inscriptions.voir') THEN RAISE EXCEPTION 'S3 : retirer n''a pas change a_capacite'; END IF;
  IF private.a_capacite('equipe.capacites') THEN RAISE EXCEPTION 'S3 : une capacite non delegable ne se donne pas'; END IF;
  IF jsonb_array_length(public.mes_capacites() -> 'capacites') <> 15 THEN RAISE EXCEPTION 'S3 : 15 attendues apres un ajout et un retrait'; END IF;
END
$s3b$;
-- Retirer ce qu'on avait accorde : l'ancienne ligne est close, la nouvelle remplace.
UPDATE private.capacites_accordees SET close_le = clock_timestamp()
 WHERE profile_id = '9e000000-0000-0000-0000-000000000002' AND capacite = 'argent.encaisser' AND close_le IS NULL;
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
VALUES ('9e000000-0000-0000-0000-000000000002', 'argent.encaisser', 'retiree', '9e000000-0000-0000-0000-000000000001', 'essai', gen_random_uuid());
DO $s3c$
BEGIN
  IF private.a_capacite('argent.encaisser') THEN RAISE EXCEPTION 'S3 : retirer apres accorder n''a pas change a_capacite'; END IF;
  -- Une seule ligne active par (personne, capacite).
  BEGIN
    INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
    VALUES ('9e000000-0000-0000-0000-000000000002', 'argent.encaisser', 'accordee', '9e000000-0000-0000-0000-000000000001', 'essai', gen_random_uuid());
    RAISE EXCEPTION 'S3 : deux lignes actives acceptees';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;
  -- Un motif trop court est refuse par la table.
  BEGIN
    INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
    VALUES ('9e000000-0000-0000-0000-000000000002', 'classes.gerer', 'accordee', '9e000000-0000-0000-0000-000000000001', 'x', gen_random_uuid());
    RAISE EXCEPTION 'S3 : motif trop court accepte par la table';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
  RAISE NOTICE 'S3 ok : valeurs par defaut, accorder, retirer';
END
$s3c$;

-- Un comptable (ou un enseignant) n'a rien par defaut, seulement ce qu'on lui accorde ; un compte desactive n'a rien.
SELECT pg_temp.prof();
DO $s3d$
BEGIN
  IF private.a_capacite('classes.voir') OR jsonb_array_length(public.mes_capacites() -> 'capacites') <> 0 THEN
    RAISE EXCEPTION 'S3 : un comptable n''a aucune capacite par defaut';
  END IF;
END
$s3d$;
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
VALUES ('9e000000-0000-0000-0000-000000000003', 'classes.voir', 'accordee', '9e000000-0000-0000-0000-000000000001', 'essai', gen_random_uuid());
DO $s3e$
BEGIN
  IF NOT private.a_capacite('classes.voir') OR private.a_capacite('classes.placer') THEN RAISE EXCEPTION 'S3 : une capacite accordee a un comptable'; END IF;
END
$s3e$;
SELECT pg_temp.moi('9e000000-0000-0000-0000-000000000006', 'associe');
DO $s3f$
BEGIN
  IF private.a_capacite('inscriptions.voir') OR jsonb_array_length(public.mes_capacites() -> 'capacites') <> 0 THEN
    RAISE EXCEPTION 'S3 : un compte desactive n''a aucune capacite';
  END IF;
END
$s3f$;

-- 4. exiger_capacite leve 42501 ---------------------------------------------------------------------------------
SELECT pg_temp.associe();
DO $s4$
DECLARE
  v uuid;
BEGIN
  v := private.exiger_capacite('classes.placer');
  IF v <> '9e000000-0000-0000-0000-000000000002' THEN RAISE EXCEPTION 'S4 : mauvais acteur'; END IF;
  BEGIN
    PERFORM private.exiger_capacite('comptes.corriger');
    RAISE EXCEPTION 'S4 : exiger_capacite aurait du lever';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  -- Un tuteur n'est pas de l'equipe : meme une capacite par defaut est refusee.
  PERFORM pg_temp.tuteur();
  BEGIN
    PERFORM private.exiger_capacite('inscriptions.voir');
    RAISE EXCEPTION 'S4 : un tuteur ne doit pas passer';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  -- Personne du tout.
  PERFORM pg_temp.moi(NULL, 'authenticated');
  BEGIN
    PERFORM private.exiger_capacite('inscriptions.voir');
    RAISE EXCEPTION 'S4 : personne ne doit pas passer';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'S4 ok : exiger_capacite leve 42501';
END
$s4$;

-- 5. mes_capacites pour un tuteur : capacites [] et aucune exception ----------------------------------------------
SELECT pg_temp.tuteur();
DO $s5$
DECLARE
  v jsonb := public.mes_capacites();
BEGIN
  IF v -> 'capacites' <> '[]'::jsonb OR (v ->> 'superAdministrateur')::boolean THEN RAISE EXCEPTION 'S5 : un tuteur doit recevoir capacites [] (%)', v; END IF;
  IF public.catalogue_gestes() <> '[]'::jsonb THEN RAISE EXCEPTION 'S5 : un tuteur ne voit aucun geste'; END IF;
  PERFORM pg_temp.moi(NULL, 'authenticated');
  IF public.mes_capacites() -> 'capacites' <> '[]'::jsonb THEN RAISE EXCEPTION 'S5 : sans personne, capacites []'; END IF;
  RAISE NOTICE 'S5 ok : mes_capacites d''un tuteur';
END
$s5$;

-- 6. Le catalogue des gestes : filtre par capacite -------------------------------------------------------------------
SELECT pg_temp.associe();
DO $s6$
DECLARE
  v jsonb;
BEGIN
  v := public.catalogue_gestes();
  IF (SELECT count(*) FROM jsonb_array_elements(v) e WHERE e ->> 'nom' IN ('essai_agir', 'essai_jamais')) <> 2
     OR EXISTS (SELECT 1 FROM jsonb_array_elements(v) e WHERE e ->> 'nom' = 'essai_argent') THEN
    RAISE EXCEPTION 'S6 : le collaborateur voit les gestes de ses capacites seulement (%)', v;
  END IF;
  PERFORM pg_temp.admin();
  IF jsonb_array_length(public.catalogue_gestes()) < 3 THEN RAISE EXCEPTION 'S6 : l''admin voit tout'; END IF;
  RAISE NOTICE 'S6 ok : catalogue_gestes';
END
$s6$;

-- 7. Idempotence, motif, journal --------------------------------------------------------------------------------------
SELECT pg_temp.admin();
DO $s7$
DECLARE
  k1 uuid := '9e0000c0-0000-0000-0000-000000000001';
  k2 uuid := '9e0000c0-0000-0000-0000-000000000002';
  v_o jsonb;
  v_r jsonb;
  v_r2 jsonb;
  v_params jsonb := jsonb_build_object('eleve', '9e000000-0000-0000-0000-000000000005');
  v_n integer;
  v_audit integer;
BEGIN
  -- Cle nulle : 22023.
  BEGIN
    PERFORM private.ge_ouvrir('essai_agir', NULL, v_params, 'un motif');
    RAISE EXCEPTION 'S7 : cle nulle acceptee';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  -- Geste inconnu : exception.
  BEGIN
    PERFORM private.ge_ouvrir('geste_qui_n_existe_pas', k1, v_params, 'un motif');
    RAISE EXCEPTION 'S7 : geste inconnu accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  -- Motif trop court ou absent : refus uniforme, rien d'enregistre.
  v_o := private.ge_ouvrir('essai_agir', k1, v_params, 'ab');
  IF NOT v_o ? 'refus' OR v_o -> 'refus' ->> 'code' <> 'motif_requis' OR (v_o -> 'refus' ->> 'ok')::boolean
     OR v_o -> 'refus' ->> 'message' <> 'ge.codes.motif_requis' THEN RAISE EXCEPTION 'S7 : motif court non refuse (%)', v_o; END IF;
  v_o := private.ge_ouvrir('essai_agir', k1, v_params, NULL);
  IF NOT v_o ? 'refus' THEN RAISE EXCEPTION 'S7 : motif absent non refuse'; END IF;
  v_o := private.ge_ouvrir('essai_agir', k1, v_params, repeat('x', 501));
  IF NOT v_o ? 'refus' THEN RAISE EXCEPTION 'S7 : motif de 501 signes non refuse'; END IF;
  -- Motif facultatif accepte absent.
  v_o := private.ge_ouvrir('essai_agir', k2, v_params, NULL, false);
  IF NOT v_o ? 'acteur' THEN RAISE EXCEPTION 'S7 : motif facultatif refuse (%)', v_o; END IF;

  -- Premier appel : le geste continue, puis conclut.
  v_o := private.ge_ouvrir('essai_agir', k1, v_params, 'un motif');
  IF NOT v_o ? 'acteur' OR (v_o ->> 'acteur')::uuid <> '9e000000-0000-0000-0000-000000000001' OR (v_o ->> 'par_agent')::boolean THEN
    RAISE EXCEPTION 'S7 : ouverture inattendue (%)', v_o;
  END IF;
  v_r := private.ge_conclure('essai_agir', k1, v_o, 'fait', jsonb_build_object('par', 'x'), jsonb_build_object('n', 1),
                             'eleve', '9e000000-0000-0000-0000-000000000005', '9effffff-0000-0000-0000-00000000000a', 'un motif');
  IF NOT (v_r ->> 'ok')::boolean OR v_r ->> 'code' <> 'fait' OR v_r ->> 'message' <> 'ge.codes.fait' OR (v_r ->> 'rejoue')::boolean
     OR v_r -> 'donnees' ->> 'n' <> '1' OR v_r -> 'params' ->> 'par' <> 'x' THEN RAISE EXCEPTION 'S7 : reponse du geste fausse (%)', v_r; END IF;

  -- Meme cle, memes parametres : la reponse est rejouee, rien n'est refait.
  v_o := private.ge_ouvrir('essai_agir', k1, v_params, 'un motif');
  IF NOT v_o ? 'rejoue' OR NOT (v_o -> 'rejoue' ->> 'rejoue')::boolean OR v_o -> 'rejoue' ->> 'code' <> 'fait'
     OR v_o -> 'rejoue' -> 'donnees' ->> 'n' <> '1' THEN RAISE EXCEPTION 'S7 : la reponse n''est pas rejouee (%)', v_o; END IF;
  -- Meme cle, autres parametres : refus.
  v_o := private.ge_ouvrir('essai_agir', k1, jsonb_build_object('eleve', gen_random_uuid()), 'un motif');
  IF NOT v_o ? 'refus' OR v_o -> 'refus' ->> 'code' <> 'cle_deja_utilisee' THEN RAISE EXCEPTION 'S7 : autres parametres non refuses (%)', v_o; END IF;
  -- Meme cle, autre geste : refus.
  v_o := private.ge_ouvrir('essai_jamais', k1, v_params, 'un motif');
  IF NOT v_o ? 'refus' OR v_o -> 'refus' ->> 'code' <> 'cle_deja_utilisee' THEN RAISE EXCEPTION 'S7 : autre geste non refuse'; END IF;

  -- Un seul enregistrement d'idempotence, un seul journal « fait », une ligne d'audit.
  SELECT count(*) INTO v_n FROM private.ge_idempotence WHERE acteur_id = '9e000000-0000-0000-0000-000000000001' AND cle = k1;
  IF v_n <> 1 THEN RAISE EXCEPTION 'S7 : %  enregistrements d''idempotence', v_n; END IF;
  SELECT count(*) INTO v_n FROM private.ge_journal WHERE geste = 'essai_agir' AND issue = 'fait' AND cible_id = '9e000000-0000-0000-0000-000000000005'
     AND motif = 'un motif' AND foyer_id = '9effffff-0000-0000-0000-00000000000a' AND code = 'fait';
  IF v_n <> 1 THEN RAISE EXCEPTION 'S7 : journal fait attendu une fois (%)', v_n; END IF;
  SELECT count(*) INTO v_audit FROM public.audit_logs WHERE action = 'essai_agir' AND row_id = '9e000000-0000-0000-0000-000000000005';
  IF v_audit <> 1 THEN RAISE EXCEPTION 'S7 : audit_logs attendu une fois (%)', v_audit; END IF;

  -- Un refus metier est journalise, sans enregistrement d'idempotence ; la meme cle peut etre renvoyee.
  v_o := private.ge_ouvrir('essai_agir', '9e0000c0-0000-0000-0000-000000000003', v_params, 'un motif');
  v_r := private.ge_refuser('essai_agir', v_o, 'classe_pleine', jsonb_build_object('places', 0), 'eleve', '9e000000-0000-0000-0000-000000000005');
  IF (v_r ->> 'ok')::boolean OR v_r ->> 'code' <> 'classe_pleine' OR v_r ->> 'message' <> 'ge.codes.classe_pleine' THEN RAISE EXCEPTION 'S7 : refus faux (%)', v_r; END IF;
  IF NOT EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'essai_agir' AND issue = 'refuse' AND code = 'classe_pleine' AND motif = 'un motif') THEN
    RAISE EXCEPTION 'S7 : refus non journalise';
  END IF;
  IF EXISTS (SELECT 1 FROM private.ge_idempotence WHERE cle = '9e0000c0-0000-0000-0000-000000000003') THEN RAISE EXCEPTION 'S7 : un refus ne s''enregistre pas'; END IF;
  v_o := private.ge_ouvrir('essai_agir', '9e0000c0-0000-0000-0000-000000000003', v_params, 'un motif');
  IF NOT v_o ? 'acteur' THEN RAISE EXCEPTION 'S7 : la meme cle doit etre reutilisable apres un refus'; END IF;

  -- deja_decide : qui, quand.
  v_r2 := private.ge_dernier_decideur('eleve', '9e000000-0000-0000-0000-000000000005', ARRAY['essai_agir']);
  IF v_r2 ->> 'par' <> 'Nadia C.' OR v_r2 ->> 'le' !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$' THEN RAISE EXCEPTION 'S7 : dernier decideur faux (%)', v_r2; END IF;
  IF private.ge_dernier_decideur('eleve', gen_random_uuid(), ARRAY['essai_agir']) -> 'par' <> 'null'::jsonb THEN RAISE EXCEPTION 'S7 : decideur absent'; END IF;

  -- La reponse ge_reponse a toutes ses clefs.
  v_r := private.ge_reponse(true, 'deja_fait', NULL, NULL);
  IF v_r ->> 'message' <> 'ge.codes.deja_fait' OR v_r -> 'params' <> '{}'::jsonb OR v_r -> 'donnees' <> '{}'::jsonb OR (v_r ->> 'rejoue')::boolean THEN
    RAISE EXCEPTION 'S7 : ge_reponse fausse (%)', v_r;
  END IF;
  RAISE NOTICE 'S7 ok : idempotence, motif, journal, refus';
END
$s7$;

-- 8. Une personne sans la capacite du geste ne l'ouvre pas ; une cle appartient a son acteur ------------------------
DO $s8$
BEGIN
  PERFORM pg_temp.associe();
  BEGIN
    PERFORM private.ge_ouvrir('essai_argent', gen_random_uuid(), '{}'::jsonb, 'un motif');
    RAISE EXCEPTION 'S8 : l''associe n''a pas argent.encaisser';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  -- Meme cle que celle de l'admin (k1), autre acteur : pas de collision.
  IF NOT private.ge_ouvrir('essai_agir', '9e0000c0-0000-0000-0000-000000000001', '{}'::jsonb, 'un motif') ? 'acteur' THEN
    RAISE EXCEPTION 'S8 : une cle ne doit pas collisionner entre deux acteurs';
  END IF;
  RAISE NOTICE 'S8 ok : capacite exigee par le geste, cles par acteur';
END
$s8$;

-- 9. L'agent IA : l'acteur est l'emetteur de la cle ; un geste « jamais » lui est ferme ; une session authentifiee
--    ne peut pas emprunter ce chemin ----------------------------------------------------------------------------------
DO $s9$
DECLARE
  v_o jsonb;
BEGIN
  PERFORM pg_temp.moi(NULL, 'service_role');
  PERFORM set_config('ge.agent_emetteur', '9e000000-0000-0000-0000-000000000001', true);
  PERFORM set_config('ge.agent_cle', '9e0000d0-0000-0000-0000-000000000001', true);
  IF NOT EXISTS (SELECT 1 FROM private.ge_acteur() a WHERE a.par_agent AND a.profile_id = '9e000000-0000-0000-0000-000000000001' AND a.super_admin) THEN
    RAISE EXCEPTION 'S9 : l''agent n''est pas reconnu';
  END IF;
  v_o := private.ge_ouvrir('essai_agir', '9e0000c0-0000-0000-0000-0000000000a1', '{}'::jsonb, 'un motif');
  IF NOT (v_o ->> 'par_agent')::boolean OR v_o ->> 'agent_cle' <> '9e0000d0-0000-0000-0000-000000000001' THEN RAISE EXCEPTION 'S9 : ouverture par un agent fausse (%)', v_o; END IF;
  PERFORM private.ge_conclure('essai_agir', '9e0000c0-0000-0000-0000-0000000000a1', v_o, 'fait', '{}', '{}', 'reglage', NULL, NULL, 'un motif');
  IF NOT EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'essai_agir' AND par_agent AND agent_cle_id = '9e0000d0-0000-0000-0000-000000000001') THEN
    RAISE EXCEPTION 'S9 : le journal ne marque pas l''agent';
  END IF;
  BEGIN
    PERFORM private.ge_ouvrir('essai_jamais', gen_random_uuid(), '{}'::jsonb, 'un motif');
    RAISE EXCEPTION 'S9 : un agent a ouvert un geste « jamais »';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  -- Reglage mal forme : personne.
  PERFORM set_config('ge.agent_emetteur', 'pas-un-uuid', true);
  IF EXISTS (SELECT 1 FROM private.ge_acteur()) THEN RAISE EXCEPTION 'S9 : reglage mal forme accepte'; END IF;
  -- Une session authenticated a un auth.uid() : les reglages ne lui servent pas.
  PERFORM set_config('ge.agent_emetteur', '9e000000-0000-0000-0000-000000000001', true);
  PERFORM pg_temp.tuteur();
  IF EXISTS (SELECT 1 FROM private.ge_acteur()) THEN RAISE EXCEPTION 'S9 : un tuteur emprunte le chemin agent'; END IF;
  PERFORM pg_temp.associe();
  IF (SELECT a.par_agent FROM private.ge_acteur() a) THEN RAISE EXCEPTION 'S9 : une personne ne devient pas agent'; END IF;
  -- Sans uid et sans role service_role : personne.
  PERFORM pg_temp.moi(NULL, 'authenticated');
  IF EXISTS (SELECT 1 FROM private.ge_acteur()) THEN RAISE EXCEPTION 'S9 : anonyme accepte comme agent'; END IF;
  RAISE NOTICE 'S9 ok : agent';
END
$s9$;

-- 10. Endosser et rendre ; jamais un admin --------------------------------------------------------------------------------
DO $s10$
DECLARE
  v_sauve jsonb;
BEGIN
  PERFORM pg_temp.admin();
  v_sauve := private.ge_endosser('9e000000-0000-0000-0000-000000000004');
  IF auth.uid() <> '9e000000-0000-0000-0000-000000000004' OR public.app_role()::text <> 'guardian'
     OR public.app_household_id() <> '9effffff-0000-0000-0000-00000000000a' THEN
    RAISE EXCEPTION 'S10 : endossement incomplet (uid %, role %)', auth.uid(), public.app_role();
  END IF;
  PERFORM private.ge_rendre(v_sauve);
  PERFORM set_config('test.uid', '', true);
  -- Les claims rendus : request.jwt.claim.sub a ete restaure ; auth.uid() lit d'abord ce reglage.
  IF coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), '') <> coalesce(v_sauve ->> 'sub', '') THEN
    RAISE EXCEPTION 'S10 : claims non rendus';
  END IF;
  BEGIN
    PERFORM private.ge_endosser('9e000000-0000-0000-0000-000000000001');
    RAISE EXCEPTION 'S10 : endossement d''un admin accepte';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'S10 ok : endosser et rendre';
END
$s10$;
SELECT set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '', true), set_config('request.jwt.claim', '', true);

-- 11. Sortir de classe : toutes les appartenances actives, avec les memes effets que retirer_eleve_groupe ----------------------
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local) VALUES
  ('9e0000a0-0000-0000-0000-000000000001', '9e000000-0000-0000-0000-000000000007', 'enfant', 5, 'Classe d''essai', 2, 17);
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES
  ('9e0000a0-0000-0000-0000-000000000001', '9e000000-0000-0000-0000-000000000005');
DO $s11$
DECLARE
  v_n integer;
BEGIN
  PERFORM pg_temp.admin();
  v_n := private.ge_sortir_de_classe('9e000000-0000-0000-0000-000000000005', 'depart de la famille', '9e000000-0000-0000-0000-000000000001');
  IF v_n <> 1 THEN RAISE EXCEPTION 'S11 : une appartenance fermee attendue (%)', v_n; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id = '9e000000-0000-0000-0000-000000000005' AND left_at IS NOT NULL
                    AND left_by = '9e000000-0000-0000-0000-000000000001' AND left_reason = 'depart de la famille') THEN
    RAISE EXCEPTION 'S11 : appartenance non fermee';
  END IF;
  IF private.ge_sortir_de_classe('9e000000-0000-0000-0000-000000000005', 'depart de la famille', '9e000000-0000-0000-0000-000000000001') <> 0 THEN
    RAISE EXCEPTION 'S11 : une seconde sortie ne doit rien fermer';
  END IF;
  RAISE NOTICE 'S11 ok : sortie de classe';
END
$s11$;

-- 12. Notifications : les tuteurs, jamais un mineur ------------------------------------------------------------------------
DO $s12$
DECLARE
  v_n integer;
BEGIN
  v_n := private.ge_notifier_famille('9e000000-0000-0000-0000-000000000005', 'eleve_inscrit', '{"prenom":"Yacine"}'::jsonb, '/tuteur', 'essai-ge-1');
  IF v_n <> 1 OR NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = '9e000000-0000-0000-0000-000000000004' AND evenement = 'eleve_inscrit') THEN
    RAISE EXCEPTION 'S12 : le tuteur doit etre prevenu une fois (%)', v_n;
  END IF;
  IF EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = '9e000000-0000-0000-0000-000000000005') THEN RAISE EXCEPTION 'S12 : un mineur a ete notifie'; END IF;
  IF private.ge_notifier_famille('9e000000-0000-0000-0000-000000000005', 'eleve_inscrit', '{}'::jsonb, '/tuteur', 'essai-ge-1') <> 0 THEN
    RAISE EXCEPTION 'S12 : une notification ouverte ne se double pas';
  END IF;
  IF private.ge_notifier_personne('9e000000-0000-0000-0000-000000000005', 'eleve_inscrit', '{}'::jsonb, '/tuteur', 'essai-ge-2') <> 0 THEN RAISE EXCEPTION 'S12 : ge_notifier_personne a notifie un mineur'; END IF;
  IF private.ge_notifier_personne('9e000000-0000-0000-0000-000000000002', 'bienvenue_equipe', '{}'::jsonb, '/admin/alertes', 'essai-ge-3') <> 1 THEN RAISE EXCEPTION 'S12 : le collaborateur doit etre prevenu'; END IF;
  IF private.ge_notifier_responsables('litige_ouvert', NULL, '{}'::jsonb, '/admin/alertes', 'essai-ge-4') < 1 THEN RAISE EXCEPTION 'S12 : les responsables doivent etre prevenus'; END IF;
  IF private.ge_foyer_de('9e000000-0000-0000-0000-000000000005') <> '9effffff-0000-0000-0000-00000000000a'
     OR private.ge_titulaire_de('9effffff-0000-0000-0000-00000000000a') <> '9e000000-0000-0000-0000-000000000004' THEN RAISE EXCEPTION 'S12 : accesseurs de foyer faux'; END IF;
  PERFORM private.ge_verrouiller('foyer', '9effffff-0000-0000-0000-00000000000a');
  PERFORM private.ge_verrouiller('eleve', '9e000000-0000-0000-0000-000000000005');
  PERFORM private.ge_verrouiller('classe', '9e0000a0-0000-0000-0000-000000000001');
  RAISE NOTICE 'S12 ok : notifications, accesseurs, verrous';
END
$s12$;

-- 13. Droits : anon et authenticated ne peuvent rien appeler d'autre que les deux lectures ---------------------------------------
DO $s13$
DECLARE
  v_f record;
  v_r text;
BEGIN
  FOR v_f IN
    SELECT p.oid::regprocedure AS sig, n.nspname, p.proname
      FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE (n.nspname = 'private' AND (p.proname LIKE 'ge\_%' OR p.proname IN ('a_capacite', 'exiger_capacite')))
        OR (n.nspname = 'public' AND p.proname IN ('mes_capacites', 'catalogue_gestes'))
  LOOP
    FOREACH v_r IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF has_function_privilege(v_r, v_f.sig, 'EXECUTE') THEN RAISE EXCEPTION 'S13 : % peut executer %', v_r, v_f.sig; END IF;
    END LOOP;
    IF has_function_privilege('authenticated', v_f.sig, 'EXECUTE') <> (v_f.nspname = 'public') THEN
      RAISE EXCEPTION 'S13 : droit de authenticated inattendu sur %', v_f.sig;
    END IF;
  END LOOP;
  FOREACH v_r IN ARRAY ARRAY['private.capacites_catalogue', 'private.capacites_accordees', 'private.gestes_catalogue',
      'private.ge_idempotence', 'private.ge_journal', 'public.eleve_departs', 'private.foyer_responsables'] LOOP
    IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = v_r::regclass) THEN RAISE EXCEPTION 'S13 : RLS inactive sur %', v_r; END IF;
    IF has_table_privilege('authenticated', v_r, 'SELECT') OR has_table_privilege('anon', v_r, 'SELECT')
       OR has_table_privilege('service_role', v_r, 'SELECT') OR has_table_privilege('agent_ro', v_r, 'SELECT') THEN
      RAISE EXCEPTION 'S13 : une table du socle est lisible : %', v_r;
    END IF;
  END LOOP;
  RAISE NOTICE 'S13 ok : droits';
END
$s13$;

-- Appels reels sous les roles de l'API.
SELECT pg_temp.admin();
SET LOCAL ROLE authenticated;
DO $s13b$
BEGIN
  IF jsonb_array_length(public.mes_capacites() -> 'capacites') <> 43 THEN RAISE EXCEPTION 'S13 : authenticated appelle mes_capacites'; END IF;
  PERFORM public.catalogue_gestes();
  BEGIN
    PERFORM private.a_capacite('eleves.voir');
    RAISE EXCEPTION 'S13 : authenticated a appele private.a_capacite';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM count(*) FROM private.ge_journal;
    RAISE EXCEPTION 'S13 : authenticated lit le journal';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM count(*) FROM public.eleve_departs;
    RAISE EXCEPTION 'S13 : authenticated lit eleve_departs';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'S13 ok : appels sous authenticated';
END
$s13b$;
RESET ROLE;
SET LOCAL ROLE anon;
DO $s13c$
BEGIN
  BEGIN
    PERFORM public.mes_capacites();
    RAISE EXCEPTION 'S13 : anon a appele mes_capacites';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM public.catalogue_gestes();
    RAISE EXCEPTION 'S13 : anon a appele catalogue_gestes';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'S13 ok : appels sous anon refuses';
END
$s13c$;
RESET ROLE;

-- 14. Le journal et l'idempotence ne se modifient pas par un chemin de l'API (RLS sans politique) -----------------------------------
DO $s14$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_policies WHERE (schemaname, tablename) IN
       (('private', 'capacites_catalogue'), ('private', 'capacites_accordees'), ('private', 'gestes_catalogue'),
        ('private', 'ge_idempotence'), ('private', 'ge_journal'), ('public', 'eleve_departs'), ('private', 'foyer_responsables'))) THEN
    RAISE EXCEPTION 'S14 : une politique existe sur une table du socle';
  END IF;
  RAISE NOTICE 'S14 ok : aucune politique';
END
$s14$;

-- 15. Les notifications nouvelles : chaque evenement du contrat et chaque destination sont admis ; le reste, refuse --------------
DO $s15$
DECLARE
  v_ev text;
  v_de text;
BEGIN
  FOREACH v_ev IN ARRAY ARRAY['compte_corrige', 'enfant_ajoute', 'eleve_depart_enregistre', 'dossier_attribue',
      'capacites_changees', 'contact_masque', 'fuite_signalee', 'depart_enregistre_equipe', 'paiement_en_retard',
      'signalement_depose', 'eleve_inscrit'] LOOP
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES ('9e000000-0000-0000-0000-000000000001', v_ev, '{}'::jsonb, '/admin');
  END LOOP;
  FOREACH v_de IN ARRAY ARRAY['/admin', '/admin/inscriptions', '/admin/eleves', '/admin/familles', '/admin/equipe',
      '/admin/equipe/signalements-contact', '/admin/inscriptions/CAND-00645',
      '/admin/eleves/9e000000-0000-0000-0000-000000000005', '/admin/familles/9effffff-0000-0000-0000-00000000000a',
      '/admin/equipe/collaborateurs/9e000000-0000-0000-0000-000000000002',
      '/tuteur', '/admin/alertes', '/admin/operations/communications/messages'] LOOP
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES ('9e000000-0000-0000-0000-000000000001', 'dossier_attribue', '{}'::jsonb, v_de);
  END LOOP;
  BEGIN
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES ('9e000000-0000-0000-0000-000000000001', 'evenement_inconnu', '{}'::jsonb, '/admin');
    RAISE EXCEPTION 'S15 : un evenement inconnu est accepte';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
  BEGIN
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES ('9e000000-0000-0000-0000-000000000001', 'dossier_attribue', '{}'::jsonb, '/admin/eleves/pas-un-uuid');
    RAISE EXCEPTION 'S15 : une destination mal formee est acceptee';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
  RAISE NOTICE 'S15 ok : evenements et destinations des notifications';
END
$s15$;

ROLLBACK;
SELECT 'GE-SOCLE : tous les scenarios sont passes' AS verdict;
