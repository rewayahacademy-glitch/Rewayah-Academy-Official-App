-- Classes inventees, chacune avec son enseignant, ses eleves et un cours commence il y a vingt minutes (une heure de duree).
-- Lu par scenarios_cours_en_ce_moment.sql, concurrence_cours_signaux.sh et mesure_cours_en_ce_moment.sql.
--   pg_temp.p(classe, k) : l'enseignant (k = 0) ou l'eleve k ; pg_temp.s(classe) : son cours ; pg_temp.d() : la direction.
CREATE FUNCTION pg_temp.x(p text, i integer, k integer DEFAULT 0) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('ec' || p || '00000-0000-4000-8000-' || lpad(i::text, 6, '0') || lpad(k::text, 6, '0'))::uuid $$;
CREATE FUNCTION pg_temp.p(i integer, k integer DEFAULT 0) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT pg_temp.x('1', i, k) $$;
CREATE FUNCTION pg_temp.s(i integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT pg_temp.x('5', i) $$;
CREATE FUNCTION pg_temp.d() RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT pg_temp.x('d', 0) $$;
CREATE FUNCTION pg_temp.qui(p_qui uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_sub text := coalesce(p_qui::text, '');
        v_jwt text := CASE WHEN p_qui IS NULL THEN '' ELSE format('{"sub":"%s","app_metadata":{"role":"%s"}}', p_qui, p_role) END;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', v_sub, false); PERFORM set_config('test.uid', v_sub, false);
  PERFORM set_config('request.jwt.claims', v_jwt, false); PERFORM set_config('test.jwt', v_jwt, false);
END $$;
CREATE FUNCTION pg_temp.semer(p_classes integer, p_eleves integer) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i integer; k integer; v_ens text; v_avis text; v_debut timestamptz := date_trunc('second', now()) - interval '20 minutes';
BEGIN
  INSERT INTO auth.users (id, email) VALUES (pg_temp.d(), 'ec-direction@test.invalid');
  INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
  VALUES (pg_temp.d(), 'EC-DIR', 'admin', 'Direction', 'Test', 'active', 'male');
  SELECT version INTO v_ens FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_avis FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR i IN 1..p_classes LOOP
    INSERT INTO auth.users (id, email) SELECT pg_temp.p(i, z), 'ec-' || i || '-' || z || '@test.invalid' FROM generate_series(0, p_eleves) z;
    INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
    VALUES (pg_temp.p(i), 'EC-T' || i, 'teacher', 'Enseignant' || i, 'Test', 'provisional_active', 'male');
    INSERT INTO public.teacher_profiles (profile_id, kyc_status, languages) VALUES (pg_temp.p(i), 'approved', ARRAY['fr']);
    PERFORM pg_temp.qui(pg_temp.p(i), 'teacher');
    PERFORM public.signer_contrat(v_ens, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version) VALUES
      (pg_temp.p(i), 'recording_and_control_notice', v_avis),
      (pg_temp.p(i), 'teacher_conduct_code', public.code_conduite_version_requise()) ON CONFLICT DO NOTHING;
    PERFORM pg_temp.qui(NULL, NULL);
    UPDATE public.profiles SET account_status = 'active' WHERE id = pg_temp.p(i);
    INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
    VALUES (pg_temp.x('c', i), pg_temp.p(i), 'enfant', 5, 'Classe essai ' || i,
            extract(isodow FROM now() + interval '3 days')::int, 8 + i % 12, 'Europe/Paris', 'hommes', now() - interval '1 day');
    FOR k IN 1..p_eleves LOOP
      INSERT INTO public.households (id, timezone) VALUES (pg_temp.x('f', i, k), 'Europe/Paris');
      INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
      VALUES (pg_temp.p(i, k), 'EC-E' || i || '-' || k, 'student', pg_temp.x('f', i, k), 'Eleve' || k, 'Classe' || i, 'active',
              'male');
      INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
      VALUES (pg_temp.x('c', i), pg_temp.p(i, k), now() - interval '1 day' + k * interval '1 second');
    END LOOP;
    INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
    VALUES (pg_temp.s(i), pg_temp.p(i), v_debut, v_debut + interval '60 minutes', 'planned', 'standard', pg_temp.x('c', i), now() - interval '1 day');
    UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id = pg_temp.s(i);
    UPDATE public.sessions SET status = 'preflight' WHERE id = pg_temp.s(i);
    UPDATE public.sessions SET status = 'in_progress' WHERE id = pg_temp.s(i);
  END LOOP;
END $$;
-- L'instant « debut du cours + minutes », une entree, une sortie.
CREATE FUNCTION pg_temp.t(i integer, m numeric) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT started_at + m * interval '1 minute' FROM public.sessions WHERE id = pg_temp.s(i) $$;
CREATE FUNCTION pg_temp.ev(i integer, k integer, p_type text, m numeric) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  VALUES (pg_temp.s(i), pg_temp.p(i, k), p_type::public.session_event_type, pg_temp.t(i, m), 'livekit_webhook') $$;
