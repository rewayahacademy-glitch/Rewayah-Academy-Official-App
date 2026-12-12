-- P6-SEANCE-NUMERO (12/12/2026) : le rang d'une seance dans sa classe (« Seance 14 »).
--
-- Inventaire : aucune colonne ni vue ne numerotait les seances d'une classe
-- (`rang_seance` de doit_demander_feedback compte les seances d'un eleve, pour
-- la cadence des avis ; sans rapport). Aucun programme ne donne de total de
-- seances : il n'y a donc pas de « sur y », le serveur ne l'invente pas.
--
-- Regle : seance_numero = nombre de seances de la classe, non supprimees et non
-- annulees (canceled, canceled_late), qui commencent au plus tard que celle-ci
-- (egalite departagee par l'identifiant). NULL pour une seance hors classe et
-- pour une seance annulee elle-meme. Calcule dans la vue, avec les droits du
-- proprietaire : la famille et l'enseignant lisent un rang vrai de toute la
-- classe, sans lire les autres seances.
--
-- Strictement additif : CREATE OR REPLACE de deux vues, une colonne ajoutee en
-- DERNIERE position, corps recopies de leur derniere definition
-- (mes_seances_v : 20261129800000 ; mes_seances_enseignant_v : 20261107500000).
-- RLS et droits inchanges. Aucune suppression de donnee ni d objet.

BEGIN;

CREATE OR REPLACE VIEW public.mes_seances_v WITH (security_barrier = true) AS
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
    CASE WHEN s.groupe_id IS NOT NULL AND s.status NOT IN ('canceled'::public.session_status, 'canceled_late'::public.session_status)
         THEN (SELECT count(*)::integer FROM public.sessions rg WHERE rg.groupe_id = s.groupe_id AND rg.deleted_at IS NULL AND rg.status NOT IN ('canceled'::public.session_status, 'canceled_late'::public.session_status) AND (rg.started_at, rg.id) <= (s.started_at, s.id)) END AS seance_numero
   FROM sessions s
     JOIN session_participants spe ON spe.session_id = s.id AND spe.role = 'student'::participant_role AND spe.deleted_at IS NULL
     JOIN profiles eleve ON eleve.id = spe.profile_id AND eleve.deleted_at IS NULL
     JOIN profiles ens ON ens.id = s.teacher_id AND ens.deleted_at IS NULL
     LEFT JOIN teacher_profiles tp ON tp.profile_id = ens.id AND tp.deleted_at IS NULL
     LEFT JOIN groupes cl ON cl.id = s.groupe_id
  WHERE s.deleted_at IS NULL AND app_account_valid() AND (app_role() = 'teacher'::app_role AND s.teacher_id = auth.uid() OR (app_role() = 'student'::app_role AND spe.profile_id = auth.uid() OR app_role() = 'guardian'::app_role AND eleve.household_id IS NOT NULL AND eleve.household_id = app_household_id()) AND NOT (EXISTS ( SELECT 1
           FROM groupe_membres gm
          WHERE gm.groupe_id = s.groupe_id AND gm.student_id = eleve.id AND gm.left_at IS NOT NULL AND gm.left_at <= s.started_at AND NOT (EXISTS ( SELECT 1
                   FROM groupe_membres gm2
                  WHERE gm2.groupe_id = s.groupe_id AND gm2.student_id = eleve.id AND gm2.left_at IS NULL)))) AND NOT (EXISTS ( SELECT 1
           FROM groupes g
          WHERE g.id = s.groupe_id AND g.ended_at IS NOT NULL AND g.ended_at <= s.started_at)) OR app_role() = 'admin'::app_role OR public.controleur_voit_session(s.id));

CREATE OR REPLACE VIEW public.mes_seances_enseignant_v WITH (security_barrier = true) AS
 SELECT s.id AS session_id,
    s.started_at,
    s.ended_at,
    s.status,
    s.session_type,
    s.prayer_pause_minutes,
    s.groupe_id,
    g.libelle AS groupe_libelle,
    g.type_public,
    g.seuil_max,
    count(DISTINCT sp.profile_id) FILTER (WHERE sp.role = 'student'::public.participant_role AND sp.deleted_at IS NULL)::integer AS nb_participants,
    (EXISTS ( SELECT 1
           FROM public.lesson_reports lr
          WHERE lr.session_id = s.id AND lr.deleted_at IS NULL)) AS cahier_depose,
    public.cahier_semaine_depose(s.id) AS cahier_semaine_depose,
    CASE WHEN s.groupe_id IS NOT NULL AND s.status NOT IN ('canceled'::public.session_status, 'canceled_late'::public.session_status)
         THEN (SELECT count(*)::integer FROM public.sessions rg WHERE rg.groupe_id = s.groupe_id AND rg.deleted_at IS NULL AND rg.status NOT IN ('canceled'::public.session_status, 'canceled_late'::public.session_status) AND (rg.started_at, rg.id) <= (s.started_at, s.id)) END AS seance_numero
   FROM public.sessions s
     LEFT JOIN public.groupes g ON g.id = s.groupe_id
     LEFT JOIN public.session_participants sp ON sp.session_id = s.id
  WHERE s.deleted_at IS NULL
    AND (s.teacher_id = auth.uid()
         -- FN-019 : le remplacant voit la seance qu'il assure. Meme regle que
         -- private.c29_enseignant_effectif_session (dernier evenement de
         -- remplacement), ecrite ici : une fonction appelee dans une vue est
         -- executee avec les droits de l'appelant, et celle-ci est fermee aux
         -- comptes clients.
         OR EXISTS (
           SELECT 1
             FROM (SELECT x.evenement, x.enseignant_remplacant_id
                     FROM public.remplacements_seance x
                    WHERE x.session_id = s.id
                    ORDER BY x.cree_le DESC, x.id DESC
                    LIMIT 1) r
            WHERE r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
              AND r.enseignant_remplacant_id = auth.uid()))
  GROUP BY s.id, s.started_at, s.ended_at, s.status, s.session_type, s.prayer_pause_minutes, s.groupe_id, g.libelle, g.type_public, g.seuil_max;

COMMIT;
