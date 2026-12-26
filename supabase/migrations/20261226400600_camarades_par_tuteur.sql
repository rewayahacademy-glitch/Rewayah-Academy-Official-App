-- LES PRÉNOMS DE LA CLASSE, QUAND LE PARENT OUVRE LA SALLE POUR SON ENFANT (26/12/2026).
--
-- D-040 (directeur, 12/11/2026) : « il faut que les autres élèves voient celui qui récite, au moins une partie du nom ».
-- public.camarades_classe_eleve() ne répond qu'au compte de l'élève. L'enfant qui entre par le compte de son parent
-- (D6, 24/10/2026 : public.autoriser_jeton_video_eleve) voyait donc une classe sans prénoms.
--
-- public.camarades_seance_enfant rend les mêmes trois champs, pas un de plus, et seulement :
--   1. à un parent au compte valide, pour un élève de SON foyer, inscrit à CETTE séance et encore dans sa classe ;
--   2. s'il a lui-même ouvert cette salle au nom de cet enfant : le journal de l'entrée le dit (video_token_par_tuteur,
--      « demande_par ») ;
--   3. hors de toute visite : un parent qui observe garde sa règle (l'enseignant et son enfant), et ne lit aucun prénom.
-- Inchangé : camarades_classe_eleve, la visite, les jetons. Additive, rejouable.
-- Scénario : supabase/tests/scenarios_camarades_par_tuteur.sql.

CREATE OR REPLACE FUNCTION public.camarades_seance_enfant(p_session_id uuid, p_eleve uuid)
RETURNS TABLE(profile_id uuid, prenom text, est_moi boolean)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_groupe uuid;
BEGIN
  IF coalesce(v_user IS NOT NULL AND p_session_id IS NOT NULL AND p_eleve IS NOT NULL
              AND public.app_account_valid() AND public.app_role() = 'guardian'
              -- Le foyer lu en base, comme à l'entrée en salle : le jeton de connexion peut dater.
              AND EXISTS (SELECT 1 FROM public.profiles t
                            JOIN public.profiles e ON e.household_id = t.household_id
                           WHERE t.id = v_user AND t.role = 'guardian' AND t.deleted_at IS NULL
                             AND e.id = p_eleve AND e.role = 'student' AND e.deleted_at IS NULL), false) THEN
    SELECT s.groupe_id INTO v_groupe
      FROM public.sessions s
      JOIN public.session_participants sp
        ON sp.session_id = s.id AND sp.profile_id = p_eleve AND sp.role = 'student' AND sp.deleted_at IS NULL
      JOIN public.groupe_membres m
        ON m.groupe_id = s.groupe_id AND m.student_id = p_eleve AND m.left_at IS NULL
     WHERE s.id = p_session_id AND s.deleted_at IS NULL
       -- La salle de cette séance, ouverte par ce parent au nom de cet enfant.
       AND EXISTS (SELECT 1 FROM public.audit_logs a
                    WHERE a.action = 'video_token_par_tuteur' AND a.row_id = p_session_id::text
                      -- « contient » : l'index du journal répond.
                      AND a.payload OPERATOR(pg_catalog.@>) pg_catalog.jsonb_build_object('demande_par', v_user, 'profile_id', p_eleve))
       -- Jamais pendant sa visite.
       AND NOT EXISTS (SELECT 1 FROM public.guardian_session_visit v
                        WHERE v.session_id = p_session_id AND v.observateur_profile_id = v_user AND v.left_at IS NULL)
     LIMIT 1;
  END IF;
  IF v_groupe IS NULL THEN
    RAISE EXCEPTION 'lecture des camarades refusee' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
    SELECT p.id, p.first_name, p.id = p_eleve
      FROM public.groupe_membres m
      JOIN public.profiles p
        ON p.id = m.student_id AND p.deleted_at IS NULL AND p.account_status IN ('active', 'provisional_active')
     WHERE m.groupe_id = v_groupe AND m.left_at IS NULL
     ORDER BY (p.id = p_eleve) DESC, p.first_name, p.id;
END;
$function$;
COMMENT ON FUNCTION public.camarades_seance_enfant(uuid, uuid) IS
  'Le prénom des élèves de la classe, pour le parent qui a ouvert cette salle au nom de son enfant : les mêmes champs que '
  'camarades_classe_eleve, jamais pendant une visite. 42501 pour tout autre.';

ALTER FUNCTION public.camarades_seance_enfant(uuid, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.camarades_seance_enfant(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.camarades_seance_enfant(uuid, uuid) TO authenticated;

DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.camarades_seance_enfant(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'public.camarades_seance_enfant(uuid,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'camarades par tuteur : droits';
  END IF;
END;
$postflight$;
