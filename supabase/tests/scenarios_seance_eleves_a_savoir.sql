-- SES-ELEVES (23/12/2026), migration 20261226370500_seance_eleves_a_savoir.sql : un fait au plus par eleve, dans l'ordre
-- nouveau, absent la derniere fois, a renforcer ; presence inconnue jamais dite « absent » ; remplacant sans fait ; les
-- autres refuses. Tout est annule a la fin.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
$$ SELECT ('5e5e0000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;

-- « Prenom=fait » de chaque eleve, dans l'ordre rendu ; « refus » sinon.
CREATE FUNCTION pg_temp.lu(p_qui text, p_role text, p_seance text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v jsonb; r text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', pg_temp.u(p_qui), 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', p_role))::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN
    v := public.seance_eleves_a_savoir(pg_temp.u(p_seance));
  EXCEPTION WHEN insufficient_privilege THEN
    RESET ROLE;
    RETURN 'refus';
  END;
  RESET ROLE;
  SELECT string_agg((x ->> 'prenom') || '=' || coalesce(x ->> 'fait', '-'), ' ' ORDER BY n) INTO r
    FROM jsonb_array_elements(v -> 'eleves') WITH ORDINALITY AS e(x, n);
  RETURN (CASE WHEN (v ->> 'remplacement')::boolean THEN 'remplacement ' ELSE '' END) || coalesce(r, '');
END $$;

CREATE FUNCTION pg_temp.egal(p_lu text, p_attendu text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_lu IS DISTINCT FROM p_attendu THEN
    RAISE EXCEPTION 'SES-ELEVES ROUGE : % (lu « % », attendu « % »)', p_label, p_lu, p_attendu;
  END IF;
  RAISE NOTICE 'ok : %', p_label;
END $$;

SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id) SELECT pg_temp.u(x) FROM unnest(ARRAY['1','2','3','11','12','13','14','15','21','31']) x;
INSERT INTO public.households (id) VALUES (pg_temp.u('901'));
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('1'), 'SE-T1', 'teacher', 'Titulaire', 'Se', 'active', 'male'),
  (pg_temp.u('2'), 'SE-T2', 'teacher', 'Remplacant', 'Se', 'active', 'male'),
  (pg_temp.u('3'), 'SE-T3', 'teacher', 'Autre', 'Se', 'active', 'male'),
  (pg_temp.u('31'), 'SE-A1', 'admin', 'Direction', 'Se', 'active', 'male');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, household_id) VALUES
  (pg_temp.u('11'), 'SE-E1', 'student', 'Aarif', 'Se', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('12'), 'SE-E2', 'student', 'Bilal', 'Se', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('13'), 'SE-E3', 'student', 'Hatim', 'Se', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('14'), 'SE-E4', 'student', 'Yanis', 'Se', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('15'), 'SE-E5', 'student', 'Zayd', 'Se', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('21'), 'SE-G1', 'guardian', 'Parent', 'Se', 'active', 'male', pg_temp.u('901'));
INSERT INTO public.groupes (id, teacher_id, type_public, weekday, hour_local, timezone_iana, libelle, seuil_max)
VALUES (pg_temp.u('c1'), pg_temp.u('1'), 'adulte', 3, 18, 'Asia/Riyadh', 'SE classe', 6);
-- 201 : il y a 7 jours, aucune entree enregistree ; 202 : il y a 3 jours, tenue ; 203 : la prochaine ; 204 : remplacee ;
-- 205 : la premiere de la classe, avant toutes.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id)
SELECT pg_temp.u(v.id), pg_temp.u('1'), now() + v.d, now() + v.d + interval '60 minutes', v.st::public.session_status,
       'standard', pg_temp.u('c1')
  FROM (VALUES ('201', interval '-7 days', 'ended'), ('202', interval '-3 days', 'ended'),
               ('203', interval '1 hour', 'planned'), ('204', interval '2 days', 'planned'),
               ('205', interval '-9 days', 'planned'), ('206', interval '-5 days', 'planned')) v(id, d, st);
-- Aarif a tout suivi ; Bilal absent a 202 et « a renforcer » ; Hatim present, « a renforcer » ; Yanis arrive pour 203 ;
-- Zayd absent, excuse.
INSERT INTO public.session_participants (session_id, profile_id, role)
SELECT pg_temp.u(s), pg_temp.u(e), 'student' FROM unnest(ARRAY['201','202','203','204','205','206']) s,
       unnest(ARRAY['11','12','13','15']) e;
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES (pg_temp.u('203'), pg_temp.u('14'), 'student');
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u('202'), pg_temp.u(e), t.k::public.session_event_type, now() - interval '3 days' + t.d, 'livekit_webhook'
  FROM unnest(ARRAY['1','11','13']) e, (VALUES ('joined', interval '1 minute'), ('left', interval '59 minutes')) t(k, d);
INSERT INTO public.point_seance (session_id, groupe_id, auteur_id) VALUES (pg_temp.u('202'), pg_temp.u('c1'), pg_temp.u('1'));
INSERT INTO public.point_seance_eleves (session_id, student_id, reponse, tire) VALUES
  (pg_temp.u('202'), pg_temp.u('11'), 'a_suivi', false), (pg_temp.u('202'), pg_temp.u('12'), 'a_renforcer', false),
  (pg_temp.u('202'), pg_temp.u('13'), 'a_renforcer', true);
