-- P6-MICRO-PAUSE (12/12/2026, `docs/current/REPRISE-2026-12-11/LIRE-EN-PREMIER.md`
-- §5 P6) : empecher la reouverture du micro d'un eleve pendant la pause.
--
-- La pause est deja en base (`pause_seances.statut = 'en_cours'`), mais cette
-- table n'est lisible par personne, la cle de service comprise. Les fonctions
-- Edge (`salle-pause`, `create-room-token`, `livekit-webhook`) ont besoin de
-- savoir, cote serveur, qu'une pause dure, pour retirer puis rendre le droit
-- de publier chez LiveKit.
--
-- Strictement additif : une seule fonction de lecture, aucune table, aucune
-- donnee touchee. Reservee a la cle de service.

CREATE OR REPLACE FUNCTION public.pause_seance_en_cours(p_seance_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT ps.statut = 'en_cours'
            -- La pause finit d'elle-meme a l'heure de reprise, meme si
            -- l'enseignant n'a pas ecrit la fin : le micro ne reste jamais
            -- ferme au-dela de la duree prevue (le client dit « Pause » avec
            -- la meme regle, `pauseALInstant`).
            AND pg_catalog.now() < ps.debut_utc
              + pg_catalog.make_interval(mins => ps.duree_prevue_minutes)
       FROM public.pause_seances ps
       JOIN public.sessions s ON s.id = ps.seance_id
      WHERE ps.seance_id = p_seance_id
        AND s.status = 'in_progress'
        AND s.deleted_at IS NULL),
    false);
$function$;

ALTER FUNCTION public.pause_seance_en_cours(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.pause_seance_en_cours(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.pause_seance_en_cours(uuid) TO service_role;
