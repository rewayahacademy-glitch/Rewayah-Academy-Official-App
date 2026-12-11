-- C1-FENETRE (directeur, 03/12/2026) : la salle d'un cours s'ouvre 5 minutes avant le debut et se ferme
-- 15 minutes au plus apres la fin prevue. Migration 20261210211000_c1_salle_ouvre_5_minutes_avant.sql.
--
--   F1  T-6 : jeton refuse a l'eleve (« salle pas encore ouverte »), meme avec `join_opens_at` a T-20
--       (l'avant-salle) ; delivre a l'enseignant depuis SALLE-20-ENSEIGNANT (11/12/2026) ;
--   F2  T-6 : `motif_refus_salle` dit `pas_encore_ouverte` et l'heure du serveur, T-5 (pas T-20) ;
--   F3  T-5 : jeton delivre a l'enseignant et a l'eleve ;
--   F4  fin + 14 min 59 s : jeton delivre a l'enseignant et a l'eleve (arbitrage du pilote, 04/12/2026 :
--       un jeton jusqu'a fin + 14 min 59 s, aucun a la coupure ni apres ; la borne exacte de
--       fin + 15 est eprouvee par scenarios_fermeture_15, apres FERMETURE-15) ;
--   F5  fin + 16 : jeton refuse a l'enseignant et a l'eleve (« salle fermee ») ;
--   F6  le geste de l'enseignant sur un eleve est refuse avant SON ouverture, a T-25 (« salle fermee ») ;
--   F7  un entretien garde son ouverture (aucune regle de cours) ;
--   F8  la fermeture se regle de 0 a 15 minutes, refus au-dela ;
--   F9  droits : `private.salle_ouverture` n'est ouverte a aucun client.
--   F7b un entretien a T-10 : jeton delivre ;
--   F10 l'observation garde T-5 : refusee a T-6, avec l'heure d'ouverture rendue (debut - 5) ;
--       refusee apres fin + 15, sans heure.
--
-- Se rejoue sur un Postgres nu, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
-- Un echec leve 'C1 ROUGE : ...'.

BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('c1f00000-0000-4000-8000-000000000001', 'c1-t1@example.test'),
  ('c1f00000-0000-4000-8000-000000000002', 'c1-t2@example.test'),
  ('c1f00000-0000-4000-8000-000000000003', 'c1-t3@example.test'),
  ('c1f00000-0000-4000-8000-000000000004', 'c1-t4@example.test'),
  ('c1f00000-0000-4000-8000-000000000011', 'c1-e1@example.test'),
  ('c1f00000-0000-4000-8000-000000000012', 'c1-e2@example.test'),
  ('c1f00000-0000-4000-8000-000000000013', 'c1-e3@example.test'),
  ('c1f00000-0000-4000-8000-000000000014', 'c1-e4@example.test');

INSERT INTO public.households (id, timezone) VALUES
  ('c1ffffff-0000-4000-8000-000000000001', 'Europe/Paris');

INSERT INTO public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('c1f00000-0000-4000-8000-000000000001', 'TEACH-C1-000001', 'teacher', NULL, 'Fixture', 'Un', 'provisional_active', 'male'),
  ('c1f00000-0000-4000-8000-000000000002', 'TEACH-C1-000002', 'teacher', NULL, 'Fixture', 'Deux', 'provisional_active', 'male'),
  ('c1f00000-0000-4000-8000-000000000003', 'TEACH-C1-000003', 'teacher', NULL, 'Fixture', 'Trois', 'provisional_active', 'male'),
  ('c1f00000-0000-4000-8000-000000000004', 'TEACH-C1-000004', 'teacher', NULL, 'Fixture', 'Quatre', 'provisional_active', 'male'),
  ('c1f00000-0000-4000-8000-000000000011', 'STUD-C1-000011', 'student', 'c1ffffff-0000-4000-8000-000000000001', 'Fixture', 'E1', 'active', 'male'),
  ('c1f00000-0000-4000-8000-000000000012', 'STUD-C1-000012', 'student', 'c1ffffff-0000-4000-8000-000000000001', 'Fixture', 'E2', 'active', 'male'),
  ('c1f00000-0000-4000-8000-000000000013', 'STUD-C1-000013', 'student', 'c1ffffff-0000-4000-8000-000000000001', 'Fixture', 'E3', 'active', 'male'),
  ('c1f00000-0000-4000-8000-000000000014', 'STUD-C1-000014', 'student', 'c1ffffff-0000-4000-8000-000000000001', 'Fixture', 'E4', 'active', 'male');

INSERT INTO public.teacher_profiles (profile_id, kyc_status) VALUES
  ('c1f00000-0000-4000-8000-000000000001', 'approved'),
  ('c1f00000-0000-4000-8000-000000000002', 'approved'),
  ('c1f00000-0000-4000-8000-000000000003', 'approved'),
  ('c1f00000-0000-4000-8000-000000000004', 'approved');

INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy) VALUES
  ('c1f00000-0000-4000-8000-000000000011', 'minor', 'standard', 'forbidden'),
  ('c1f00000-0000-4000-8000-000000000012', 'minor', 'standard', 'forbidden'),
  ('c1f00000-0000-4000-8000-000000000013', 'minor', 'standard', 'forbidden'),
  ('c1f00000-0000-4000-8000-000000000014', 'minor', 'standard', 'forbidden');

