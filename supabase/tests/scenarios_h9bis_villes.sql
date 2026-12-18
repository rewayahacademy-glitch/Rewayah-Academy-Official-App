-- H9-BIS (18/12/2026) : la migration 20261218900100_h9bis_villes_proposees ne change aucune reponse de
-- public.villes_proposees. L'ancien corps (production, md5 de prosrc 0828009bd082220ae6301ff5ec3313e1) est recopie ci-dessous
-- dans le schema temporaire de la seance ; on le compare au nouveau pour tous les decalages de -840 a 840 minutes
-- (par pas de 15), pour quatre limites, avec et sans compte connecte. A rejouer sur une base NEUVE apres toutes les
-- migrations (villes_ref est remplie par les migrations) ; tout se passe dans une transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.villes_avant(p_decalage_minutes integer, p_limite integer DEFAULT 12)
 RETURNS TABLE(id bigint, nom text, nom_ar text, pays_code text, region text, fuseau_iana text, milliers integer)
 LANGUAGE plpgsql STABLE SET search_path TO '' AS $function$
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
      FROM (SELECT DISTINCT x.fuseau_iana FROM public.villes_ref x) f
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

CREATE TEMP TABLE r(cas text, avant text, apres text);
DO $cmp$
DECLARE
  d integer; l integer; a text; b text; v_qui boolean; n_non_vides integer := 0;
BEGIN
  FOREACH v_qui IN ARRAY ARRAY[true, false] LOOP
    PERFORM pg_catalog.set_config('request.jwt.claim.sub',
      CASE WHEN v_qui THEN 'e7000000-0000-4000-8000-000000000001' ELSE '' END, true);
    FOREACH l IN ARRAY ARRAY[1, 12, 20, 99] LOOP
      FOR d IN SELECT g FROM pg_catalog.generate_series(-840, 840, 15) g UNION ALL SELECT NULL UNION ALL SELECT 841 LOOP
        BEGIN
          SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x))::text, '[]') INTO a FROM pg_temp.villes_avant(d, l) x;
        EXCEPTION WHEN OTHERS THEN a := SQLSTATE; END;
        BEGIN
          SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x))::text, '[]') INTO b FROM public.villes_proposees(d, l) x;
        EXCEPTION WHEN OTHERS THEN b := SQLSTATE; END;
        INSERT INTO r VALUES (v_qui::text || '/' || l || '/' || coalesce(d::text, 'null'), a, b);
        IF a NOT IN ('[]', '42501') THEN n_non_vides := n_non_vides + 1; END IF;
      END LOOP;
    END LOOP;
  END LOOP;
  IF n_non_vides < 20 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : jeu trop maigre (% reponses non vides)', n_non_vides;
  END IF;
END $cmp$;
\o
DO $verdict$
DECLARE v record;
BEGIN
  FOR v IN SELECT * FROM r LOOP
    IF v.avant IS DISTINCT FROM v.apres THEN
      RAISE EXCEPTION 'H9-BIS ROUGE : villes % : avant %, apres %', v.cas, pg_catalog.left(v.avant, 200), pg_catalog.left(v.apres, 200);
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM r WHERE cas LIKE 'false/%' AND apres = '42501') THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : le refus sans compte n''a pas ete essaye';
  END IF;
  RAISE NOTICE 'H9-BIS OK : % appels identiques avant et apres', (SELECT pg_catalog.count(*) FROM r);
END $verdict$;
DO $droits$
BEGIN
  IF NOT pg_catalog.has_function_privilege('authenticated', 'public.villes_proposees(integer,integer)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.villes_proposees(integer,integer)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('public', 'public.villes_proposees(integer,integer)'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : droits EXECUTE de villes_proposees';
  END IF;
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.villes_proposees(integer,integer)'::regprocedure), 'H9-BIS') = 0 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : villes_proposees porte encore l''ancien corps';
  END IF;
  RAISE NOTICE 'H9-BIS OK : droits de villes_proposees';
END $droits$;
ROLLBACK;
