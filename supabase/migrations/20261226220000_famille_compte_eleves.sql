-- Le nombre d'eleves d'une classe, vu par une famille (23/12/2026) : chaque eleve compte une fois.
-- Constat : deux personnes du meme foyer dans la meme classe, et l'accueil affichait « 8 élèves sur 6 places » pour une
-- classe de 4. La vue joint les membres du foyer (m) a tous les membres de la classe (m2) : chaque eleve etait compte
-- autant de fois que le foyer a de membres dans la classe.
-- Repart de la vue de 20261213200100_age_genre_classe.sql, la meme qu'en production le 23/12/2026 (empreinte ci-dessous) ;
-- seul le compte change (DISTINCT). Colonnes, droits et lignes rendues : inchanges. Aucune donnee ecrite. Rejouable.

DO $preflight$
DECLARE
  v_md5 text := pg_catalog.md5(pg_catalog.pg_get_viewdef('public.mes_groupes_famille_v'::pg_catalog.regclass, true));
BEGIN
  IF v_md5 NOT IN ('c4b4452199f4eda991833677c0b0277a', 'e192aa711e7620bcb960adfe7cc063f8') THEN
    RAISE EXCEPTION 'famille_compte_eleves : definition inattendue de mes_groupes_famille_v (md5 %), relire la production', v_md5;
  END IF;
END
$preflight$;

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
    count(DISTINCT m2.id) FILTER (WHERE m2.left_at IS NULL)::integer AS nb_membres,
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