-- Quatre cours, un enseignant et un eleve chacun ; `join_opens_at` a debut - 20, comme les pose
-- `materialiser_seances_groupe` (l'avant-salle).
--   s6  : debut dans 6 min (T-6) ;
--   s5  : debut dans 5 min (T-5) ;
--   f15 : fini depuis 14 min 59 s (une seconde avant la coupure) ;
--   f16 : fini depuis 16 min.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, join_opens_at) VALUES
  ('c1a00000-0000-4000-8000-000000000006', 'c1f00000-0000-4000-8000-000000000001',
   now() + interval '6 minutes', now() + interval '66 minutes', 'planned', 'standard', now() - interval '14 minutes'),
  ('c1a00000-0000-4000-8000-000000000005', 'c1f00000-0000-4000-8000-000000000002',
   now() + interval '5 minutes', now() + interval '65 minutes', 'planned', 'standard', now() - interval '15 minutes'),
  ('c1a00000-0000-4000-8000-000000000015', 'c1f00000-0000-4000-8000-000000000003',
   now() - interval '74 minutes 59 seconds', now() - interval '14 minutes 59 seconds', 'in_progress', 'child', now() - interval '94 minutes 59 seconds'),
  ('c1a00000-0000-4000-8000-000000000016', 'c1f00000-0000-4000-8000-000000000004',
   now() - interval '76 minutes', now() - interval '16 minutes', 'in_progress', 'standard', now() - interval '96 minutes');

INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
  ('c1a00000-0000-4000-8000-000000000006', 'c1f00000-0000-4000-8000-000000000011', 'student'),
  ('c1a00000-0000-4000-8000-000000000005', 'c1f00000-0000-4000-8000-000000000012', 'student'),
  ('c1a00000-0000-4000-8000-000000000015', 'c1f00000-0000-4000-8000-000000000013', 'student'),
  ('c1a00000-0000-4000-8000-000000000016', 'c1f00000-0000-4000-8000-000000000014', 'student');

-- Le jeton, ou le message du refus.
CREATE FUNCTION pg_temp.jeton(p_seance uuid, p_profil uuid) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  v jsonb;
BEGIN
  v := public.autoriser_jeton_video(p_seance, p_profil, 'wss://c1.cloud.test', 'wss://c1.auto.test');
  RETURN 'jeton:' || coalesce(v->>'role', '?');
EXCEPTION WHEN OTHERS THEN
  RETURN 'refus:' || SQLERRM;
END;
$$;

CREATE FUNCTION pg_temp.attendre(p_vu text, p_attendu text, p_quoi text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_vu IS DISTINCT FROM p_attendu THEN
    RAISE EXCEPTION 'C1 ROUGE %: attendu %, vu %', p_quoi, p_attendu, p_vu;
  END IF;
  RAISE NOTICE 'C1 OK %', p_quoi;
END;
$$;

-- F1 : T-6, refuse a l'eleve. L'enseignant, lui, entre des T-20 depuis SALLE-20-ENSEIGNANT
-- (11/12/2026, guide partie 6) : voir scenarios_salle_20_enseignant.sql. L'eleve est teste d'abord,
-- l'enseignant n'est pas dans la salle.
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000006', 'c1f00000-0000-4000-8000-000000000011'),
  'refus:salle pas encore ouverte', 'F1 eleve a T-6');
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000006', 'c1f00000-0000-4000-8000-000000000001'),
  'jeton:teacher', 'F1 enseignant a T-6 (SALLE-20-ENSEIGNANT)');

