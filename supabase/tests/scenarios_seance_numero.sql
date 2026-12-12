-- P6-SEANCE-NUMERO : rang d'une seance dans sa classe (`seance_numero`) lu par
-- mes_seances_v (famille) et mes_seances_enseignant_v (enseignant).
-- Une classe, trois seances dont une annulee : rangs 1 et 2, NULL pour
-- l'annulee. Donnees inventees, tout est annule a la fin.
\o /dev/null
BEGIN;
\ir _acl_photo.sql
GRANT SELECT ON public.mes_seances_v, public.mes_seances_enseignant_v TO authenticated;

CREATE FUNCTION pg_temp.qui_foyer(p_id uuid, p_role text, p_foyer uuid) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := pg_catalog.json_build_object('app_metadata',
    pg_catalog.json_build_object('role', p_role, 'household_id', p_foyer))::text;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui_foyer(uuid, text, uuid), pg_temp.vrai(boolean, text)
  TO authenticated;

INSERT INTO auth.users(id, email) VALUES
 ('d1700000-0000-4000-8000-0000000000b1','sn-t1@test.invalid'),
 ('d1700000-0000-4000-8000-0000000000d1','sn-g1@test.invalid'),
 ('d1700000-0000-4000-8000-0000000000e1','sn-e1@test.invalid');
INSERT INTO public.households(id, timezone) VALUES
 ('d1700000-0000-4000-8000-0000000000f1','Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 ('d1700000-0000-4000-8000-0000000000b1','SN-ENS-0001','teacher',NULL,'Maryam','SN','provisional_active','female'),
 ('d1700000-0000-4000-8000-0000000000d1','SN-TUT-0001','guardian','d1700000-0000-4000-8000-0000000000f1','Amina','SN','active','female'),
 ('d1700000-0000-4000-8000-0000000000e1','SN-ELV-0001','student','d1700000-0000-4000-8000-0000000000f1','Yasmine','SN','active','female');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) VALUES
 ('d1700000-0000-4000-8000-0000000000e1','minor','child');
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 ('d1700000-0000-4000-8000-0000000000c1','d1700000-0000-4000-8000-0000000000b1','enfant',5,'An-Nour SN',1,9,'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES
 ('d1700000-0000-4000-8000-0000000000c1','d1700000-0000-4000-8000-0000000000e1');
DELETE FROM public.session_participants sp USING public.sessions s
 WHERE sp.session_id = s.id AND s.groupe_id = 'd1700000-0000-4000-8000-0000000000c1';
DELETE FROM public.sessions WHERE groupe_id = 'd1700000-0000-4000-8000-0000000000c1';
-- 501 : tenue ; 502 : annulee (entre les deux) ; 503 : prevue.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id) VALUES
 ('d1700000-0000-4000-8000-000000000501','d1700000-0000-4000-8000-0000000000b1',
  now() - interval '7 days', now() - interval '7 days' + interval '45 minutes', 'ended',
  'd1700000-0000-4000-8000-0000000000c1'),
 ('d1700000-0000-4000-8000-000000000502','d1700000-0000-4000-8000-0000000000b1',
  now() + interval '1 day', now() + interval '1 day 45 minutes', 'canceled',
  'd1700000-0000-4000-8000-0000000000c1'),
 ('d1700000-0000-4000-8000-000000000503','d1700000-0000-4000-8000-0000000000b1',
  now() + interval '2 days', now() + interval '2 days 45 minutes', 'planned',
  'd1700000-0000-4000-8000-0000000000c1');
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT s.id, 'd1700000-0000-4000-8000-0000000000e1', 'student'
  FROM public.sessions s WHERE s.groupe_id = 'd1700000-0000-4000-8000-0000000000c1';

-- Enseignant : une ligne par seance.
SELECT pg_temp.qui_foyer('d1700000-0000-4000-8000-0000000000b1','teacher',NULL::uuid);
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT seance_numero FROM public.mes_seances_enseignant_v
  WHERE session_id = 'd1700000-0000-4000-8000-000000000501') = 1, 'enseignant : la premiere seance est la 1');
SELECT pg_temp.vrai((SELECT seance_numero FROM public.mes_seances_enseignant_v
  WHERE session_id = 'd1700000-0000-4000-8000-000000000503') = 2, 'enseignant : l annulee ne compte pas, la suivante est la 2');
SELECT pg_temp.vrai((SELECT seance_numero IS NULL FROM public.mes_seances_enseignant_v
  WHERE session_id = 'd1700000-0000-4000-8000-000000000502'), 'enseignant : une seance annulee n a pas de rang');
RESET ROLE;

-- Famille.
SELECT pg_temp.qui_foyer('d1700000-0000-4000-8000-0000000000d1','guardian','d1700000-0000-4000-8000-0000000000f1');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT seance_numero FROM public.mes_seances_v
  WHERE session_id = 'd1700000-0000-4000-8000-000000000501') = 1, 'famille : rang 1');
SELECT pg_temp.vrai((SELECT seance_numero FROM public.mes_seances_v
  WHERE session_id = 'd1700000-0000-4000-8000-000000000503') = 2, 'famille : rang 2');
SELECT pg_temp.vrai((SELECT seance_numero IS NULL FROM public.mes_seances_v
  WHERE session_id = 'd1700000-0000-4000-8000-000000000502'), 'famille : annulee sans rang');
RESET ROLE;

ROLLBACK;
