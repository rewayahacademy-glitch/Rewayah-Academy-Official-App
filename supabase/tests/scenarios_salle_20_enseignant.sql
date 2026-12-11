-- SALLE-20-ENSEIGNANT (11/12/2026, guide de l'enseignant partie 6 : « la salle est ouverte 20 minutes
-- avant »). Migration 20261211291000_salle_20_enseignant.sql.
--
--   S1  T-15 : jeton delivre a l'enseignant ; T-25 : refuse, et son motif dit debut - 20 ;
--   S2  T-15, enseignant hors de la salle : jeton refuse a l'eleve, son motif dit debut - 5 ;
--   S3  T-15, enseignant dans la salle (evenement `joined`) : jeton delivre a l'eleve, aucun motif ;
--   S4  l'enseignant sort (`left`) : l'eleve est de nouveau refuse ;
--   S5  T-25, enseignant dans la salle : l'eleve est refuse (avant l'ouverture de l'enseignant) ;
--   S6  le geste de l'enseignant a T-15 n'est pas refuse pour « salle fermee » ;
--   S7  le reglage se lit dans app_config, borne de 5 a 60 ; a 10, l'enseignant est refuse a T-15 ;
--   S8  un entretien n'est pas touche ;
--   S9  droits : les trois fonctions privees ne sont ouvertes a aucun client.
--
-- Se rejoue sur un Postgres nu, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
-- Un echec leve 'SALLE-20 ROUGE : ...'.

BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('5a200000-0000-4000-8000-000000000001', 's20-t1@example.test'),
  ('5a200000-0000-4000-8000-000000000002', 's20-t2@example.test'),
  ('5a200000-0000-4000-8000-000000000011', 's20-e1@example.test'),
  ('5a200000-0000-4000-8000-000000000012', 's20-e2@example.test');

INSERT INTO public.households (id, timezone) VALUES
  ('5a2fffff-0000-4000-8000-000000000001', 'Europe/Paris');

INSERT INTO public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('5a200000-0000-4000-8000-000000000001', 'TEACH-S20-00001', 'teacher', NULL, 'Fixture', 'Un', 'provisional_active', 'male'),
  ('5a200000-0000-4000-8000-000000000002', 'TEACH-S20-00002', 'teacher', NULL, 'Fixture', 'Deux', 'provisional_active', 'male'),
  ('5a200000-0000-4000-8000-000000000011', 'STUD-S20-000011', 'student', '5a2fffff-0000-4000-8000-000000000001', 'Fixture', 'E1', 'active', 'male'),
  ('5a200000-0000-4000-8000-000000000012', 'STUD-S20-000012', 'student', '5a2fffff-0000-4000-8000-000000000001', 'Fixture', 'E2', 'active', 'male');

INSERT INTO public.teacher_profiles (profile_id, kyc_status) VALUES
  ('5a200000-0000-4000-8000-000000000001', 'approved'),
  ('5a200000-0000-4000-8000-000000000002', 'approved');

INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy) VALUES
  ('5a200000-0000-4000-8000-000000000011', 'minor', 'standard', 'forbidden'),
  ('5a200000-0000-4000-8000-000000000012', 'minor', 'standard', 'forbidden');

-- s15 : debut dans 15 min ; s25 : debut dans 25 min. `join_opens_at` a debut - 20 (l'avant-salle).
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, join_opens_at) VALUES
  ('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000001',
   now() + interval '15 minutes', now() + interval '75 minutes', 'planned', 'standard', now() - interval '5 minutes'),
  ('5a2a0000-0000-4000-8000-000000000025', '5a200000-0000-4000-8000-000000000002',
   now() + interval '25 minutes', now() + interval '85 minutes', 'planned', 'child', now() + interval '5 minutes');

INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
  ('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000011', 'student'),
  ('5a2a0000-0000-4000-8000-000000000025', '5a200000-0000-4000-8000-000000000012', 'student');

