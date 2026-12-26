-- Les annonces d'une classe et les messages de l'académie se lisent page par page (LISTES-SANS-FIN, point 4, 25/12/2026).
--
-- Les deux sont une section au milieu d'une autre page (Espace Classe, Suivi) : trois à la fois, avec le total et la suite.
--   * public.com_annonces_classe_page : les annonces de la classe, qui étaient toutes demandées et toutes affichées. Même droit que
--     public.com_annonces_de_classe (private.com_lit_classe), qui reste pour les applications déjà ouvertes ;
--   * public.messages_academie_page : ce que la direction a transmis à la famille sur un élève. L'écran en lisait 20 sans le dire, et
--     son compteur s'arrêtait à 20. La règle « qui lit quoi » reste celle de la vue concern_famille_v, lue telle quelle ;
--   * un index par élève : la table porte les signalements de toute l'académie. Sans élève nommé, ce sont les messages sur la
--     personne elle-même (l'élève adulte) : ni toute la table à vérifier, ni ceux de ses enfants, sans leur nom, sur sa page.
--
-- Aucune donnée écrite. Rejouable. Scénario : supabase/tests/scenarios_annonces_et_messages_par_pages.sql.

CREATE OR REPLACE FUNCTION public.com_annonces_classe_page(p_groupe_id uuid, p_curseur text DEFAULT NULL, p_taille integer DEFAULT 3)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 3), 1), 100);
  v_le timestamptz;
  v_id uuid;
BEGIN
  IF p_groupe_id IS NULL OR NOT private.com_lit_classe(p_groupe_id) THEN
    RAISE EXCEPTION 'annonces non autorisees' USING ERRCODE = '42501';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_le, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    WITH page AS MATERIALIZED (
      SELECT a.id, a.diffusee_le, pg_catalog.row_number() OVER (ORDER BY a.diffusee_le DESC, a.id DESC) AS n
        FROM public.com_annonces a
       WHERE a.groupe_id = p_groupe_id AND a.diffusee_le <= pg_catalog.clock_timestamp()
         AND (p_curseur IS NULL OR (a.diffusee_le, a.id) < (v_le, v_id))
       ORDER BY a.diffusee_le DESC, a.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(private.com_annonce_json(p.id) ORDER BY p.n)
                            FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM public.com_annonces a
                 WHERE a.groupe_id = p_groupe_id AND a.diffusee_le <= pg_catalog.clock_timestamp()),
      'suivant', (SELECT private.ge_curseur_coder(
                           pg_catalog.to_char(p.diffusee_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille,
      'peut_publier', private.com_publie_classe(p_groupe_id)));
END;
$function$;
COMMENT ON FUNCTION public.com_annonces_classe_page(uuid, text, integer) IS
  'Les annonces publiees pour une classe, trois a la fois, la plus recente d''abord : lignes, total, curseur de la suite, et si la personne peut y publier. Meme droit que com_annonces_de_classe.';
REVOKE ALL ON FUNCTION public.com_annonces_classe_page(uuid, text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.com_annonces_classe_page(uuid, text, integer) TO authenticated;

CREATE INDEX IF NOT EXISTS student_concern_transmis_idx
  ON public.student_concern (student_id, transmis_le DESC, id DESC) WHERE transmis_le IS NOT NULL;

CREATE OR REPLACE FUNCTION public.messages_academie_page(p_eleve_id uuid DEFAULT NULL, p_curseur text DEFAULT NULL,
                                                         p_taille integer DEFAULT 3)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 3), 1), 100);
  v_eleve uuid := coalesce(p_eleve_id, auth.uid());
  v_le timestamptz;
  v_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'connexion requise' USING ERRCODE = '42501';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_le, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    -- La vue dit qui lit quoi (la famille de l'élève, ou l'élève adulte), et ne rend jamais la note interne ni la sécurité d'un
    -- enfant : cette fonction ne fait que tourner ses pages.
    WITH messages AS MATERIALIZED (
      SELECT v.id, v.categorie, v.family_summary, v.transmis_le, v.transmis_a
        FROM public.concern_famille_v v
       WHERE v.student_id = v_eleve
    ), page AS MATERIALIZED (
      SELECT m.*, pg_catalog.row_number() OVER (ORDER BY m.transmis_le DESC, m.id DESC) AS n
        FROM messages m
       WHERE p_curseur IS NULL OR (m.transmis_le, m.id) < (v_le, v_id)
       ORDER BY m.transmis_le DESC, m.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'id', p.id, 'categorie', p.categorie, 'family_summary', p.family_summary,
                                   'transmis_le', p.transmis_le, 'transmis_a', p.transmis_a) ORDER BY p.n)
                            FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM messages),
      'suivant', (SELECT private.ge_curseur_coder(
                           pg_catalog.to_char(p.transmis_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille));
END;
$function$;
COMMENT ON FUNCTION public.messages_academie_page(uuid, text, integer) IS
  'Les messages que la direction a transmis a la famille sur un eleve (NULL : sur la personne connectee), trois a la fois, le plus recent d''abord. Lit concern_famille_v, qui dit qui lit quoi.';
REVOKE ALL ON FUNCTION public.messages_academie_page(uuid, text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.messages_academie_page(uuid, text, integer) TO authenticated;
