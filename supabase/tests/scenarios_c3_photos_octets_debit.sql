-- C3 PHOTOS DU CHAT (03/12/2026). Migration 20261210212000_c3_photos_octets_debit.sql.
--
-- Ce que le scenario prouve :
--   (a) un compte lit jusqu'a 300 images par heure (12 par appel), puis la
--       reponse est « non » ; un autre compte a son propre compte ;
--   (b) l'heure suivante, le compte repart (ligne mise a jour, pas effacee) ;
--   (c) le seau ne porte pas l'identifiant en clair ;
--   (d) refus : sans compte (42501), nombre hors de 1 a 12 (22023) ;
--   (e) droits : executable par authenticated seulement (ni anon, ni PUBLIC),
--       DEFINER, search_path vide.
-- A rejouer sur une base NEUVE (stub_auth puis toutes les migrations).
-- Tout est annule a la fin. Mots d'effacement : aucun.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'C3 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.refus(p_sql text, p_code text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_passe boolean := false;
  v_code text;
BEGIN
  BEGIN
    EXECUTE p_sql;
    v_passe := true;
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE;
  END;
  IF v_passe THEN
    RAISE EXCEPTION 'C3 ROUGE : % (aucun refus)', p_label;
  END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'C3 ROUGE : % (code % au lieu de %)', p_label, v_code, p_code;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

-- (d) sans compte
SELECT pg_catalog.set_config('request.jwt.claim.sub', '', true);
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(1)', '42501', 'sans compte : refus');

-- (a) le compte A
SELECT pg_catalog.set_config('request.jwt.claim.sub', 'c3000000-0000-4000-8000-00000000000a', true);
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(0)', '22023', 'zero image : refus');
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(13)', '22023', 'treize images : refus');

DO $a$
DECLARE
  v_ok boolean;
  i integer;
BEGIN
  -- 25 appels de 12 = 300 : tous permis.
  FOR i IN 1..25 LOOP
    v_ok := public.message_images_octets_debit(12);
    IF v_ok IS NOT TRUE THEN
      RAISE EXCEPTION 'C3 ROUGE : appel % refuse avant 300', i;
    END IF;
  END LOOP;
END $a$;
SELECT pg_temp.vrai(public.message_images_octets_debit(1) IS FALSE, '301e image de l''heure : non');

-- Un autre compte n'est pas touche.
SELECT pg_catalog.set_config('request.jwt.claim.sub', 'c3000000-0000-4000-8000-00000000000b', true);
SELECT pg_temp.vrai(public.message_images_octets_debit(12) IS TRUE, 'compte B : son propre compte');

-- (c) aucun identifiant en clair
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.rate_limits WHERE bucket LIKE '%c3000000%')
  AND (SELECT count(*) FROM public.rate_limits WHERE bucket LIKE 'octets-images:%') = 2,
  'seaux sans identifiant en clair, un par compte');

-- (b) l'heure suivante : la ligne du compte A est reculee d'une heure.
UPDATE public.rate_limits
   SET updated_at = updated_at - interval '1 hour'
 WHERE bucket = 'octets-images:' || pg_catalog.md5('c3000000-0000-4000-8000-00000000000a');
SELECT pg_catalog.set_config('request.jwt.claim.sub', 'c3000000-0000-4000-8000-00000000000a', true);
SELECT pg_temp.vrai(public.message_images_octets_debit(12) IS TRUE, 'heure suivante : le compte repart');
SELECT pg_temp.vrai(
  (SELECT tokens FROM public.rate_limits
    WHERE bucket = 'octets-images:' || pg_catalog.md5('c3000000-0000-4000-8000-00000000000a')) = 12,
  'heure suivante : compte remis a 12');

-- (e) droits
SELECT pg_temp.vrai(
  has_function_privilege('authenticated', 'public.message_images_octets_debit(integer)', 'EXECUTE'),
  'authenticated execute');
SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'public.message_images_octets_debit(integer)', 'EXECUTE'),
  'anon n''execute pas');
SELECT pg_temp.vrai(
  (SELECT p.prosecdef AND p.proconfig = ARRAY['search_path=""']
     FROM pg_catalog.pg_proc p
    WHERE p.oid = 'public.message_images_octets_debit(integer)'::regprocedure),
  'DEFINER, search_path vide');

\o
SELECT 'C3 PHOTOS OCTETS DEBIT : VERT' AS resultat;
ROLLBACK;
