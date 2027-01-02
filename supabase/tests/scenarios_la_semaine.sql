-- LA SEMAINE (20261226402500) : mes cours ou un eleve a prevenu, pour l'enseignante, la famille et la direction.
-- Deux classes, deux foyers, des cours demain, dans trois jours et dans vingt jours.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'LA-SEMAINE ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'LA-SEMAINE OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('5e500000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.qui(p text, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_id text := CASE WHEN p IS NULL THEN '' ELSE pg_temp.u(p)::text END;
  v_foyer text := (SELECT household_id::text FROM public.profiles WHERE id = pg_temp.u(p));
  v_jwt text := CASE WHEN p IS NULL THEN '' ELSE pg_catalog.json_build_object('app_metadata',
    pg_catalog.json_strip_nulls(pg_catalog.json_build_object('role', p_role, 'household_id', v_foyer)))::text END;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', v_id, true);
  PERFORM set_config('test.uid', v_id, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
END $$;
-- Ce que la personne connectee lit : « seance:eleve », dans l'ordre.
CREATE FUNCTION pg_temp.lu() RETURNS text
LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.string_agg(right(x ->> 'seance', 3) || ':' || right(x ->> 'eleve', 2), ',' ORDER BY x ->> 'seance', x ->> 'eleve'), '')
    FROM pg_catalog.jsonb_array_elements(public.absences_annoncees_de_mes_cours()) x $$;

INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'la-semaine-' || x || '@test.invalid' FROM unnest(ARRAY['1','2','13','11','12','14','21','22']) AS x;
INSERT INTO public.households (id, timezone) SELECT pg_temp.u('90' || x), 'Europe/Paris' FROM unnest(ARRAY['1','2']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x), 'LSEM-' || x, 'teacher'::public.app_role, NULL::uuid, 'Enseignante' || x, 'Essai', 'provisional_active'::public.account_status, 'female'::public.gender
  FROM unnest(ARRAY['1','2']) AS x
UNION ALL SELECT pg_temp.u('13'), 'LSEM-13', 'admin', NULL, 'Direction', 'Essai', 'active', 'female'
UNION ALL SELECT pg_temp.u(x || '1'), 'LSEM-' || x || '1', 'guardian', pg_temp.u('90' || x), 'Tuteur' || x, 'Essai', 'active', 'female'
  FROM unnest(ARRAY['1','2']) AS x
UNION ALL SELECT pg_temp.u(x), 'LSEM-' || x, 'student', pg_temp.u('90' || left(x, 1)), 'Eleve' || x, 'Essai', 'active', 'female'
  FROM unnest(ARRAY['12','14','22']) AS x;
UPDATE public.households h SET primary_guardian_id = pg_temp.u(x || '1') FROM unnest(ARRAY['1','2']) AS x WHERE h.id = pg_temp.u('90' || x);
INSERT INTO public.student_profiles (profile_id) SELECT id FROM public.profiles WHERE id::text LIKE '5e500000-%' AND role = 'student';
INSERT INTO public.teacher_profiles (profile_id, kyc_status) SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE '5e500000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t text; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOREACH v_t IN ARRAY ARRAY['1','2'] LOOP
    PERFORM pg_temp.qui(v_t, 'teacher');
    PERFORM public.signer_contrat(v_nda, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (pg_temp.u(v_t), 'recording_and_control_notice', v_notice), (pg_temp.u(v_t), 'teacher_conduct_code', public.code_conduite_version_requise())
    ON CONFLICT DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = pg_temp.u(v_t);
  END LOOP;
END
$contrats$;
SELECT pg_temp.qui(NULL, NULL);

-- Un creneau a six jours d'ici : les cours que la classe cree d'elle-meme ne sont pas couverts par l'absence ci-dessous.
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u('10' || x), pg_temp.u(x), 'enfant', 5, 'Classe semaine ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '6 days')::int, 18, 'Europe/Paris', 'femmes', now() - interval '1 day'
  FROM unnest(ARRAY['1','2']) AS x;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u('10' || left(x, 1)), pg_temp.u(x), now() - interval '1 day' FROM unnest(ARRAY['12','14','22']) AS x;
-- Classe 1 : demain (201), dans trois jours (202), dans vingt jours (203) ; classe 2 : demain (211).
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
SELECT pg_temp.u(s), pg_temp.u(e), d, d + interval '45 minutes', 'planned', 'child', pg_temp.u('10' || e), now() - interval '1 day'
  FROM (VALUES ('201', '1', now() + interval '1 day'), ('202', '1', now() + interval '3 days'),
               ('203', '1', now() + interval '20 days'), ('211', '2', now() + interval '1 day')) v(s, e, d);
INSERT INTO public.session_participants (session_id, profile_id, role)
SELECT pg_temp.u(s), pg_temp.u(e), 'student'
  FROM (VALUES ('201','12'),('201','14'),('202','12'),('202','14'),('203','12'),('211','22')) v(s, e)
ON CONFLICT DO NOTHING;
INSERT INTO public.absences_eleve (eleve_id, du, au, fuseau, debut_le, fin_le, motif, notee_par)
SELECT pg_temp.u(e), d::date, a::date, 'Europe/Paris', d, a, 'Malade', pg_temp.u('13')
  FROM (VALUES ('12', now() + interval '12 hours', now() + interval '36 hours'),
               ('12', now() + interval '19 days', now() + interval '21 days'),
               ('22', now() + interval '12 hours', now() + interval '36 hours')) v(e, d, a);

SELECT pg_temp.qui('1', 'teacher');
SELECT pg_temp.vrai(pg_temp.lu() = '201:12', 'l''enseignante lit qui a prevenu, pour ses cours seulement, pas ceux dans vingt jours');
SELECT pg_temp.vrai(public.absences_annoncees_de_mes_cours()::text NOT LIKE '%Malade%', 'jamais le motif');
SELECT pg_temp.qui('2', 'teacher');
SELECT pg_temp.vrai(pg_temp.lu() = '211:22', 'une autre enseignante ne lit que les siens');
SELECT pg_temp.qui('11', 'guardian');
SELECT pg_temp.vrai(pg_temp.lu() = '201:12', 'la famille lit l''absence de son enfant');
SELECT pg_temp.qui('21', 'guardian');
SELECT pg_temp.vrai(pg_temp.lu() = '211:22', 'une autre famille ne lit pas celle-la');
SELECT pg_temp.qui('12', 'student');
SELECT pg_temp.vrai(pg_temp.lu() = '201:12', 'l''eleve lit la sienne');
SELECT pg_temp.qui('14', 'student');
SELECT pg_temp.vrai(pg_temp.lu() = '', 'son frere, dans la meme classe, ne lit pas la sienne');
SELECT pg_temp.qui('13', 'admin');
SELECT pg_temp.vrai(pg_temp.lu() = '', 'la direction a sa propre lecture');
SELECT pg_temp.qui(NULL, NULL);
SELECT pg_temp.vrai(pg_temp.lu() = '', 'personne de connecte : rien');

UPDATE public.absences_eleve SET annulee_le = now(), annulee_par = pg_temp.u('13') WHERE eleve_id = pg_temp.u('12');
SELECT pg_temp.qui('11', 'guardian');
SELECT pg_temp.vrai(pg_temp.lu() = '', 'une absence annulee disparait');
SELECT pg_temp.qui(NULL, NULL);
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.absences_annoncees_de_mes_cours()', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.absences_annoncees_de_mes_cours()', 'EXECUTE')
  AND (SELECT p.provolatile = 's' FROM pg_proc p WHERE p.oid = 'public.absences_annoncees_de_mes_cours()'::regprocedure), 'droits ; lecture seule');
ROLLBACK;
