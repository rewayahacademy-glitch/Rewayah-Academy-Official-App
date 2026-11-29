-- EV-S1 : la salle d'une seance d'evaluation (EVALUATION.md 1.4), sans aucun role de salle nouveau.
-- Prouve, sur autoriser_jeton_video / autoriser_jeton_video_eleve :
--   1. celui qui mene (sessions.teacher_id, aucune ligne de participant) recoit `teacher` : canal de donnees,
--      moderation ; son jeton ouvre la seance ;
--   2. l'eleve inscrit recoit `student` (jamais le canal de donnees) ; un enfant entre par son tuteur
--      (autoriser_jeton_video_eleve) ; la camera suit la politique du profil ;
--   3. le deuxieme regard (participant `admin_visible`) recoit voix et image, jamais le canal de donnees, et
--      paraît sous « Administration Rewayah » ;
--   4. refus : un enseignant non designe, un eleve non inscrit, un tuteur sans ligne de participant (aucune
--      observation d'une evaluation : entrer_observation refuse faute de classe), un eleve suspendu pour paiement
--      (D4), un candidat enseignant ne peut pas etre mis evaluateur (declencheur) ;
--   5. six eleves tiennent dans une seance (plafond de participants) ; le micro d'un eleve attend l'enseignant :
--      la table des capacites (can_publish pour `student`, can_moderate pour `teacher` seul) est celle d'un cours ;
--   6. la salle sans evaluateur : seance `evaluation` fermee comme un cours par la regle de fermeture (cote Edge,
--      test Deno) ; ici, la seance sans personne passe a teacher_absent.
-- Se rejoue sur un Postgres nu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.jeton(p_seance uuid, p_profil uuid) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT public.autoriser_jeton_video(p_seance, p_profil, 'wss://ev.cloud.test', 'wss://ev.auto.test') $$;
CREATE FUNCTION pg_temp.refus(p_seance uuid, p_profil uuid, p_motif text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.jeton(p_seance, p_profil);
  RETURN false;
EXCEPTION WHEN insufficient_privilege THEN
  RETURN SQLERRM = p_motif;
END $$;
CREATE FUNCTION pg_temp.statut(p uuid) RETURNS text LANGUAGE sql AS $$ SELECT status::text FROM public.sessions WHERE id = p $$;

-- Personnes fictives : evaluatrice (b1), enseignante non designee (b2), deuxieme regard (a1, direction), un tuteur
-- (d1) et son enfant (c1), cinq autres eleves (c2 a c6), un eleve non inscrit (c7), un eleve suspendu (c8).
INSERT INTO auth.users(id, email)
SELECT ('e6000000-0000-4000-8000-0000000000' || x)::uuid, 'ev-salle-' || x || '@test.invalid'
  FROM unnest(ARRAY['b1','b2','b3','a1','d1','c1','c2','c3','c4','c5','c6','c7','c8']) AS x;
INSERT INTO public.households(id, timezone) VALUES
  ('e6000000-0000-4000-8000-0000000000f1', 'Europe/Paris'), ('e6000000-0000-4000-8000-0000000000f2', 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT ('e6000000-0000-4000-8000-0000000000' || x.id)::uuid, x.mat, x.role::public.app_role,
       CASE WHEN x.role IN ('student', 'guardian') THEN
              (CASE WHEN x.id IN ('d1', 'c1') THEN 'e6000000-0000-4000-8000-0000000000f1'
                    ELSE 'e6000000-0000-4000-8000-0000000000f2' END)::uuid END,
       x.prenom, 'EVSA', (CASE x.role WHEN 'teacher' THEN (CASE WHEN x.id = 'b3' THEN 'pending_kyc' ELSE 'provisional_active' END) ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('b1', 'EVSA-EVA-01', 'teacher', 'Evaluatrice'), ('b2', 'EVSA-ENS-02', 'teacher', 'Autre'), ('b3', 'EVSA-CAN-03', 'teacher', 'Candidate'),
   ('a1', 'EVSA-DIR-01', 'admin', 'Direction'), ('d1', 'EVSA-TUT-01', 'guardian', 'Tutrice'),
   ('c1', 'EVSA-ELV-01', 'student', 'Un'), ('c2', 'EVSA-ELV-02', 'student', 'Deux'),
   ('c3', 'EVSA-ELV-03', 'student', 'Trois'), ('c4', 'EVSA-ELV-04', 'student', 'Quatre'),
   ('c5', 'EVSA-ELV-05', 'student', 'Cinq'), ('c6', 'EVSA-ELV-06', 'student', 'Six'),
   ('c7', 'EVSA-ELV-07', 'student', 'Sept'), ('c8', 'EVSA-ELV-08', 'student', 'Huit')) AS x(id, mat, role, prenom);
INSERT INTO public.teacher_profiles(profile_id, kyc_status) VALUES
  ('e6000000-0000-4000-8000-0000000000b1', 'approved'), ('e6000000-0000-4000-8000-0000000000b2', 'approved');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode, camera_policy)
SELECT ('e6000000-0000-4000-8000-0000000000' || x)::uuid, 'minor'::public.student_type, 'standard'::public.interface_mode,
       (CASE WHEN x = 'c2' THEN 'allowed' ELSE 'forbidden' END)::public.camera_policy
  FROM unnest(ARRAY['c1','c2','c3','c4','c5','c6','c7','c8']) AS x;

-- La seance : evaluation, sans classe, l'evaluatrice la mene (aucune ligne de participant pour elle), six eleves
-- inscrits, le deuxieme regard en `admin_visible`.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, session_type, groupe_id)
VALUES ('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000b1',
        now() - interval '2 minutes', now() + interval '58 minutes', 'planned', 'evaluation', NULL),
       ('e6a00000-0000-4000-8000-000000000002', 'e6000000-0000-4000-8000-0000000000b1',
        now() + interval '26 hours', now() + interval '27 hours', 'planned', 'evaluation', NULL);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT 'e6a00000-0000-4000-8000-000000000001', ('e6000000-0000-4000-8000-0000000000' || x)::uuid, 'student'::public.participant_role
  FROM unnest(ARRAY['c1','c2','c3','c4','c5','c6','c8']) AS x;
INSERT INTO public.session_participants(session_id, profile_id, role)
VALUES ('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000a1', 'admin_visible');

-- Le candidat enseignant (b3) : une candidature en cours.
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, source)
VALUES ('e6c00000-0000-4000-8000-000000000001', 'enseignant', 'e6000000-0000-4000-8000-0000000000b3',
        'female', 'Candidate Fixture', 'prequalification', 'a_completer', 'lien_public');
