-- L'élève et sa famille lisent l'enseignant qui donne la séance (migration 20261226340000).
--  1. sans remplacement : aucune colonne « remplacant » remplie, l'enseignant prévu comme avant ;
--  2. remplacement pris : l'élève et son tuteur lisent le remplaçant, son titre, son matricule ; teacher_id ne change pas ;
--  3. l'autre séance du même titulaire ne change pas ;
--  4. l'enseignant prévu entre le premier après la prise : c'est lui qui donne le cours, plus de remplaçant ;
--  5. un tuteur d'un autre foyer et un autre enseignant n'apprennent rien ; anon n'exécute pas la fonction ;
--  6. l'absence déclarée après la prise (personne pour l'instant) : l'enseignant prévu ;
--  7. WhatsApp : pas de message d'absence pour un cours non tenu ou une panne ; une vraie absence le propose toujours ;
--  8. la migration se rejoue.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated, anon;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'titulaire', pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
INSERT INTO ids SELECT 'remplacant', pg_temp.mk_ens('female', ARRAY['francais'], 'Remplacante');
INSERT INTO ids SELECT 'autre', pg_temp.mk_ens('female', ARRAY['francais'], 'Autre');
INSERT INTO ids SELECT 'e1', pg_temp.mk_eleve('Yasmine', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 'e2', pg_temp.mk_eleve('Ilyes', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 't1', pg_temp.mk_tuteur(pg_temp.foyer_de(pg_temp.i('e1')));
INSERT INTO ids SELECT 't2', pg_temp.mk_tuteur(pg_temp.foyer_de(pg_temp.i('e2')));
INSERT INTO ids VALUES ('s1', gen_random_uuid()), ('s2', gen_random_uuid()), ('sv', gen_random_uuid()), ('c1', gen_random_uuid()),
                       ('direction', gen_random_uuid());

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i('direction'));
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status)
VALUES (pg_temp.i('direction'), 'FXD' || pg_temp.alea(13), 'admin', 'Direction', 'Fixture', 'active');
UPDATE public.teacher_profiles SET titre = 'sayyida' WHERE profile_id = pg_temp.i('remplacant');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status) VALUES
  (pg_temp.i('s1'), pg_temp.i('titulaire'), now() - interval '10 minutes', now() + interval '50 minutes', 'in_progress'),
  (pg_temp.i('s2'), pg_temp.i('titulaire'), now() + interval '1 day', now() + interval '1 day 1 hour', 'planned'),
  (pg_temp.i('sv'), pg_temp.i('titulaire'), now() - interval '3 days', now() - interval '3 days' + interval '1 hour',
   'teacher_absent');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES (pg_temp.i('c1'), pg_temp.i('titulaire'), 'enfant', 6, 'Classe d''essai', 1, 18, 'Europe/Paris');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.i('c1'), pg_temp.i('e1'), now() - interval '90 days');
UPDATE public.sessions SET groupe_id = pg_temp.i('c1') WHERE id = pg_temp.i('sv');
INSERT INTO public.session_participants (session_id, profile_id, role)
  SELECT s.id, pg_temp.i('e1'), 'student' FROM ids s WHERE s.cle IN ('s1', 's2', 'sv');
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text, p_foyer uuid DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'aal', 'aal2', 'app_metadata',
                    json_build_object('role', p_role, 'household_id', p_foyer))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('test.uid', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('test.jwt', v, true);
END $$;
-- « prévu/remplaçant/titre » de la séance lue.
CREATE FUNCTION pg_temp.lit(p_seance text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  SET LOCAL ROLE authenticated;
  SELECT string_agg(teacher_first_name || '/' || coalesce(remplacant_first_name, '-') || '/' || coalesce(remplacant_titre, '-')
                    || '/' || (remplacant_immutable_id IS NOT NULL AND remplacant_id IS NOT NULL)::text, ' ') INTO v
    FROM public.mes_seances_v WHERE session_id = pg_temp.i(p_seance);
  RESET ROLE;
  RETURN coalesce(v, '');
END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % »)', p_label, p; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.evenement(p_quoi text, p_qui text, p_il_y_a interval) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
                                           acteur_id, cle_idempotence, cree_le)
  VALUES (pg_temp.i('s1'), p_quoi, pg_temp.i('titulaire'), CASE WHEN p_quoi <> 'absence_declaree' THEN pg_temp.i(p_qui) END, pg_temp.i('titulaire'), gen_random_uuid(),
          now() - p_il_y_a);
