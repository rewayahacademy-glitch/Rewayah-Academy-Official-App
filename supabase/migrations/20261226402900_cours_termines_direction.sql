-- COURS-TERMINES (02/01/2027) : sur le planning, un cours termine ne disait que « Terminée ». La direction lit maintenant,
-- sur la meme ligne, combien d'eleves etaient presents et si le point de fin de seance est envoye.
-- Les regles sont celles que lit deja l'enseignant : presence (private.pai_eleves_presents, le compte de la paie), point
-- attendu (private.point_seance_attendu). `point` : envoye ; a_ecrire ; nul quand aucun point n'est attendu (personne
-- present assez longtemps, ou cours d'avant la regle). Direction seulement. Lecture seule, huit jours au plus. Rejouable.
CREATE OR REPLACE FUNCTION public.cours_termines_direction(p_debut timestamptz, p_fin timestamptz)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'cours termines refuses' USING ERRCODE = '42501';
  END IF;
  IF p_debut IS NULL OR p_fin IS NULL OR p_fin <= p_debut OR p_fin > p_debut + interval '8 days' THEN
    RAISE EXCEPTION 'periode invalide' USING ERRCODE = '22023';
  END IF;
  RETURN (
    SELECT coalesce(pg_catalog.jsonb_object_agg(s.id::text, pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'presents', private.pai_eleves_presents(s.id),
             'inscrits', (SELECT pg_catalog.count(DISTINCT sp.profile_id) FROM public.session_participants sp
                           WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL),
             'point', CASE WHEN EXISTS (SELECT 1 FROM public.point_seance pt WHERE pt.session_id = s.id) THEN 'envoye'
                           WHEN private.point_seance_attendu(s.id) THEN 'a_ecrire' END))), '{}'::jsonb)
      FROM public.sessions s
     WHERE s.deleted_at IS NULL AND s.groupe_id IS NOT NULL AND s.status = 'ended'
       AND s.started_at >= p_debut AND s.started_at < p_fin);
END;
$function$;
ALTER FUNCTION public.cours_termines_direction(timestamptz, timestamptz) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.cours_termines_direction(timestamptz, timestamptz) FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION public.cours_termines_direction(timestamptz, timestamptz) FROM agent_ro;
  END IF;
END;
$agent_ro$;
GRANT EXECUTE ON FUNCTION public.cours_termines_direction(timestamptz, timestamptz) TO authenticated;
COMMENT ON FUNCTION public.cours_termines_direction(timestamptz, timestamptz) IS
  'Planning de la direction : pour chaque cours termine de la periode, les eleves presents, les inscrits et l''etat du point '
  'de fin de seance (envoye, a_ecrire, absent si rien n''est attendu). Garde : direction et compte valide. Lecture seule.';
