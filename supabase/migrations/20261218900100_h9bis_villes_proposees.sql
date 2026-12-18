-- H9-BIS (harmonisation du 17/12/2026). Deuxieme migration du lot : public.villes_proposees (les villes proposees a la
-- personne selon le decalage horaire de son appareil, a l'inscription et dans les reglages).
--
-- MESURE (production, lecture seule, pg_stat_statements, 18/12/2026) : 1 475 appels, 235 ms en moyenne, 10 799 blocs
-- par appel. Le corps installe en production est celui du depot (md5 de prosrc 0828009bd082220ae6301ff5ec3313e1).
-- Cause : « SELECT DISTINCT fuseau_iana FROM villes_ref » est filtre par le decalage ET par app_private.fuseau_connu ;
-- le planificateur pousse ce filtre sous le DISTINCT et le calcule pour chacune des 34 215 villes (deux conversions
-- d'heure et une fonction par ville) au lieu des 356 fuseaux distincts. Local, a 34 215 villes : 44 ms de filtre,
-- 19 000 blocs.
--
-- CE QUI CHANGE : « OFFSET 0 » dans la sous-requete du DISTINCT (le filtre se calcule apres, une fois par fuseau).
-- Memes colonnes, memes lignes, meme ordre ; la fonction reste STABLE (le decalage depend de l'heure du jour : aucune
-- table de decalages figee, l'heure d'ete reste juste). Preuve : supabase/tests/scenarios_h9bis_villes.sql.
--
-- MOTS D'EFFACEMENT : DROP 0, DELETE 0, TRUNCATE 0. Aucune donnee ecrite. Sans BEGIN ni COMMIT de premier niveau.
-- Rejouable.

DO $preflight$
DECLARE
  v_md5 text;
  v_src text;
BEGIN
  SELECT pg_catalog.md5(p.prosrc), p.prosrc INTO v_md5, v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure('public.villes_proposees(integer,integer)');
  IF v_md5 IS NULL THEN
    RAISE EXCEPTION 'H9-BIS : public.villes_proposees(integer,integer) absente';
  END IF;
  IF v_md5 IS DISTINCT FROM '0828009bd082220ae6301ff5ec3313e1' AND pg_catalog.strpos(v_src, 'H9-BIS') = 0 THEN
    RAISE EXCEPTION 'H9-BIS : corps inattendu de villes_proposees (md5 %) : la fonction a change depuis le depot', v_md5;
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION public.villes_proposees(p_decalage_minutes integer, p_limite integer DEFAULT 12)
 RETURNS TABLE(id bigint, nom text, nom_ar text, pays_code text, region text, fuseau_iana text, milliers integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_limite integer := least(greatest(coalesce(p_limite, 12), 1), 20);
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'proposition non autorisee' USING ERRCODE = '42501';
  END IF;
  IF p_decalage_minutes IS NULL OR p_decalage_minutes NOT BETWEEN -840 AND 840 THEN
    RETURN;
  END IF;
  RETURN QUERY
  WITH fuseaux AS (
    SELECT f.fuseau_iana
      -- H9-BIS : OFFSET 0 garde le DISTINCT en dessous du filtre (356 fuseaux, et non 34 215 villes).
      FROM (SELECT DISTINCT x.fuseau_iana FROM public.villes_ref x OFFSET 0) f
     WHERE app_private.fuseau_connu(f.fuseau_iana)
       AND (pg_catalog.date_part('epoch',
              (pg_catalog.now() AT TIME ZONE f.fuseau_iana) - (pg_catalog.now() AT TIME ZONE 'UTC')) / 60)::integer
           = p_decalage_minutes)
  SELECT v.id, v.nom, v.nom_ar, v.pays_code::text, v.region, v.fuseau_iana, v.milliers
    FROM public.villes_ref v
    JOIN fuseaux f ON f.fuseau_iana = v.fuseau_iana
   ORDER BY v.milliers DESC, v.nom, v.id
   LIMIT v_limite;
END;
$function$;

DO $postflight$
DECLARE
  p pg_catalog.pg_proc%ROWTYPE;
BEGIN
  SELECT * INTO p FROM pg_catalog.pg_proc x
   WHERE x.oid = pg_catalog.to_regprocedure('public.villes_proposees(integer,integer)');
  IF p.oid IS NULL OR pg_catalog.strpos(p.prosrc, 'H9-BIS') = 0 THEN
    RAISE EXCEPTION 'H9-BIS : nouveau corps absent : villes_proposees';
  END IF;
  IF p.proowner IS DISTINCT FROM 'postgres'::regrole
     OR p.prosecdef IS DISTINCT FROM true
     OR p.provolatile IS DISTINCT FROM 's'
     OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[]
     OR p.proacl::text IS DISTINCT FROM '{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}'
     OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'H9-BIS : attributs ou droits modifies : villes_proposees (%, %, %, %)', p.prosecdef,
      p.provolatile, p.proconfig, p.proacl;
  END IF;
END
$postflight$;
