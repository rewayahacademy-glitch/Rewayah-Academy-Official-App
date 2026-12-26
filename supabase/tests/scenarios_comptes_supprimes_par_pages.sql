-- Les comptes supprimés se lisent page par page (migration 20261226398985).
--  A. Chaque état et tous : les mêmes lignes et le même ordre que l'ancienne lecture, une seule fois chacune, y compris trois comptes
--     retirés à la même heure au bord d'une page ; le nombre de tous.
--  B. Un compte restauré entre deux pages ne fait perdre personne.
--  C. Personne d'autre que la direction en double vérification ; curseur illisible, état inconnu, tailles hors bornes ; la migration se
--     rejoue.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'p', pg_temp.mk_ens('female', ARRAY['francais'], 'Une');
INSERT INTO ids SELECT 'e', pg_temp.mk_eleve('Eleve', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['d', 'c', 'm', 'f']) x;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i(x)) FROM unnest(ARRAY['d', 'c', 'm']) x;
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES (pg_temp.i('f'), pg_temp.i('m'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
  SELECT pg_temp.i(x.c), 'FXA' || pg_temp.alea(13), x.r::public.app_role, pg_temp.i(x.f), x.c, 'Fixture', 'active'
    FROM (VALUES ('d', 'admin', NULL), ('c', 'accountant', NULL), ('m', 'guardian', 'f')) x(c, r, f);

-- 45 comptes retirés : un sur trois est anonymisé, un sur trois est restauré, les autres sont en cours. Le motif dit le rang ; 20, 21 et 22 à
-- la même heure ; le 45 n'a pas son état d'avant.
CREATE TEMP TABLE x AS SELECT n, gen_random_uuid() AS profil, now() - (CASE WHEN n IN (21, 22) THEN 20 ELSE n END) * interval '1 hour' AS le FROM generate_series(1, 45) n;
SELECT pg_temp.mk_user(profil) FROM x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
  SELECT profil, 'FXA' || pg_temp.alea(13), 'student', pg_temp.i('f'), 'Prénom' || n, CASE WHEN n % 5 = 0 THEN '' ELSE 'Nom' || n END, 'active' FROM x;
INSERT INTO private.retraits_comptes (profile_id, role_au_retrait, source, motif, acteur, retire_le, anonymiser_le, anonymise_le, restaure_le, restaure_par, statut_avant)
  SELECT profil, 'student', CASE n % 2 WHEN 0 THEN 'direction' ELSE 'tuteur' END, 'n' || n, pg_temp.i('d'), le, le + interval '30 days',
         CASE n % 3 WHEN 1 THEN now() END, CASE n % 3 WHEN 2 THEN now() END, CASE n % 3 WHEN 2 THEN pg_temp.i('d') END,
         CASE WHEN n <> 45 THEN 'active'::public.account_status END
    FROM x;
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text, p_aal text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'aal', p_aal, 'app_metadata', json_build_object('role', p_role))::text;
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
CREATE FUNCTION pg_temp.lire(p_sql text, p_qui text DEFAULT 'd', p_role text DEFAULT 'admin', p_aal text DEFAULT 'aal2') RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role, p_aal);
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO v;
  RESET ROLE;
  RETURN v;
EXCEPTION WHEN OTHERS THEN RESET ROLE; RETURN to_jsonb(SQLSTATE); END $$;
-- Toutes les lignes, page après page, et la taille de chacune.
CREATE FUNCTION pg_temp.pages(p_etat text, p_taille integer) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_curseur text; v_lignes jsonb := '[]'; v_tailles text := '';
BEGIN
  LOOP
    v := pg_temp.lire(format('SELECT public.retraits_comptes_page(%L, %L, %s)', p_etat, v_curseur, p_taille));
    IF jsonb_typeof(v) <> 'object' THEN RETURN v; END IF;
    v_lignes := v_lignes || (v -> 'lignes');
    v_tailles := v_tailles || ' ' || jsonb_array_length(v -> 'lignes');
    v_curseur := v ->> 'suivant';
    EXIT WHEN v_curseur IS NULL OR jsonb_array_length(v_lignes) > 200;
  END LOOP;
  RETURN jsonb_build_array(v_lignes, trim(v_tailles));
