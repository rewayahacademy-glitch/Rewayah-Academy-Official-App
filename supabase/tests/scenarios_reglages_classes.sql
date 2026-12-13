-- REGLAGES-CLASSES (20261213400000) : le minimum et les maximums d'une classe, regles par la direction.
-- Prouve :
--   1. les quatre reglages existent avec leurs valeurs posees par les migrations (4, 5, 6, 4) ;
--   2. la direction (admin, en authenticated, sous la RLS de app_config) change le minimum et un maximum
--      tant que le minimum ne depasse aucun maximum ; 4.0 est ecrit 4 ;
--   3. refus 23514 : un minimum plus grand qu'un maximum, ou un maximum plus petit que le minimum ;
--   4. refus 22023 : 0, un nombre negatif, un decimal, un texte, plus de 1000, une valeur geante (3000000000) ;
--   5. refus 42501 : renommer l'une des cles ;
--   6. un comptable n'ecrit rien (RLS, inchangee) ; la validation n'est executable par aucun role de l'API ;
--      le declencheur precede le journal app_config_history.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK). Mots d'effacement : aucun.
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'REGLAGES-CLASSES ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Une ecriture qui doit etre refusee avec ce code (sous le role courant).
CREATE FUNCTION pg_temp.refus(p_sql text, p_code text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_passe boolean := false;
  v_code text;
  v_msg text;
BEGIN
  BEGIN
    EXECUTE p_sql;
    v_passe := true;
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE;
    v_msg := SQLERRM;
  END;
  IF v_passe THEN
    RAISE EXCEPTION 'REGLAGES-CLASSES ROUGE : % (aucun refus)', p_label;
  END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'REGLAGES-CLASSES ROUGE : % (code % au lieu de % : %)', p_label, v_code, p_code, v_msg;
  END IF;
  IF p_code IN ('23514', '22023') AND v_msg NOT LIKE 'bornes des classes : %' THEN
    RAISE EXCEPTION 'REGLAGES-CLASSES ROUGE : % (message sans le prefixe lu par l''ecran : %)', p_label, v_msg;
  END IF;
  RAISE NOTICE 'OK % (%)', p_label, v_msg;
END $$;

CREATE FUNCTION pg_temp.en_tant_que(p_qui text, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('app_metadata',
  pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_qui, true);
  PERFORM set_config('test.uid', p_qui, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;
CREATE FUNCTION pg_temp.v(p_cle text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT value FROM public.app_config WHERE key = p_cle $$;
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.refus(text, text, text),
  pg_temp.v(text) TO authenticated;

-- 1. Les valeurs posees par les migrations (les memes qu'en production le 13/12/2026).
SELECT pg_temp.vrai(
  pg_temp.v('groupe.minimum_lancement') = '4'::jsonb
  AND pg_temp.v('groupe.capacite_enfant') = '5'::jsonb
  AND pg_temp.v('groupe.capacite_adulte') = '6'::jsonb
  AND pg_temp.v('groupe.capacite_debutant') = '4'::jsonb,
  '1. minimum 4, enfants 5, adultes 6, debutants 4');

-- Une direction et un comptable (comptes inventes).
INSERT INTO auth.users (id, email) VALUES
 ('7c1a0000-0000-0000-0000-000000000001', 'rc-direction@test.invalid'),
 ('7c1a0000-0000-0000-0000-000000000002', 'rc-comptable@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
VALUES
 ('7c1a0000-0000-0000-0000-000000000001', 'RC-A', 'admin', NULL, 'Direction', 'Test', 'active'),
 ('7c1a0000-0000-0000-0000-000000000002', 'RC-C', 'accountant', NULL, 'Comptable', 'Test', 'active');

-- 2. La direction ecrit, en authenticated.
SELECT pg_temp.en_tant_que('7c1a0000-0000-0000-0000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
UPDATE public.app_config SET value = '5'::jsonb WHERE key = 'groupe.capacite_debutant';
UPDATE public.app_config SET value = '5'::jsonb WHERE key = 'groupe.minimum_lancement';
SELECT pg_temp.vrai(
  pg_temp.v('groupe.minimum_lancement') = '5'::jsonb AND pg_temp.v('groupe.capacite_debutant') = '5'::jsonb,
  '2a. debutants 5 puis minimum 5 (egal au plus petit maximum) acceptes');
UPDATE public.app_config SET value = '4.0'::jsonb WHERE key = 'groupe.minimum_lancement';
SELECT pg_temp.vrai(pg_temp.v('groupe.minimum_lancement') = '4'::jsonb, '2b. 4.0 ecrit 4');
UPDATE public.app_config SET value = '8'::jsonb WHERE key = 'groupe.capacite_adulte';
SELECT pg_temp.vrai(pg_temp.v('groupe.capacite_adulte') = '8'::jsonb, '2c. adultes 8 accepte');

-- 3. L'ordre minimum <= chaque maximum.
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '6'::jsonb WHERE key = 'groupe.minimum_lancement'$$,
  '23514', '3a. minimum 6 au-dessus des enfants (5) refuse');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'groupe.capacite_enfant'$$,
  '23514', '3b. enfants 3 sous le minimum (4) refuse');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'groupe.capacite_debutant'$$,
  '23514', '3c. debutants 3 sous le minimum (4) refuse');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'groupe.capacite_adulte'$$,
  '23514', '3d. adultes 3 sous le minimum (4) refuse');

-- 4. Au moins 1, un entier.
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'groupe.minimum_lancement'$$,
  '22023', '4a. minimum 0 refuse');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'groupe.capacite_enfant'$$,
  '22023', '4b. enfants 0 refuse');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '-2'::jsonb WHERE key = 'groupe.capacite_adulte'$$,
  '22023', '4c. adultes -2 refuse');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '4.5'::jsonb WHERE key = 'groupe.capacite_debutant'$$,
  '22023', '4d. debutants 4.5 refuse');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '"quatre"'::jsonb WHERE key = 'groupe.minimum_lancement'$$,
  '22023', '4e. un texte refuse');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '1001'::jsonb WHERE key = 'groupe.capacite_enfant'$$,
  '22023', '4f. enfants 1001 refuse (plafond de garde 1000)');
