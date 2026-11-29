-- Mesure du temps de la vitrine (VITRINE.md §6, VT-S1 critere 9) : 500 classes (1 a 3 membres), 200 creneaux publies, 5 000 eleves.
-- Outil de mesure, PAS un scenario de CI (un temps depend de la machine). Tout est annule a la fin.
-- Usage : psql -f mesure_vitrine.sql sur une base neuve apres stub_auth.sql et toutes les migrations.
-- Rend, pour chaque appel : le temps CPU du processus du serveur (il ne depend pas de la charge de la machine) et l'horloge.
-- Parametres (psql -v nc=30 -v no=5) : nombre de classes (500 par defaut) et de creneaux publies (200 par defaut).
\set ON_ERROR_STOP on
\if :{?nc}
\else
  \set nc 500
\endif
\if :{?no}
\else
  \set no 200
\endif
BEGIN;
SET LOCAL session_replication_role = replica;

INSERT INTO auth.users (id, email) SELECT gen_random_uuid(), 'm' || g || '@example.test' FROM generate_series(1, 1) g;

CREATE TEMP TABLE m_ens AS SELECT gen_random_uuid() AS id, g AS n FROM generate_series(1, 200) g;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, created_at)
SELECT id, 'VT' || lpad(n::text, 14, '0'), 'teacher', 'Ens' || n, 'Mesure', 'active', CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       now() - make_interval(days => n) FROM m_ens;
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status, timezone_iana, weekly_hours_cap)
SELECT id, 'FR', ARRAY['francais'], 'approved', 'Europe/Paris', 40 FROM m_ens;

CREATE TEMP TABLE m_cl AS SELECT gen_random_uuid() AS id, g AS n FROM generate_series(1, :nc) g;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, created_at, langue_code, etat, genre_public, niveau)
SELECT c.id, (SELECT e.id FROM m_ens e WHERE e.n = 1 + (c.n % 200)), 'enfant', 5, 'Classe mesure ' || c.n, 1 + (c.n % 7), 14 + (c.n % 7), 'Europe/Paris',
       now() - make_interval(mins => c.n), 'francais', 'active', 'femmes',
       (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (c.n % 5)]
  FROM m_cl c;
INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local) SELECT c.id, 1 + ((c.n + 2) % 7), 14 + (c.n % 7) FROM m_cl c;
INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local) SELECT c.id, 1 + ((c.n + 4) % 7), 14 + (c.n % 7) FROM m_cl c;

CREATE TEMP TABLE m_el AS SELECT gen_random_uuid() AS id, gen_random_uuid() AS foyer, g AS n FROM generate_series(1, 5000) g;
INSERT INTO public.households (id) SELECT foyer FROM m_el;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key, created_at)
SELECT id, 'VE' || lpad(n::text, 14, '0'), 'student', foyer, 'Eleve' || n, 'Mesure', 'active', 'female', 'avatars/x.jpg', now() - make_interval(mins => n) FROM m_el;
INSERT INTO public.student_profiles (profile_id, student_type, cohorte, langue_cours, niveau_declare, avatar_storage_key)
SELECT id, 'minor', 'enfant_6_9', 'francais',
       (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (n % 5)], 'avatars/x.jpg' FROM m_el;
-- 1 000 eleves en classe (2 par classe) ; les autres sans classe, avec un voeu
INSERT INTO public.groupe_membres (groupe_id, student_id)
SELECT c.id, e.id FROM m_el e JOIN m_cl c ON c.n = 1 + ((e.n - 1) % :nc) WHERE e.n <= 1000;
INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, etat, niveau_declare, created_at)
SELECT e.id, 'enfant', 'francais', 'Europe/Paris', ARRAY[1 + (e.n % 7), 1 + ((e.n + 2) % 7)]::smallint[], ARRAY[14 + (e.n % 7), 14 + (e.n % 7)]::smallint[],
       'personnalisee', 'envoyee', (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (e.n % 5)],
       now() - make_interval(mins => e.n)
  FROM m_el e WHERE e.n > 1000 AND e.n <= 3000;