$$;

SELECT pg_temp.qui('e1', 'student');
SELECT pg_temp.egal(pg_temp.lit('s1'), 'Titulaire/-/-/false', '1 sans remplacement, l enseignant prevu');

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.evenement('remplacement_pris', 'remplacant', interval '5 minutes');
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.egal(pg_temp.lit('s1'), 'Titulaire/Remplacante/sayyida/true', '2 l eleve lit le remplacant et son titre');
SELECT pg_temp.egal(pg_temp.lit('s2'), 'Titulaire/-/-/false', '3 l autre seance ne change pas');
SELECT pg_temp.qui('t1', 'guardian', pg_temp.foyer_de(pg_temp.i('e1')));
SELECT pg_temp.egal(pg_temp.lit('s1'), 'Titulaire/Remplacante/sayyida/true', '2 son tuteur aussi');
SELECT pg_temp.egal(public.enseignant_remplacant_seance(pg_temp.i('s1'))::text, pg_temp.i('remplacant')::text,
                    '2 la fonction rend le remplacant');
SELECT pg_temp.qui('t2', 'guardian', pg_temp.foyer_de(pg_temp.i('e2')));
SELECT pg_temp.egal(pg_temp.lit('s1') || coalesce(public.enseignant_remplacant_seance(pg_temp.i('s1'))::text, ''), '',
                    '5 un autre foyer n apprend rien');
SELECT pg_temp.qui('autre', 'teacher');
SELECT pg_temp.egal(pg_temp.lit('s1') || coalesce(public.enseignant_remplacant_seance(pg_temp.i('s1'))::text, ''), '',
                    '5 un autre enseignant non plus');
SELECT pg_temp.egal(has_function_privilege('anon', 'public.enseignant_remplacant_seance(uuid)', 'EXECUTE')::text, 'false',
                    '5 anon n execute rien');

SELECT pg_temp.qui('e1', 'student');
SAVEPOINT retour;
SET LOCAL session_replication_role = 'replica';
INSERT INTO public.video_token_grants (session_id, profile_id, role, provider, can_publish, can_publish_video, can_publish_data,
                                       emis_le, expire_le)
VALUES (pg_temp.i('s1'), pg_temp.i('titulaire'), 'teacher', 'cloud', true, true, true, now() - interval '2 minutes', now() + interval '1 hour');
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.egal(pg_temp.lit('s1'), 'Titulaire/-/-/false', '4 l enseignant prevu est entre le premier');
ROLLBACK TO SAVEPOINT retour;
SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.evenement('absence_declaree', 'autre', interval '1 minute');
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.egal(pg_temp.lit('s1'), 'Titulaire/-/-/false', '6 personne n a pris : l enseignant prevu');

CREATE FUNCTION pg_temp.absence() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  SELECT m INTO v FROM jsonb_array_elements(public.whatsapp_modeles_eleve(pg_temp.i('e1'), 'fr') -> 'modeles') m
   WHERE m ->> 'code' = 'absence';
  RESET ROLE;
  RETURN coalesce(v ->> 'raison', 'possible');
END $$;
SELECT pg_temp.qui('direction', 'admin');
SELECT pg_temp.egal(pg_temp.absence(), 'sans_absence', '7 un cours non tenu n est pas une absence');
SET LOCAL session_replication_role = 'replica';
UPDATE public.sessions SET status = 'tech_failure' WHERE id = pg_temp.i('sv');
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.egal(pg_temp.absence(), 'sans_absence', '7 une panne non plus');
SET LOCAL session_replication_role = 'replica';
UPDATE public.sessions SET status = 'ended' WHERE id = pg_temp.i('sv');
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.egal(pg_temp.absence(), 'possible', '7 une vraie absence le propose toujours');

\ir ../migrations/20261226340000_enseignant_effectif_eleve.sql
SELECT pg_temp.qui('e1', 'student');
SELECT pg_temp.egal(pg_temp.lit('s1'), 'Titulaire/-/-/false', '8 la migration se rejoue');
ROLLBACK;
