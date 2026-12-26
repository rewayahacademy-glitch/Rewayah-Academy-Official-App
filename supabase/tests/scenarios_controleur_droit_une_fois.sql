-- Le contrôleur : son droit se vérifie une fois, et dit la même chose que mission par mission (migration 20261226400310).
--  A. Pour chaque personne, private.b12_missions_lisibles rend les missions que private.b12_mission_autorisee accepte une à une :
--     toutes les classes, une classe, une enseignante, une classe ou une enseignante ; capacité retirée, à venir, finie ;
--     compte suspendu, provisoire, accès échu, redevenu enseignant ; direction, direction suspendue, enseignant, tuteur, élève, personne.
--  B. Lire une page vérifie le droit une poignée de fois, et non pour chaque mission.
--  C. La migration se rejoue ; la règle commune n'est ouverte à personne.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
SET LOCAL track_functions = 'all';
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT x, pg_temp.mk_ens('female', ARRAY['francais'], x) FROM unnest(ARRAY['p1', 'p2']) x;
INSERT INTO ids SELECT 'eleve', pg_temp.mk_eleve('Yasmine', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
-- Chaque contrôleur : toutes les classes ou non, sa classe, son enseignante, du jour, au jour, capacité retirée, état du compte, fin de l'accès.
CREATE TEMP TABLE q AS SELECT * FROM (VALUES
  ('toutes', true, NULL, NULL, -1, 1, false, 'active', NULL), ('classe', false, 'k2', NULL, -1, 1, false, 'active', NULL),
  ('enseignante', false, NULL, 'p2', -1, 1, false, 'active', 1), ('les_deux', false, 'k1', 'p2', -1, 1, false, 'active', NULL),
  ('retiree', true, NULL, NULL, -1, 1, true, 'active', NULL),
  ('a_venir', true, NULL, NULL, 1, 2, false, 'active', NULL), ('finie', true, NULL, NULL, -2, -1, false, 'active', NULL),
  ('suspendu', true, NULL, NULL, -1, 1, false, 'disabled', NULL), ('provisoire', true, NULL, NULL, -1, 1, false, 'provisional_active', NULL),
  ('echu', true, NULL, NULL, -1, 1, false, 'active', -1), ('redevenu', true, NULL, NULL, -1, 1, false, 'active', NULL)) x(cle, toutes, classe, enseignante, du, au, retiree, etat, acces);
INSERT INTO ids SELECT x, gen_random_uuid() FROM (SELECT cle FROM q UNION ALL SELECT unnest(ARRAY['sans_capacite', 'direction', 'suspendue', 'tuteur', 'f', 'k1', 'k2'])) z(x);

SET LOCAL session_replication_role = 'replica';
SELECT count(*) FROM (SELECT pg_temp.mk_user(pg_temp.i(x)) FROM (SELECT cle FROM q UNION ALL SELECT unnest(ARRAY['sans_capacite', 'direction', 'suspendue', 'tuteur'])) z(x)) y;
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES (pg_temp.i('f'), pg_temp.i('tuteur'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, access_until)
  SELECT pg_temp.i(cle), 'FXD' || pg_temp.alea(13), r::public.app_role, CASE r WHEN 'guardian' THEN pg_temp.i('f') END, cle, 'Fixture', etat::public.account_status, now() + acces * interval '1 day'
    FROM (SELECT cle, CASE cle WHEN 'redevenu' THEN 'teacher' ELSE 'controller' END AS r, etat, acces FROM q UNION ALL VALUES ('sans_capacite', 'controller', 'active', NULL::integer), ('direction', 'admin', 'active', NULL), ('suspendue', 'admin', 'disabled', NULL), ('tuteur', 'guardian', 'active', NULL)) x;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.i('k1'), pg_temp.i('p1'), 'enfant', 5, 'Classe Une', 1, 18, 'Europe/Paris'), (pg_temp.i('k2'), pg_temp.i('p1'), 'enfant', 5, 'Classe Deux', 2, 18, 'Europe/Paris');
INSERT INTO private.controle_capacites (profile_id, approved_by, active_from, expires_at, scope_all_groups, scope_group_ids, scope_teacher_ids, grant_idempotency_key, revoked_at, revoked_by, revoke_reason, revoke_idempotency_key)
  SELECT pg_temp.i(cle), pg_temp.i('direction'), now() + du * interval '1 day', now() + au * interval '1 day', toutes,
         CASE WHEN classe IS NULL THEN '{}' ELSE ARRAY[pg_temp.i(classe)] END, CASE WHEN enseignante IS NULL THEN '{}' ELSE ARRAY[pg_temp.i(enseignante)] END, gen_random_uuid(),
         CASE WHEN retiree THEN now() END, CASE WHEN retiree THEN pg_temp.i('direction') END, CASE WHEN retiree THEN 'Fixture' END, CASE WHEN retiree THEN gen_random_uuid() END FROM q;
-- Quatre missions chacun, une par classe et par enseignante ; quatre sans contrôleur ; cent en tout pour « toutes ».
CREATE TEMP TABLE v AS
  SELECT gen_random_uuid() AS seance, gen_random_uuid() AS mission, x.cle AS qui, k, p, row_number() OVER () AS n
    FROM (SELECT cle, 1 AS fois FROM q UNION ALL VALUES ('sans_capacite', 1), (NULL, 1), ('toutes', 24)) x, generate_series(1, x.fois), unnest(ARRAY['k1', 'k2']) k, unnest(ARRAY['p1', 'p2']) p;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, groupe_id)
  SELECT seance, pg_temp.i(p), now() - n * interval '1 hour', now() - n * interval '1 hour' + interval '30 minutes', 'ended', pg_temp.i(k) FROM v;
