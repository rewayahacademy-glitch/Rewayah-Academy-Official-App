-- « Retard » se lit encore une fois la séance finie (défaut vu dans la vraie application le 24/12/2026 : un élève arrivé
-- six minutes après l'heure lisait « Retard » pendant le cours, puis « Présence » une fois sorti). etat_presence dit
-- l'état en direct : la sortie y remplace le retard. Ce fichier ajoute la mesure, à côté de l'état, sans le changer :
--   * private.retard_reel et public.retard_seance (séance, personne) : les minutes entre l'heure prévue et la première entrée, seulement au-delà
--     du réglage presence.seuil_retard_secondes (celui d'etat_presence) ; NULL sinon, et NULL quand la direction a décidé ;
--   * public.presence_seance_v : la colonne retard_minutes, en dernière position ;
--   * public.historique_seances_eleve : retard_minutes et minutes_connectees, pour que l'enseignant et la direction lisent
--     la même phrase que la famille ;
--   * corrige_par (vue, historique, revenus) : « direction » ou « enseignant » quand une présence a été décidée à la main
--     (session_presence_override, écrit aussi par l'exception du cahier de l'enseignant), pour lire l'état corrigé et qui ;
--   * public.mes_revenus_enseignant : la mesure, les minutes, le retard et corrige_par de chaque élève, en plus de ce
--     qu'elle rendait : l'enseignant y lit les mêmes mots que la famille. Aucun montant ne change ;
--   * public.fiche_eleve_direction : les mêmes mesures, dans les comptes et les dernières séances.
-- Aucune règle de présence ni de paie ne change ; aucune donnée écrite ; aucun droit élargi. Les corps repartent de ceux
-- de la production (empreintes ci-dessous). Rejouable.

DO $preflight$
DECLARE
  v_vue text := pg_catalog.md5(pg_catalog.pg_get_viewdef(pg_catalog.to_regclass('public.presence_seance_v')));
BEGIN
  IF v_vue IS DISTINCT FROM '39882e09f2ce75e6e81238e8afbf0d3b'
     AND NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                      WHERE a.attrelid = pg_catalog.to_regclass('public.presence_seance_v')
                        AND a.attname = 'retard_minutes' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'retard_apres_seance : vue inattendue (%), relire la production', v_vue;
  END IF;
END
$preflight$;

-- Le calcul, sans droit ouvert : l'appelant a déjà vérifié qui lit (même partage que private.presence_temps_reel).
CREATE OR REPLACE FUNCTION private.retard_reel(p_seance uuid, p_profil uuid)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.floor(extract(epoch FROM (e.entree - s.started_at)) / 60)::integer
    FROM public.sessions s
    CROSS JOIN LATERAL (SELECT min(ev.server_ts) AS entree FROM public.session_events ev
                         WHERE ev.session_id = s.id AND ev.profile_id = p_profil AND ev.event_type = 'joined') e
   WHERE s.id = p_seance
     AND e.entree > s.started_at
                    + pg_catalog.make_interval(secs => public.app_config_int('presence.seuil_retard_secondes', 300))
     AND NOT EXISTS (SELECT 1 FROM public.session_presence_override o
                      WHERE o.session_id = p_seance AND o.profile_id = p_profil);
$function$;
COMMENT ON FUNCTION private.retard_reel(uuid, uuid) IS
  'Minutes de retard à l''entrée, au-delà de presence.seuil_retard_secondes ; NULL sans retard, ou quand la direction a décidé de la présence.';
REVOKE ALL ON FUNCTION private.retard_reel(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.presence_corrigee_par(p_seance uuid, p_profil uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN d.role = 'admin' THEN 'direction' ELSE 'enseignant' END
    FROM public.session_presence_override o
    JOIN public.profiles d ON d.id = o.decide_par
   WHERE o.session_id = p_seance AND o.profile_id = p_profil
     AND o.etat IN ('excusee', 'corrigee_manuel');
$function$;
COMMENT ON FUNCTION private.presence_corrigee_par(uuid, uuid) IS
  'Qui a corrigé cette présence à la main : direction ou enseignant ; NULL quand elle est mesurée.';
REVOKE ALL ON FUNCTION private.presence_corrigee_par(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.retard_seance(p_session_id uuid, p_profile_id uuid)
RETURNS integer
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_enseignant uuid;
BEGIN
  SELECT s.teacher_id INTO v_enseignant FROM public.sessions s
   WHERE s.id = p_session_id AND s.deleted_at IS NULL;
  -- Les mêmes personnes que public.presence_temps_seance ; les autres ne reçoivent rien.
  IF NOT coalesce(public.app_account_valid() AND v_enseignant IS NOT NULL AND (
       public.app_role() = ANY (ARRAY['admin', 'controller']::public.app_role[])
       OR v_enseignant = auth.uid()
       OR p_session_id IN (SELECT m.id FROM public.seances_prises_en_remplacement() AS m(id))
       OR (public.app_role() = 'guardian' AND public.est_du_foyer(p_profile_id))
       OR p_profile_id = auth.uid()), false) THEN
    RETURN NULL;
  END IF;
  RETURN private.retard_reel(p_session_id, p_profile_id);
END;
$function$;
COMMENT ON FUNCTION public.retard_seance(uuid, uuid) IS
  'Le retard à l''entrée (private.retard_reel) pour ceux qui lisent la présence de la séance ; NULL pour les autres.';
REVOKE ALL ON FUNCTION public.retard_seance(uuid, uuid) FROM PUBLIC, anon;
-- agent_ro (Praxis en lecture) lit déjà la vue : il exécute ce qu'elle appelle.
GRANT EXECUTE ON FUNCTION public.retard_seance(uuid, uuid) TO authenticated, service_role, agent_ro;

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
    t.statut AS presence_temps,
    public.retard_seance(sp.session_id, sp.profile_id) AS retard_minutes,
        CASE
            WHEN o.etat IN ('excusee', 'corrigee_manuel') THEN
                CASE WHEN (SELECT d.role FROM public.profiles d WHERE d.id = o.decide_par) = 'admin' THEN 'direction' ELSE 'enseignant' END
        END AS corrige_par
   FROM public.session_participants sp
     JOIN public.sessions s ON s.id = sp.session_id
     JOIN public.profiles p ON p.id = sp.profile_id
     LEFT JOIN public.session_presence_override o ON o.session_id = sp.session_id AND o.profile_id = sp.profile_id
     LEFT JOIN LATERAL public.presence_temps_seance(sp.session_id, sp.profile_id) t(arrivee, sortie, minutes, minutes_prevues, statut) ON true
  WHERE ( SELECT public.app_account_valid() AS app_account_valid) AND sp.deleted_at IS NULL AND s.deleted_at IS NULL AND p.deleted_at IS NULL AND ((public.app_role() = ANY (ARRAY['admin'::public.app_role, 'controller'::public.app_role])) OR s.teacher_id = auth.uid()
    OR s.id IN (SELECT m.id FROM public.seances_prises_en_remplacement() AS m(id))
    OR public.app_role() = 'guardian'::public.app_role AND public.est_du_foyer(p.id) OR sp.profile_id = auth.uid()) AND ((sp.role <> ALL (ARRAY['masked_controller'::public.participant_role, 'admin_masked'::public.participant_role])) OR public.app_role() = 'admin'::public.app_role);

-- L'historique lu par l'enseignant, la direction et la famille : le corps lu en base est repris avec trois rubriques de
-- plus ; une définition différente arrête le fichier.
DO $historique$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.historique_seances_eleve(uuid,integer)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre constant text := $a$'presence', (SELECT t.statut FROM private.presence_temps_reel(s.id, p_eleve_id) t),$a$;
BEGIN
  IF pg_catalog.strpos(v_def, 'private.retard_reel') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> '77d9a8c9cc9f5196c3410d02b7f29cfa' THEN
    RAISE EXCEPTION 'historique_seances_eleve a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre, v_ancre || E'\n'
    || $a$               'minutes_connectees', (SELECT t.minutes FROM private.presence_temps_reel(s.id, p_eleve_id) t),$a$ || E'\n'
    || $a$               'retard_minutes', private.retard_reel(s.id, p_eleve_id),$a$ || E'\n'
    || $a$               'corrige_par', private.presence_corrigee_par(s.id, p_eleve_id),$a$);
END
$historique$;

-- Les revenus de l'enseignant : la même reprise du corps lu en base ; chaque ancre doit y être une seule fois.
DO $revenus$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.mes_revenus_enseignant(date)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre text;
BEGIN
  IF pg_catalog.strpos(v_def, 'private.presence_corrigee_par') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> '3a8f4f9466bf4da3d2c2f09b6eff3357' THEN
    RAISE EXCEPTION 'mes_revenus_enseignant a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  FOREACH v_ancre IN ARRAY ARRAY['t.statut AS statut', 'r.present, r.statut,', $a$'eleveId', x.eleve,$a$] LOOP
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) <> 2 THEN
      RAISE EXCEPTION 'mes_revenus_enseignant : ancre inattendue (%)', v_ancre;
    END IF;
  END LOOP;
  v_def := pg_catalog.replace(v_def, 't.statut AS statut', 't.statut AS statut, t.minutes AS minutes_eleve');
  v_def := pg_catalog.replace(v_def, 'r.present, r.statut,', 'r.present, r.statut, r.minutes_eleve,');
  v_def := pg_catalog.replace(v_def, $a$'eleveId', x.eleve,$a$, $a$'eleveId', x.eleve,
                      'mesure', x.statut, 'minutesConnecte', x.minutes_eleve,
                      'retardMinutes', private.retard_reel(x.seance, x.eleve),
                      'corrigePar', private.presence_corrigee_par(x.seance, x.eleve),$a$);
  EXECUTE v_def;
END
$revenus$;

-- La fiche de l'élève lue par la direction (et la fiche partagée qui en vient) : la présence réelle, plus l'état du lien.
-- Une séance que l'élève n'a pas manquée (enseignant absent, incident technique) n'est plus comptée : la famille y lit
-- « Cours non tenu ».
DO $fiche$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.fiche_eleve_direction(uuid)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_lecture constant text := $a$           public.etat_presence(s.id, p_eleve_id)::text AS etat
      FROM public.session_participants sp
      JOIN public.sessions s ON s.id = sp.session_id
$a$;
  v_comptes constant text := $a$    SELECT pg_catalog.count(*)::int AS total,
           pg_catalog.count(*) FILTER (WHERE etat IN ('presente', 'reconnectee', 'sortie', 'finalisee',
                                                      'corrigee_manuel', 'deconnectee',
                                                      'en_reconnexion'))::int AS presents,
           pg_catalog.count(*) FILTER (WHERE etat = 'en_retard')::int AS retards,
           pg_catalog.count(*) FILTER (WHERE etat = 'absente')::int AS absents,
           pg_catalog.count(*) FILTER (WHERE etat = 'excusee')::int AS excuses
      FROM seances
$a$;
  v_rendu constant text := $a$'absents', c.absents, 'excuses', c.excuses,$a$;
  v_ligne constant text := $a$'statut', d.statut_seance, 'etat', d.etat)$a$;
  v_ancre text;
BEGIN
  IF pg_catalog.strpos(v_def, 'private.presence_corrigee_par') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> 'a1ddabe4bf3f632547992f4d10eadf9c' THEN
    RAISE EXCEPTION 'fiche_eleve_direction a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  FOREACH v_ancre IN ARRAY ARRAY[v_lecture, v_comptes, v_rendu, v_ligne] LOOP
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) <> 2 THEN
      RAISE EXCEPTION 'fiche_eleve_direction : ancre inattendue (%)', v_ancre;
    END IF;
  END LOOP;
  v_def := pg_catalog.replace(v_def, v_lecture, $a$           public.etat_presence(s.id, p_eleve_id)::text AS etat,
           CASE WHEN s.status IN ('ended', 'student_absent') THEN t.statut END AS mesure,
           t.minutes AS minutes_connectees,
           private.retard_reel(s.id, p_eleve_id) AS retard_minutes,
           private.presence_corrigee_par(s.id, p_eleve_id) AS corrige_par
      FROM public.session_participants sp
      JOIN public.sessions s ON s.id = sp.session_id
      LEFT JOIN LATERAL private.presence_temps_reel(s.id, p_eleve_id) t ON true
$a$);
  v_def := pg_catalog.replace(v_def, v_comptes, $a$    SELECT pg_catalog.count(mesure)::int AS total,
           pg_catalog.count(*) FILTER (WHERE mesure = 'presente' AND retard_minutes IS NULL)::int AS presents,
           pg_catalog.count(*) FILTER (WHERE mesure = 'presente' AND retard_minutes IS NOT NULL)::int AS retards,
           pg_catalog.count(*) FILTER (WHERE mesure = 'partielle')::int AS partiels,
           pg_catalog.count(*) FILTER (WHERE mesure = 'absente')::int AS absents,
           pg_catalog.count(*) FILTER (WHERE mesure = 'excusee')::int AS excuses
      FROM seances
$a$);
  v_def := pg_catalog.replace(v_def, v_rendu, v_rendu || $a$ 'partiels', c.partiels,$a$);
  v_def := pg_catalog.replace(v_def, v_ligne, $a$'statut', d.statut_seance, 'etat', d.etat,
                      'mesure', d.mesure, 'minutes_connectees', d.minutes_connectees,
                      'retard_minutes', d.retard_minutes, 'corrige_par', d.corrige_par)$a$);
  EXECUTE v_def;
END
$fiche$;
