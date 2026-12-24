-- Le remplaçant lit les prénoms et la présence de la séance qu'il a prise (défaut vu dans la vraie application le
-- 24/12/2026 : en salle, chaque élève s'appelait « Participant »). presence_seance_v et presence_temps_seance ne
-- connaissaient que l'enseignant titulaire ; etat_presence connaît déjà le remplaçant depuis le 31/10/2026.
-- Aucune seconde définition : le remplaçant est celui de private.c29_enseignant_effectif_session. Il ne lit que les
-- séances qu'il a prises, et plus rien si la séance revient à un autre. Aucune règle de remplacement ni de paie ne
-- change ; aucune donnée écrite. Les corps repartent de ceux de la production (empreintes ci-dessous). Rejouable.

DO $preflight$
DECLARE
  v_vue text := pg_catalog.md5(pg_catalog.pg_get_viewdef(pg_catalog.to_regclass('public.presence_seance_v')));
  v_temps text;
BEGIN
  SELECT pg_catalog.md5(p.prosrc) INTO v_temps FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure('public.presence_temps_seance(uuid,uuid)');
  IF pg_catalog.to_regprocedure('private.c29_enseignant_effectif_session(uuid)') IS NULL THEN
    RAISE EXCEPTION 'presence_pour_le_remplacant : l''enseignant effectif manque, relire la production';
  END IF;
  -- Une seconde installation trouve la fonction déjà posée : elle repart des corps de ce fichier.
  IF pg_catalog.to_regprocedure('public.seances_prises_en_remplacement()') IS NULL
     AND (v_vue IS DISTINCT FROM '8416fea4a72bd311b2195e0dbf65117c'
          OR v_temps IS DISTINCT FROM '3e71f9cb6077d871ad68f27929184360') THEN
    RAISE EXCEPTION 'presence_pour_le_remplacant : corps inattendus (vue %, fonction %), relire la production',
      v_vue, v_temps;
  END IF;
END
$preflight$;

-- Les séances que la personne connectée donne à la place du titulaire. Elle ne rend que des identifiants de séances à elle.
CREATE OR REPLACE FUNCTION public.seances_prises_en_remplacement()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT DISTINCT r.session_id
    FROM public.remplacements_seance r
   WHERE r.enseignant_remplacant_id = auth.uid()
     AND public.app_account_valid()
     AND private.c29_enseignant_effectif_session(r.session_id) = auth.uid();
$function$;
REVOKE ALL ON FUNCTION public.seances_prises_en_remplacement() FROM PUBLIC, anon;
-- agent_ro (Praxis en lecture) lit déjà cette vue : il exécute ce qu'elle appelle, et n'y prend aucune séance.
GRANT EXECUTE ON FUNCTION public.seances_prises_en_remplacement() TO authenticated, service_role, agent_ro;
COMMENT ON FUNCTION public.seances_prises_en_remplacement() IS
  'Séances dont l''appelant est l''enseignant effectif par remplacement (private.c29_enseignant_effectif_session).';

CREATE OR REPLACE VIEW public.presence_seance_v WITH (security_barrier = true) AS
 SELECT sp.session_id,
    sp.profile_id,
    sp.role,
        CASE
            WHEN public.agent_identite_masquee() THEN p.immutable_id
            ELSE p.first_name
        END AS prenom,
    p.immutable_id AS identifiant_immuable,
    public.etat_presence(sp.session_id, sp.profile_id) AS etat,
    ( SELECT
                CASE
                    WHEN min(e.server_ts) IS NOT NULL THEN GREATEST(min(e.server_ts), s.started_at)
                    ELSE NULL::timestamp with time zone
                END AS "case"
           FROM public.session_events e
          WHERE e.session_id = sp.session_id AND e.profile_id = sp.profile_id AND e.event_type = 'joined'::public.session_event_type) AS entre_le,
    ( SELECT max(e.server_ts) AS max
           FROM public.session_events e
          WHERE e.session_id = sp.session_id AND e.profile_id = sp.profile_id) AS derniere_trace_le,
    o.etat IS NOT NULL AS consolide,
    o.decide_le AS consolide_le,
    s.started_at,
    s.ended_at,
    s.status AS statut_seance,
    t.sortie AS sortie_le,
    t.minutes AS minutes_connectees,
    t.minutes_prevues,
    t.statut AS presence_temps
   FROM public.session_participants sp
     JOIN public.sessions s ON s.id = sp.session_id
     JOIN public.profiles p ON p.id = sp.profile_id
     LEFT JOIN public.session_presence_override o ON o.session_id = sp.session_id AND o.profile_id = sp.profile_id
     LEFT JOIN LATERAL public.presence_temps_seance(sp.session_id, sp.profile_id) t(arrivee, sortie, minutes, minutes_prevues, statut) ON true
  WHERE ( SELECT public.app_account_valid() AS app_account_valid) AND sp.deleted_at IS NULL AND s.deleted_at IS NULL AND p.deleted_at IS NULL AND ((public.app_role() = ANY (ARRAY['admin'::public.app_role, 'controller'::public.app_role])) OR s.teacher_id = auth.uid()
    OR s.id IN (SELECT m.id FROM public.seances_prises_en_remplacement() AS m(id))
    OR public.app_role() = 'guardian'::public.app_role AND public.est_du_foyer(p.id) OR sp.profile_id = auth.uid()) AND ((sp.role <> ALL (ARRAY['masked_controller'::public.participant_role, 'admin_masked'::public.participant_role])) OR public.app_role() = 'admin'::public.app_role);

CREATE OR REPLACE FUNCTION public.presence_temps_seance(p_session_id uuid, p_profile_id uuid)
 RETURNS TABLE(arrivee timestamp with time zone, sortie timestamp with time zone, minutes integer, minutes_prevues integer, statut text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_enseignant uuid;
BEGIN
  IF NOT public.app_account_valid() THEN
    RAISE EXCEPTION 'compte non valide' USING ERRCODE = 'insufficient_privilege';
  END IF;
  SELECT s.teacher_id INTO v_enseignant FROM public.sessions s
   WHERE s.id = p_session_id AND s.deleted_at IS NULL;
  IF NOT coalesce(
    public.app_role() = ANY (ARRAY['admin', 'controller']::public.app_role[])
    OR v_enseignant = auth.uid()
    OR p_session_id IN (SELECT m.id FROM public.seances_prises_en_remplacement() AS m(id))
    OR (public.app_role() = 'guardian' AND public.est_du_foyer(p_profile_id))
    OR p_profile_id = auth.uid(),
    false
  ) THEN
    RAISE EXCEPTION 'acces refuse' USING ERRCODE = 'insufficient_privilege';
  END IF;
  RETURN QUERY SELECT * FROM private.presence_temps_reel(p_session_id, p_profile_id);
END;
$function$
;