INSERT INTO private.controle_missions (id, session_id, groupe_id, enseignant_effectif_id, controleur_id, version_regles, cycle_debut, critere, affectee_le, echeance, statut)
  SELECT mission, seance, pg_temp.i(k), pg_temp.i(p), pg_temp.i(qui), 1, current_date, 'aleatoire', now(), now(), CASE WHEN qui IS NULL THEN 'deja_controlee' ELSE 'controlee' END FROM v;
INSERT INTO public.rapports_mission (mission_id, session_id, controleur_id, classe, enseignant, debut, duree_observee_secondes)
  SELECT mission, seance, pg_temp.i(qui), k, p, now() - n * interval '1 hour', 600 FROM v WHERE qui IS NOT NULL;
INSERT INTO public.mission_fils (mission_id) SELECT mission FROM v WHERE qui IS NOT NULL;
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text, p_aal text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'aal', p_aal, 'session_id', pg_temp.i(p_qui), 'app_metadata', json_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', coalesce(pg_temp.i(p_qui)::text, ''), true);
  PERFORM set_config('test.uid', coalesce(pg_temp.i(p_qui)::text, ''), true);
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('test.jwt', v, true);
END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % », attendu « % »)', p_label, left(p, 900), left(p_attendu, 900); END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
-- Le nombre de missions que lit la personne, et si les deux règles disent les mêmes.
CREATE FUNCTION pg_temp.lit(p_qui text, p_role text, p_aal text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_une text; v_ensemble text; v_n integer;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role, p_aal);
  SELECT string_agg(m.id::text, ' ' ORDER BY m.id), count(*) INTO v_une, v_n FROM private.controle_missions m JOIN v ON v.mission = m.id WHERE private.b12_mission_autorisee(m.id, true);
  SELECT string_agg(l.id::text, ' ' ORDER BY l.id) INTO v_ensemble FROM (SELECT private.b12_missions_lisibles()) l(id) JOIN v ON v.mission = l.id;
  RETURN v_n || CASE WHEN v_une IS DISTINCT FROM v_ensemble THEN ' et les deux règles diffèrent' ELSE '' END;
END $$;

-- A. La même réponse, d'un coup ou une à une.
SELECT pg_temp.egal(string_agg(cle || ' ' || pg_temp.lit(cle, 'controller', 'aal2'), ', ' ORDER BY cle COLLATE "C"),
                    'a_venir 0, classe 2, echu 0, enseignante 2, finie 0, les_deux 3, provisoire 0, redevenu 0, retiree 0, sans_capacite 0, suspendu 0, toutes 100',
                    'A chaque contrôleur : ses missions, dans sa portée, tant que sa capacité court')
  FROM (SELECT cle FROM q UNION ALL SELECT 'sans_capacite') x;
SELECT pg_temp.egal(string_agg(q || ' ' || a || ' ' || pg_temp.lit(q, r, a), ', ' ORDER BY o),
                    'direction aal2 ' || (SELECT count(*) FROM v) || ', direction aal1 0, suspendue aal2 0, p1 aal2 0, tuteur aal2 0, eleve aal2 0, personne aal2 0', 'A la direction les lit toutes, suspendue ou sans la seconde étape aucune, ni les autres rôles')
  FROM (VALUES (1, 'direction', 'admin', 'aal2'), (2, 'direction', 'admin', 'aal1'), (3, 'suspendue', 'admin', 'aal2'), (4, 'p1', 'teacher', 'aal2'), (5, 'tuteur', 'guardian', 'aal2'), (6, 'eleve', 'student', 'aal2'), (7, 'personne', 'controller', 'aal2')) x(o, q, r, a);

-- B. Lire une page vérifie le droit une poignée de fois, et non pour chaque mission.
CREATE FUNCTION pg_temp.verifications() RETURNS bigint LANGUAGE sql AS $$
  SELECT coalesce(sum(calls), 0)::bigint FROM pg_stat_xact_user_functions WHERE funcname IN ('app_account_valid', 'b12_mission_autorisee') $$;
CREATE FUNCTION pg_temp.verifiees_pour(p_appel text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_avant bigint := pg_temp.verifications(); v_total integer; v_n bigint;
BEGIN
  PERFORM pg_temp.qui('toutes', 'controller', 'aal2');
  EXECUTE p_appel INTO v_total;
  v_n := pg_temp.verifications() - v_avant;
  RETURN v_total || ' lignes, ' || CASE WHEN v_n BETWEEN 1 AND 9 THEN 'moins de dix' ELSE v_n::text END || ' vérifications';
END $$;
SELECT pg_temp.egal(pg_temp.verifiees_pour('SELECT public.controleur_rapports_page() ->> ''total'''), '100 lignes, moins de dix vérifications', 'B les rapports : le droit se vérifie une fois pour tous');
SELECT pg_temp.egal(pg_temp.verifiees_pour('SELECT public.controleur_fils_page() ->> ''total'''), '100 lignes, moins de dix vérifications', 'B les fils : le droit se vérifie une fois pour tous');

-- C. Rejeu et droits.
SELECT pg_temp.egal((SELECT string_agg(has_function_privilege(r, 'private.b12_missions_lisibles()', 'EXECUTE')::text, ' ') FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r), 'false false false', 'C ouverte à personne');
\ir ../migrations/20261226400310_controleur_droit_une_fois.sql
SELECT pg_temp.egal(pg_temp.lit('toutes', 'controller', 'aal2'), '100', 'C rejouée');
ROLLBACK;
