-- LE DÉTAIL D'UNE SÉANCE RESPECTE LE PARTAGE COUPÉ (27/12/2026, relecture de #1215).
--
-- Sans ancien cahier, public.compte_rendu_famille répondait « enAttente », que la direction ait coupé le partage ou non. Le détail
-- d'une séance montre maintenant à cette place les mots du point de fin de séance : il lui faut savoir que le partage est coupé.
-- Une seule branche change : sans cahier, et partage coupé pour la classe ou pour l'élève, la réponse est « nonPartage », état que
-- l'application connaît déjà. Partage ouvert : « enAttente », comme avant. Le reste du corps est celui de la production.
-- Additive, rejouable, aucune ligne changée. Scénario : supabase/tests/scenarios_ped_cahier_partage.sql.

DO $preflight$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = pg_catalog.to_regprocedure('public.compte_rendu_famille(uuid,uuid)')
                    AND (pg_catalog.md5(p.prosrc) = '761497cdccc092b27165aee4a0fdd9c7'
                         OR p.prosrc LIKE '%partage coupe, elle ne le montre pas%')) THEN
    RAISE EXCEPTION 'compte_rendu_famille a changé depuis la relecture : rien n''est changé';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION public.compte_rendu_famille(p_seance_id uuid, p_eleve_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_session public.sessions%ROWTYPE;
  v_entree jsonb;
  v_corrige timestamptz;
  v_resume public.seance_resumes%ROWTYPE;
  v_actif boolean;
  v_a_resume boolean;
  v_projection jsonb;
BEGIN
  IF v_user IS NULL OR p_seance_id IS NULL OR p_eleve_id IS NULL
     OR NOT coalesce(public.app_role() = 'guardian' AND public.app_account_valid(), false)
     OR NOT EXISTS (
       SELECT 1 FROM public.profiles p
       JOIN public.student_profiles sp ON sp.profile_id = p.id
       WHERE p.id = p_eleve_id AND p.deleted_at IS NULL AND sp.deleted_at IS NULL
         AND ((p.role = 'student' AND p.household_id IS NOT NULL
               AND p.household_id = public.app_household_id())
              OR (p.id = v_user AND sp.titulaire_profile_id = v_user))
     ) THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'compte rendu indisponible';
  END IF;

  SELECT s.* INTO v_session FROM public.sessions s
   WHERE s.id = p_seance_id AND s.deleted_at IS NULL AND s.groupe_id IS NOT NULL
     AND EXISTS (
       SELECT 1 FROM public.groupe_membres m
        WHERE m.groupe_id = s.groupe_id AND m.student_id = p_eleve_id
          AND m.joined_at <= s.ended_at
          AND (m.left_at IS NULL OR m.left_at >= s.started_at));
  IF NOT FOUND THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'compte rendu indisponible';
  END IF;

  -- Le cahier confirme de cet eleve (le plus recent), ou rien.
  SELECT e.value,
         CASE WHEN lr.updated_at > lr.created_at THEN lr.updated_at ELSE NULL END
    INTO v_entree, v_corrige
    FROM public.lesson_reports lr
    CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(
      CASE WHEN jsonb_typeof(lr.content -> 'eleves') = 'array'
        THEN lr.content -> 'eleves' ELSE '[]'::jsonb END
    ) e(value)
   WHERE lr.session_id = p_seance_id AND lr.deleted_at IS NULL
     AND e.value ->> 'student_id' = p_eleve_id::text
     AND coalesce((e.value ->> 'confirme')::boolean, false)
   ORDER BY lr.updated_at DESC, lr.id DESC
   LIMIT 1;
  IF v_entree IS NULL THEN
    -- Sans ancien cahier, l'application lit le point de fin de seance : partage coupe, elle ne le montre pas.
    IF NOT coalesce((SELECT r.actif FROM private.partage_regle_effective(v_session.groupe_id, p_eleve_id) r), true) THEN
      RETURN jsonb_build_object('etat', 'nonPartage');
    END IF;
    RETURN jsonb_build_object('etat', 'enAttente');
  END IF;

  SELECT r.* INTO v_resume FROM public.seance_resumes r
   WHERE r.session_id = p_seance_id AND r.student_id = p_eleve_id;
  v_a_resume := FOUND;
  IF v_a_resume AND v_resume.publie_le IS NOT NULL AND v_resume.revoque_le IS NULL
     AND (v_resume.publication_manuelle
          OR (v_resume.auto_partage AND v_resume.regle_ouverte)) THEN
    v_projection := private.partage_projection(v_resume.texte_famille, v_entree, v_corrige);
    RETURN v_projection || jsonb_build_object(
      'etat', CASE WHEN v_projection ->> 'travaille' IS NULL
                    AND v_projection ->> 'appreciation' IS NULL
                    AND jsonb_array_length(v_projection -> 'a_renforcer') = 0
                    AND jsonb_array_length(v_projection -> 'a_preparer') = 0
                   THEN 'aucunChamp' ELSE 'partage' END);
  END IF;

  -- Non visible. Revoque ou partage coupe : la famille ne distingue pas.
  v_actif := coalesce(
    (SELECT r.actif FROM private.partage_regle_effective(v_session.groupe_id, p_eleve_id) r), true);
  IF (v_a_resume AND v_resume.revoque_le IS NOT NULL)
     OR (NOT v_actif)
     OR (v_a_resume AND v_resume.publie_le IS NOT NULL) THEN
    RETURN jsonb_build_object('etat', 'nonPartage');
  END IF;
  -- Partage actif, mais l'enseignant n'a pas (encore) publie de resume.
  RETURN jsonb_build_object('etat', 'aucunChamp');
END;
$function$;

ALTER FUNCTION public.compte_rendu_famille(uuid, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.compte_rendu_famille(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.compte_rendu_famille(uuid, uuid) TO authenticated;
