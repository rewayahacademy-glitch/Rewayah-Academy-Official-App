-- Quatre listes de la direction se lisent page par page (migration 20261226398975).
--  A. Séances à reprogrammer : trois à la fois, les mêmes que l'ancienne lecture et dans le même ordre, y compris deux séances de la même
--     heure au bord d'une page ; ni celle dont la date est fixée, ni celle d'une classe fermée.
--  B. Suppressions d'un compte : au-delà des deux cents d'avant ; celles qui attendent d'abord, avec leur nombre ; les mêmes lignes ; une
--     demande traitée entre deux pages ne fait perdre personne.
--  C. Avis : chaque statut et tous, les mêmes lignes, le nombre de ceux qui attendent dans la liste demandée.
--  D. Évaluations : les cinq vues et leur nombre, les mêmes lignes ; le nom masqué pour un agent qui n'y a pas droit.
--  E. Personne d'autre que la direction ; curseur illisible, vue ou statut inconnus, tailles hors bornes ; la migration se rejoue.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'p', pg_temp.mk_ens('female', ARRAY['francais'], 'Une');
INSERT INTO ids SELECT 'p2', pg_temp.mk_ens('female', ARRAY['francais'], 'Deux');
INSERT INTO ids SELECT 'e' || n, pg_temp.mk_eleve('Eleve' || n, 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente') FROM generate_series(1, 5) n;
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['d', 'c', 'm', 'f', 'k1', 'k2', 'l', 'v', 'et']) x;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i(x)) FROM unnest(ARRAY['d', 'c', 'm']) x;
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES (pg_temp.i('f'), pg_temp.i('m'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
  SELECT pg_temp.i(x.c), 'FXA' || pg_temp.alea(13), x.r::public.app_role, pg_temp.i(x.f), x.c, 'Fixture', 'active'
    FROM (VALUES ('d', 'admin', NULL), ('c', 'accountant', NULL), ('m', 'guardian', 'f')) x(c, r, f);
UPDATE public.profiles SET household_id = pg_temp.i('f') WHERE id IN (pg_temp.i('e1'), pg_temp.i('e2'));
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, ended_at, ended_by, end_reason) VALUES
  (pg_temp.i('k1'), pg_temp.i('p'), 'enfant', 5, 'Classe Une', 1, 18, 'Europe/Paris', NULL, NULL, NULL),
  (pg_temp.i('k2'), pg_temp.i('p'), 'enfant', 5, 'Classe Fermée', 2, 18, 'Europe/Paris', now() - interval '1 day', pg_temp.i('d'), 'Fixture');

-- Neuf séances reportées : 3 et 4 à la même heure ; la 8 a sa nouvelle date, la 9 est d'une classe fermée.
CREATE TEMP TABLE r AS SELECT n, gen_random_uuid() AS seance, gen_random_uuid() AS report FROM generate_series(1, 9) n;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, groupe_id)
  SELECT seance, pg_temp.i(CASE n WHEN 4 THEN 'p2' ELSE 'p' END), date_trunc('hour', now()) - interval '20 days' + (CASE n WHEN 4 THEN 3 ELSE n END) * interval '1 day',
         date_trunc('hour', now()) - interval '20 days' + (CASE n WHEN 4 THEN 3 ELSE n END) * interval '1 day' + interval '1 hour', 'planned',
         pg_temp.i(CASE n WHEN 9 THEN 'k2' ELSE 'k1' END) FROM r;
INSERT INTO public.seances_reportees (id, session_id, groupe_id, enseignant_titulaire_id, cree_le, echeance, relance_le, seance_nouvelle_id, fixee_le, fixee_par, fixee_par_role)
  SELECT report, seance, pg_temp.i(CASE n WHEN 9 THEN 'k2' ELSE 'k1' END), pg_temp.i(CASE n WHEN 4 THEN 'p2' ELSE 'p' END), now() - interval '10 days', now() + n * interval '1 hour',
         CASE n WHEN 2 THEN now() END, CASE n WHEN 8 THEN (SELECT seance FROM r WHERE n = 7) END, CASE n WHEN 8 THEN now() END,
         CASE n WHEN 8 THEN pg_temp.i('d') END, CASE n WHEN 8 THEN 'direction' END
    FROM r;