SELECT pg_temp.refus($$UPDATE public.app_config SET value = '3000000000'::jsonb WHERE key = 'groupe.capacite_adulte'$$,
  '22023', '4g. une valeur geante refusee par une phrase, pas par un debordement');

-- 5. Les cles gardent leur nom.
SELECT pg_temp.refus($$UPDATE public.app_config SET key = 'groupe.minimum_autre' WHERE key = 'groupe.minimum_lancement'$$,
  '42501', '5. renommer le minimum refuse');

SELECT pg_temp.vrai(
  pg_temp.v('groupe.minimum_lancement') = '4'::jsonb AND pg_temp.v('groupe.capacite_enfant') = '5'::jsonb
  AND pg_temp.v('groupe.capacite_adulte') = '8'::jsonb AND pg_temp.v('groupe.capacite_debutant') = '5'::jsonb,
  '3-5. aucun refus n''a rien ecrit');
RESET ROLE;

-- 6. Un comptable n'ecrit rien (RLS) ; droits ; ordre des declencheurs.
SELECT pg_temp.en_tant_que('7c1a0000-0000-0000-0000-000000000002', 'accountant');
SET LOCAL ROLE authenticated;
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'groupe.minimum_lancement';
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(pg_temp.v('groupe.minimum_lancement') = '4'::jsonb, '6a. le comptable ne change pas le minimum');

SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'private.classes_bornes_valider()', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.classes_bornes_valider()', 'EXECUTE')
  AND NOT has_function_privilege('service_role', 'private.classes_bornes_valider()', 'EXECUTE'),
  '6b. la validation n''est executable par aucun role de l''API');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM pg_trigger WHERE tgrelid = 'public.app_config'::regclass
     AND tgname = 'app_config_classes_bornes' AND tgenabled = 'O') = 1
  AND 'app_config_classes_bornes' COLLATE "C" < 'app_config_history' COLLATE "C",
  '6c. declencheur pose, avant le journal');

SELECT 'REGLAGES-CLASSES : tous les controles sont verts' AS verdict;
ROLLBACK;
