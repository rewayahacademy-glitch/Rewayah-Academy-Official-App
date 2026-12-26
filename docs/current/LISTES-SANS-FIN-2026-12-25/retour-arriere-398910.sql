-- Retour en arrière de 20261226398910_vues_seances_droit_une_fois.sql : les deux vues, mot pour mot comme avant.
--
-- À passer seulement si la nouvelle version pose un problème, seule elle aussi. Aucune donnée écrite, rejouable.
-- Ce qu'il ne touche pas : les colonnes, les droits, security_barrier. Ce qu'il refuse : effacer un changement fait depuis
-- (une colonne, une jointure) : il s'arrête et ne change rien.
-- Preuve : à la fin, l'empreinte de chaque vue est celle d'avant l'installation, sinon tout s'annule.

DO $retour$
DECLARE
  v record;
  v_ancienne text;
  v_actuelle text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
  ('public.mes_seances_v', 'd3f5f54deb032adeca94013b7a1727c6', $ancienne$
 SELECT s.id AS session_id,
    s.started_at,
    s.ended_at,
    s.status,
    s.session_type,
    s.prayer_pause_minutes,
    eleve.id AS student_id,
        CASE
            WHEN agent_identite_masquee() THEN eleve.immutable_id
            ELSE eleve.first_name
        END AS student_first_name,
    eleve.immutable_id AS student_immutable_id,
    ens.id AS teacher_id,
        CASE
            WHEN agent_identite_masquee() THEN ens.immutable_id
            ELSE ens.first_name
        END AS teacher_first_name,
    ens.immutable_id AS teacher_immutable_id,
        CASE
            WHEN agent_identite_masquee() THEN NULL::text
            ELSE tp.country
        END AS teacher_country,
    s.groupe_id,
    cl.libelle AS groupe_libelle,
        CASE
            WHEN ((s.groupe_id IS NOT NULL) AND (s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status]))) THEN ( SELECT (count(*))::integer AS count
               FROM sessions rg
              WHERE ((rg.groupe_id = s.groupe_id) AND (rg.deleted_at IS NULL) AND (rg.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) AND (ROW(rg.started_at, rg.id) <= ROW(s.started_at, s.id))))
            ELSE NULL::integer
        END AS seance_numero,
    cl.type_public AS groupe_type_public,
        CASE
            WHEN (cl.id IS NULL) THEN NULL::text
            WHEN cl.mixte THEN 'mixte'::text
            ELSE COALESCE(cl.genre_public, 'indetermine'::text)
        END AS groupe_genre,
        CASE
            WHEN (s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) THEN NULL::text
            WHEN agent_identite_masquee() THEN NULL::text
            WHEN (EXISTS ( SELECT 1
               FROM seances_sans_eleve sse
              WHERE (sse.session_id = s.id))) THEN NULL::text
            WHEN ((cl.nature_fermeture IS NOT NULL) AND (s.motif_annulation ~~ 'fermeture de la classe (%'::text) AND (strpos(s.motif_annulation, ') : '::text) > 0)) THEN NULLIF(btrim(substr(s.motif_annulation, (strpos(s.motif_annulation, ') : '::text) + 4))), ''::text)
            ELSE NULLIF(btrim(s.motif_annulation), ''::text)
        END AS motif_annulation,
        CASE
            WHEN (s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) THEN NULL::text
            WHEN (EXISTS ( SELECT 1
               FROM seances_sans_eleve sse
              WHERE (sse.session_id = s.id))) THEN ( SELECT sse.motif
               FROM seances_sans_eleve sse
              WHERE (sse.session_id = s.id))
            WHEN ((cl.nature_fermeture IS NOT NULL) AND (s.motif_annulation ~~ 'fermeture de la classe (%'::text)) THEN
            CASE
                WHEN (cl.format = 'individuel'::text) THEN 'cours_arrete'::text
                ELSE 'classe_fermee'::text
            END
            ELSE NULL::text
        END AS motif_annulation_code,
    rempl.id AS remplacant_id,
        CASE
            WHEN agent_identite_masquee() THEN rempl.immutable_id
            ELSE rempl.first_name
        END AS remplacant_first_name,
    rempl.immutable_id AS remplacant_immutable_id,
    COALESCE(remplt.titre,
        CASE rempl.gender
            WHEN 'female'::gender THEN 'sayyida'::text
            WHEN 'male'::gender THEN 'sayyid'::text
            ELSE NULL::text
        END) AS remplacant_titre
   FROM (((((((sessions s
     JOIN session_participants spe ON (((spe.session_id = s.id) AND (spe.role = 'student'::participant_role) AND (spe.deleted_at IS NULL))))
     JOIN profiles eleve ON (((eleve.id = spe.profile_id) AND (eleve.deleted_at IS NULL))))
     JOIN profiles ens ON (((ens.id = s.teacher_id) AND (ens.deleted_at IS NULL))))
     LEFT JOIN teacher_profiles tp ON (((tp.profile_id = ens.id) AND (tp.deleted_at IS NULL))))
     LEFT JOIN groupes cl ON ((cl.id = s.groupe_id)))
     LEFT JOIN profiles rempl ON (((rempl.id = enseignant_remplacant_seance(s.id)) AND (rempl.deleted_at IS NULL))))
     LEFT JOIN teacher_profiles remplt ON (((remplt.profile_id = rempl.id) AND (remplt.deleted_at IS NULL))))
  WHERE ((s.deleted_at IS NULL) AND app_account_valid() AND (((app_role() = 'teacher'::app_role) AND (s.teacher_id = auth.uid())) OR ((((app_role() = 'student'::app_role) AND (spe.profile_id = auth.uid())) OR ((app_role() = 'guardian'::app_role) AND (eleve.household_id IS NOT NULL) AND (eleve.household_id = app_household_id()))) AND (NOT (EXISTS ( SELECT 1
           FROM groupe_membres gm
          WHERE ((gm.groupe_id = s.groupe_id) AND (gm.student_id = eleve.id) AND (gm.left_at IS NOT NULL) AND (gm.left_at <= s.started_at) AND (NOT (EXISTS ( SELECT 1
                   FROM groupe_membres gm2
                  WHERE ((gm2.groupe_id = s.groupe_id) AND (gm2.student_id = eleve.id) AND (gm2.left_at IS NULL))))))))) AND (NOT (EXISTS ( SELECT 1
           FROM groupes g
          WHERE ((g.id = s.groupe_id) AND (g.ended_at IS NOT NULL) AND (g.ended_at <= s.started_at)))))) OR (app_role() = 'admin'::app_role) OR controleur_voit_session(s.id)));