-- 210 demandes de suppression : cinq attendent (celle de la mère, et de quatre élèves), 205 annulées ou traitées. Le motif dit le rang attendu ;
-- 7 et 8 ont la même heure. La demande 1 a son délai écoulé.
INSERT INTO public.demandes_suppression_compte (profile_id, role_au_depot, motif, delai_jours, demandee_le, echeance_le, statut, annulee_le, traitee_le)
  SELECT CASE WHEN n = 1 THEN pg_temp.i('m') WHEN n <= 5 THEN pg_temp.i('e' || (n - 1)) ELSE pg_temp.i('e5') END,
         CASE n WHEN 1 THEN 'guardian' ELSE 'student' END, 'n' || n, 14,
         now() - (CASE n WHEN 8 THEN 7 ELSE n END) * interval '1 hour', CASE n WHEN 1 THEN now() - interval '1 minute' ELSE now() + interval '14 days' END,
         CASE WHEN n <= 5 THEN 'en_attente' WHEN n % 2 = 0 THEN 'annulee' ELSE 'traitee' END,
         CASE WHEN n > 5 AND n % 2 = 0 THEN now() END, CASE WHEN n > 5 AND n % 2 = 1 THEN now() END
    FROM generate_series(1, 210) n;

-- 45 avis : un sur trois attend, un sur trois est publié, les autres refusés ou retirés ; 20 et 21 à la même heure.
INSERT INTO public.avis_liens (id, libelle, jeton_empreinte, cree_par, expire_le, avis_max)
  VALUES (pg_temp.i('l'), 'Lien', decode(repeat('ab', 32), 'hex'), pg_temp.i('d'), now() + interval '90 days', 200);
INSERT INTO public.avis (lien_id, nom_affiche, qualite, pays, depuis, note, titre, texte, accord_public_le, statut, motif, depose_le, modere_le, modere_par, publie_le)
  SELECT pg_temp.i('l'), 'Avis ' || n, 'parent', 'FR', DATE '2026-01-01', 1 + n % 5, 'n' || n, repeat('texte ', 5) || n, now(), s,
         CASE WHEN s IN ('refuse', 'retire') THEN 'motif' END, now() - (CASE n WHEN 21 THEN 20 ELSE n END) * interval '1 hour',
         CASE WHEN s <> 'en_attente' THEN now() END, CASE WHEN s <> 'en_attente' THEN pg_temp.i('d') END, CASE WHEN s = 'publie' THEN now() END
    FROM (SELECT n, CASE n % 3 WHEN 0 THEN 'en_attente' WHEN 1 THEN 'publie' ELSE CASE WHEN n % 2 = 0 THEN 'refuse' ELSE 'retire' END END AS s
            FROM generate_series(1, 45) n) x;

-- 45 évaluations : 1 à 25 à venir, puis passées ; 20 et 21 le même jour.
INSERT INTO public.programme_versions (id, statut, numero_version, cree_par, publiee_par, publiee_at)
  VALUES (pg_temp.i('v'), 'publiee', 9001, pg_temp.i('d'), pg_temp.i('d'), now());
INSERT INTO public.programme_niveaux (id, version_id, code_technique, nom_humain, cycle, ordre)
  VALUES (pg_temp.i('et'), pg_temp.i('v'), 'FX-N1', 'Première étape', 'bases', 1);