CREATE FUNCTION pg_temp.jeton(p_seance uuid, p_profil uuid) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  v jsonb;
BEGIN
  v := public.autoriser_jeton_video(p_seance, p_profil, 'wss://s20.cloud.test', 'wss://s20.auto.test');
  RETURN 'jeton:' || coalesce(v->>'role', '?');
EXCEPTION WHEN OTHERS THEN
  RETURN 'refus:' || SQLERRM;
END;
$$;

CREATE FUNCTION pg_temp.attendre(p_vu text, p_attendu text, p_quoi text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_vu IS DISTINCT FROM p_attendu THEN
    RAISE EXCEPTION 'SALLE-20 ROUGE %: attendu %, vu %', p_quoi, p_attendu, p_vu;
  END IF;
  RAISE NOTICE 'SALLE-20 OK %', p_quoi;
END;
$$;

CREATE FUNCTION pg_temp.ouverture(p_seance uuid, p_profil uuid) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(public.motif_refus_salle(p_seance, p_profil, NULL)->>'motif', 'aucun') || '@'
      || coalesce(round(extract(epoch from ((public.motif_refus_salle(p_seance, p_profil, NULL)->>'ouverture_utc')::timestamptz
                                            - now())) / 60)::text, '-');
$$;

-- S2 d'abord (aucun jeton encore delivre) : l'eleve a T-15, enseignant hors de la salle.
SELECT pg_temp.attendre(pg_temp.jeton('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000011'),
  'refus:salle pas encore ouverte', 'S2 eleve a T-15, enseignant absent');
SELECT pg_temp.attendre(pg_temp.ouverture('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000011'),
  'pas_encore_ouverte@10', 'S2 motif de l''eleve : debut - 5');

-- S1 : l'enseignant.
SELECT pg_temp.attendre(pg_temp.ouverture('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000001'),
  'aucun@-', 'S1 motif de l''enseignant a T-15 : porte ouverte');
SELECT pg_temp.attendre(pg_temp.jeton('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000001'),
  'jeton:teacher', 'S1 enseignant a T-15');
SELECT pg_temp.attendre(pg_temp.jeton('5a2a0000-0000-4000-8000-000000000025', '5a200000-0000-4000-8000-000000000002'),
  'refus:salle pas encore ouverte', 'S1 enseignant a T-25');
SELECT pg_temp.attendre(pg_temp.ouverture('5a2a0000-0000-4000-8000-000000000025', '5a200000-0000-4000-8000-000000000002'),
  'pas_encore_ouverte@5', 'S1 motif de l''enseignant a T-25 : debut - 20');
-- Un jeton delivre ne suffit pas : l'enseignant n'est pas encore « dans la salle ».
SELECT pg_temp.attendre(pg_temp.jeton('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000011'),
  'refus:salle pas encore ouverte', 'S2 eleve a T-15, enseignant avec un jeton mais pas entre');

-- S3 : l'enseignant entre (webhook de LiveKit).
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
  ('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000001', 'joined',
   now() - interval '1 minute', 'livekit_webhook');
SELECT pg_temp.attendre(pg_temp.ouverture('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000011'),
  'aucun@-', 'S3 motif de l''eleve, enseignant dans la salle : porte ouverte');
SELECT pg_temp.attendre(pg_temp.jeton('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000011'),
  'jeton:student', 'S3 eleve a T-15, enseignant dans la salle');

-- S6 : le geste de l'enseignant a T-15 passe la porte.
DO $s6$
BEGIN
  PERFORM public.autoriser_geste_salle('5a2a0000-0000-4000-8000-000000000015',
    '5a200000-0000-4000-8000-000000000001', '5a200000-0000-4000-8000-000000000011', 'couper_micro');
  RAISE NOTICE 'SALLE-20 OK S6 geste a T-15';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM = 'salle fermee' THEN
    RAISE EXCEPTION 'SALLE-20 ROUGE S6 : geste refuse a T-15 (salle fermee)';
  END IF;
  RAISE NOTICE 'SALLE-20 OK S6 geste a T-15 : la porte est passee (refus suivant : %)', SQLERRM;
END;
$s6$;

-- S4 : l'enseignant sort.
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
  ('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000001', 'left',
   now() - interval '10 seconds', 'user_action');
SELECT pg_temp.attendre(pg_temp.jeton('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000011'),
  'refus:salle pas encore ouverte', 'S4 eleve a T-15, enseignant sorti');

-- S5 : T-25, enseignant « dans la salle » : l'eleve reste dehors.
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
  ('5a2a0000-0000-4000-8000-000000000025', '5a200000-0000-4000-8000-000000000002', 'joined',
   now() - interval '1 minute', 'livekit_webhook');
SELECT pg_temp.attendre(pg_temp.jeton('5a2a0000-0000-4000-8000-000000000025', '5a200000-0000-4000-8000-000000000012'),
  'refus:salle pas encore ouverte', 'S5 eleve a T-25, enseignant dans la salle');

-- S7 : le reglage.
DO $s7$
BEGIN
  BEGIN
    UPDATE public.app_config SET value = '4'::jsonb WHERE key = 'salle_ouverture_enseignant_minutes';
    RAISE EXCEPTION 'SALLE-20 ROUGE S7 : 4 accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  BEGIN
    UPDATE public.app_config SET value = '61'::jsonb WHERE key = 'salle_ouverture_enseignant_minutes';
    RAISE EXCEPTION 'SALLE-20 ROUGE S7 : 61 accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  UPDATE public.app_config SET value = '10'::jsonb WHERE key = 'salle_ouverture_enseignant_minutes';
  RAISE NOTICE 'SALLE-20 OK S7 bornes 5 a 60';
END;
$s7$;
SELECT pg_temp.attendre(pg_temp.jeton('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000001'),
  'refus:salle pas encore ouverte', 'S7 enseignant a T-15 avec le reglage a 10');
SELECT pg_temp.attendre(pg_temp.ouverture('5a2a0000-0000-4000-8000-000000000015', '5a200000-0000-4000-8000-000000000001'),
  'pas_encore_ouverte@5', 'S7 motif de l''enseignant : debut - 10');
UPDATE public.app_config SET value = '20'::jsonb WHERE key = 'salle_ouverture_enseignant_minutes';

-- S8 : entretien.
SELECT pg_temp.attendre(
  (private.salle_ouverture_enseignant('entretien', now(), now() - interval '7 minutes') = now() - interval '7 minutes')::text,
  'true', 'S8 entretien inchange');
SELECT pg_temp.attendre(
  (private.salle_ouverture_enseignant('standard', now(), now() - interval '5 minutes') = now() - interval '20 minutes')::text,
  'true', 'S8 cours : debut - 20');

-- S9 : droits.
DO $s9$
BEGIN
  IF has_function_privilege('authenticated', 'private.salle_porte_ouverte(uuid,text,timestamptz,timestamptz,boolean)', 'EXECUTE')
     OR has_function_privilege('anon', 'private.salle_porte_ouverte(uuid,text,timestamptz,timestamptz,boolean)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'private.salle_enseignant_present(uuid)', 'EXECUTE')
     OR has_function_privilege('anon', 'private.salle_enseignant_present(uuid)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'private.salle_ouverture_enseignant(text,timestamptz,timestamptz)', 'EXECUTE')
     OR has_function_privilege('anon', 'private.salle_ouverture_enseignant(text,timestamptz,timestamptz)', 'EXECUTE') THEN
    RAISE EXCEPTION 'SALLE-20 ROUGE S9 : fonction privee ouverte';
  END IF;
  RAISE NOTICE 'SALLE-20 OK S9 droits fermes';
END;
$s9$;

ROLLBACK;

SELECT 'scenarios_salle_20_enseignant : 17 controles verts' AS resultat;
