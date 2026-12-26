-- Les e-mails envoyés se lisent vingt à la fois (LISTES-SANS-FIN, point 6, 25/12/2026).
--
-- La direction en voyait cent, sans rien qui le dise : les plus anciens semblaient n'avoir jamais existé.
--   * public.admin_courriels_page(statut, curseur, taille) : une page, la plus récente d'abord, avec le nombre de tous ceux de ce
--     statut et la suite. Même garde et mêmes colonnes que public.admin_courriels_lister ; toujours pas le texte de l'e-mail.
--   * Deux e-mails mis en file au même instant (une annonce) gardent un ordre : aucun ne se perd entre deux pages.
-- public.admin_courriels_lister reste pour les applications déjà ouvertes.
--
-- Aucune donnée écrite. Rejouable. Scénario : supabase/tests/scenarios_courriels.sql.

CREATE OR REPLACE FUNCTION public.admin_courriels_page(p_statut text DEFAULT NULL, p_curseur text DEFAULT NULL,
                                                       p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_cree timestamptz;
  v_id uuid;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'acces refuse' USING ERRCODE = '42501';
  END IF;
  IF p_statut NOT IN ('en_attente', 'envoi', 'envoye', 'echec', 'annule') THEN
    RAISE EXCEPTION 'statut inconnu' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_cree, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    WITH page AS MATERIALIZED (
      SELECT s.*, pg_catalog.row_number() OVER (ORDER BY s.cree_le DESC, s.id DESC) AS n
        FROM public.courriels_sortants s
       WHERE (p_statut IS NULL OR s.statut = p_statut)
         AND (p_curseur IS NULL OR (s.cree_le, s.id) < (v_cree, v_id))
       ORDER BY s.cree_le DESC, s.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'id', p.id, 'categorie', p.categorie, 'modele', p.modele,
                                   'destinataire_adresse', p.destinataire_adresse, 'origine', p.origine, 'statut', p.statut,
                                   'tentatives', p.tentatives, 'derniere_erreur', p.derniere_erreur, 'cree_le', p.cree_le,
                                   'envoye_le', p.envoye_le, 'langue', p.langue,
                                   'sujet', CASE WHEN p.modele = 'message_libre' THEN p.donnees ->> 'sujet' END) ORDER BY p.n)
                            FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM public.courriels_sortants s WHERE p_statut IS NULL OR s.statut = p_statut),
      'suivant', (SELECT private.ge_curseur_coder(
                           pg_catalog.to_char(p.cree_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille));
END;
$function$;
COMMENT ON FUNCTION public.admin_courriels_page(text, text, integer) IS
  'Les e-mails sortants pour la direction, vingt a la fois, le plus recent d''abord ; statut nul : tous. Rend lignes (sans le texte de l''e-mail), total du statut, curseur de la suite, taille.';
REVOKE ALL ON FUNCTION public.admin_courriels_page(text, text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.admin_courriels_page(text, text, integer) TO authenticated;