INSERT INTO public.evaluations (student_id, niveau_id, type, statut, date_prevue, date_realisee, resultat, evaluateur_id, notes)
  SELECT pg_temp.i('e' || 1 + n % 5), pg_temp.i('et'),
         (ARRAY['initiale', 'periodique', 'reevaluation', 'certification'])[1 + n % 4], s, CURRENT_DATE + 100 - (CASE n WHEN 21 THEN 20 ELSE n END),
         CASE s WHEN 'realisee' THEN CURRENT_DATE END, CASE s WHEN 'realisee' THEN 'reussi' END, CASE s WHEN 'realisee' THEN pg_temp.i('p') END, 'n' || n
    FROM (SELECT n, CASE WHEN n <= 25 THEN 'planifiee' WHEN n % 2 = 0 THEN 'realisee' ELSE 'annulee' END AS s FROM generate_series(1, 45) n) x;
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text, p_plus jsonb DEFAULT '{}') RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := (json_build_object('sub', pg_temp.i(p_qui), 'aal', 'aal2', 'session_id', pg_temp.i(p_qui), 'app_metadata',
                    json_build_object('role', p_role, 'household_id', (SELECT household_id FROM public.profiles WHERE id = pg_temp.i(p_qui))))::jsonb || p_plus)::text;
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
CREATE FUNCTION pg_temp.lire(p_sql text, p_qui text DEFAULT 'd', p_role text DEFAULT 'admin', p_plus jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role, p_plus);
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO v;
  RESET ROLE;
  RETURN v;