END $$;
CREATE FUNCTION pg_temp.rangs(p jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(substring(l ->> 'motif' FROM '\d+$'), ' ' ORDER BY o) FROM jsonb_array_elements(p) WITH ORDINALITY z(l, o) $$;

-- A. Les mêmes lignes, dans le même ordre.
SELECT pg_temp.egal(pg_temp.pages('tous', 20) ->> 1, '20 20 5', 'A vingt à la fois');
SELECT pg_temp.egal(string_agg(e || ' ' || (pg_temp.pages(e, t) -> 0 = pg_temp.lire(format('SELECT public.retraits_comptes_lister(%L, NULL, NULL, 100)', e)) -> 'lignes')::text, ', ' ORDER BY e, t),
                    'anonymises true, anonymises true, en_cours true, en_cours true, restaures true, restaures true, tous true, tous true',
                    'A les mêmes lignes et le même ordre que l''ancienne lecture, état par état, par vingt et par sept')
  FROM unnest(ARRAY['en_cours', 'anonymises', 'restaures', 'tous']) e, unnest(ARRAY[20, 7]) t;
SELECT pg_temp.egal((SELECT string_agg(x.n::text, ' ' ORDER BY x.le DESC, x.n) FROM unnest(string_to_array(pg_temp.rangs(pg_temp.pages('tous', 20) -> 0), ' ')::integer[]) r JOIN x ON x.n = r),
                    (SELECT string_agg(n::text, ' ' ORDER BY n) FROM x), 'A chacun une seule fois, trois de la même heure au bord de la page');
SELECT pg_temp.egal(string_agg(e || ' ' || (l ->> 'total') || ' ' || (l ->> 'taille'), ', ' ORDER BY e), 'anonymises 15 20, en_cours 15 20, restaures 15 20, tous 45 20', 'A le nombre de tous')
  FROM unnest(ARRAY['en_cours', 'anonymises', 'restaures', 'tous']) e, LATERAL pg_temp.lire(format('SELECT public.retraits_comptes_page(%L)', e)) l;
SELECT pg_temp.egal((SELECT string_agg(DISTINCT substring(l ->> 'motif' FROM 2)::integer % 3 || ' ' || (l ->> 'restaurable'), ', ') FROM jsonb_array_elements(pg_temp.pages('tous', 20) -> 0) l
                      WHERE l ->> 'motif' <> 'n45'), '0 true, 1 false, 2 false', 'A seul un compte en cours se restaure');
SELECT pg_temp.egal((SELECT l ->> 'restaurable' FROM jsonb_array_elements(pg_temp.pages('en_cours', 20) -> 0) l WHERE l ->> 'motif' = 'n45'), 'false', 'A sans son état d''avant, il ne se restaure pas');
SELECT pg_temp.egal(coalesce(pg_temp.lire('SELECT public.retraits_comptes_page(''en_cours'', NULL, 15)') ->> 'suivant', 'aucune'), 'aucune', 'A une dernière page pleine n''annonce pas de suite');

-- B. Une restauration entre deux pages.
CREATE FUNCTION pg_temp.restaure_entre_deux() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_1 jsonb; v_2 jsonb;
BEGIN
  v_1 := pg_temp.lire('SELECT public.retraits_comptes_page(''en_cours'', NULL, 3)');
  UPDATE private.retraits_comptes SET restaure_le = now(), restaure_par = pg_temp.i('d') WHERE motif = 'n6';
  v_2 := pg_temp.lire(format('SELECT public.retraits_comptes_page(''en_cours'', %L, 3)', v_1 ->> 'suivant'));
  RAISE EXCEPTION USING ERRCODE = 'P0099', MESSAGE = pg_temp.rangs(v_1 -> 'lignes') || ' puis ' || pg_temp.rangs(v_2 -> 'lignes');
EXCEPTION WHEN SQLSTATE 'P0099' THEN RETURN SQLERRM; END $$;
SELECT pg_temp.egal(pg_temp.restaure_entre_deux(), '3 6 9 puis 12 15 18', 'B un compte restauré entre deux pages : aucun autre ne se perd');

-- C. Refus et rejeu.
SELECT pg_temp.egal(string_agg(q || ' ' || a || ' ' || (pg_temp.lire('SELECT public.retraits_comptes_page()', q, r, a) #>> '{}'), ', ' ORDER BY q, a),
                    'c aal2 42501, d aal1 42501, e aal2 42501, m aal2 42501, p aal2 42501, personne aal2 42501', 'C la direction seule, en double vérification')
  FROM (VALUES ('c', 'accountant', 'aal2'), ('p', 'teacher', 'aal2'), ('m', 'guardian', 'aal2'), ('e', 'student', 'aal2'), ('personne', 'admin', 'aal2'), ('d', 'admin', 'aal1')) z(q, r, a);
SELECT pg_temp.egal(string_agg(pg_temp.lire(format('SELECT public.retraits_comptes_page(%s)', a)) #>> '{}', ' '), '22023 22023 22023 22023', 'C curseur illisible, curseur venu d''une autre liste, état inconnu ou nul')
  FROM unnest(ARRAY['''tous'', ''rien''', '''tous'', ' || quote_literal(private.ge_curseur_coder('0|2026-01-01', gen_random_uuid())), '''autre''', 'NULL']) a;
SELECT pg_temp.egal(string_agg(pg_temp.lire(format('SELECT public.retraits_comptes_page(''tous'', NULL, %s)', n)) ->> 'taille', ' ' ORDER BY n), '1 100', 'C une page a de 1 à 100 lignes') FROM unnest(ARRAY[0, 5000]) n;
SELECT pg_temp.egal((SELECT string_agg(r || ' ' || has_function_privilege(r, 'public.retraits_comptes_page(text,text,integer)', 'EXECUTE'), ', ' ORDER BY r) FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r),
                    'anon false, authenticated true, service_role false', 'C un compte connecté seulement');
\ir ../migrations/20261226398985_comptes_supprimes_par_pages.sql
SELECT pg_temp.egal(pg_temp.lire('SELECT public.retraits_comptes_page(''tous'')') ->> 'total', '45', 'C rejouée');
ROLLBACK;
