-- CHANGER-DE-CLASSE (02/01/2027) : un eleve change de classe meme si l'horaire ou le niveau change
-- (actions 34 et 76 de l'inventaire ; ETUDE-DOMAINE, ligne 4).
--
-- Avant : public.transferer_eleve refusait toute classe qui n'avait pas exactement le meme horaire, la meme langue et le
-- meme niveau (`cible_incompatible`). La direction devait retirer l'eleve, puis le placer : deux gestes, deux avis a la
-- famille, et un moment sans classe.
--
-- Apres :
--   * toute classe ouverte peut accueillir l'eleve. Les autres regles ne changent pas : place libre, aucune
--     seance qui se chevauche, freres et soeurs, genre, mixite, photo (private.ge_placement_refus) ;
--   * un cours individuel et une classe de groupe n'ont pas le meme prix : refuse (`format_different`) ;
--   * les deux horaires sont verrouilles, toujours dans le meme ordre ;
--   * l'avis `classe_changee` dit, quand l'horaire change, la nouvelle classe et le prochain cours, a l'heure de la famille,
--     et ouvre la classe. Une fusion garde sa phrase (meme horaire).
-- L'argent ne bouge pas : ce geste ne touche a aucune facture. Rejouable. Aucune suppression.

-- 1. Ce que l'avis dit en plus.
CREATE OR REPLACE FUNCTION private.classe_changee_precisions(p_eleve uuid, p_source uuid, p_cible uuid, p_destinataire uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $f$
  SELECT CASE
    WHEN (SELECT n.creneaux FROM app_private.classes_numerotees() n WHERE n.groupe_id = p_source)
         IS NOT DISTINCT FROM
         (SELECT n.creneaux FROM app_private.classes_numerotees() n WHERE n.groupe_id = p_cible)
      THEN '{}'::jsonb
    ELSE pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
      'horaire_change', true,
      'portee', CASE WHEN p_destinataire = p_eleve THEN 'soi' ELSE 'foyer' END,
      'classe', nullif(pg_catalog.btrim(g.libelle), ''),
      'eleves', CASE WHEN p_destinataire <> p_eleve AND nullif(pg_catalog.btrim(e.first_name), '') IS NOT NULL
                     THEN pg_catalog.jsonb_build_array(pg_catalog.btrim(e.first_name)) END,
      'prochaine_local', pg_catalog.to_char(s.debut AT TIME ZONE z.fuseau, 'YYYY-MM-DD"T"HH24:MI:SS'),
      'fuseau', CASE WHEN s.debut IS NOT NULL THEN z.fuseau END))
  END
  FROM public.groupes g
  JOIN public.profiles e ON e.id = p_eleve
  LEFT JOIN public.households h ON h.id = e.household_id
  CROSS JOIN LATERAL (SELECT coalesce(h.timezone, g.timezone_iana, 'UTC') AS fuseau) z
  LEFT JOIN LATERAL (
    SELECT pg_catalog.min(x.started_at) AS debut FROM public.sessions x
     WHERE x.groupe_id = p_cible AND x.deleted_at IS NULL AND x.status = 'planned' AND x.started_at > pg_catalog.now()
  ) s ON true
  WHERE g.id = p_cible;
$f$;
REVOKE ALL ON FUNCTION private.classe_changee_precisions(uuid, uuid, uuid, uuid) FROM PUBLIC, anon, authenticated;

-- 2. L'avis porte ces precisions, et ouvre la classe quand l'horaire change.
SELECT private.lot1_inserer('app_private.deplacer_membre_classe(uuid,uuid,uuid,text)'::pg_catalog.regprocedure,
$ancre$         pg_catalog.jsonb_build_object('motif', CASE WHEN p_motif LIKE 'fusion%' THEN 'fusion' ELSE 'transfert' END),
         '/tuteur/demandes'
  FROM public.profiles eleve$ancre$,
$neuf$         pg_catalog.jsonb_build_object('motif', CASE WHEN p_motif LIKE 'fusion%' THEN 'fusion' ELSE 'transfert' END)
           || coalesce(precisions.p, '{}'::jsonb),
         CASE WHEN NOT coalesce(precisions.p ? 'horaire_change', false) THEN '/tuteur/demandes'
              WHEN dest.id = p_eleve_id THEN '/eleve'
              -- Une classe sans enseignant n'a pas encore de page pour la famille (CL-SANS-PROF).
              WHEN v_etat_cible = 'enseignant_affecte' THEN '/tuteur/classes/' || p_cible_id::text
              ELSE '/tuteur' END
  FROM public.profiles eleve$neuf$);
SELECT private.lot1_inserer('app_private.deplacer_membre_classe(uuid,uuid,uuid,text)'::pg_catalog.regprocedure,
$ancre$  ) dest
  WHERE eleve.id = p_eleve_id;$ancre$,
$neuf$  ) dest
  CROSS JOIN LATERAL (SELECT CASE WHEN p_motif LIKE 'fusion%' THEN '{}'::jsonb
    ELSE private.classe_changee_precisions(p_eleve_id, p_source_id, p_cible_id, dest.id) END AS p) precisions
  WHERE eleve.id = p_eleve_id;$neuf$);

-- 3. Le transfert : les deux horaires verrouilles, et la porte ouverte a un autre horaire.
SELECT private.lot1_inserer('public.transferer_eleve(uuid,uuid,uuid,text)'::pg_catalog.regprocedure,
$ancre$  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('classe-famille:' || v_cle_source, 0));$ancre$,
$neuf$  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('classe-famille:' || least(v_cle_source, v_cle_cible), 0));
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('classe-famille:' || greatest(v_cle_source, v_cle_cible), 0));$neuf$);
SELECT private.lot1_inserer('public.transferer_eleve(uuid,uuid,uuid,text)'::pg_catalog.regprocedure,
$ancre$  IF v_cle_cible <> v_cle_source THEN
    RETURN pg_catalog.jsonb_build_object('statut', 'refuse', 'raison', 'autre', 'motif', 'cible_incompatible');$ancre$,
$neuf$  IF (SELECT g.format FROM public.groupes g WHERE g.id = p_source_id) IS DISTINCT FROM v_cible.format THEN
    RETURN pg_catalog.jsonb_build_object('statut', 'refuse', 'raison', 'autre', 'motif', 'format_different');$neuf$);
-- Le public de l'eleve : controle seulement quand le public change (un transfert entre classes du meme public passait deja).
SELECT private.lot1_inserer('public.transferer_eleve(uuid,uuid,uuid,text)'::pg_catalog.regprocedure,
$ancre$   WHERE r IN ('fratrie_meme_classe', 'genre_incompatible',$ancre$,
$neuf$   WHERE (r = 'type_incompatible' AND v_cible.type_public IS DISTINCT FROM (SELECT g.type_public FROM public.groupes g WHERE g.id = p_source_id))
      OR r IN ('fratrie_meme_classe', 'genre_incompatible',$neuf$);

-- L'empreinte ecrite dans le commentaire de la fonction (F86) suit son nouveau texte.
DO $empreinte$
DECLARE
  f pg_catalog.regprocedure := 'public.transferer_eleve(uuid,uuid,uuid,text)'::pg_catalog.regprocedure;
BEGIN
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', f,
    pg_catalog.regexp_replace(pg_catalog.obj_description(f, 'pg_proc'), 'md5_functiondef=[0-9a-f]{32}',
                              'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f))));
END
$empreinte$;
