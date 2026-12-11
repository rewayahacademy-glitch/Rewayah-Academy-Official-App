-- REGLAGES-PAIE, point 2 (pilote, 11/12/2026) : la direction regle elle-meme, depuis Finance > Paie des
-- enseignants, les reglages du point de fin de seance (POINT-DE-SEANCE, #883, migration 20261211294000)
-- qui ne se changeaient qu'en SQL (fiche LOT-6-POINT-DE-SEANCE.md, point 5 : « Aucun ecran de la
-- direction pour les reglages »).
--
-- CE QUE FAIT CE FICHIER
--   1. `public.reglages_point_seance_direction()` (lecture seule, STABLE) : garde admin + compte valide
--      (42501 sinon) ; rend les trois reglages utiles a la direction, tels que le serveur les lit :
--        * `modifiableHeures` (`point_seance.modifiable_heures`, 24 par defaut) : le delai pendant lequel
--          l'enseignant corrige un point envoye ;
--        * `aSuiviParSemaine` (`point_seance.a_suivi_par_semaine`, 1) : un « A suivi » laisse par defaut
--          compte pour une observation « Acquis » au plus N fois par semaine et par etape (garde-fou
--          contre un « Stable » trop rapide, REGLAGES.md) ;
--        * `tientLieuDeCahier` (`point_seance.tient_lieu_de_cahier`, vrai) : une seance qui a son point
--          n'attend plus son cahier (arbitrage du 13/11/2026, n. 1).
--   2. `public.fixer_reglages_point_seance(heures, par_semaine, tient_lieu)` : la direction (admin, compte
--      valide) change un ou plusieurs de ces reglages ; un parametre nul garde la valeur. Bornes
--      (arbitrage du 11/12/2026, agent REGLAGES-PAIE) : delai de 1 a 168 heures (une semaine au plus :
--      au-dela, un point corrige longtemps apres la paie du mois) ; « A suivi » de 0 a 7 par semaine
--      (0 : un « A suivi » ne compte jamais comme « Acquis ») ; booleen pour le cahier. Hors bornes :
--      22023, rien n'est ecrit. Chaque ecriture passe par `app_config` (journal `app_config_history`,
--      declencheur existant) et le geste est journalise (`log_sensitive_access`).
--   `point_seance.debut` n'est pas expose : c'est l'instant de l'installation (rien de retroactif), pas un
--   reglage de la direction.
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * aucune valeur ne change a l'installation ;
--   * le reglage du cahier ne rouvre ni ne ferme retroactivement une ligne deja lue ailleurs : il vaut pour
--     les lectures suivantes.
--
-- Fichier SANS mot d'effacement, sans BEGIN ni COMMIT de premier niveau, rejouable. N'installe rien tout
-- seul. Scenario : supabase/tests/scenarios_reglages_point_seance.sql.
-- PREREQUIS : 20261211294000_point_de_seance.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.point_seance_reglage_int(text,integer)') IS NULL
     OR pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL
     OR pg_catalog.to_regclass('public.app_config') IS NULL THEN
    RAISE EXCEPTION 'REGLAGES-PAIE point de seance : installer d''abord 20261211294000_point_de_seance.sql';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La lecture
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.reglages_point_seance_json()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'modifiableHeures', private.point_seance_reglage_int('point_seance.modifiable_heures', 24),
    'aSuiviParSemaine', private.point_seance_reglage_int('point_seance.a_suivi_par_semaine', 1),
    'tientLieuDeCahier', coalesce((SELECT CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'boolean'
                                               THEN (c.value #>> '{}')::boolean END
                                     FROM public.app_config c
                                    WHERE c.key = 'point_seance.tient_lieu_de_cahier'), false));
$function$;

CREATE OR REPLACE FUNCTION public.reglages_point_seance_direction()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN private.reglages_point_seance_json();
END;
$function$;

