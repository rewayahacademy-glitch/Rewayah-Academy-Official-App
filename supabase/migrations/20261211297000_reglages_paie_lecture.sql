-- REGLAGES-PAIE (11/12/2026) : la direction lit, sur son ecran de la paie, le minimum de versement des
-- gains de remplacement (P5 du guide de l'enseignant) : celui en vigueur ce mois et ceux deja fixes pour
-- un mois a venir. Le geste qui le fixe existe deja (`public.fixer_minimum_remplacement`, migration
-- 20261211261000) ; il manquait une lecture qui ne passe pas par le calcul complet du releve, et qui dise
-- aussi les mois a venir (le releve ne rend que le minimum du mois lu).
--
-- CE QUE FAIT CE FICHIER
--   `public.reglages_paie_direction()` (lecture seule, STABLE) : garde admin + compte valide (42501 sinon) ;
--   rend le mois comptable en cours, la devise de la paie de ce mois, et pour le minimum de remplacement :
--   le montant en vigueur, le mois depuis lequel il vaut (null : jamais fixe, 0), et la liste des minimums
--   deja fixes pour un mois a venir (mois d'effet, montant), du plus proche au plus lointain.
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * aucun reglage ne change : la lecture seule s'ajoute ;
--   * les reglages du point de fin de seance (`point_seance.*`, PR #883) ne sont pas lus ici : #883 n'est
--     pas dans `main` le 11/12/2026.
--
-- Fichier SANS mot d'effacement, sans BEGIN ni COMMIT de premier niveau, rejouable. N'installe rien tout
-- seul. Scenario : supabase/tests/scenarios_reglages_paie.sql.
-- PREREQUIS : 20261211261000_paie_suite_minimum_remplacant.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.pai_minimum_remplacement_au(date)',
    'private.pai_politique_au(date)',
    'private.bf1_fuseau_comptable()',
    'private.bf1_montant(bigint,text)',
    'public.fixer_minimum_remplacement(bigint,date)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'REGLAGES-PAIE : % absente, installer d''abord 20261211261000', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.paie_minimum_remplacement') IS NULL THEN
    RAISE EXCEPTION 'REGLAGES-PAIE : table paie_minimum_remplacement absente, installer d''abord 20261211261000';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La lecture
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.reglages_paie_direction()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_courant date;
  v_devise text;
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  v_courant := pg_catalog.date_trunc('month', (pg_catalog.now() AT TIME ZONE private.bf1_fuseau_comptable()))::date;
  v_devise := coalesce((private.pai_politique_au(v_courant)).devise, 'USD');
  RETURN pg_catalog.jsonb_build_object(
    'moisCourant', pg_catalog.to_char(v_courant, 'YYYY-MM-DD'),
    'devise', v_devise,
    'minimumRemplacement', pg_catalog.jsonb_build_object(
      'enVigueur', private.bf1_montant(private.pai_minimum_remplacement_au(v_courant), v_devise),
      'depuis', (SELECT pg_catalog.to_char(max(x.mois_effet), 'YYYY-MM-DD')
                   FROM public.paie_minimum_remplacement x WHERE x.mois_effet <= v_courant),
      'aVenir', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'moisEffet', pg_catalog.to_char(x.mois_effet, 'YYYY-MM-DD'),
                 'montant', private.bf1_montant(x.montant_minor, x.devise)) ORDER BY x.mois_effet)
          FROM public.paie_minimum_remplacement x WHERE x.mois_effet > v_courant), '[]'::jsonb)));
END;
$function$;

ALTER FUNCTION public.reglages_paie_direction() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.reglages_paie_direction() FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.reglages_paie_direction() FROM agent_ro';
  END IF;
END;
$agent_ro$;
GRANT EXECUTE ON FUNCTION public.reglages_paie_direction() TO authenticated;

COMMENT ON FUNCTION public.reglages_paie_direction() IS
  'REGLAGES-PAIE (11/12/2026) : les reglages de la paie que la direction fixe elle-meme, en lecture : le minimum de versement des gains de remplacement (P5 du guide) en vigueur ce mois, depuis quel mois, et ceux deja fixes pour un mois a venir. Garde : admin + compte valide. Lecture seule.';

-- ---------------------------------------------------------------------------
-- 2. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.reglages_paie_direction()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'public.reglages_paie_direction()', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.reglages_paie_direction()', 'EXECUTE') THEN
    RAISE EXCEPTION 'REGLAGES-PAIE postflight : droits incorrects';
  END IF;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid = 'public.reglages_paie_direction()'::pg_catalog.regprocedure
          AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']::text[]
                   AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres')) THEN
    RAISE EXCEPTION 'REGLAGES-PAIE postflight : SECURITY DEFINER, search_path ou proprietaire incorrect';
  END IF;
END;
$postflight$;
