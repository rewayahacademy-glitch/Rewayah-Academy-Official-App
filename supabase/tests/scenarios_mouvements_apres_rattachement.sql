-- Un enfant rattaché à une autre famille n'emporte pas les montants payés par l'ancienne (migration 20261226400300).
--  Famille f1 : la titulaire t, ses enfants e1 et e2. Famille f2 : le titulaire u, son enfant e3. Un élève adulte ad, seul.
--  Le rattachement passe par le vrai geste de la direction, public.rattacher_enfant_famille.
--  A. Personne n'a changé de famille : l'ancienne lecture et la nouvelle rendent toutes les écritures de chaque élève, dans l'ordre.
--  B. e1 passe chez u : u n'y lit rien de ce que f1 a payé, puis seulement ce que f2 paie ; t ne lit plus e1, mais garde ses paiements
--     et ses derniers mouvements, mot pour mot ; e2, e3 et ad ne changent pas.
--  C. e1 revient chez t : t relit tout ce qu'elle avait payé, et rien de ce que f2 a payé.
--  D. La migration se rejoue ; la règle commune n'est ouverte à personne.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT x, pg_temp.mk_eleve('Enfant ' || x, 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente') FROM unnest(ARRAY['e1', 'e2', 'e3']) x;
INSERT INTO ids SELECT 'ad', pg_temp.mk_eleve('Adulte', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['t', 'u', 'd', 'f1', 'f2', 'f3', 'w1', 'w2', 'w3']) x;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i(x)) FROM unnest(ARRAY['t', 'u', 'd']) x;
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES
  (pg_temp.i('f1'), pg_temp.i('t'), 'Europe/Paris'), (pg_temp.i('f2'), pg_temp.i('u'), 'Europe/Paris'), (pg_temp.i('f3'), pg_temp.i('ad'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
  SELECT pg_temp.i(x.c), 'FXA' || pg_temp.alea(13), x.r::public.app_role, pg_temp.i(x.f), x.c, 'Fixture', 'active'
    FROM (VALUES ('t', 'guardian', 'f1'), ('u', 'guardian', 'f2'), ('d', 'admin', NULL)) x(c, r, f);
UPDATE public.profiles SET household_id = pg_temp.i(CASE WHEN id = pg_temp.i('e3') THEN 'f2' WHEN id = pg_temp.i('ad') THEN 'f3' ELSE 'f1' END)
 WHERE id IN (pg_temp.i('e1'), pg_temp.i('e2'), pg_temp.i('e3'), pg_temp.i('ad'));
INSERT INTO public.wallets (id, household_id, currency) VALUES
  (pg_temp.i('w1'), pg_temp.i('f1'), 'USD'), (pg_temp.i('w2'), pg_temp.i('f2'), 'USD'), (pg_temp.i('w3'), pg_temp.i('f3'), 'USD');
-- e1 : 45 écritures payées par f1 ; e2 : 3 ; e3 : 2 chez f2 ; ad : 25. Un paiement sur deux, le reste débité. Le montant dit l'élève et le rang.
INSERT INTO public.wallet_entries (wallet_id, beneficiaire_id, amount_minor, currency, reference_type, created_at, confirme_par_prestataire_le)
  SELECT pg_temp.i(x.w), pg_temp.i(x.c), x.base + n, 'USD', CASE WHEN n % 2 = 1 THEN 'credit' ELSE 'debit' END,
         now() - n * interval '1 day', CASE WHEN n % 2 = 1 THEN now() - n * interval '1 day' END
    FROM (VALUES ('e1', 'w1', 1000, 45), ('e2', 'w1', 2000, 3), ('e3', 'w2', 3000, 2), ('ad', 'w3', 4000, 25)) x(c, w, base, combien), generate_series(1, x.combien) n;
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.lire(p_qui text, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_jwt text := json_build_object('sub', pg_temp.i(p_qui), 'aal', 'aal2', 'session_id', pg_temp.i(p_qui), 'app_metadata',
                  json_build_object('role', p_role, 'household_id', (SELECT household_id FROM public.profiles WHERE id = pg_temp.i(p_qui))))::text;
  v jsonb;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('test.uid', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO v;
  RESET ROLE;
  RETURN v;
EXCEPTION WHEN OTHERS THEN RESET ROLE; RETURN to_jsonb(SQLSTATE); END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % », attendu « % »)', p_label, left(p, 700), left(p_attendu, 700); END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
-- Ce que lit une personne des mouvements d'un élève : les montants, par l'ancienne lecture puis par la nouvelle, et le total de celle-ci.
CREATE FUNCTION pg_temp.montants(p jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT CASE jsonb_typeof(p) WHEN 'array' THEN coalesce(string_agg(abs((x #>> '{montant,mineur}')::bigint)::text, ' ' ORDER BY o), 'rien') ELSE p #>> '{}' END
    FROM jsonb_array_elements(CASE jsonb_typeof(p) WHEN 'array' THEN p ELSE '[]'::jsonb END) WITH ORDINALITY l(x, o) $$;
CREATE FUNCTION pg_temp.voit(p_qui text, p_eleve text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  v_role text := CASE p_qui WHEN 'ad' THEN 'student' ELSE 'guardian' END;
  v_f text := CASE p_qui WHEN 'ad' THEN 'public.mes_mouvements_eleve' ELSE 'public.mouvements_profil_foyer' END;
  v_a text := CASE p_qui WHEN 'ad' THEN '' ELSE quote_literal(pg_temp.i(p_eleve)) || ', ' END;
  v_vieille jsonb := pg_temp.lire(p_qui, v_role, format('SELECT %s(%s200)', v_f, v_a));
  v jsonb; v_curseur text; v_lignes jsonb := '[]'; v_total text;
BEGIN
  LOOP
    v := pg_temp.lire(p_qui, v_role, format('SELECT %s_page(%s%L)', v_f, v_a, v_curseur));
    IF jsonb_typeof(v) <> 'object' THEN RETURN pg_temp.montants(v_vieille) || ' | ' || (v #>> '{}'); END IF;
    v_lignes := v_lignes || (v -> 'lignes'); v_total := v ->> 'total'; v_curseur := v ->> 'suivant';
    EXIT WHEN v_curseur IS NULL;
  END LOOP;
  IF v_lignes <> v_vieille THEN RETURN 'les deux lectures diffèrent'; END IF;
  RETURN v_total || ' : ' || pg_temp.montants(v_lignes);
END $$;
CREATE FUNCTION pg_temp.serie(p_base integer, p_n integer) RETURNS text LANGUAGE sql AS $$ SELECT p_n || ' : ' || string_agg((p_base + n)::text, ' ' ORDER BY n) FROM generate_series(1, p_n) n $$;
CREATE FUNCTION pg_temp.garde_de(p_qui text) RETURNS text LANGUAGE sql AS $$
  SELECT jsonb_build_array(pg_temp.lire(p_qui, 'guardian', 'SELECT public.paiements_foyer()'), pg_temp.lire(p_qui, 'guardian', 'SELECT public.paiements_foyer_page(NULL, 100)'),
                           pg_temp.lire(p_qui, 'guardian', 'SELECT public.derniers_mouvements_foyer(50)'))::text $$;
CREATE FUNCTION pg_temp.rattacher(p_eleve text, p_foyer text) RETURNS text LANGUAGE sql AS $$
  SELECT x ->> 'ok' FROM pg_temp.lire('d', 'admin', format('SELECT public.rattacher_enfant_famille(%L, %L, ''Correction de famille'', gen_random_uuid())', pg_temp.i(p_eleve), pg_temp.i(p_foyer))) x $$;

-- A. Personne n'a changé de famille.
SELECT pg_temp.egal(pg_temp.voit('t', 'e1'), pg_temp.serie(1000, 45), 'A la titulaire lit toutes les écritures de son enfant, dans l''ordre');
SELECT pg_temp.egal(pg_temp.voit('t', 'e2') || ', ' || pg_temp.voit('u', 'e3') || ', ' || pg_temp.voit('ad', 'ad'),
                    pg_temp.serie(2000, 3) || ', ' || pg_temp.serie(3000, 2) || ', ' || pg_temp.serie(4000, 25), 'A son autre enfant, l''autre famille et l''élève adulte aussi');
CREATE TEMP TABLE avant AS SELECT pg_temp.garde_de('t') AS t, pg_temp.garde_de('u') AS u;
SELECT pg_temp.egal((SELECT (length(t) > 2000 AND length(u) > 200)::text FROM avant), 'true', 'A les deux familles ont des paiements et des mouvements');

-- B. e1 passe chez u.
SELECT pg_temp.egal(pg_temp.rattacher('e1', 'f2'), 'true', 'B le vrai geste de la direction aboutit');
SELECT pg_temp.egal((SELECT count(*)::text || ' ' || count(*) FILTER (WHERE wallet_id = pg_temp.i('w1')) FROM public.wallet_entries WHERE beneficiaire_id = pg_temp.i('e1')), '45 45', 'B le geste ne déplace aucune écriture');
SELECT pg_temp.egal(pg_temp.voit('u', 'e1'), '0 : rien', 'B le nouveau titulaire ne lit rien de ce que l''ancienne famille a payé');
SELECT pg_temp.egal(pg_temp.voit('t', 'e1'), 'P0002 | P0002', 'B l''ancienne titulaire ne lit plus cet enfant');
SELECT pg_temp.egal(pg_temp.garde_de('t'), (SELECT t FROM avant), 'B elle garde ses paiements et ses derniers mouvements, mot pour mot');
SELECT pg_temp.egal(pg_temp.garde_de('u'), (SELECT u FROM avant), 'B le nouveau titulaire n''en reçoit aucun');
INSERT INTO public.wallet_entries (wallet_id, beneficiaire_id, amount_minor, currency, reference_type, confirme_par_prestataire_le)
  VALUES (pg_temp.i('w2'), pg_temp.i('e1'), 5001, 'USD', 'credit', now());
SELECT pg_temp.egal(pg_temp.voit('u', 'e1'), '1 : 5001', 'B puis seulement ce que sa nouvelle famille paie');
SELECT pg_temp.egal(pg_temp.voit('t', 'e2') || ', ' || pg_temp.voit('u', 'e3') || ', ' || pg_temp.voit('ad', 'ad'),
                    pg_temp.serie(2000, 3) || ', ' || pg_temp.serie(3000, 2) || ', ' || pg_temp.serie(4000, 25), 'B les autres élèves ne changent pas');

-- C. e1 revient chez t.
SELECT pg_temp.egal(pg_temp.rattacher('e1', 'f1'), 'true', 'C le retour aboutit');
SELECT pg_temp.egal(pg_temp.voit('t', 'e1'), pg_temp.serie(1000, 45), 'C la titulaire relit ce qu''elle avait payé, et rien de l''autre famille');

-- D. Rejeu et droits.
SELECT pg_temp.egal((SELECT string_agg(DISTINCT has_function_privilege(r, f, 'EXECUTE')::text, ' ') FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r,
                       unnest(ARRAY['private.bf1_mouvements_du_profil(uuid)', 'private.bf1_mouvements_profil(uuid,integer)', 'private.bf1_mouvements_page(uuid,text,integer)']) f), 'false', 'D ouvertes à personne');
\ir ../migrations/20261226400300_mouvements_du_foyer_actuel.sql
SELECT pg_temp.egal(pg_temp.voit('t', 'e1'), pg_temp.serie(1000, 45), 'D rejouée');
ROLLBACK;
