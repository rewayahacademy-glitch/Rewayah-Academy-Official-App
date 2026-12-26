-- Les mouvements d'un profil et les paiements de la famille se lisent page par page (migration 20261226398970).
--  Famille f1 : la titulaire t (élève aussi, pour elle-même), l'autre adulte s, les enfants e1 et e2. Famille f2 : le titulaire u et
--  l'enfant e3. Un élève adulte ad, seul.
--  A. Mouvements : 1. vingt à la fois, au-delà des cinquante d'avant, les mêmes que l'ancienne lecture, dans l'ordre, y compris deux
--     écritures de la même heure au bord d'une page ; un mouvement ajouté entre deux pages ne décale rien ; 2. la titulaire lit chaque
--     profil de son foyer, l'élève adulte et la titulaire élève le leur ; refusé : l'autre adulte, l'enfant, l'enseignante, la
--     direction, un profil d'une autre famille.
--  B. Paiements : 1. vingt à la fois, les mêmes que l'ancienne lecture mot pour mot, reçu et remboursement compris ; ni le retour d'un
--     remboursement refusé, ni un paiement d'une autre famille ; 2. paiements_foyer rend ce qu'elle rendait, en entier et pour un seul
--     paiement ; 3. les mêmes refus.
--  C. Curseur illisible ou venu d'une autre liste, tailles hors bornes, anon et service_role ; l'index ; la migration se rejoue.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'p', pg_temp.mk_ens('female', ARRAY['francais'], 'Une');
INSERT INTO ids SELECT x, pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente') FROM unnest(ARRAY['e1', 'e2', 'e3']) x;
INSERT INTO ids SELECT 'ad', pg_temp.mk_eleve('Adulte', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['t', 's', 'u', 'd', 'f1', 'f2', 'f3', 'w1', 'w2', 'w3', 'c1', 'c2']) x;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i(x)) FROM unnest(ARRAY['t', 's', 'u', 'd']) x;
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES
  (pg_temp.i('f1'), pg_temp.i('t'), 'Europe/Paris'), (pg_temp.i('f2'), pg_temp.i('u'), 'Europe/Paris'),
  (pg_temp.i('f3'), pg_temp.i('ad'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
  SELECT pg_temp.i(x.c), 'FXA' || pg_temp.alea(13), x.r::public.app_role, pg_temp.i(x.f), x.c, 'Fixture', 'active'
    FROM (VALUES ('t', 'guardian', 'f1'), ('s', 'guardian', 'f1'), ('u', 'guardian', 'f2'), ('d', 'admin', NULL)) x(c, r, f);
UPDATE public.profiles SET household_id = pg_temp.i('f1') WHERE id IN (pg_temp.i('e1'), pg_temp.i('e2'));
UPDATE public.profiles SET household_id = pg_temp.i('f2') WHERE id = pg_temp.i('e3');
UPDATE public.profiles SET household_id = pg_temp.i('f3') WHERE id = pg_temp.i('ad');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, titulaire_profile_id)
  VALUES (pg_temp.i('t'), 'autonomous', 'standard', pg_temp.i('t'));
INSERT INTO public.wallets (id, household_id, currency) VALUES
  (pg_temp.i('w1'), pg_temp.i('f1'), 'USD'), (pg_temp.i('w2'), pg_temp.i('f2'), 'USD'), (pg_temp.i('w3'), pg_temp.i('f3'), 'USD');

-- e1 : 65 écritures (n pair : un paiement ; 20 et 21 à la même heure). e2 : 3. t : 4. ad : 40, deux pages pleines. e3, l'autre famille : 5.
-- Quinze paiements sans élève nommé (d'avant la ventilation). Le paiement 6 de e1 n'est pas confirmé.
CREATE TEMP TABLE m (cle text, n integer, entree bigint, PRIMARY KEY (cle, n));
WITH voulues AS (
  SELECT 'e1' AS cle, 'w1' AS portefeuille, n FROM generate_series(1, 65) n
  UNION ALL SELECT 'e2', 'w1', n FROM generate_series(1, 3) n
  UNION ALL SELECT 't', 'w1', n FROM generate_series(1, 4) n
  UNION ALL SELECT 'sans', 'w1', n FROM generate_series(2, 30, 2) n
  UNION ALL SELECT 'ad', 'w3', n FROM generate_series(1, 40) n
  UNION ALL SELECT 'e3', 'w2', n FROM generate_series(1, 5) n
), posees AS (
  INSERT INTO public.wallet_entries (wallet_id, beneficiaire_id, amount_minor, currency, reference_type, reference_id, created_at,
                                     confirme_par_prestataire_le)
  SELECT pg_temp.i(v.portefeuille), pg_temp.i(v.cle), 100000 * ascii(right(v.cle, 1)) + v.n, 'USD',
         CASE WHEN v.n % 2 = 0 THEN 'credit' WHEN v.n % 3 = 0 THEN 'adjustment' ELSE 'debit' END,
         CASE WHEN v.cle = 'e1' AND v.n IN (2, 4) THEN pg_temp.i('c' || v.n / 2) END,
         now() - (CASE v.n WHEN 21 THEN 20 ELSE v.n END) * interval '1 day' - ascii(right(v.cle, 1)) * interval '1 minute',
         CASE WHEN v.n % 2 = 0 AND NOT (v.cle = 'e1' AND v.n = 6) THEN now() - v.n * interval '1 day' END
    FROM voulues v
  RETURNING id, amount_minor, beneficiaire_id
)
INSERT INTO m SELECT coalesce((SELECT cle FROM ids WHERE ids.id = p.beneficiaire_id), 'sans'), (p.amount_minor % 100000)::integer, p.id FROM posees p;

-- Le paiement 2 de e1 a son reçu ; le paiement 4, un remboursement parti à la banque ; le crédit 8, le retour d'un remboursement refusé.
INSERT INTO public.commandes_recharge (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur, etat, environnement, confirme_le)
  SELECT pg_temp.i(c), 'FX-' || c, gen_random_uuid(), pg_temp.i('t'), pg_temp.i('f1'), gen_random_uuid(), 'USD', 5500, 'completed', 'live', now()
    FROM unnest(ARRAY['c1', 'c2']) c;
INSERT INTO public.commandes_recharge_allocations (commande_id, rang, profile_id, montant_mineur, entry_id)
  SELECT pg_temp.i('c' || n / 2), 1, pg_temp.i('e1'), 5500, entree FROM m WHERE cle = 'e1' AND n IN (2, 4);
INSERT INTO public.remboursements_paiement (commande_id, origine, profile_id, montant_mineur, entry_id, evenement_id)
  VALUES (pg_temp.i('c2'), 'remboursement', pg_temp.i('e1'), 5500, (SELECT entree FROM m WHERE cle = 'e1' AND n = 5), 'fx');
INSERT INTO public.remboursements_echecs (remboursement_stripe, environnement, commande_id, profile_id, montant_mineur, devise,
                                          statut_stripe, cause, montant_repris_mineur, entry_id, phrase, evenement_id)
  VALUES ('re_fx', 'live', pg_temp.i('c2'), pg_temp.i('e1'), 100, 'USD', 'failed', 'fx', 100, (SELECT entree FROM m WHERE cle = 'e1' AND n = 8), 'fx', 'fx');
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'aal', 'aal2', 'session_id', pg_temp.i(p_qui), 'app_metadata',
                    json_build_object('role', p_role, 'household_id', (SELECT household_id FROM public.profiles WHERE id = pg_temp.i(p_qui))))::text;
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
-- Un appel avec les droits de la personne ; un refus rend son code.
CREATE FUNCTION pg_temp.lire(p_qui text, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO v;
  RESET ROLE;
  RETURN v;
EXCEPTION WHEN OTHERS THEN RESET ROLE; RETURN to_jsonb(SQLSTATE); END $$;
-- Toutes les lignes, page après page, et la taille de chacune : [lignes, "20 20 5"]. Un refus rend son code.
CREATE FUNCTION pg_temp.pages(p_qui text, p_role text, p_appel text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_curseur text; v_lignes jsonb := '[]'; v_tailles text := '';
BEGIN
  LOOP
    v := pg_temp.lire(p_qui, p_role, format(p_appel, v_curseur));
    IF jsonb_typeof(v) <> 'object' THEN RETURN v; END IF;
    v_lignes := v_lignes || (v -> 'lignes');
    v_tailles := v_tailles || ' ' || jsonb_array_length(v -> 'lignes');
    v_curseur := v ->> 'suivant';
    EXIT WHEN v_curseur IS NULL OR jsonb_array_length(v_lignes) > 500;
  END LOOP;
  RETURN jsonb_build_array(v_lignes, trim(v_tailles));
END $$;
CREATE FUNCTION pg_temp.mouvements(p_qui text, p_role text, p_profil text, p_taille integer DEFAULT 20) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.pages(p_qui, p_role, format('SELECT public.mouvements_profil_foyer_page(%L, %%L, %s)', pg_temp.i(p_profil), p_taille)) $$;
CREATE FUNCTION pg_temp.les_miens(p_qui text, p_role text, p_taille integer DEFAULT 20) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.pages(p_qui, p_role, format('SELECT public.mes_mouvements_eleve_page(%%L, %s)', p_taille)) $$;
CREATE FUNCTION pg_temp.paiements(p_qui text, p_role text, p_taille integer DEFAULT 20) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.pages(p_qui, p_role, format('SELECT public.paiements_foyer_page(%%L, %s)', p_taille)) $$;

-- A1. Les pages des mouvements.
SELECT pg_temp.egal(pg_temp.mouvements('t', 'guardian', 'e1') ->> 1, '20 20 20 5', 'A1 vingt à la fois, au-delà de cinquante');
SELECT pg_temp.egal((SELECT string_agg(m.n::text, ' ' ORDER BY l.rang) FROM jsonb_array_elements(pg_temp.mouvements('t', 'guardian', 'e1') -> 0) WITH ORDINALITY l(x, rang)
                       JOIN m ON m.entree::text = l.x ->> 'id'),
                    (SELECT string_agg(n::text, ' ' ORDER BY CASE n WHEN 21 THEN 20 ELSE n END, entree DESC) FROM m WHERE cle = 'e1'),
                    'A1 les 65 écritures, la plus récente d''abord, une seule fois chacune, deux de la même heure au bord de la page');
SELECT pg_temp.egal((pg_temp.mouvements('t', 'guardian', 'e1') -> 0)::text,
                    pg_temp.lire('t', 'guardian', format('SELECT public.mouvements_profil_foyer(%L, 200)', pg_temp.i('e1')))::text, 'A1 les mêmes lignes que l''ancienne lecture');
SELECT pg_temp.egal((SELECT (x ->> 'total') || ' ' || (x ->> 'taille') FROM pg_temp.lire('t', 'guardian', format('SELECT public.mouvements_profil_foyer_page(%L)', pg_temp.i('e1'))) x),
                    '65 20', 'A1 le total est celui du profil');
SELECT pg_temp.egal(pg_temp.les_miens('ad', 'student') ->> 1, '20 20', 'A1 une dernière page pleine n''annonce pas de suite');
SELECT pg_temp.egal((pg_temp.les_miens('ad', 'student', 7) -> 0)::text, pg_temp.lire('ad', 'student', 'SELECT public.mes_mouvements_eleve(200)')::text,
                    'A1 l''élève adulte : les mêmes lignes que l''ancienne lecture, quelle que soit la taille des pages');
-- Un mouvement arrive entre deux pages : la seconde ne recommence pas la dernière ligne de la première.
CREATE FUNCTION pg_temp.arrive_entre_deux() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_1 jsonb; v_2 jsonb;
BEGIN
  v_1 := pg_temp.lire('t', 'guardian', format('SELECT public.mouvements_profil_foyer_page(%L)', pg_temp.i('e1')));
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.wallet_entries (wallet_id, beneficiaire_id, amount_minor, currency, reference_type) VALUES (pg_temp.i('w1'), pg_temp.i('e1'), 999, 'USD', 'debit');
  PERFORM set_config('session_replication_role', 'origin', true);
  v_2 := pg_temp.lire('t', 'guardian', format('SELECT public.mouvements_profil_foyer_page(%L, %L)', pg_temp.i('e1'), v_1 ->> 'suivant'));
  RAISE EXCEPTION USING ERRCODE = 'P0099', MESSAGE = (v_2 ->> 'total') || ' ' || (SELECT string_agg(m.n::text, ' ' ORDER BY m.n) FROM m
    WHERE m.cle = 'e1' AND m.entree::text IN (SELECT x ->> 'id' FROM jsonb_array_elements(v_2 -> 'lignes') x));
EXCEPTION WHEN SQLSTATE 'P0099' THEN RETURN SQLERRM; END $$;
SELECT pg_temp.egal(regexp_replace(pg_temp.arrive_entre_deux(), '^66 2[01] ', '66, '), '66, ' || (SELECT string_agg(n::text, ' ' ORDER BY n) FROM generate_series(22, 40) n),
                    'A1 un mouvement ajouté entre deux pages ne décale pas la suite');
-- A2. Qui lit.
SELECT pg_temp.egal(string_agg(e || ' ' || (pg_temp.mouvements('t', 'guardian', e) ->> 1), ', ' ORDER BY e), 'e1 20 20 20 5, e2 3, t 4',
                    'A2 la titulaire lit chaque profil de son foyer, elle comprise') FROM unnest(ARRAY['e1', 'e2', 't']) e;
SELECT pg_temp.egal((pg_temp.les_miens('t', 'guardian') -> 0)::text, (pg_temp.mouvements('t', 'guardian', 't') -> 0)::text, 'A2 la titulaire élève lit les siens, jamais ceux de ses enfants');
SELECT pg_temp.egal(string_agg(q || ' ' || (pg_temp.mouvements(q, r, e) #>> '{}'), ', ' ORDER BY q, e),
                    'ad 42501, d 42501, e1 42501, p 42501, s 42501, t P0002, t P0002, u P0002', 'A2 refusé : l''autre adulte, l''enfant, l''élève adulte, l''enseignante, la direction, une autre famille, personne')
  FROM (VALUES ('s', 'guardian', 'e1'), ('e1', 'student', 'e1'), ('ad', 'student', 'ad'), ('p', 'teacher', 'e1'), ('d', 'admin', 'e1'), ('t', 'guardian', 'e3'),
               ('u', 'guardian', 'e1'), ('t', 'guardian', 'nul')) x(q, r, e);
SELECT pg_temp.egal(string_agg(q || ' ' || (pg_temp.les_miens(q, r) #>> '{}'), ', ' ORDER BY q), 'd 42501, e1 42501, p 42501, s 42501, u 42501',
                    'A2 « les miens » : refusé à qui n''est pas élève adulte')
  FROM (VALUES ('s', 'guardian'), ('u', 'guardian'), ('e1', 'student'), ('p', 'teacher'), ('d', 'admin')) x(q, r);

-- B. L'ancienne lecture, telle qu'elle était en production avant cette migration.
CREATE FUNCTION pg_temp.paiements_avant(p_foyer uuid, p_id bigint DEFAULT NULL) RETURNS jsonb LANGUAGE sql STABLE AS $$
    SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', x.id::text,
             'montantMineur', abs(x.amount_minor),
             'devise', x.currency,
             'statut', CASE WHEN x.confirme_par_prestataire_le IS NOT NULL
                            THEN 'confirme' ELSE 'en_confirmation' END,
             'date', coalesce(x.confirme_par_prestataire_le, x.created_at),
             'justificatifDisponible', private.documents_commande_du_recu(x.id) IS NOT NULL)
             || CASE WHEN x.remboursement IS NULL THEN '{}'::jsonb
                     ELSE pg_catalog.jsonb_build_object('remboursement', x.remboursement) END
             ORDER BY x.created_at DESC, x.id DESC), '[]'::jsonb)
      FROM (SELECT e.*, private.h1s_remboursement_json(e.id) AS remboursement
              FROM public.wallet_entries e
              JOIN public.wallets w ON w.id = e.wallet_id AND w.household_id = p_foyer
             WHERE e.reference_type = 'credit' AND (p_id IS NULL OR e.id = p_id)
               AND NOT EXISTS (SELECT 1 FROM public.remboursements_echecs x WHERE x.entry_id = e.id)
             ORDER BY e.created_at DESC, e.id DESC
             LIMIT 200) x $$;
CREATE FUNCTION pg_temp.avant(p_qui text, p_foyer text, p_id bigint DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(p_qui, 'guardian');
  RETURN pg_temp.paiements_avant(pg_temp.i(p_foyer), p_id)::text;
END $$;
-- B1. 32 paiements de e1 (sans le retour du remboursement refusé : 31), 1 de e2, 2 de t, 15 sans élève nommé.
SELECT pg_temp.egal(pg_temp.paiements('t', 'guardian') ->> 1, '20 20 9', 'B1 vingt à la fois');
SELECT pg_temp.egal((pg_temp.paiements('t', 'guardian') -> 0)::text, pg_temp.avant('t', 'f1'), 'B1 les mêmes paiements qu''avant, mot pour mot');
SELECT pg_temp.egal((SELECT (x ->> 'total') || ' ' || (x ->> 'taille') FROM pg_temp.lire('t', 'guardian', 'SELECT public.paiements_foyer_page()') x), '49 20', 'B1 le total est celui de la famille');
SELECT pg_temp.egal(pg_temp.paiements('t', 'guardian', 49) ->> 1, '49', 'B1 une dernière page pleine n''annonce pas de suite');
SELECT pg_temp.egal((SELECT string_agg(m.n || ' ' || (l ->> 'statut') || ' ' || (l ->> 'justificatifDisponible') || ' ' || coalesce(l #>> '{remboursement,etat}', 'rien'), ', ' ORDER BY m.n)
                       FROM jsonb_array_elements(pg_temp.paiements('t', 'guardian') -> 0) l JOIN m ON m.cle = 'e1' AND m.entree::text = l ->> 'id' WHERE m.n <= 10),
                    '2 confirme true rien, 4 confirme false envoye, 6 en_confirmation false rien, 10 confirme false rien',
                    'B1 le reçu, le remboursement et l''attente se lisent ; le retour d''un remboursement refusé n''est pas un paiement');
SELECT pg_temp.egal(pg_temp.paiements('u', 'guardian') ->> 1, '2', 'B1 chaque famille les siens');
-- B2. L'ancienne porte rend ce qu'elle rendait.
SELECT pg_temp.egal(pg_temp.lire('t', 'guardian', 'SELECT public.paiements_foyer()')::text, pg_temp.avant('t', 'f1'), 'B2 paiements_foyer n''a pas changé');
SELECT pg_temp.egal(bool_and(pg_temp.lire('t', 'guardian', format('SELECT public.paiements_foyer(%s)', entree))::text = pg_temp.avant('t', 'f1', entree))::text,
                    'true', 'B2 ni pour un seul paiement : le sien, celui d''une autre famille, un mouvement qui n''en est pas un') FROM m WHERE cle IN ('e1', 'e3');
SELECT pg_temp.egal(string_agg((jsonb_array_length(pg_temp.lire('t', 'guardian', format('SELECT public.paiements_foyer(%s)', entree))))::text, ' ' ORDER BY cle, n),
                    '1 0 0 0', 'B2 le paiement 2 de e1 se lit ; ni une séance, ni un retour, ni un paiement d''une autre famille') FROM m
  WHERE (cle, n) IN (('e1', 2), ('e1', 3), ('e1', 8), ('e3', 2));
-- B3. Qui lit.
SELECT pg_temp.egal(string_agg(q || ' ' || (pg_temp.paiements(q, r) #>> '{}'), ', ' ORDER BY q), 'ad 42501, d 42501, e1 42501, p 42501, s 42501',
                    'B3 refusé : l''autre adulte, l''enfant, l''élève adulte, l''enseignante, la direction')
  FROM (VALUES ('s', 'guardian'), ('e1', 'student'), ('ad', 'student'), ('p', 'teacher'), ('d', 'admin')) x(q, r);

-- C. Curseurs, tailles, droits, index, rejeu.
CREATE TEMP VIEW appels AS SELECT * FROM (VALUES
  (1, 't', 'guardian', format('SELECT public.mouvements_profil_foyer_page(%L, %%s)', pg_temp.i('e1'))),
  (2, 'ad', 'student', 'SELECT public.mes_mouvements_eleve_page(%s)'), (3, 't', 'guardian', 'SELECT public.paiements_foyer_page(%s)')) a(rang, qui, role, appel);
SELECT pg_temp.egal(string_agg(pg_temp.lire(qui, role, format(appel, c)) #>> '{}', ' ' ORDER BY rang, c), '22023 22023 22023 22023 22023 22023',
                    'C curseur illisible, ou venu d''une autre liste')
  FROM appels, unnest(ARRAY[quote_literal('rien'), quote_literal(private.ge_curseur_coder(now()::text, gen_random_uuid()))]) c;
SELECT pg_temp.egal(string_agg((pg_temp.lire(qui, role, format(appel, 'NULL, ' || n)) ->> 'taille'), ' ' ORDER BY rang, n), '1 100 1 100 1 100', 'C une page a de 1 à 100 lignes')
  FROM appels, unnest(ARRAY[0, 5000]) n;
SELECT pg_temp.egal((SELECT string_agg(r || ' ' || (SELECT string_agg(has_function_privilege(r, f, 'EXECUTE')::text, ' ') FROM unnest(ARRAY[
                       'public.mouvements_profil_foyer_page(uuid,text,integer)', 'public.mes_mouvements_eleve_page(text,integer)',
                       'public.paiements_foyer_page(text,integer)', 'public.paiements_foyer(bigint)']) f), ', ' ORDER BY r)
                       FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r),
                    'anon false false false false, authenticated true true true true, service_role false false false false', 'C un compte connecté, personne d''autre');
SELECT pg_temp.egal((SELECT string_agg(DISTINCT has_function_privilege(r, p.oid, 'EXECUTE')::text, ' ') FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r, pg_proc p
                      WHERE p.pronamespace = 'private'::regnamespace AND p.proname IN ('bf1_curseur_coder', 'bf1_curseur_lire', 'bf1_mouvements_page', 'bf1_paiements_du_foyer', 'bf1_paiement_json')),
                    'false', 'C ce que ces portes partagent ne s''appelle pas du dehors');
SELECT pg_temp.egal((SELECT indexdef FROM pg_indexes WHERE indexname = 'wallet_entries_portefeuille_idx'),
                    'CREATE INDEX wallet_entries_portefeuille_idx ON public.wallet_entries USING btree (wallet_id, created_at DESC, id DESC)', 'C l''index d''un portefeuille');
\ir ../migrations/20261226398970_mouvements_et_paiements_par_pages.sql
SELECT pg_temp.egal((pg_temp.paiements('t', 'guardian') ->> 1) || ', ' || (pg_temp.mouvements('t', 'guardian', 'e1') ->> 1), '20 20 9, 20 20 20 5', 'C rejouée');
ROLLBACK;