$ancienne$),
  ('public.presence_seance_v', '18a7fbc78a1b61e2ed2895e0cddf7eb2', $ancienne$
 SELECT sp.session_id,
    sp.profile_id,
    sp.role,
        CASE
            WHEN agent_identite_masquee() THEN p.immutable_id
            ELSE p.first_name
        END AS prenom,
    p.immutable_id AS identifiant_immuable,
    etat_presence(sp.session_id, sp.profile_id) AS etat,
    ( SELECT
                CASE
                    WHEN (min(e.server_ts) IS NOT NULL) THEN GREATEST(min(e.server_ts), s.started_at)
                    ELSE NULL::timestamp with time zone
                END AS "case"
           FROM session_events e
          WHERE ((e.session_id = sp.session_id) AND (e.profile_id = sp.profile_id) AND (e.event_type = 'joined'::session_event_type))) AS entre_le,
    ( SELECT max(e.server_ts) AS max
           FROM session_events e
          WHERE ((e.session_id = sp.session_id) AND (e.profile_id = sp.profile_id))) AS derniere_trace_le,
    (o.etat IS NOT NULL) AS consolide,
    o.decide_le AS consolide_le,
    s.started_at,
    s.ended_at,
    s.status AS statut_seance,
    t.sortie AS sortie_le,
    t.minutes AS minutes_connectees,
    t.minutes_prevues,
    t.statut AS presence_temps,
    retard_seance(sp.session_id, sp.profile_id) AS retard_minutes,
        CASE
            WHEN (o.etat = ANY (ARRAY['excusee'::presence_state, 'corrigee_manuel'::presence_state])) THEN
            CASE
                WHEN (( SELECT d.role
                   FROM profiles d
                  WHERE (d.id = o.decide_par)) = 'admin'::app_role) THEN 'direction'::text
                ELSE 'enseignant'::text
            END
            ELSE NULL::text
        END AS corrige_par
   FROM ((((session_participants sp
     JOIN sessions s ON ((s.id = sp.session_id)))
     JOIN profiles p ON ((p.id = sp.profile_id)))
     LEFT JOIN session_presence_override o ON (((o.session_id = sp.session_id) AND (o.profile_id = sp.profile_id))))
     LEFT JOIN LATERAL presence_temps_seance(sp.session_id, sp.profile_id) t(arrivee, sortie, minutes, minutes_prevues, statut) ON (true))
  WHERE (( SELECT app_account_valid() AS app_account_valid) AND (sp.deleted_at IS NULL) AND (s.deleted_at IS NULL) AND (p.deleted_at IS NULL) AND ((app_role() = ANY (ARRAY['admin'::app_role, 'controller'::app_role])) OR (s.teacher_id = auth.uid()) OR (s.id IN ( SELECT m.id
           FROM seances_prises_en_remplacement() m(id))) OR ((app_role() = 'guardian'::app_role) AND est_du_foyer(p.id)) OR (sp.profile_id = auth.uid())) AND ((sp.role <> ALL (ARRAY['masked_controller'::participant_role, 'admin_masked'::participant_role])) OR (app_role() = 'admin'::app_role)));
$ancienne$)) AS x(nom, empreinte, texte)
  LOOP
    v_ancienne := pg_catalog.btrim(v.texte, E'\n');
    v_actuelle := pg_catalog.pg_get_viewdef(v.nom::pg_catalog.regclass);
    CONTINUE WHEN pg_catalog.md5(v_actuelle) = v.empreinte;
    -- Seule la règle d'accès (le WHERE) a changé : tout ce qui la précède doit être identique.
    IF pg_catalog.split_part(v_actuelle, E'\n  WHERE ((', 1) <> pg_catalog.split_part(v_ancienne, E'\n  WHERE ((', 1) THEN
      RAISE EXCEPTION '% a changé depuis l''installation : rien n''est changé, repartir de sa version actuelle', v.nom;
    END IF;
    EXECUTE 'CREATE OR REPLACE VIEW ' || v.nom || ' WITH (security_barrier = true) AS ' || v_ancienne;
    IF pg_catalog.md5(pg_catalog.pg_get_viewdef(v.nom::pg_catalog.regclass)) <> v.empreinte THEN
      RAISE EXCEPTION '% : l''empreinte d''avant n''est pas retrouvée, tout est annulé', v.nom;
    END IF;
  END LOOP;
END
$retour$;

COMMENT ON VIEW public.mes_seances_v IS
  'Les seances de l''appelant, quel que soit son role. Prenom et identifiant immuable des deux cotes, jamais de nom de famille ni de courriel (ADR-008).';

COMMENT ON VIEW public.presence_seance_v IS
  'Presence par seance (inscrits, pas connectes). PRESENCE-MINUTES (31/10/2026) : sortie_le, minutes_connectees, minutes_prevues, presence_temps (presente, partielle, absente, excusee) calcules au serveur.';
