-- Les comptes supprimés se lisent page par page (LISTES-SANS-FIN, 26/12/2026).
--
--   * public.retraits_comptes_page : les comptes retirés par la direction ou par un tuteur, vingt à la fois, avec leur nombre. L'écran
--     empilait les pages (« Afficher plus »), sans jamais dire combien il en restait.
-- La même personne, les mêmes lignes et le même ordre que public.retraits_comptes_lister, qui reste pour les applications déjà ouvertes.
--
-- Aucune donnée écrite, aucun index. Rejouable. Scénario : supabase/tests/scenarios_comptes_supprimes_par_pages.sql.

DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.ge_curseur_coder(text,uuid)', 'private.ge_curseur_lire(text)', 'public.app_aal()'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION '% absente, rien n''est changé', v_f;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION public.retraits_comptes_page(p_etat text DEFAULT 'en_cours', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_le timestamptz;
  v_id uuid;
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_role() = 'admin'
                  AND public.app_account_valid() AND public.app_aal() = 'aal2', false) THEN
    RAISE EXCEPTION 'liste reservee a la direction en double verification' USING ERRCODE = '42501';
  END IF;
  IF p_etat IS NULL OR p_etat NOT IN ('en_cours', 'anonymises', 'restaures', 'tous') THEN
    RAISE EXCEPTION 'etat inconnu' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_le, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    WITH tous AS MATERIALIZED (
      SELECT r.*, p.immutable_id, p.first_name, p.last_name
        FROM private.retraits_comptes r
        JOIN public.profiles p ON p.id = r.profile_id
       WHERE CASE p_etat WHEN 'en_cours' THEN r.anonymise_le IS NULL AND r.restaure_le IS NULL
                         WHEN 'anonymises' THEN r.anonymise_le IS NOT NULL
                         WHEN 'restaures' THEN r.restaure_le IS NOT NULL
                         ELSE true END
    ), page AS MATERIALIZED (
      SELECT t.*, pg_catalog.row_number() OVER (ORDER BY t.retire_le DESC, t.id DESC) AS n
        FROM tous t
       WHERE p_curseur IS NULL OR (t.retire_le, t.id) < (v_le, v_id)
       ORDER BY t.retire_le DESC, t.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'retrait_id', p.id, 'profile_id', p.profile_id, 'matricule', p.immutable_id,
                                   'nom', pg_catalog.btrim(pg_catalog.concat_ws(' ', p.first_name, p.last_name)),
                                   'role', p.role_au_retrait, 'source', p.source, 'motif', p.motif,
                                   'retire_le', p.retire_le, 'anonymiser_le', p.anonymiser_le,
                                   'anonymise_le', p.anonymise_le, 'restaure_le', p.restaure_le,
                                   'restaurable', p.anonymise_le IS NULL AND p.restaure_le IS NULL AND p.statut_avant IS NOT NULL) ORDER BY p.n)
                            FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM tous),
      'suivant', (SELECT private.ge_curseur_coder(pg_catalog.to_char(p.retire_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille));
END;
$function$;
COMMENT ON FUNCTION public.retraits_comptes_page(text, text, integer) IS
  'Les comptes retires par la direction ou par un tuteur, pour la direction en double verification, le plus recent d''abord, vingt a la fois : les memes que retraits_comptes_lister. Rend lignes, total, curseur de la suite et taille.';

REVOKE ALL ON FUNCTION public.retraits_comptes_page(text, text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.retraits_comptes_page(text, text, integer) TO authenticated;
