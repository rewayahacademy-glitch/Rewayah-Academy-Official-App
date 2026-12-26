-- La page Observations de la famille se lit vingt séances à la fois (LISTES-SANS-FIN, point 3, 25/12/2026).
--
-- Elle lisait les 200 dernières visites sans le dire, et « Période », « Classe » et « Statut » ne cherchaient que dans ces 200.
--   * public.mes_observations_page(enfant, classe, depuis, ouvertes, curseur, taille) : une page, la séance la plus récente
--     d'abord ; les filtres cherchent partout, et c'est le serveur qui compte ;
--   * un index par personne : la table porte les visites de toutes les familles.
-- Chacun lit ses propres visites, comme avant (règle guardian_visit_self), avec le nom de la classe où il est entré, même
-- fermée depuis. Le détail d'une séance et la page de la direction ne changent pas.
--
-- Aucune donnée écrite. Rejouable. Scénario : supabase/tests/scenarios_observations_par_pages.sql.

CREATE INDEX IF NOT EXISTS guardian_visit_observateur_idx
  ON public.guardian_session_visit (observateur_profile_id, enfant_profile_id, entered_at DESC);

CREATE OR REPLACE FUNCTION public.mes_observations_page(p_enfant_id uuid, p_groupe_id uuid DEFAULT NULL, p_depuis timestamptz DEFAULT NULL,
                                                        p_ouvertes boolean DEFAULT NULL, p_curseur text DEFAULT NULL,
                                                        p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_entree timestamptz;
  v_seance uuid;
BEGIN
  IF v_moi IS NULL THEN
    RAISE EXCEPTION 'connexion requise' USING ERRCODE = '42501';
  END IF;
  IF p_enfant_id IS NULL THEN
    RAISE EXCEPTION 'enfant requis' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_entree, v_seance FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    WITH visites AS MATERIALIZED (
      SELECT v.* FROM public.guardian_session_visit v
       WHERE v.observateur_profile_id = v_moi AND v.enfant_profile_id = p_enfant_id AND v.role = 'guardian_observer'
    ), seances AS MATERIALIZED (
      -- Une séance est à la date de la première entrée ; ouverte tant qu'une visite n'a pas de sortie.
      SELECT v.session_id AS seance, pg_catalog.min(v.entered_at) AS entree, pg_catalog.bool_or(v.left_at IS NULL) AS ouverte,
             (pg_catalog.array_agg(v.groupe_id ORDER BY v.visit_number, v.id))[1] AS classe
        FROM visites v
       GROUP BY v.session_id
    ), retenues AS MATERIALIZED (
      SELECT s.* FROM seances s
       WHERE (p_groupe_id IS NULL OR s.classe = p_groupe_id)
         AND (p_depuis IS NULL OR s.entree >= p_depuis)
         AND (p_ouvertes IS NULL OR s.ouverte = p_ouvertes)
    ), page AS MATERIALIZED (
      SELECT r.*, pg_catalog.row_number() OVER (ORDER BY r.entree DESC, r.seance DESC) AS n
        FROM retenues r
       WHERE p_curseur IS NULL OR (r.entree, r.seance) < (v_entree, v_seance)
       ORDER BY r.entree DESC, r.seance DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'classe', g.libelle,
                 'visites', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                      'id', v.id, 'session_id', v.session_id, 'groupe_id', v.groupe_id,
                                      'observateur_profile_id', v.observateur_profile_id, 'role', v.role,
                                      'enfant_profile_id', v.enfant_profile_id, 'entered_at', v.entered_at, 'left_at', v.left_at,
                                      'duration_seconds', v.duration_seconds, 'visit_number', v.visit_number,
                                      'policy_version', v.policy_version, 'fin_de_visite', v.fin_de_visite)
                                    ORDER BY v.visit_number, v.id)
                               FROM visites v WHERE v.session_id = p.seance)) ORDER BY p.n)
          FROM page p
          LEFT JOIN public.groupes g ON g.id = p.classe
         WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM retenues),
      'suivant', (SELECT private.ge_curseur_coder(
                           pg_catalog.to_char(p.entree AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.seance)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille,
      -- Les menus de filtre : toutes les classes et tous les états de cet enfant, quel que soit le filtre posé.
      'classes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('groupe_id', g.id, 'nom', g.libelle)
                                                       ORDER BY g.libelle, g.id)
                             FROM public.groupes g WHERE g.id IN (SELECT s.classe FROM seances s)), '[]'::jsonb),
      'terminees', (SELECT pg_catalog.count(*) FROM seances s WHERE NOT s.ouverte),
      'ouvertes', (SELECT pg_catalog.count(*) FROM seances s WHERE s.ouverte)));
END;
$function$;
COMMENT ON FUNCTION public.mes_observations_page(uuid, uuid, timestamptz, boolean, text, integer) IS
  'La page Observations de la famille : les seances que la personne connectee a observees pour un enfant, vingt a la fois, la plus recente d''abord. Filtres : classe, depuis, sortie non enregistree. Rend lignes, total, curseur, et de quoi remplir les menus (classes, terminees, ouvertes).';
REVOKE ALL ON FUNCTION public.mes_observations_page(uuid, uuid, timestamptz, boolean, text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mes_observations_page(uuid, uuid, timestamptz, boolean, text, integer) TO authenticated;