INSERT INTO public.classe_position_reprise (groupe_id, support, page, session_id, presentee_par, presentee_le)
VALUES (pg_temp.u('c1'), 'mushaf', 42, pg_temp.u('202'), pg_temp.u('1'), now() - interval '3 days');
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le, origine)
VALUES (pg_temp.u('204'), 'remplacement_designe_admin', pg_temp.u('1'), pg_temp.u('2'), pg_temp.u('1'), gen_random_uuid(),
        now(), 'manuelle');
SET LOCAL session_replication_role = origin;

SELECT pg_temp.egal(pg_temp.lu('1', 'teacher', '203'),
  'Bilal=absent_derniere Hatim=a_renforcer Yanis=nouveau Zayd=absent_derniere Aarif=-',
  '1 : un fait au plus, ceux qui ont quelque chose a savoir d abord');
SELECT pg_temp.egal(pg_temp.lu('1', 'teacher', '206'), 'Aarif=- Bilal=- Hatim=- Zayd=-',
  '2 : derniere seance sans aucune entree enregistree : presence inconnue, personne n est dit absent');
SELECT pg_temp.egal(pg_temp.lu('1', 'teacher', '205'), 'Aarif=- Bilal=- Hatim=- Zayd=-',
  '3 : premiere seance de la classe : personne n est nouveau');
SELECT pg_temp.egal(pg_temp.lu('2', 'teacher', '204'), 'remplacement Aarif=- Bilal=- Hatim=- Zayd=-',
  '4 : le remplacant lit les prenoms, aucun fait');
SELECT pg_temp.egal(pg_temp.lu('1', 'teacher', '204'), 'refus', '5 : le titulaire remplace n enseigne pas cette seance');
SELECT pg_temp.egal(pg_temp.lu('3', 'teacher', '203'), 'refus', '6 : un autre enseignant est refuse');
SELECT pg_temp.egal(pg_temp.lu('11', 'student', '203'), 'refus', '7 : un eleve est refuse');
SELECT pg_temp.egal(pg_temp.lu('21', 'guardian', '203'), 'refus', '7 bis : un parent est refuse');
SELECT pg_temp.egal(pg_temp.lu('31', 'admin', '203'), 'refus', '7 ter : la direction est refusee');
SELECT pg_temp.egal(pg_temp.lu('1', 'teacher', '999'), 'refus', '8 : une seance inconnue, la meme reponse');
SELECT pg_temp.egal((NOT has_function_privilege('anon', 'public.seance_eleves_a_savoir(uuid)', 'EXECUTE'))::text, 'true',
  '9 : anon n appelle pas');

SELECT pg_temp.lu('2', 'teacher', '204');
SET LOCAL ROLE authenticated;
SELECT pg_temp.egal((public.seance_eleves_a_savoir(pg_temp.u('204')) -> 'reprise' ->> 'page')
    || ' ' || (public.seance_eleves_a_savoir(pg_temp.u('204')) -> 'reprise' ->> 'vue_le')::timestamptz::date,
  '42 ' || (now() - interval '3 days')::date, '10 : la page de reprise et son jour, remplacant compris');
RESET ROLE;

-- « En direct » : l'enseignant est-il dans la salle ?
CREATE FUNCTION pg_temp.salle(p_qui text, p_role text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE r boolean;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', pg_temp.u(p_qui), 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', p_role))::text, true);
  SET LOCAL ROLE authenticated;
  r := public.seance_je_suis_en_salle(pg_temp.u('203'));
  RESET ROLE;
  RETURN r::text;
END $$;
CREATE FUNCTION pg_temp.trace(p_qui text, p_type text, p_il_y_a interval) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  VALUES (pg_temp.u('203'), pg_temp.u(p_qui), p_type::public.session_event_type, now() - p_il_y_a, 'livekit_webhook')
$$;
SET LOCAL session_replication_role = replica;
UPDATE public.sessions SET status = 'in_progress', started_at = now() - interval '20 minutes' WHERE id = pg_temp.u('203');
SELECT pg_temp.trace('11', 'joined', interval '15 minutes');
SELECT pg_temp.egal(pg_temp.salle('1', 'teacher'), 'false', '11 : un eleve seul est entre, pas l enseignant');
SELECT pg_temp.trace('1', 'joined', interval '14 minutes');
SELECT pg_temp.egal(pg_temp.salle('1', 'teacher'), 'true', '12 : il est dans la salle');
SELECT pg_temp.trace('1', 'joined', interval '10 minutes');
SELECT pg_temp.trace('1', 'left', interval '9 minutes');
SELECT pg_temp.egal(pg_temp.salle('1', 'teacher'), 'true', '13 : sorti d un appareil, encore la sur l autre');
SELECT pg_temp.trace('1', 'left', interval '1 minute');
SELECT pg_temp.egal(pg_temp.salle('1', 'teacher'), 'false', '14 : il vient de sortir');
SELECT pg_temp.egal(pg_temp.salle('3', 'teacher') || pg_temp.salle('11', 'student'), 'falsefalse',
  '15 : un autre enseignant, un eleve : rien');
SELECT pg_temp.trace('1', 'joined', interval '30 seconds');
UPDATE public.sessions SET status = 'ended', ended_at = now() WHERE id = pg_temp.u('203');
SELECT pg_temp.egal(pg_temp.salle('1', 'teacher'), 'false', '16 : seance finie');
SELECT pg_temp.egal((NOT has_function_privilege('anon', 'public.seance_je_suis_en_salle(uuid)', 'EXECUTE'))::text, 'true',
  '17 : anon n appelle pas');
SET LOCAL session_replication_role = origin;

ROLLBACK;
