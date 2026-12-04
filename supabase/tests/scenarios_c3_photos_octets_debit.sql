-- C3 PHOTOS DU CHAT (03/12/2026, revu le 04/12). Migration
-- 20261210212000_c3_photos_octets_debit.sql.
--
-- Ce que le scenario prouve :
--   (a) poids : une miniature vaut 1 point, une image complete 20 ;
--   (b) un usage intense passe (3 fils de 200 photos parcourus deux fois, 60
--       apercus : 2 400 points) ; le plafond tombe a 6 000 points, et une
--       demande refusee ne fait pas monter le niveau ;
--   (c) seau a fuite : 30 minutes plus tard, 3 000 points sont rendus (aucune
--       fenetre a l'heure pleine) ; un autre compte a son propre seau ;
--   (d) le seau ne porte pas l'identifiant en clair ;
--   (e) refus : sans compte (42501), nombres hors bornes (22023) ;
--   (g) updated_at ne recule jamais (heure lue apres le verrou) ;
--   (f) droits : executable par authenticated seulement (ni anon, ni PUBLIC),
--       DEFINER, search_path vide ;
--   (h) verification du 04/12, point 2 : message_image_lire_depot rend l'age
--       du depot (age_s) et message_image_annuler refuse un depot de moins de
--       10 minutes (ImageDepotEnCours) ; porte des candidats gardee, droits
--       inchanges. Le parcours complet (refus, puis abandon passe 10 min) est
--       joue dans scenarios_images_messagerie.sql et scenarios_image_candidat.sql.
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

-- (e) sans compte
SELECT pg_catalog.set_config('request.jwt.claim.sub', '', true);
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(1, 0)', '42501', 'sans compte : refus');

SELECT pg_catalog.set_config('request.jwt.claim.sub', 'c3000000-0000-4000-8000-00000000000a', true);
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(0, 0)', '22023', 'rien a lire : refus');
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(13, 0)', '22023', 'treize miniatures : refus');
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(0, 2)', '22023', 'deux images completes : refus');
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(-1, 1)', '22023', 'nombre negatif : refus');
SELECT pg_temp.refus('SELECT public.message_images_octets_debit(NULL, 1)', '22023', 'nombre nul : refus');

CREATE FUNCTION pg_temp.niveau(p_compte text) RETURNS real
LANGUAGE sql AS $$
  SELECT tokens FROM public.rate_limits
   WHERE bucket = 'octets-images:' || pg_catalog.md5(p_compte)
$$;

-- (a) poids
SELECT pg_temp.vrai(public.message_images_octets_debit(12, 0) IS TRUE, 'douze miniatures permises');
SELECT pg_temp.vrai(public.message_images_octets_debit(0, 1) IS TRUE, 'une image complete permise');
SELECT pg_temp.vrai(
  pg_temp.niveau('c3000000-0000-4000-8000-00000000000a') BETWEEN 31.5 AND 32.5,
  'niveau 12 + 20 = 32 points');

-- (b) usage intense : 1 200 miniatures (100 appels de 12) et 60 apercus.
DO $a$
DECLARE
  i integer;
BEGIN
  FOR i IN 1..100 LOOP
    IF public.message_images_octets_debit(12, 0) IS NOT TRUE THEN
      RAISE EXCEPTION 'C3 ROUGE : usage intense refuse (miniatures, appel %)', i;
    END IF;
  END LOOP;
  FOR i IN 1..60 LOOP
    IF public.message_images_octets_debit(0, 1) IS NOT TRUE THEN
      RAISE EXCEPTION 'C3 ROUGE : usage intense refuse (apercu %)', i;
    END IF;
  END LOOP;
  RAISE NOTICE 'OK usage intense (2 432 points) permis';
END $a$;

-- Jusqu'au plafond : le reste en miniatures, puis le refus.
DO $b$
DECLARE
  i integer := 0;
BEGIN
  WHILE public.message_images_octets_debit(12, 0) LOOP
    i := i + 1;
    IF i > 400 THEN
      RAISE EXCEPTION 'C3 ROUGE : aucun plafond';
    END IF;
  END LOOP;
  RAISE NOTICE 'OK plafond atteint apres % appels de plus', i;
END $b$;
SELECT pg_temp.vrai(
  pg_temp.niveau('c3000000-0000-4000-8000-00000000000a') BETWEEN 5980 AND 6000,
  'plafond de 6 000 points');
SELECT pg_temp.vrai(public.message_images_octets_debit(0, 1) IS FALSE, 'au plafond : image complete refusee');
SELECT pg_temp.vrai(
  pg_temp.niveau('c3000000-0000-4000-8000-00000000000a') <= 6000,
  'une demande refusee ne monte pas le niveau');

-- (c) un autre compte n'est pas touche.
SELECT pg_catalog.set_config('request.jwt.claim.sub', 'c3000000-0000-4000-8000-00000000000b', true);
SELECT pg_temp.vrai(public.message_images_octets_debit(12, 0) IS TRUE, 'compte B : son propre seau');

-- (d) aucun identifiant en clair
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.rate_limits WHERE bucket LIKE '%c3000000%')
  AND (SELECT count(*) FROM public.rate_limits WHERE bucket LIKE 'octets-images:%') = 2,
  'seaux sans identifiant en clair, un par compte');

