-- Apres un cours, l'ecran de l'enseignant doit proposer le bon geste : le point de fin de seance (dont depend le
-- versement du mois) ou le cahier (seances d'avant la regle, ou sans aucun eleve present). Il ne pouvait pas le savoir :
-- `points_seance_a_faire()` ne dit que ce qui manque, ni la date de depart de la regle, ni les points deja envoyes.
--
-- `mes_etats_points_seance()` (lecture seule) rend, pour l'enseignant connecte :
--   * `debut` : le reglage `point_seance.debut` ; une seance commencee avant n'attend aucun point ; nul sans reglage ;
--   * `seances` : { "<seance>": "a_ecrire" | "envoye" | "sans_present" }, les seances tenues des 35 derniers jours dont
--     il est l'enseignant (titulaire ou remplacant), depuis `debut`.
-- Les memes regles que `points_seance_a_faire()`, par les memes fonctions privees : rien n'est recalcule ici.
--
-- Mots d'effacement : aucun. Aucune donnee ecrite. Sans BEGIN ni COMMIT de premier niveau. Rejouable.
-- Scenario : supabase/tests/scenarios_etats_points_seance.sql.
-- PREREQUIS : 20261211294000_point_de_seance.sql.

DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.point_seance_debut()',
    'private.point_seance_tenue(uuid)',
    'private.point_seance_enseignant(uuid)',
    'private.point_seance_presents(uuid)',
    'public.points_seance_a_faire()'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'etats des points de seance : % absente, installer d''abord 20261211294000', v_f;
    END IF;
  END LOOP;
END;
$preflight$;

CREATE OR REPLACE FUNCTION public.mes_etats_points_seance()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_debut timestamptz := private.point_seance_debut();
  v_seances jsonb;
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'etats des points de seance refuses' USING ERRCODE = '42501';
  END IF;

  SELECT coalesce(pg_catalog.jsonb_object_agg(x.id::text, x.etat), '{}'::jsonb)
    INTO v_seances
    FROM (
      SELECT s.id,
             CASE
               WHEN EXISTS (SELECT 1 FROM public.point_seance pt WHERE pt.session_id = s.id) THEN 'envoye'
               WHEN EXISTS (SELECT 1 FROM private.point_seance_presents(s.id)) THEN 'a_ecrire'
               ELSE 'sans_present'
             END AS etat
        FROM public.sessions s
       WHERE s.deleted_at IS NULL
         AND s.groupe_id IS NOT NULL
         AND s.started_at >= greatest(v_debut, pg_catalog.now() - interval '35 days')
         AND (s.teacher_id = v_user
              OR EXISTS (SELECT 1 FROM public.remplacements_seance r
                          WHERE r.session_id = s.id AND r.enseignant_remplacant_id = v_user))
         AND private.point_seance_enseignant(s.id) = v_user
         AND private.point_seance_tenue(s.id)
    ) x;

  RETURN pg_catalog.jsonb_build_object(
    'debut', CASE WHEN pg_catalog.isfinite(v_debut) THEN v_debut END,
    'seances', v_seances);
END;
$function$;

ALTER FUNCTION public.mes_etats_points_seance() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.mes_etats_points_seance() FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION public.mes_etats_points_seance() FROM agent_ro;
  END IF;
END;
$agent_ro$;
GRANT EXECUTE ON FUNCTION public.mes_etats_points_seance() TO authenticated;

COMMENT ON FUNCTION public.mes_etats_points_seance() IS
  'Pour l''enseignant connecte : la date de depart de la regle du point de fin de seance (point_seance.debut) et l''etat '
  'du point de chaque seance tenue des 35 derniers jours (a_ecrire, envoye, sans_present). L''ecran choisit ainsi entre '
  'le point et le cahier. Garde : enseignant + compte valide. Lecture seule.';
