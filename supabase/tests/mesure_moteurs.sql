-- Mesure des temps des moteurs (MOTEURS.md §3.7, §4.7, §5.7) : 5 000 eleves, 500 classes, 200 enseignants.
-- Outil de mesure, PAS un scenario de CI (un temps depend de la machine). Tout est annule a la fin.
-- Usage : psql -f mesure_moteurs.sql sur une base neuve apres stub_auth.sql et toutes les migrations.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL session_replication_role = replica;

INSERT INTO auth.users (id, email) SELECT gen_random_uuid(), 'm' || g || '@example.test' FROM generate_series(1, 1) g;

CREATE TEMP TABLE m_ens AS SELECT gen_random_uuid() AS id, g AS n FROM generate_series(1, 200) g;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, created_at)
SELECT id, 'MT' || lpad(n::text, 14, '0'), 'teacher', 'Ens' || n, 'Mesure', 'active', CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       now() - make_interval(days => n) FROM m_ens;
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status, timezone_iana, weekly_hours_cap)
SELECT id, 'FR', ARRAY['francais'], 'approved', 'Europe/Paris', 40 FROM m_ens;
INSERT INTO public.weekly_availability (profile_id, weekday, hour_local, timezone_iana)
SELECT e.id, d, h, 'Europe/Paris' FROM m_ens e, generate_series(1, 7) d, generate_series(14, 20) h;

CREATE TEMP TABLE m_cl AS SELECT gen_random_uuid() AS id, g AS n FROM generate_series(1, 500) g;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, created_at, langue_code, etat, genre_public, niveau)
SELECT c.id, (SELECT e.id FROM m_ens e WHERE e.n = 1 + (c.n % 200)), 'enfant', 5, 'Classe mesure ' || c.n, 1 + (c.n % 7), 14 + (c.n % 7), 'Europe/Paris',
       now() - make_interval(mins => c.n), 'francais', 'active', 'femmes',
       (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (c.n % 5)]
  FROM m_cl c;
INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local)
SELECT c.id, 1 + ((c.n + 2) % 7), 14 + (c.n % 7) FROM m_cl c;
INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local)
SELECT c.id, 1 + ((c.n + 4) % 7), 14 + (c.n % 7) FROM m_cl c;

CREATE TEMP TABLE m_el AS SELECT gen_random_uuid() AS id, gen_random_uuid() AS foyer, g AS n FROM generate_series(1, 5000) g;
INSERT INTO public.households (id) SELECT foyer FROM m_el;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at)
SELECT id, 'ME' || lpad(n::text, 14, '0'), 'student', foyer, 'Eleve' || n, 'Mesure', 'active', 'female', now() - make_interval(mins => n) FROM m_el;
INSERT INTO public.student_profiles (profile_id, student_type, cohorte, langue_cours, niveau_declare, avatar_storage_key)
SELECT id, 'minor', 'enfant_6_9', 'francais',
       (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (n % 5)], 'avatars/x.jpg' FROM m_el;
-- 1 500 eleves en classe (3 par classe), 3 500 sans classe avec un voeu
INSERT INTO public.groupe_membres (groupe_id, student_id)
SELECT c.id, e.id FROM m_el e JOIN m_cl c ON c.n = 1 + ((e.n - 1) % 500) WHERE e.n <= 1500;
INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, etat, niveau_declare, created_at)
SELECT e.id, 'enfant', 'francais', 'Europe/Paris', ARRAY[1 + (e.n % 7), 1 + ((e.n + 2) % 7)]::smallint[], ARRAY[14 + (e.n % 7), 14 + (e.n % 7)]::smallint[],
       'personnalisee', 'envoyee', (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (e.n % 5)],
       now() - make_interval(mins => e.n)
  FROM m_el e WHERE e.n > 1500;
ANALYZE public.groupes; ANALYZE public.groupe_membres; ANALYZE public.profiles; ANALYZE public.student_profiles;
RESET session_replication_role;

-- Temps CPU du processus du serveur (utime + stime de /proc/self/stat, en millisecondes) : il ne depend pas de la charge
-- de la machine, contrairement au temps d'horloge (superutilisateur requis ; Linux).
CREATE FUNCTION pg_temp.cpu_ms() RETURNS numeric LANGUAGE sql AS $$
  SELECT ((string_to_array(substr(f, strpos(f, ')') + 2), ' '))[12]::numeric + (string_to_array(substr(f, strpos(f, ')') + 2), ' '))[13]::numeric) * 10
    FROM (SELECT pg_read_file('/proc/self/stat') AS f) z $$;
CREATE TEMP TABLE m_t (moteur text, ms numeric, cpu numeric, budget_ms integer);
CREATE FUNCTION pg_temp.mesurer(p_moteur text, p_budget integer, p_f text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE c0 numeric; t0 timestamptz; r jsonb;
BEGIN
  c0 := pg_temp.cpu_ms(); t0 := clock_timestamp();
  EXECUTE p_f INTO r;
  INSERT INTO m_t VALUES (p_moteur, extract(epoch FROM clock_timestamp() - t0) * 1000, pg_temp.cpu_ms() - c0, p_budget);
END $$;
DO $mesure$
DECLARE
  v_admin uuid := gen_random_uuid(); i integer; v_e uuid; v_c uuid;
BEGIN
  SET LOCAL session_replication_role = replica;
  INSERT INTO auth.users (id, email) VALUES (v_admin, 'adm@example.test');
  INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
  VALUES (v_admin, 'MTADMIN000000001', 'admin', 'Fixture', 'Direction', 'active', 'female');
  SET LOCAL session_replication_role = origin;
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', v_admin, 'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_admin::text, true);
  SELECT m.id INTO v_e FROM public.profiles m WHERE m.immutable_id = 'ME' || lpad('2000', 14, '0');
  SELECT g.id INTO v_c FROM public.groupes g WHERE g.libelle = 'Classe mesure 7';
  FOR i IN 1 .. 5 LOOP
    PERFORM pg_temp.mesurer('classes_conseillees (500 classes)', 150, format('SELECT public.classes_conseillees(p_eleve_id => %L)', v_e));
    PERFORM pg_temp.mesurer('enseignants_conseilles (200 enseignants)', 400, format('SELECT public.enseignants_conseilles(p_classe_id => %L)', v_c));
    PERFORM pg_temp.mesurer('profils_semblables (3 500 sans classe)', 500, format('SELECT public.profils_semblables(p_eleve_id => %L, p_action => ''placer'')', v_e));
    PERFORM pg_temp.mesurer('regroupements_conseilles (3 500 sans classe)', 800, 'SELECT public.regroupements_conseilles()');
  END LOOP;
END
$mesure$;
SELECT moteur, round(min(cpu)) AS cpu_ms_min, round(min(ms)) AS horloge_ms_min, budget_ms,
       CASE WHEN min(cpu) <= budget_ms THEN 'dans le budget' ELSE 'HORS BUDGET' END AS verdict
  FROM m_t GROUP BY moteur, budget_ms ORDER BY 1;
ROLLBACK;