EXCEPTION WHEN OTHERS THEN RESET ROLE; RETURN to_jsonb(SQLSTATE); END $$;
-- Toutes les lignes, page après page, et la taille de chacune.
CREATE FUNCTION pg_temp.pages(p_appel text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_curseur text; v_lignes jsonb := '[]'; v_tailles text := '';
BEGIN
  LOOP
    v := pg_temp.lire(format(p_appel, v_curseur));
    IF jsonb_typeof(v) <> 'object' THEN RETURN v; END IF;
    v_lignes := v_lignes || (v -> 'lignes');
    v_tailles := v_tailles || ' ' || jsonb_array_length(v -> 'lignes');
    v_curseur := v ->> 'suivant';
    EXIT WHEN v_curseur IS NULL OR jsonb_array_length(v_lignes) > 900;
  END LOOP;
  RETURN jsonb_build_array(v_lignes, trim(v_tailles));
END $$;
CREATE FUNCTION pg_temp.trie(p jsonb) RETURNS text LANGUAGE sql AS $$ SELECT jsonb_agg(x ORDER BY x ->> 'id', x ->> 'evaluation_id')::text FROM jsonb_array_elements(p) x $$;
-- La suite des rangs, écrits dans un champ ; deux lignes de la même heure se lisent dans un ordre ou dans l'autre.
CREATE FUNCTION pg_temp.rangs(p jsonb, p_champ text, p_a integer, p_b integer) RETURNS text LANGUAGE sql AS $$
  SELECT regexp_replace(string_agg(substring(x ->> p_champ FROM '\d+$'), ' ' ORDER BY o), format('\m%s %s\M', p_b, p_a), p_a || ' ' || p_b) FROM jsonb_array_elements(p) WITH ORDINALITY l(x, o) $$;
CREATE FUNCTION pg_temp.serie(VARIADIC p int4range[]) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(n::text, ' ' ORDER BY o, n) FROM unnest(p) WITH ORDINALITY z(r, o), generate_series(lower(r), upper(r) - 1) n $$;

-- A. Les séances à reprogrammer.
SELECT pg_temp.egal(pg_temp.pages('SELECT public.seances_reportees_page(%L)') ->> 1, '3 3 1', 'A trois à la fois');
SELECT pg_temp.egal((pg_temp.pages('SELECT public.seances_reportees_page(%L)') -> 0)::text, pg_temp.lire('SELECT public.lister_seances_reportees()')::text,
                    'A les mêmes séances que l''ancienne lecture, dans l''ordre');
SELECT pg_temp.egal((SELECT string_agg(r.n::text, ' ' ORDER BY r.n) FROM jsonb_array_elements(pg_temp.pages('SELECT public.seances_reportees_page(%L)') -> 0) x JOIN r ON r.report::text = x ->> 'id'),
                    '1 2 3 4 5 6 7', 'A ni celle dont la date est fixée, ni celle d''une classe fermée');
SELECT pg_temp.egal((SELECT (x ->> 'total') || ' ' || (x ->> 'taille') FROM pg_temp.lire('SELECT public.seances_reportees_page()') x), '7 3', 'A le total');
SELECT pg_temp.egal(coalesce(pg_temp.lire('SELECT public.seances_reportees_page(NULL, 7)') ->> 'suivant', 'aucune'), 'aucune', 'A une dernière page pleine n''annonce pas de suite');

-- B. Les demandes de suppression.
SELECT pg_temp.egal(pg_temp.pages('SELECT public.demandes_suppression_page(%L, 100)') ->> 1, '100 100 10', 'B au-delà de deux cents');
SELECT pg_temp.egal(pg_temp.rangs(pg_temp.pages('SELECT public.demandes_suppression_page(%L, 7)') -> 0, 'motif', 7, 8), pg_temp.serie(int4range(1, 211)),
                    'B celles qui attendent d''abord, puis la plus récente, une seule fois chacune');
SELECT pg_temp.egal((SELECT string_agg(x ->> k, ' ' ORDER BY k) FROM pg_temp.lire('SELECT public.demandes_suppression_page()') x, unnest(ARRAY['attendent', 'taille', 'total']) k),
                    '5 20 210', 'B le nombre de toutes, et de celles qui attendent');
SELECT pg_temp.egal(pg_temp.trie((SELECT jsonb_agg(x) FROM (SELECT x FROM jsonb_array_elements(pg_temp.pages('SELECT public.demandes_suppression_page(%L)') -> 0) WITH ORDINALITY l(x, o) WHERE o <= 200) z)),
                    pg_temp.trie(pg_temp.lire('SELECT public.demandes_suppression_lister()')), 'B les mêmes lignes que l''ancienne lecture');
SELECT pg_temp.egal((SELECT string_agg(concat_ws(' ', x ->> 'motif', x ->> 'delai_ecoule', x ->> 'eleves_du_foyer', x #>> '{situation,solde_du}'), ', ' ORDER BY o)
                       FROM jsonb_array_elements(pg_temp.lire('SELECT public.demandes_suppression_page(NULL, 6)') -> 'lignes') WITH ORDINALITY l(x, o)),
                    'n1 true 2 false, n2 false 0 false, n3 false 0 false, n4 false 0 false, n5 false 0 false, n6 false 0', 'B le délai, les élèves du foyer, et ce qui reste dû tant que la demande attend');
CREATE FUNCTION pg_temp.traitee_entre_deux() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_1 jsonb; v_2 jsonb;
BEGIN
  v_1 := pg_temp.lire('SELECT public.demandes_suppression_page(NULL, 3)');
  UPDATE public.demandes_suppression_compte SET statut = 'annulee', annulee_le = now() WHERE motif = 'n2';
  v_2 := pg_temp.lire(format('SELECT public.demandes_suppression_page(%L, 3)', v_1 ->> 'suivant'));
  RAISE EXCEPTION USING ERRCODE = 'P0099', MESSAGE = (SELECT string_agg(x ->> 'motif', ' ' ORDER BY o) FROM jsonb_array_elements(v_2 -> 'lignes') WITH ORDINALITY l(x, o));
EXCEPTION WHEN SQLSTATE 'P0099' THEN RETURN SQLERRM; END $$;
SELECT pg_temp.egal(pg_temp.traitee_entre_deux(), 'n4 n5 n2', 'B une demande retirée entre deux pages : aucune autre ne se perd');

-- C. Les avis.
SELECT pg_temp.egal(pg_temp.pages('SELECT public.avis_admin_page(NULL, %L)') ->> 1, '20 20 5', 'C vingt à la fois');
SELECT pg_temp.egal(pg_temp.rangs(pg_temp.pages('SELECT public.avis_admin_page(NULL, %L)') -> 0, 'titre', 20, 21), pg_temp.serie(int4range(1, 46)), 'C le plus récent d''abord, une seule fois chacun');
SELECT pg_temp.egal(string_agg(coalesce(s, 'tous') || ' ' || (pg_temp.trie(pg_temp.pages(format('SELECT public.avis_admin_page(%L, %%L, 7)', s)) -> 0)
                                                               = pg_temp.trie(pg_temp.lire(format('SELECT public.avis_lister_admin(%L)', s))))::text, ', ' ORDER BY s),
                    'en_attente true, publie true, refuse true, retire true, tous true', 'C les mêmes avis que l''ancienne lecture, statut par statut')
  FROM unnest(ARRAY['en_attente', 'publie', 'refuse', 'retire', NULL]) s;
SELECT pg_temp.egal(string_agg(coalesce(s, 'tous') || ' ' || (x ->> 'total') || ' ' || (x ->> 'attendent'), ', ' ORDER BY s),
                    'en_attente 15 15, publie 15 0, refuse 8 0, retire 7 0, tous 45 15', 'C le total de la liste demandée, et ceux qui y attendent')
  FROM unnest(ARRAY['en_attente', 'publie', 'refuse', 'retire', NULL]) s, LATERAL pg_temp.lire(format('SELECT public.avis_admin_page(%L)', s)) x;
SELECT pg_temp.egal(coalesce(pg_temp.lire('SELECT public.avis_admin_page(''publie'', NULL, 15)') ->> 'suivant', 'aucune'), 'aucune', 'C une dernière page pleine n''annonce pas de suite');

-- D. Les évaluations.
SELECT pg_temp.egal(pg_temp.pages('SELECT public.evaluations_page(''toutes'', %L)') ->> 1, '20 20 5', 'D vingt à la fois');
SELECT pg_temp.egal(pg_temp.rangs(pg_temp.pages('SELECT public.evaluations_page(''toutes'', %L)') -> 0, 'notes', 20, 21), pg_temp.serie(int4range(1, 46)),
                    'D celles à venir d''abord, une seule fois chacune, deux du même jour au bord de la page');
SELECT pg_temp.egal(pg_temp.trie(pg_temp.pages('SELECT public.evaluations_page(''toutes'', %L, 7)') -> 0),
                    pg_temp.trie(pg_temp.lire('SELECT jsonb_agg(to_jsonb(e)) FROM public.evaluations_admin() e')), 'D les mêmes lignes que l''ancienne lecture');
SELECT pg_temp.egal(string_agg(v || ' ' || (x ->> 'total') || ' ' || (x #>> ARRAY['comptes', v]) || ' ' || jsonb_array_length(pg_temp.pages(format('SELECT public.evaluations_page(%L, %%L, 4)', v)) -> 0), ', ' ORDER BY o),
                    'toutes 45 45 45, planifiees 25 25 25, realisees 10 10 10, annulees 10 10 10, certifications 11 11 11', 'D chaque vue, son nombre et ses lignes')
  FROM unnest(ARRAY['toutes', 'planifiees', 'realisees', 'annulees', 'certifications']) WITH ORDINALITY z(v, o), LATERAL pg_temp.lire(format('SELECT public.evaluations_page(%L)', v)) x;
SELECT pg_temp.egal(string_agg(DISTINCT x ->> 'comptes', ' | '), '{"toutes": 45, "annulees": 10, "realisees": 10, "planifiees": 25, "certifications": 11}', 'D les nombres des autres vues ne changent pas avec la vue ouverte')
  FROM unnest(ARRAY['toutes', 'planifiees', 'realisees', 'annulees', 'certifications']) v, LATERAL pg_temp.lire(format('SELECT public.evaluations_page(%L)', v)) x;
SELECT pg_temp.egal((SELECT string_agg(DISTINCT x ->> 'type', ' ') || ' ' || (SELECT string_agg(DISTINCT y ->> 'statut', ' ') FROM jsonb_array_elements(pg_temp.pages('SELECT public.evaluations_page(''annulees'', %L)') -> 0) y)
                       FROM jsonb_array_elements(pg_temp.pages('SELECT public.evaluations_page(''certifications'', %L)') -> 0) x), 'certification annulee', 'D une vue ne montre que les siennes');
SELECT pg_temp.egal((SELECT string_agg(DISTINCT coalesce(x ->> 'student_prenom', 'masqué') || ' ' || (x ->> 'student_immutable_id' IS NOT NULL), ', ')
                       FROM jsonb_array_elements(pg_temp.lire('SELECT public.evaluations_page()', 'd', 'admin', jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin', 'agent_token_id', gen_random_uuid()))) -> 'lignes') x),
                    'masqué true', 'D un agent qui n''a pas droit aux noms lit le matricule seul');

-- E. Refus et rejeu.
CREATE TEMP VIEW appels AS SELECT * FROM (VALUES (1, 'SELECT public.seances_reportees_page(%s)'), (2, 'SELECT public.demandes_suppression_page(%s)'),
  (3, 'SELECT public.avis_admin_page(NULL, %s)'), (4, 'SELECT public.evaluations_page(''toutes'', %s)')) a(rang, appel);
SELECT pg_temp.egal(string_agg(q || ' ' || (SELECT string_agg(DISTINCT pg_temp.lire(format(appel, 'NULL'), q, r) #>> '{}', ' ') FROM appels), ', ' ORDER BY q),
                    'c 42501, e1 42501, m 42501, p 42501, personne 42501', 'E personne d''autre que la direction')
  FROM (VALUES ('c', 'accountant'), ('p', 'teacher'), ('m', 'guardian'), ('e1', 'student'), ('personne', 'admin')) x(q, r);
SELECT pg_temp.egal(string_agg(pg_temp.lire(format(appel, quote_literal('rien'))) #>> '{}', ' ' ORDER BY rang), '22023 22023 22023 22023', 'E curseur illisible') FROM appels;
SELECT pg_temp.egal(string_agg(pg_temp.lire(format(appel, quote_literal(private.ge_curseur_coder('0|2026-01-01', gen_random_uuid())))) #>> '{}', ' ' ORDER BY rang), '22023 22023',
                    'E curseur venu d''une autre liste') FROM appels WHERE rang IN (1, 3);
SELECT pg_temp.egal((pg_temp.lire('SELECT public.avis_admin_page(''autre'')') #>> '{}') || ' ' || (pg_temp.lire('SELECT public.evaluations_page(''autre'')') #>> '{}') || ' ' || (pg_temp.lire('SELECT public.evaluations_page(NULL)') #>> '{}'),
                    '22023 22023 22023', 'E statut ou vue inconnus');
SELECT pg_temp.egal(string_agg(pg_temp.lire(format(appel, 'NULL, ' || n)) ->> 'taille', ' ' ORDER BY rang, n), '1 100 1 100 1 100 1 100', 'E une page a de 1 à 100 lignes') FROM appels, unnest(ARRAY[0, 5000]) n;
SELECT pg_temp.egal((SELECT string_agg(r || ' ' || (SELECT string_agg(DISTINCT has_function_privilege(r, f, 'EXECUTE')::text, ' ') FROM unnest(ARRAY[
                       'public.seances_reportees_page(text,integer)', 'public.demandes_suppression_page(text,integer)', 'public.avis_admin_page(text,text,integer)',
                       'public.evaluations_page(text,text,integer)']) f), ', ' ORDER BY r) FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r),
                    'anon false, authenticated true, service_role false', 'E un compte connecté seulement');
\ir ../migrations/20261226398975_listes_direction_par_pages.sql
SELECT pg_temp.egal(string_agg(pg_temp.lire(format(appel, 'NULL')) ->> 'total', ' ' ORDER BY rang), '7 210 45 45', 'E rejouée') FROM appels;
ROLLBACK;
