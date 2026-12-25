-- Un an de cours : le foyer mesuré (3 enfants, 3 classes) et une académie de 20 classes autour.
-- Données inventées, base d'essai locale seulement.
SET session_replication_role = replica;
CREATE TEMP TABLE c AS
SELECT g AS n, gen_random_uuid() AS groupe, gen_random_uuid() AS ens,
       (ARRAY[ARRAY[1,3,5],ARRAY[2,4,6],ARRAY[1,3,6]])[1 + (g % 3)][1] AS j1,
       (ARRAY[ARRAY[1,3,5],ARRAY[2,4,6],ARRAY[1,3,6]])[1 + (g % 3)][2] AS j2,
       (ARRAY[ARRAY[1,3,5],ARRAY[2,4,6],ARRAY[1,3,6]])[1 + (g % 3)][3] AS j3,
       8 + (g % 10) AS h
  FROM generate_series(1, 20) g;
CREATE TEMP TABLE e AS
SELECT c.n, k, gen_random_uuid() AS id,
       CASE WHEN c.n <= 3 AND k = 1 THEN '5e500000-0000-4000-8000-0000000000f1'::uuid ELSE gen_random_uuid() END AS foyer
  FROM c, generate_series(1, 4) k;
UPDATE e SET id = ('5e500000-0000-4000-8000-0000000000e' || n)::uuid WHERE n <= 3 AND k = 1;
INSERT INTO auth.users(id, email)
  SELECT id, 'e-' || n || '-' || k || '@test.invalid' FROM e
  UNION ALL SELECT ens, 'ens-' || n || '@test.invalid' FROM c
  UNION ALL SELECT '5e500000-0000-4000-8000-0000000000d1', 'tuteur@test.invalid';
INSERT INTO public.households(id, timezone) SELECT DISTINCT foyer, 'Europe/Paris' FROM e;
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  SELECT id, 'ES-ELV-' || n || '-' || k, 'student'::public.app_role, foyer, 'Eleve' || n || k, 'Essai', 'active'::public.account_status, 'female'::public.gender FROM e
  UNION ALL SELECT ens, 'ES-ENS-' || n, 'teacher'::public.app_role, NULL, 'Ens' || n, 'Essai', 'provisional_active'::public.account_status, 'male'::public.gender FROM c
  UNION ALL SELECT '5e500000-0000-4000-8000-0000000000d1', 'ES-TUT-1', 'guardian'::public.app_role, '5e500000-0000-4000-8000-0000000000f1', 'Tuteur', 'Essai', 'active'::public.account_status, 'female'::public.gender;
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) SELECT id, 'minor', 'standard' FROM e;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
  SELECT groupe, ens, 'enfant', 5, 'Classe ' || n, j1, h, 'Europe/Paris' FROM c;
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
  SELECT c.groupe, e.id, now() - interval '380 days' FROM e JOIN c USING (n);
CREATE TEMP TABLE s AS
SELECT gen_random_uuid() AS id, c.n, c.groupe, c.ens,
       (d + make_time(c.h, 0, 0)) AT TIME ZONE 'Europe/Paris' AS debut
  FROM c, generate_series(current_date - 365, current_date - 1, interval '1 day') d
 WHERE extract(isodow FROM d) IN (c.j1, c.j2, c.j3);
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id, finance_started_at, finance_ended_at)
  SELECT id, ens, debut, debut + interval '1 hour', 'ended', groupe, debut, debut + interval '1 hour' FROM s;
INSERT INTO public.session_participants(session_id, profile_id, role)
  SELECT id, ens, 'teacher'::public.participant_role FROM s
  UNION ALL SELECT s.id, e.id, 'student'::public.participant_role FROM s JOIN e USING (n);
-- Chacun entre, une coupure sur quatre, et sort.
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts)
  SELECT s.id, e.id, 'joined'::public.session_event_type, s.debut + interval '1 minute' FROM s JOIN e USING (n)
  UNION ALL SELECT s.id, e.id, 'left'::public.session_event_type, s.debut + interval '20 minutes' FROM s JOIN e USING (n) WHERE extract(doy FROM s.debut)::int % 4 = 0
  UNION ALL SELECT s.id, e.id, 'joined'::public.session_event_type, s.debut + interval '22 minutes' FROM s JOIN e USING (n) WHERE extract(doy FROM s.debut)::int % 4 = 0
  UNION ALL SELECT s.id, e.id, 'left'::public.session_event_type, s.debut + interval '59 minutes' FROM s JOIN e USING (n);
INSERT INTO public.point_seance(session_id, groupe_id, auteur_id, envoye_le, eleve_tire, page_arret)
  SELECT id, groupe, ens, debut + interval '65 minutes', NULL, 1 + (extract(doy FROM debut)::int % 600) FROM s;
INSERT INTO public.point_seance_eleves(session_id, student_id, reponse, tire)
  SELECT s.id, e.id, CASE WHEN extract(doy FROM s.debut)::int % 11 = 0 THEN 'a_renforcer' ELSE 'a_suivi' END, false FROM s JOIN e USING (n);
SET session_replication_role = origin;
ANALYZE;
SELECT 'classes', count(*) FROM public.groupes UNION ALL SELECT 'cours', count(*) FROM public.sessions
UNION ALL SELECT 'participants', count(*) FROM public.session_participants UNION ALL SELECT 'evenements', count(*) FROM public.session_events
UNION ALL SELECT 'cours du foyer', count(*) FROM public.session_participants sp JOIN public.profiles p ON p.id=sp.profile_id WHERE p.household_id='5e500000-0000-4000-8000-0000000000f1';