-- (c) la fuite : 30 minutes plus tard, 3 000 points sont rendus.
UPDATE public.rate_limits
   SET updated_at = updated_at - interval '30 minutes'
 WHERE bucket = 'octets-images:' || pg_catalog.md5('c3000000-0000-4000-8000-00000000000a');
SELECT pg_catalog.set_config('request.jwt.claim.sub', 'c3000000-0000-4000-8000-00000000000a', true);
SELECT pg_temp.vrai(public.message_images_octets_debit(0, 1) IS TRUE, 'trente minutes plus tard : permis');
SELECT pg_temp.vrai(
  pg_temp.niveau('c3000000-0000-4000-8000-00000000000a') BETWEEN 3000 AND 3030,
  'trente minutes plus tard : niveau d''environ 3 020 points');

-- (g) updated_at ne recule jamais (revue adverse du 04/12, point 9) : une
-- ligne ecrite par un appel plus tardif (ici, une heure d'avance) n'est pas
-- ramenee en arriere, et le niveau ne fuit pas a reculons.
UPDATE public.rate_limits
   SET updated_at = pg_catalog.clock_timestamp() + interval '1 hour'
 WHERE bucket = 'octets-images:' || pg_catalog.md5('c3000000-0000-4000-8000-00000000000a');
CREATE TEMP TABLE c3_avant AS
  SELECT updated_at, tokens FROM public.rate_limits
   WHERE bucket = 'octets-images:' || pg_catalog.md5('c3000000-0000-4000-8000-00000000000a');
SELECT pg_temp.vrai(public.message_images_octets_debit(1, 0) IS TRUE, 'appel apres une heure plus tardive');
SELECT pg_temp.vrai(
  (SELECT r.updated_at >= a.updated_at AND r.tokens = a.tokens + 1
     FROM public.rate_limits r, c3_avant a
    WHERE r.bucket = 'octets-images:' || pg_catalog.md5('c3000000-0000-4000-8000-00000000000a')),
  'updated_at ne recule pas, le niveau ne fuit pas a reculons');

-- (f) droits
SELECT pg_temp.vrai(
  has_function_privilege('authenticated', 'public.message_images_octets_debit(integer, integer)', 'EXECUTE'),
  'authenticated execute');
SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'public.message_images_octets_debit(integer, integer)', 'EXECUTE'),
  'anon n''execute pas');
SELECT pg_temp.vrai(
  NOT has_function_privilege('public', 'public.message_images_octets_debit(integer, integer)', 'EXECUTE'),
  'PUBLIC n''execute pas');
SELECT pg_temp.vrai(
  (SELECT p.prosecdef AND p.proconfig = ARRAY['search_path=""']
     FROM pg_catalog.pg_proc p
    WHERE p.oid = 'public.message_images_octets_debit(integer, integer)'::regprocedure),
  'DEFINER, search_path vide');

-- (h) l'age du depot, juge par la base
SELECT pg_temp.vrai(
  (SELECT bool_and(p.prosecdef AND p.proconfig = ARRAY['search_path=""']
                   AND p.prosrc LIKE '%com_appelant_candidat%')
     FROM pg_catalog.pg_proc p
    WHERE p.oid IN ('public.message_image_annuler(uuid)'::regprocedure,
                    'public.message_image_lire_depot(uuid)'::regprocedure)),
  'annuler et lire_depot : DEFINER, search_path vide, porte des candidats gardee');
SELECT pg_temp.vrai(
  (SELECT p.prosrc LIKE '%ImageDepotEnCours%' AND p.prosrc LIKE '%10 minutes%'
     FROM pg_catalog.pg_proc p
    WHERE p.oid = 'public.message_image_annuler(uuid)'::regprocedure),
  'annuler refuse un depot de moins de 10 minutes');
SELECT pg_temp.vrai(
  (SELECT p.prosrc LIKE '%age_s%'
     FROM pg_catalog.pg_proc p
    WHERE p.oid = 'public.message_image_lire_depot(uuid)'::regprocedure),
  'lire_depot rend l''age du depot');
SELECT pg_temp.vrai(
  has_function_privilege('authenticated', 'public.message_image_annuler(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.message_image_annuler(uuid)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.message_image_lire_depot(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.message_image_lire_depot(uuid)', 'EXECUTE'),
  'droits inchanges : authenticated oui, anon non');

\o
SELECT 'C3 PHOTOS OCTETS DEBIT : VERT' AS resultat;
ROLLBACK;
