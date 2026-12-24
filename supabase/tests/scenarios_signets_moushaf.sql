-- Les signets du Moushaf suivent la personne d'un appareil à l'autre (directeur, 23/12/2026).
-- Migration 20261226290000. Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'SIGNETS ROUGE : %', p_label; END IF;
  RAISE NOTICE 'SIGNETS OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('c2312900-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.moi(p text) RETURNS void LANGUAGE sql AS $$
  SELECT set_config('request.jwt.claims', json_build_object('sub', pg_temp.u(p), 'role', 'authenticated',
           'app_metadata', json_build_object('role', 'teacher'))::text, true),
         set_config('request.jwt.claim.sub', pg_temp.u(p)::text, true) $$;
-- Les signets posés, en une ligne : « 50 42|2:255 ».
CREATE FUNCTION pg_temp.poses(p jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg((x ->> 'page') || coalesce('|' || (x ->> 'verset'), ''), ' '
                             ORDER BY (x ->> 'page')::int, x ->> 'verset'), '')
    FROM jsonb_array_elements(p) x WHERE (x ->> 'pose')::boolean $$;
CREATE FUNCTION pg_temp.refuse(p_sql text, p_etat text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_etat text := 'aucune erreur';
BEGIN
  BEGIN EXECUTE p_sql; EXCEPTION WHEN OTHERS THEN v_etat := SQLSTATE; END;
  PERFORM pg_temp.vrai(v_etat = p_etat, p_label || ' (' || v_etat || ')');
END $$;

SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email) VALUES
  (pg_temp.u('1'), 'signets-1@test.invalid'), (pg_temp.u('2'), 'signets-2@test.invalid'),
  (pg_temp.u('3'), 'signets-3@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status) VALUES
  (pg_temp.u('1'), 'RA-SIGNETS-1', 'teacher', 'Essai', 'Un', 'active'),
  (pg_temp.u('2'), 'RA-SIGNETS-2', 'teacher', 'Essai', 'Deux', 'active'),
  (pg_temp.u('3'), 'RA-SIGNETS-3', 'teacher', 'Essai', 'Trois', 'disabled')
ON CONFLICT (id) DO UPDATE SET role = excluded.role, account_status = excluded.account_status;
SET LOCAL session_replication_role = origin;

SELECT pg_temp.moi('1');
SET LOCAL ROLE authenticated;

SELECT pg_temp.vrai(public.signets_mushaf() = '[]'::jsonb, 'au départ : aucun signet');
SELECT pg_temp.vrai(pg_temp.poses(public.signets_mushaf(jsonb_build_array(
  jsonb_build_object('page', 50, 'pose', true, 'le', now() - interval '3 hours'),
  jsonb_build_object('page', 42, 'verset', '2:255', 'pose', true, 'le', now() - interval '3 hours'))))
  = '42|2:255 50', 'le premier appareil pose une page et un verset');
SELECT pg_temp.vrai(pg_temp.poses(public.signets_mushaf()) = '42|2:255 50', 'le second appareil les lit');
SELECT pg_temp.vrai(pg_temp.poses(public.signets_mushaf(jsonb_build_array(
  jsonb_build_object('page', 50, 'pose', false, 'le', now() - interval '1 hour')))) = '42|2:255',
  'le second appareil en retire un');
SELECT pg_temp.vrai(pg_temp.poses(public.signets_mushaf(jsonb_build_array(
  jsonb_build_object('page', 50, 'pose', true, 'le', now() - interval '3 hours')))) = '42|2:255',
  'le premier, en retard, ne le fait pas revenir');
SELECT pg_temp.vrai(pg_temp.poses(public.signets_mushaf(jsonb_build_array(
  jsonb_build_object('page', 50, 'pose', true, 'le', now() + interval '5 years')))) = '42|2:255 50',
  'un geste plus récent le repose');
SELECT pg_temp.vrai((SELECT bool_and((x ->> 'le')::timestamptz <= now()) FROM jsonb_array_elements(public.signets_mushaf()) x),
  'une horloge en avance ne bloque pas l''avenir');
SELECT pg_temp.vrai(pg_temp.poses(public.signets_mushaf(jsonb_build_array(
  jsonb_build_object('page', 605, 'pose', true, 'le', now()),
  jsonb_build_object('page', 0, 'pose', true, 'le', now()),
  jsonb_build_object('page', 42, 'verset', '2:300', 'pose', true, 'le', now()),
  jsonb_build_object('page', 42, 'verset', 'texte', 'pose', true, 'le', now()),
  jsonb_build_object('page', 42, 'verset', '999:999', 'pose', true, 'le', now())))) = '42|2:255 50',
  'une page ou un verset qui n''existe pas ne se garde pas');
SELECT pg_temp.refuse($$SELECT public.signets_mushaf('{"page": 1}'::jsonb)$$, '22023', 'autre chose qu''une liste : refusé');
SELECT pg_temp.refuse($$SELECT public.signets_mushaf((SELECT jsonb_agg(i) FROM generate_series(1, 201) i))$$, '22023',
  'plus de deux cents gestes d''un coup : refusé');
SELECT pg_temp.refuse('SELECT * FROM private.mushaf_signets', '42501', 'la table ne se lit pas directement');

-- Une autre personne : ses signets à elle, jamais ceux du premier.
RESET ROLE; SELECT pg_temp.moi('2'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.signets_mushaf() = '[]'::jsonb, 'une autre personne ne voit rien');
SELECT pg_temp.vrai(pg_temp.poses(public.signets_mushaf((SELECT jsonb_agg(jsonb_build_object(
  'page', i, 'pose', true, 'le', now() - make_interval(mins => 100 - i))) FROM generate_series(1, 60) i))) =
  (SELECT string_agg(i::text, ' ' ORDER BY i) FROM generate_series(11, 60) i),
  'au-delà de cinquante, les plus anciens sortent');

RESET ROLE; SELECT pg_temp.moi('1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.poses(public.signets_mushaf()) = '42|2:255 50', 'les signets du premier n''ont pas bougé');
SELECT pg_temp.vrai(jsonb_array_length(public.mes_donnees_export() -> 'signets_moushaf') = 2,
  'la copie de ses données porte ses signets');
SELECT pg_temp.vrai(public.mes_donnees_export() ? 'position_de_lecture', 'et garde les rubriques d''avant');

RESET ROLE; SELECT pg_temp.moi('3'); SET LOCAL ROLE authenticated;
SELECT pg_temp.refuse('SELECT public.signets_mushaf()', '42501', 'compte suspendu : refusé');
RESET ROLE;

-- Lire n'écrit rien : la date de chaque ligne reste la même.
CREATE TEMP TABLE avant AS SELECT * FROM private.mushaf_signets;
SELECT pg_temp.moi('1'); SET LOCAL ROLE authenticated;
SELECT count(public.signets_mushaf()) FROM generate_series(1, 3);
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT * FROM private.mushaf_signets EXCEPT SELECT * FROM avant)
  AND (SELECT count(*) FROM avant) = (SELECT count(*) FROM private.mushaf_signets), 'lire n''écrit rien');

SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.signets_mushaf(jsonb)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.signets_mushaf(jsonb)', 'EXECUTE')
  AND (SELECT relrowsecurity FROM pg_class WHERE oid = 'private.mushaf_signets'::regclass),
  'fermé au visiteur, règles de lecture actives');
ROLLBACK;