-- ---------------------------------------------------------------------------
-- 2. Le geste
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fixer_reglages_point_seance(
  p_modifiable_heures integer DEFAULT NULL,
  p_a_suivi_par_semaine integer DEFAULT NULL,
  p_tient_lieu_de_cahier boolean DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_avant jsonb;
  v_apres jsonb;
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_modifiable_heures IS NOT NULL AND (p_modifiable_heures < 1 OR p_modifiable_heures > 168) THEN
    RAISE EXCEPTION 'point de seance : delai de correction entre 1 et 168 heures attendu' USING ERRCODE = '22023';
  END IF;
  IF p_a_suivi_par_semaine IS NOT NULL AND (p_a_suivi_par_semaine < 0 OR p_a_suivi_par_semaine > 7) THEN
    RAISE EXCEPTION 'point de seance : « A suivi » entre 0 et 7 par semaine attendu' USING ERRCODE = '22023';
  END IF;
  v_avant := private.reglages_point_seance_json();
  IF p_modifiable_heures IS NOT NULL THEN
    INSERT INTO public.app_config (key, value, updated_by, updated_at)
    VALUES ('point_seance.modifiable_heures', pg_catalog.to_jsonb(p_modifiable_heures), v_uid, pg_catalog.now())
    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_by = EXCLUDED.updated_by,
                                    updated_at = EXCLUDED.updated_at
      WHERE public.app_config.value IS DISTINCT FROM EXCLUDED.value;
  END IF;
  IF p_a_suivi_par_semaine IS NOT NULL THEN
    INSERT INTO public.app_config (key, value, updated_by, updated_at)
    VALUES ('point_seance.a_suivi_par_semaine', pg_catalog.to_jsonb(p_a_suivi_par_semaine), v_uid, pg_catalog.now())
    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_by = EXCLUDED.updated_by,
                                    updated_at = EXCLUDED.updated_at
      WHERE public.app_config.value IS DISTINCT FROM EXCLUDED.value;
  END IF;
  IF p_tient_lieu_de_cahier IS NOT NULL THEN
    INSERT INTO public.app_config (key, value, updated_by, updated_at)
    VALUES ('point_seance.tient_lieu_de_cahier', pg_catalog.to_jsonb(p_tient_lieu_de_cahier), v_uid, pg_catalog.now())
    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_by = EXCLUDED.updated_by,
                                    updated_at = EXCLUDED.updated_at
      WHERE public.app_config.value IS DISTINCT FROM EXCLUDED.value;
  END IF;
  v_apres := private.reglages_point_seance_json();
  PERFORM public.log_sensitive_access('reglages_point_seance_fixes', 'app_config', 'point_seance',
    pg_catalog.jsonb_build_object('avant', v_avant, 'apres', v_apres));
  RETURN v_apres;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Droits et commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_oid IN ARRAY ARRAY[
    'private.reglages_point_seance_json()'::pg_catalog.regprocedure,
    'public.reglages_point_seance_direction()'::pg_catalog.regprocedure,
    'public.fixer_reglages_point_seance(integer,integer,boolean)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_oid);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_oid);
    END IF;
  END LOOP;
END;
$droits$;
GRANT EXECUTE ON FUNCTION public.reglages_point_seance_direction() TO authenticated;
GRANT EXECUTE ON FUNCTION public.fixer_reglages_point_seance(integer, integer, boolean) TO authenticated;

COMMENT ON FUNCTION private.reglages_point_seance_json() IS
  'REGLAGES-PAIE (11/12/2026) : les reglages point_seance.* utiles a la direction (delai de correction, « A suivi » par semaine, le point tient lieu de cahier), tels que le serveur les lit. Privee.';
COMMENT ON FUNCTION public.reglages_point_seance_direction() IS
  'REGLAGES-PAIE (11/12/2026) : lecture par la direction des reglages du point de fin de seance. Garde : admin + compte valide. Lecture seule.';
COMMENT ON FUNCTION public.fixer_reglages_point_seance(integer, integer, boolean) IS
  'REGLAGES-PAIE (11/12/2026) : la direction change les reglages du point de fin de seance dans app_config (delai de correction 1 a 168 h, « A suivi » 0 a 7 par semaine, point tient lieu de cahier) ; nul = inchange. Garde : admin + compte valide. Journal : app_config_history et log_sensitive_access.';

-- ---------------------------------------------------------------------------
-- 4. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.fixer_reglages_point_seance(integer,integer,boolean)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.reglages_point_seance_direction()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'public.fixer_reglages_point_seance(integer,integer,boolean)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.fixer_reglages_point_seance(integer,integer,boolean)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.reglages_point_seance_direction()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.reglages_point_seance_json()', 'EXECUTE') THEN
    RAISE EXCEPTION 'REGLAGES-PAIE point de seance postflight : droits incorrects';
  END IF;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid IN ('private.reglages_point_seance_json()'::pg_catalog.regprocedure,
                        'public.reglages_point_seance_direction()'::pg_catalog.regprocedure,
                        'public.fixer_reglages_point_seance(integer,integer,boolean)'::pg_catalog.regprocedure)
          AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']::text[]
                   AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres')) THEN
    RAISE EXCEPTION 'REGLAGES-PAIE point de seance postflight : SECURITY DEFINER, search_path ou proprietaire incorrect';
  END IF;
END;
$postflight$;
