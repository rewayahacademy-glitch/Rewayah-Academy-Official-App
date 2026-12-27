-- LE PARENT QUI A OUVERT LA SALLE POUR SON ENFANT, ET QUI LA QUITTE (26/12/2026, relecture des écrans de #1212, point 10).
--
-- public.quitter_salle() note la sortie de la personne connectée, si elle est inscrite. Le parent ne l'est pas : son départ
-- était refusé, seule la vidéo notait la sortie de l'enfant, et l'enseignant lisait « connexion perdue ».
--
-- public.quitter_salle_enfant note la sortie de l'enfant au moment du geste, comme s'il avait quitté lui-même, et seulement :
--   1. pour le tuteur actuel de cet enfant (foyer lu en base), au compte valide ;
--   2. pour l'enfant inscrit à cette séance ;
--   3. si la DERNIÈRE entrée au nom de cet enfant est celle de ce parent. L'enfant entré ensuite sur son appareil, ou un autre
--      tuteur après lui : refusé, la présence en cours ne se coupe pas.
-- L'enfant est nommé par l'application : un parent peut ouvrir la salle pour deux enfants, sur deux appareils.
-- Un second appel n'écrit rien. Les minutes : la sortie vidéo qui suit dans les 30 secondes n'est plus écrite
-- (enregistrer_webhook_livekit), une entrée après la sortie rouvre la présence. Un geste qui arrive après une sortie vidéo prend
-- l'heure de cette sortie : il n'allonge rien. La paie ne lit que ces minutes.
-- Inchangé : quitter_salle, donc l'élève et l'enseignant. Additive, rejouable.
-- Scénario : supabase/tests/scenarios_quitter_salle_enfant.sql.

CREATE OR REPLACE FUNCTION public.quitter_salle_enfant(p_session_id uuid, p_eleve uuid)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_entree timestamptz;
  v_dernier record;
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND p_session_id IS NOT NULL AND p_eleve IS NOT NULL
                  AND public.app_account_valid()
                  AND EXISTS (SELECT 1 FROM public.profiles t
                                JOIN public.profiles e ON e.household_id = t.household_id
                               WHERE t.id = v_user AND t.role = 'guardian' AND t.deleted_at IS NULL
                                 AND e.id = p_eleve AND e.role = 'student' AND e.deleted_at IS NULL)
                  AND EXISTS (SELECT 1 FROM public.session_participants sp
                                JOIN public.sessions s ON s.id = sp.session_id AND s.deleted_at IS NULL
                               WHERE sp.session_id = p_session_id AND sp.profile_id = p_eleve
                                 AND sp.role = 'student' AND sp.deleted_at IS NULL), false) THEN
    RAISE EXCEPTION 'sortie refusee' USING ERRCODE = '42501';
  END IF;

  -- Deux départs du même enfant à la fois : l'un après l'autre.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('quitter_salle_enfant:' || p_session_id || ':' || p_eleve, 0));

  -- La dernière entrée au nom de l'enfant, puis la ligne du journal écrite dans la même transaction
  -- (autoriser_jeton_video_eleve) : elle dit quel tuteur l'a demandée. L'entrée de l'enfant lui-même n'en a pas.
  SELECT g.emis_le INTO v_entree FROM public.video_token_grants g
   WHERE g.session_id = p_session_id AND g.profile_id = p_eleve
   ORDER BY g.emis_le DESC, g.id DESC LIMIT 1;
  IF v_entree IS NULL OR NOT EXISTS (
       SELECT 1 FROM public.audit_logs a
        WHERE a.created_at = v_entree AND a.action = 'video_token_par_tuteur' AND a.row_id = p_session_id::text
          AND a.payload ->> 'demande_par' = v_user::text AND a.payload ->> 'profile_id' = p_eleve::text) THEN
    RAISE EXCEPTION 'sortie refusee' USING ERRCODE = '42501';
  END IF;

  SELECT e.event_type, e.source, e.server_ts INTO v_dernier FROM public.session_events e
   WHERE e.session_id = p_session_id AND e.profile_id = p_eleve AND e.event_type IN ('joined', 'left')
   ORDER BY e.server_ts DESC, e.id DESC LIMIT 1;
  IF NOT FOUND OR (v_dernier.event_type = 'left' AND v_dernier.source IN ('user_action', 'server')) THEN
    RETURN;  -- jamais entré, ou déjà sorti : rien à noter.
  END IF;

  -- La vidéo a déjà noté une sortie : le geste, plus tardif, la confirme à son heure. Noté maintenant, il allongerait la présence.
  INSERT INTO public.session_events (session_id, profile_id, event_type, source, server_ts)
  VALUES (p_session_id, p_eleve, 'left', 'user_action',
          CASE WHEN v_dernier.event_type = 'left' THEN v_dernier.server_ts ELSE pg_catalog.now() END);
END;
$function$;
COMMENT ON FUNCTION public.quitter_salle_enfant(uuid, uuid) IS
  'Le tuteur quitte la salle qu''il a ouverte au nom de son enfant : la sortie de l''enfant est notée. 42501 si la dernière '
  'entrée de l''enfant n''est pas celle de ce tuteur.';

ALTER FUNCTION public.quitter_salle_enfant(uuid, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.quitter_salle_enfant(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.quitter_salle_enfant(uuid, uuid) TO authenticated;

DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.quitter_salle_enfant(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'public.quitter_salle_enfant(uuid,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'quitter_salle_enfant : droits';
  END IF;
END;
$postflight$;