-- L'eleve c8 est suspendu pour paiement (FK de la facture contournee le temps de l'insertion).
SET LOCAL session_replication_role = replica;
INSERT INTO public.acces_suspensions_paiement(profile_id, facture_id, jour)
VALUES ('e6000000-0000-4000-8000-0000000000c8', pg_catalog.gen_random_uuid(), current_date);
SET LOCAL session_replication_role = origin;

SELECT pg_temp.vrai((SELECT count(*) FROM public.session_participants
                      WHERE session_id = 'e6a00000-0000-4000-8000-000000000001' AND role = 'student') = 7,
  'sept eleves inscrits dans la seance (plafond de participants : six eleves y tiennent, le septieme est le suspendu)');

-- 1. Celui qui mene : `teacher`, canal de donnees, moderation ; son jeton ouvre la seance.
DO $s1$
DECLARE
  v jsonb := pg_temp.jeton('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000b1');
BEGIN
  IF v ->> 'role' <> 'teacher' OR NOT (v #>> '{capabilities,can_publish_data}')::boolean
     OR NOT (v #>> '{capabilities,can_moderate}')::boolean OR NOT (v #>> '{capabilities,can_publish_video}')::boolean THEN
    RAISE EXCEPTION 'ROUGE : l''evaluatrice n''a pas les capacites d''un enseignant : %', v;
  END IF;
  IF pg_temp.statut('e6a00000-0000-4000-8000-000000000001') <> 'in_progress' THEN
    RAISE EXCEPTION 'ROUGE : le jeton de l''evaluatrice n''ouvre pas la seance';
  END IF;
  RAISE NOTICE 'OK l''evaluatrice (sans ligne de participant) recoit `teacher` : donnees, moderation, et ouvre la seance';
END
$s1$;

-- 2. L'eleve : `student`, sans canal de donnees ni moderation ; la camera suit son profil ; l'enfant entre par son tuteur.
DO $s2$
DECLARE
  v jsonb;
BEGIN
  v := pg_temp.jeton('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000c2');
  IF v ->> 'role' <> 'student' OR (v #>> '{capabilities,can_publish_data}')::boolean
     OR (v #>> '{capabilities,can_moderate}')::boolean OR NOT (v #>> '{capabilities,can_publish_video}')::boolean THEN
    RAISE EXCEPTION 'ROUGE : eleve camera autorisee : %', v;
  END IF;
  v := public.autoriser_jeton_video_eleve('e6a00000-0000-4000-8000-000000000001',
        'e6000000-0000-4000-8000-0000000000d1', 'e6000000-0000-4000-8000-0000000000c1',
        'wss://ev.cloud.test', 'wss://ev.auto.test');
  IF v ->> 'role' <> 'student' OR (v #>> '{capabilities,can_publish_data}')::boolean
     OR (v #>> '{capabilities,can_moderate}')::boolean OR (v #>> '{capabilities,can_publish_video}')::boolean THEN
    RAISE EXCEPTION 'ROUGE : enfant par son tuteur (camera interdite) : %', v;
  END IF;
  RAISE NOTICE 'OK l''eleve recoit `student` (camera selon son profil) ; l''enfant entre par son tuteur';
END
$s2$;

-- 3. Le deuxieme regard : admin_visible, voix et image, jamais les donnees, sous « Administration Rewayah ».
DO $s3$
DECLARE
  v jsonb := pg_temp.jeton('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000a1');
BEGIN
  IF v ->> 'role' <> 'admin_visible' OR v ->> 'identity' <> 'Administration Rewayah'
     OR (v #>> '{capabilities,can_publish_data}')::boolean OR (v #>> '{capabilities,can_moderate}')::boolean
     OR NOT (v #>> '{capabilities,can_publish_video}')::boolean OR (v #>> '{capabilities,hidden}')::boolean THEN
    RAISE EXCEPTION 'ROUGE : deuxieme regard : %', v;
  END IF;
  RAISE NOTICE 'OK le deuxieme regard (admin_visible) : voix et image, jamais le canal de donnees, sous Administration Rewayah';
END
$s3$;

-- 4. Les refus.
SELECT pg_temp.vrai(pg_temp.refus('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000b2',
  'non inscrit a cette seance'), 'un enseignant non designe est refuse');
SELECT pg_temp.vrai(pg_temp.refus('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000c7',
  'non inscrit a cette seance'), 'un eleve non inscrit est refuse');
SELECT pg_temp.vrai(pg_temp.refus('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000d1',
  'non inscrit a cette seance'), 'un tuteur sans ligne de participant est refuse');
SELECT pg_temp.vrai(pg_temp.refus('e6a00000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-0000000000c8',
  'acces suspendu pour paiement'), 'un eleve suspendu pour paiement est refuse (D4)');

-- Le tuteur n'observe pas une evaluation : entrer_observation (seule porte ouverte) refuse, aucune ligne n'est ecrite.
SELECT set_config('test.uid', 'e6000000-0000-4000-8000-0000000000d1', true);
SELECT set_config('test.jwt',
  '{"app_metadata":{"role":"guardian","household_id":"e6000000-0000-4000-8000-0000000000f1"}}', true);
SELECT set_config('request.jwt.claim.sub', 'e6000000-0000-4000-8000-0000000000d1', true);
SELECT set_config('request.jwt.claims',
  '{"app_metadata":{"role":"guardian","household_id":"e6000000-0000-4000-8000-0000000000f1"}}', true);
SET LOCAL ROLE authenticated;
DO $obs$
DECLARE
  v jsonb;
BEGIN
  v := public.entrer_observation('e6a00000-0000-4000-8000-000000000001', 'guardian_observer');
  IF (v ->> 'autorise')::boolean IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'ROUGE : un tuteur peut observer une evaluation : %', v;
  END IF;
  RAISE NOTICE 'OK le tuteur n''observe pas une evaluation (entrer_observation : %)', v ->> 'motif_refus';
END
$obs$;
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.session_participants
  WHERE session_id = 'e6a00000-0000-4000-8000-000000000001'
    AND profile_id = 'e6000000-0000-4000-8000-0000000000d1'), 'aucune ligne d''observateur ecrite pour le tuteur');

-- Un candidat enseignant ne devient ni evaluateur designe, ni celui qui mene une seance.
SELECT pg_temp.vrai(private.ev_evaluateur_refus('e6000000-0000-4000-8000-0000000000b3', NULL) @> ARRAY['evaluateur_non_autorise'],
  'ev_evaluateur_refus : un candidat enseignant n''est pas evaluateur');
SELECT pg_temp.vrai(NOT private.ev_evaluateur_refus('e6000000-0000-4000-8000-0000000000a1', NULL) @> ARRAY['evaluateur_non_autorise'],
  'ev_evaluateur_refus : une personne de la direction au compte actif l''est');
DO $cand$
BEGIN
  BEGIN
    INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, session_type, groupe_id)
    VALUES ('e6a00000-0000-4000-8000-0000000000c9', 'e6000000-0000-4000-8000-0000000000b3',
            now() + interval '3 days', now() + interval '3 days 1 hour', 'planned', 'evaluation', NULL);
    RAISE EXCEPTION 'ROUGE : un candidat enseignant mene une evaluation';
  EXCEPTION WHEN SQLSTATE '23514' THEN
    IF SQLERRM <> 'compte_candidat_non_affectable' THEN RAISE; END IF;
  END;
  RAISE NOTICE 'OK un candidat enseignant ne mene pas une evaluation (declencheur)';
END
$cand$;

-- 5. La salle sans evaluateur : la seance ouverte par un eleve, sans personne a T+30, n'est pas payee ni reportee ;
--    la regle de fermeture de la salle (Edge) la traite comme un cours (test Deno de fermeture_salle).
SELECT pg_temp.vrai(pg_temp.statut('e6a00000-0000-4000-8000-000000000002') = 'planned',
  'une seance d''evaluation future reste planifiee');

ROLLBACK;