-- F2 : le motif dit l'heure du serveur, debut - 5.
DO $f2$
DECLARE
  v jsonb := public.motif_refus_salle('c1a00000-0000-4000-8000-000000000006', 'c1f00000-0000-4000-8000-000000000011', NULL);
BEGIN
  IF v->>'motif' IS DISTINCT FROM 'pas_encore_ouverte'
     OR (v->>'ouverture_utc')::timestamptz IS DISTINCT FROM now() + interval '1 minute' THEN
    RAISE EXCEPTION 'C1 ROUGE F2 : motif %', v;
  END IF;
  RAISE NOTICE 'C1 OK F2 motif pas_encore_ouverte, ouverture a debut - 5';
END;
$f2$;

-- F3 : T-5, delivre aux deux.
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000005', 'c1f00000-0000-4000-8000-000000000002'),
  'jeton:teacher', 'F3 enseignant a T-5');
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000005', 'c1f00000-0000-4000-8000-000000000012'),
  'jeton:student', 'F3 eleve a T-5');

-- F4 : fin + 14 min 59 s, delivre aux deux.
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000015', 'c1f00000-0000-4000-8000-000000000003'),
  'jeton:teacher', 'F4 enseignant a fin + 14 min 59 s');
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000015', 'c1f00000-0000-4000-8000-000000000013'),
  'jeton:student', 'F4 eleve a fin + 14 min 59 s');

-- F5 : fin + 16, refuse aux deux.
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000016', 'c1f00000-0000-4000-8000-000000000004'),
  'refus:salle fermee', 'F5 enseignant a fin + 16');
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000016', 'c1f00000-0000-4000-8000-000000000014'),
  'refus:salle fermee', 'F5 eleve a fin + 16');

-- F6 : le geste de l'enseignant, avant l'ouverture de SA salle (T-25 : seance s25 ci-dessous).
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, join_opens_at) VALUES
  ('c1a00000-0000-4000-8000-000000000025', 'c1f00000-0000-4000-8000-000000000003',
   now() + interval '25 minutes', now() + interval '85 minutes', 'planned', 'standard', now() + interval '5 minutes');
-- (la porte se juge avant la cible : aucun eleve inscrit n'est necessaire pour ce refus)
DO $f6$
BEGIN
  BEGIN
    PERFORM public.autoriser_geste_salle('c1a00000-0000-4000-8000-000000000025',
      'c1f00000-0000-4000-8000-000000000003', 'c1f00000-0000-4000-8000-000000000012', 'couper_micro');
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM = 'salle fermee' THEN
      RAISE NOTICE 'C1 OK F6 geste refuse a T-25';
      RETURN;
    END IF;
    RAISE EXCEPTION 'C1 ROUGE F6 : refus inattendu %', SQLERRM;
  END;
  RAISE EXCEPTION 'C1 ROUGE F6 : geste accepte a T-25';
END;
$f6$;

-- F7 : un entretien garde son ouverture (join_opens_at a T-10 : ouvert).
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, join_opens_at) VALUES
  ('c1a00000-0000-4000-8000-000000000007', 'c1f00000-0000-4000-8000-000000000001',
   now() + interval '3 hours', now() + interval '4 hours', 'planned', 'entretien', now() - interval '1 minute');
SELECT pg_temp.attendre(
  (SELECT private.salle_ouverture(s.session_type::text, s.started_at, s.join_opens_at, 20) = now() - interval '1 minute'
     FROM public.sessions s WHERE s.id = 'c1a00000-0000-4000-8000-000000000007')::text,
  'true', 'F7 entretien inchange');
SELECT pg_temp.attendre(
  (SELECT private.salle_ouverture(s.session_type::text, s.started_at, s.join_opens_at, 20) = now() + interval '1 minute'
     FROM public.sessions s WHERE s.id = 'c1a00000-0000-4000-8000-000000000006')::text,
  'true', 'F7 cours a debut - 5');

