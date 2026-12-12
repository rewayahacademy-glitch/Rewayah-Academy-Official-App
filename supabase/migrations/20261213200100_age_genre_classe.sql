-- P6-AGE-GENRE-CLASSE (13/12/2026) : pour qui est la classe (enfants ou adultes, garcons, filles, femmes, hommes,
-- mixte), dite sous le nom de la classe chez l'enseignant et chez la famille.
--
-- Inventaire : le serveur porte deja `groupes.type_public` (enfant, adulte), `groupes.genre_public` (hommes, femmes,
-- indetermine, 0077) et `groupes.mixte` (D1, 29/10/2026). Il ne porte AUCUN age minimum ni maximum sur une classe :
-- `cohortes_age` est une table de tranches des PROFILS d'eleves (student_profiles.cohorte), pas de la classe. La tranche
-- d'age n'est donc pas inventee ici. Ce que les ecrans ne lisaient pas : le genre, absent des quatre vues.
--
-- Regle (celle de la liste de la direction, classes_admin_page) : genre = 'mixte' si groupes.mixte, sinon
-- groupes.genre_public, sinon 'indetermine'.
--
-- Strictement additif : CREATE OR REPLACE de quatre vues, colonnes ajoutees en DERNIERE position, corps recopies de leur
-- definition installee (relue sur un Postgres rejoue avec toutes les migrations : mes_groupes_v 0025 + 20261210216000,
-- mes_groupes_famille_v 20261109400000, mes_seances_v 20261129800000 + 20261213100000, mes_seances_enseignant_v
-- 20261107500000 + 20261213100000). Options (security_barrier) et droits inchanges : CREATE OR REPLACE les garde.
-- Aucune suppression de donnee ni d'objet.

BEGIN;

CREATE OR REPLACE VIEW public.mes_groupes_v WITH (security_barrier = true) AS
SELECT g.id AS groupe_id,
    g.libelle,
    g.type_public,
    g.seuil_max,
    g.weekday,
    g.hour_local,
    g.timezone_iana,
    g.created_at,
    count(m.id) FILTER (WHERE m.left_at IS NULL)::integer AS nb_membres,
    g.minute_local,
    CASE WHEN g.mixte THEN 'mixte' ELSE coalesce(g.genre_public, 'indetermine') END AS genre
   FROM groupes g
     LEFT JOIN groupe_membres m ON m.groupe_id = g.id
  WHERE g.ended_at IS NULL AND g.teacher_id = auth.uid()
  GROUP BY g.id, g.libelle, g.type_public, g.seuil_max, g.weekday, g.hour_local, g.timezone_iana, g.created_at, g.minute_local, g.mixte, g.genre_public;

CREATE OR REPLACE VIEW public.mes_groupes_famille_v WITH (security_barrier = true) AS
SELECT g.id AS groupe_id,
    g.libelle,
    g.type_public,
    g.seuil_max,
    g.weekday,
    g.hour_local,
    g.timezone_iana,
    g.couleur_jeton,
    g.nom_cours,
    g.programme_niveau_id,
    g.teacher_id,
        CASE
            WHEN agent_identite_masquee() THEN NULL::text
            ELSE tp_p.first_name
        END AS teacher_prenom,
    tp.titre AS teacher_titre,
    tp.photo_storage_key AS teacher_photo_cle,
    count(m2.id) FILTER (WHERE m2.left_at IS NULL)::integer AS nb_membres,
        CASE
            WHEN agent_identite_masquee() THEN NULL::text
            ELSE tp.country
        END AS teacher_country,
    CASE WHEN g.mixte THEN 'mixte' ELSE coalesce(g.genre_public, 'indetermine') END AS genre
   FROM groupes g
     JOIN groupe_membres m ON m.groupe_id = g.id AND m.left_at IS NULL
     JOIN profiles tp_p ON tp_p.id = g.teacher_id
     LEFT JOIN teacher_profiles tp ON tp.profile_id = g.teacher_id
     LEFT JOIN groupe_membres m2 ON m2.groupe_id = g.id
  WHERE g.ended_at IS NULL AND app_account_valid() AND (m.student_id = auth.uid() OR est_du_foyer(m.student_id))
  GROUP BY g.id, g.libelle, g.type_public, g.seuil_max, g.weekday, g.hour_local, g.timezone_iana, g.couleur_jeton, g.nom_cours, g.programme_niveau_id, g.teacher_id, tp_p.first_name, tp.titre, tp.photo_storage_key, tp.country, g.mixte, g.genre_public;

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
        CASE
            WHEN s.groupe_id IS NOT NULL AND (s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) THEN ( SELECT count(*)::integer AS count
               FROM sessions rg
              WHERE rg.groupe_id = s.groupe_id AND rg.deleted_at IS NULL AND (rg.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) AND ((ROW(rg.started_at, rg.id) <= ROW(s.started_at, s.id))))
            ELSE NULL::integer
        END AS seance_numero,
    cl.type_public AS groupe_type_public,
    CASE WHEN cl.id IS NULL THEN NULL::text WHEN cl.mixte THEN 'mixte' ELSE coalesce(cl.genre_public, 'indetermine') END AS groupe_genre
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
          WHERE g.id = s.groupe_id AND g.ended_at IS NOT NULL AND g.ended_at <= s.started_at)) OR app_role() = 'admin'::app_role OR controleur_voit_session(s.id));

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
    count(DISTINCT sp.profile_id) FILTER (WHERE sp.role = 'student'::participant_role AND sp.deleted_at IS NULL)::integer AS nb_participants,
    (EXISTS ( SELECT 1
           FROM lesson_reports lr
          WHERE lr.session_id = s.id AND lr.deleted_at IS NULL)) AS cahier_depose,
    cahier_semaine_depose(s.id) AS cahier_semaine_depose,
        CASE
            WHEN s.groupe_id IS NOT NULL AND (s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) THEN ( SELECT count(*)::integer AS count
               FROM sessions rg
              WHERE rg.groupe_id = s.groupe_id AND rg.deleted_at IS NULL AND (rg.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) AND ((ROW(rg.started_at, rg.id) <= ROW(s.started_at, s.id))))
            ELSE NULL::integer
        END AS seance_numero,
    CASE WHEN g.id IS NULL THEN NULL::text WHEN g.mixte THEN 'mixte' ELSE coalesce(g.genre_public, 'indetermine') END AS groupe_genre
   FROM sessions s
     LEFT JOIN groupes g ON g.id = s.groupe_id
     LEFT JOIN session_participants sp ON sp.session_id = s.id
  WHERE s.deleted_at IS NULL AND (s.teacher_id = auth.uid() OR (EXISTS ( SELECT 1
           FROM ( SELECT x.evenement,
                    x.enseignant_remplacant_id
                   FROM remplacements_seance x
                  WHERE x.session_id = s.id
                  ORDER BY x.cree_le DESC, x.id DESC
                 LIMIT 1) r
          WHERE (r.evenement = ANY (ARRAY['remplacement_pris'::text, 'remplacement_designe_admin'::text])) AND r.enseignant_remplacant_id = auth.uid())))
  GROUP BY s.id, s.started_at, s.ended_at, s.status, s.session_type, s.prayer_pause_minutes, s.groupe_id, g.libelle, g.type_public, g.seuil_max, g.id, g.mixte, g.genre_public;

COMMIT;
