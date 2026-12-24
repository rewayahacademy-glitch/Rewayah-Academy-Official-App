-- FAMILLE-COMPTE-ELEVES (23/12/2026), migration 20261226220000_famille_compte_eleves.sql.
-- Rouge sans la migration, vert avec : un foyer qui a deux membres dans une classe de quatre lit « 4 », pas « 8 ».
-- Inchanges : l'eleve parti ne compte pas ; un foyer a un seul membre lit le meme nombre ; un autre foyer ne lit rien.
-- Tout est annule a la fin.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
$$ SELECT ('9ce10000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;

CREATE FUNCTION pg_temp.lu(p_id uuid, p_role text, p_foyer uuid) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', p_role, 'household_id', p_foyer))::text, true);
  SET LOCAL ROLE authenticated;
  SELECT string_agg(nb_membres::text, ',') INTO v FROM public.mes_groupes_famille_v WHERE groupe_id = pg_temp.u('c1');
  RESET ROLE;
  RETURN coalesce(v, 'rien');
END $$;

CREATE FUNCTION pg_temp.egal(p_lu text, p_attendu text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_lu IS DISTINCT FROM p_attendu THEN
    RAISE EXCEPTION 'FAMILLE-COMPTE-ELEVES ROUGE : % (lu %, attendu %)', p_label, p_lu, p_attendu;
  END IF;
  RAISE NOTICE 'ok : %', p_label;
END $$;

SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id) SELECT pg_temp.u(x) FROM unnest(ARRAY['1','2','3','4','5','6','7','8','9']) x;
INSERT INTO public.households (id) VALUES (pg_temp.u('f1')), (pg_temp.u('f2')), (pg_temp.u('f3'));
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('1'), 'FC-ENS', 'teacher',  NULL,             'Ens', 'Fc', 'active', 'male'),
  (pg_temp.u('2'), 'FC-T1',  'guardian', pg_temp.u('f1'), 'T1',  'Fc', 'active', 'male'),
  (pg_temp.u('3'), 'FC-E1',  'student',  pg_temp.u('f1'), 'E1',  'Fc', 'active', 'male'),
  (pg_temp.u('4'), 'FC-E2',  'student',  pg_temp.u('f1'), 'E2',  'Fc', 'active', 'male'),
  (pg_temp.u('5'), 'FC-E3',  'student',  pg_temp.u('f2'), 'E3',  'Fc', 'active', 'male'),
  (pg_temp.u('6'), 'FC-E4',  'student',  pg_temp.u('f2'), 'E4',  'Fc', 'active', 'male'),
  (pg_temp.u('7'), 'FC-E5',  'student',  pg_temp.u('f2'), 'E5',  'Fc', 'active', 'male'),
  (pg_temp.u('8'), 'FC-T3',  'guardian', pg_temp.u('f3'), 'T3',  'Fc', 'active', 'male'),
  (pg_temp.u('9'), 'FC-E6',  'student',  pg_temp.u('f3'), 'E6',  'Fc', 'active', 'male');
INSERT INTO public.groupes (id, teacher_id, type_public, weekday, hour_local, timezone_iana, libelle, seuil_max)
VALUES (pg_temp.u('c1'), pg_temp.u('1'), 'enfant', 3, 18, 'Asia/Riyadh', 'FC classe', 6);
-- Quatre eleves presents (deux du foyer 1), un cinquieme parti.
INSERT INTO public.groupe_membres (groupe_id, student_id)
SELECT pg_temp.u('c1'), pg_temp.u(x) FROM unnest(ARRAY['3','4','5','6']) x;
INSERT INTO public.groupe_membres (groupe_id, student_id, left_at, left_by, left_reason)
VALUES (pg_temp.u('c1'), pg_temp.u('7'), now(), pg_temp.u('1'), 'essai');
SET LOCAL session_replication_role = origin;

SELECT pg_temp.egal(pg_temp.lu(pg_temp.u('2'), 'guardian', pg_temp.u('f1')), '4', '1 : le foyer de deux eleves lit 4');
SELECT pg_temp.egal(pg_temp.lu(pg_temp.u('3'), 'student', pg_temp.u('f1')), '4', '2 : l eleve lit 4');
SELECT pg_temp.egal(pg_temp.lu(pg_temp.u('8'), 'guardian', pg_temp.u('f3')), 'rien', '3 : un autre foyer ne lit rien');

ROLLBACK;