-- 200 creneaux publies, tous differents (la contrainte d'unicite porte sur type, langue, fuseau, heure, jours)
INSERT INTO auth.users (id, email) VALUES ('00000000-0000-4000-8000-0000000000aa', 'vt-adm@example.test');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES ('00000000-0000-4000-8000-0000000000aa', 'VTADMIN000000001', 'admin', 'Fixture', 'Direction', 'active', 'female');
WITH combos AS (
  SELECT row_number() OVER () AS n, j AS jours, h AS heure FROM (
    SELECT ARRAY[a]::smallint[] AS j FROM generate_series(1, 7) a
    UNION ALL SELECT ARRAY[a, b]::smallint[] FROM generate_series(1, 7) a, generate_series(1, 7) b WHERE a < b
    UNION ALL SELECT ARRAY[a, b, c]::smallint[] FROM generate_series(1, 7) a, generate_series(1, 7) b, generate_series(1, 7) c WHERE a < b AND b < c
  ) x, generate_series(14, 20) h)
INSERT INTO public.offres_horaires (type_public, langue_code, fuseau_iana, jours, heure_locale, duree_minutes, etat, publiee_at, publiee_par, created_by)
SELECT 'enfant', 'francais', 'Europe/Paris', jours, heure, 60, 'publiee', now(), '00000000-0000-4000-8000-0000000000aa', '00000000-0000-4000-8000-0000000000aa'
  FROM combos WHERE n <= :no;
-- le tuteur de l'eleve mesure (le 2000e)
INSERT INTO auth.users (id, email) VALUES ('00000000-0000-4000-8000-0000000000bb', 'vt-tut@example.test');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT '00000000-0000-4000-8000-0000000000bb', 'VTTUT00000000001', 'guardian', foyer, 'Tuteur', 'Mesure', 'active', 'female' FROM m_el WHERE n = 2000;
ANALYZE public.groupes; ANALYZE public.groupe_membres; ANALYZE public.profiles; ANALYZE public.student_profiles; ANALYZE public.offres_horaires;
RESET session_replication_role;

CREATE FUNCTION pg_temp.cpu_ms() RETURNS numeric LANGUAGE sql AS $$
  SELECT ((string_to_array(substr(f, strpos(f, ')') + 2), ' '))[12]::numeric + (string_to_array(substr(f, strpos(f, ')') + 2), ' '))[13]::numeric) * 10
    FROM (SELECT pg_read_file('/proc/self/stat') AS f) z $$;
CREATE TEMP TABLE m_t (appel text, ms numeric, cpu numeric, budget_ms integer, cartes integer);
CREATE FUNCTION pg_temp.mesurer(p_appel text, p_budget integer, p_f text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE c0 numeric; t0 timestamptz; r jsonb;
BEGIN
  c0 := pg_temp.cpu_ms(); t0 := clock_timestamp();
  EXECUTE p_f INTO r;
  INSERT INTO m_t VALUES (p_appel, extract(epoch FROM clock_timestamp() - t0) * 1000, pg_temp.cpu_ms() - c0, p_budget,
                          pg_catalog.jsonb_array_length(coalesce(r -> 'cartes', r -> 'lignes', '[]'::jsonb)));
END $$;
SELECT pg_catalog.set_config('vt.nc', :'nc', false), pg_catalog.set_config('vt.no', :'no', false) \gset
DO $mesure$
DECLARE
  v_e uuid; i integer;
BEGIN
  SELECT m.id INTO v_e FROM public.profiles m WHERE m.immutable_id = 'VE' || lpad('2000', 14, '0');
  PERFORM set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-0000000000bb', true);
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', '00000000-0000-4000-8000-0000000000bb', 'role', 'authenticated',
    'app_metadata', pg_catalog.jsonb_build_object('role', 'guardian', 'household_id', (SELECT household_id FROM public.profiles WHERE id = v_e)))::text, true);
  FOR i IN 1 .. 5 LOOP
    PERFORM pg_temp.mesurer('vitrine_pour_eleve (' || pg_catalog.current_setting('vt.nc') || ' classes, ' || pg_catalog.current_setting('vt.no') || ' creneaux)', 150, format('SELECT public.vitrine_pour_eleve(%L, ''Europe/Paris'')', v_e));
  END LOOP;
  -- pour comparaison : la direction, sur les 500 classes seules
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', '00000000-0000-4000-8000-0000000000aa',
    'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-0000000000aa', true);
  FOR i IN 1 .. 5 LOOP
    PERFORM pg_temp.mesurer('classes_conseillees (pour comparaison)', 150, format('SELECT public.classes_conseillees(p_eleve_id => %L)', v_e));
    PERFORM pg_temp.mesurer('private.moteur_classes (les classes seules)', 150, 'SELECT to_jsonb(count(*)) FROM private.moteur_classes()');
  END LOOP;
END
$mesure$;
SELECT appel, round(min(cpu)) AS cpu_ms_min, round(min(ms)) AS horloge_ms_min, max(cartes) AS cartes_ou_lignes, budget_ms,
       CASE WHEN min(cpu) <= budget_ms THEN 'dans le budget' ELSE 'HORS BUDGET' END AS verdict
  FROM m_t GROUP BY appel, budget_ms ORDER BY 1;
-- les index de la vitrine
SELECT indexname FROM pg_indexes
 WHERE indexname IN ('offres_horaires_publiees', 'demandes_horaires_famille_offre_id_idx', 'demandes_horaires_famille_groupe_souhaite_idx',
                     'groupes_ouvertes_public_genre_idx', 'groupes_horaire_public_idx') ORDER BY 1;
ROLLBACK;