-- F7b : un entretien a T-10 (join_opens_at a T-20) : le jeton est delivre, la regle de cours ne
-- s'y applique pas (relecture du pilote, 03/12/2026).
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, join_opens_at) VALUES
  ('c1a00000-0000-4000-8000-000000000010', 'c1f00000-0000-4000-8000-000000000004',
   now() + interval '10 minutes', now() + interval '70 minutes', 'planned', 'entretien', now() - interval '10 minutes');
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
  ('c1a00000-0000-4000-8000-000000000010', 'c1f00000-0000-4000-8000-000000000004', 'intervieweur');
SELECT pg_temp.attendre(pg_temp.jeton('c1a00000-0000-4000-8000-000000000010', 'c1f00000-0000-4000-8000-000000000004'),
  'jeton:intervieweur', 'F7b entretien a T-10 : jeton delivre a l''intervieweur');

-- F10 : l'observation (la direction, en visite masquee) garde T-5 : refusee a T-6, avec l'heure
-- d'ouverture rendue par le serveur (debut - 5) ; le client dit « La salle ouvre a HH:MM ».
INSERT INTO auth.users (id, email) VALUES
  ('c1f00000-0000-4000-8000-0000000000a1', 'c1-admin@example.test');
INSERT INTO public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('c1f00000-0000-4000-8000-0000000000a1', 'ADMIN-C1-0000A1', 'admin', NULL, 'Fixture', 'Direction', 'active', 'male');
DO $f10$
DECLARE
  v_claims text := jsonb_build_object('sub', 'c1f00000-0000-4000-8000-0000000000a1',
    'app_metadata', jsonb_build_object('role', 'admin'))::text;
  v jsonb;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', 'c1f00000-0000-4000-8000-0000000000a1', true);
  PERFORM set_config('request.jwt.claims', v_claims, true);
  PERFORM set_config('test.uid', 'c1f00000-0000-4000-8000-0000000000a1', true);
  PERFORM set_config('test.jwt', v_claims, true);
  v := public.entrer_observation('c1a00000-0000-4000-8000-000000000006', 'admin_masked');
  IF coalesce((v->>'autorise')::boolean, true)
     OR v->>'motif_refus' IS DISTINCT FROM 'hors_fenetre'
     OR (v->>'ouverture_utc')::timestamptz IS DISTINCT FROM now() + interval '1 minute' THEN
    RAISE EXCEPTION 'C1 ROUGE F10 : observation a T-6 %', v;
  END IF;
  -- Une seance finie : refusee, sans heure d'ouverture (rien a annoncer).
  v := public.entrer_observation('c1a00000-0000-4000-8000-000000000016', 'admin_masked');
  IF coalesce((v->>'autorise')::boolean, true)
     OR v->>'motif_refus' IS DISTINCT FROM 'hors_fenetre'
     OR v->'ouverture_utc' IS DISTINCT FROM 'null'::jsonb THEN
    RAISE EXCEPTION 'C1 ROUGE F10 : observation apres fin + 15 %', v;
  END IF;
  PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.jwt', '', true);
  RAISE NOTICE 'C1 OK F10 observation refusee a T-6, ouverture rendue a debut - 5';
END;
$f10$;

-- F8 : bornes des reglages.
DO $f8$
BEGIN
  UPDATE public.app_config SET value = '10'::jsonb WHERE key = 'grace_after_end_minutes';
  BEGIN
    UPDATE public.app_config SET value = '16'::jsonb WHERE key = 'grace_after_end_minutes';
    RAISE EXCEPTION 'C1 ROUGE F8 : fermeture a 16 acceptee';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  BEGIN
    UPDATE public.app_config SET value = '"vingt"'::jsonb WHERE key = 'grace_after_end_minutes';
    RAISE EXCEPTION 'C1 ROUGE F8 : fermeture en texte acceptee';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  RAISE NOTICE 'C1 OK F8 fermeture bornee de 0 a 15';
END;
$f8$;

-- F9 : droits.
DO $f9$
BEGIN
  IF has_function_privilege('anon', 'private.salle_ouverture(text,timestamptz,timestamptz,integer)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'private.salle_ouverture(text,timestamptz,timestamptz,integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'C1 ROUGE F9 : private.salle_ouverture ouverte';
  END IF;
  RAISE NOTICE 'C1 OK F9 droits fermes';
END;
$f9$;

ROLLBACK;

SELECT 'scenarios_c1_fenetre_salle : 16 controles verts' AS resultat;
