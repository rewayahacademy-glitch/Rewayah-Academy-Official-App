-- Les mouvements d'un profil et les paiements de la famille se lisent vingt à la fois (LISTES-SANS-FIN, point 9, 25/12/2026).
--
-- « Mouvements » s'arrêtait à cinquante lignes sans le dire, et « Paiements » en montrait jusqu'à deux cents d'un coup.
--   * public.mouvements_profil_foyer_page (le titulaire, un profil de son foyer) et public.mes_mouvements_eleve_page (l'élève
--     adulte, le sien) : les mêmes personnes, les mêmes lignes et le même ordre que mouvements_profil_foyer et
--     mes_mouvements_eleve, page par page.
--   * public.paiements_foyer_page (le titulaire) : les mêmes lignes que paiements_foyer.
--   * Ce qu'est un paiement de la famille, et ce qu'on en dit, s'écrit une seule fois (private.bf1_paiements_du_foyer et
--     private.bf1_paiement_json) : paiements_foyer passe par là, et rend exactement ce qu'elle rendait.
-- Les anciennes fonctions restent pour les applications déjà ouvertes.
--
-- Un index : les écritures d'un portefeuille, la plus récente d'abord. Aucune donnée écrite. Rejouable.
-- Scénario : supabase/tests/scenarios_mouvements_et_paiements_par_pages.sql.

SET LOCAL lock_timeout = '5s';

DO $preflight$
DECLARE
  v_f text;
  v_md5 text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.bf1_est_titulaire()', 'private.bf1_profil_du_foyer(uuid)', 'private.bf1_profil_personnel()',
                             'private.bf1_mouvement_json(public.wallet_entries)', 'private.h1s_remboursement_json(bigint)',
                             'private.documents_commande_du_recu(bigint)', 'private.ge_curseur_coder(text,uuid)',
                             'private.ge_curseur_lire(text)', 'public.paiements_foyer(bigint)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION '% absente, rien n''est changé', v_f;
    END IF;
  END LOOP;
  v_md5 := (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = 'public.paiements_foyer(bigint)'::pg_catalog.regprocedure);
  -- Le corps en production le 25/12/2026, ou celui de ce fichier.
  IF v_md5 NOT IN ('54616d28e1b6a7813ec66cd8051e70dd', 'b226387c1deef610e6c2d870652ec3f9') THEN
    RAISE EXCEPTION 'paiements_foyer a changé (%), la relire avant de la remplacer ; rien n''est changé', v_md5;
  END IF;
END
$preflight$;

CREATE INDEX IF NOT EXISTS wallet_entries_portefeuille_idx
  ON public.wallet_entries (wallet_id, created_at DESC, id DESC);

-- Le curseur des listes porte un uuid ; une écriture a un numéro, qui voyage avec son heure.
CREATE OR REPLACE FUNCTION private.bf1_curseur_coder(p_le timestamptz, p_id bigint)
RETURNS text
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT private.ge_curseur_coder(
           pg_catalog.to_char(p_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') || '|' || p_id::text,
           '00000000-0000-0000-0000-000000000000');
$function$;

CREATE OR REPLACE FUNCTION private.bf1_curseur_lire(p_curseur text)
RETURNS TABLE (le timestamptz, id bigint)
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $function$
BEGIN
  IF p_curseur IS NULL THEN
    RETURN;
  END IF;
  SELECT pg_catalog.split_part(c.cle, '|', 1)::timestamptz, pg_catalog.split_part(c.cle, '|', 2)::bigint
    INTO le, id
    FROM private.ge_curseur_lire(p_curseur) c;
  RETURN NEXT;
EXCEPTION WHEN OTHERS THEN
  RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
END;
$function$;

-- ---------------------------------------------------------------------------
-- Les mouvements d'un profil
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.bf1_mouvements_page(p_profil uuid, p_curseur text, p_taille integer)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_le timestamptz;
  v_id bigint;
BEGIN
  SELECT c.le, c.id INTO v_le, v_id FROM private.bf1_curseur_lire(p_curseur) c;
  RETURN (
    WITH page AS MATERIALIZED (
      SELECT e AS ligne, e.created_at AS le, e.id, pg_catalog.row_number() OVER (ORDER BY e.created_at DESC, e.id DESC) AS n
        FROM public.wallet_entries e
       WHERE e.beneficiaire_id = p_profil
         AND (p_curseur IS NULL OR (e.created_at, e.id) < (v_le, v_id))
       ORDER BY e.created_at DESC, e.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(private.bf1_mouvement_json(p.ligne) ORDER BY p.n)
                            FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM public.wallet_entries e WHERE e.beneficiaire_id = p_profil),
      'suivant', (SELECT private.bf1_curseur_coder(p.le, p.id) FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille));
END;
$function$;

CREATE OR REPLACE FUNCTION public.mouvements_profil_foyer_page(p_profil uuid, p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'finances du foyer reservees au titulaire' USING ERRCODE = '42501';
  END IF;
  IF NOT private.bf1_profil_du_foyer(p_profil) THEN
    RAISE EXCEPTION 'profil introuvable dans le foyer' USING ERRCODE = 'P0002';
  END IF;
  RETURN private.bf1_mouvements_page(p_profil, p_curseur, p_taille);
END;
$function$;
COMMENT ON FUNCTION public.mouvements_profil_foyer_page(uuid, text, integer) IS
  'Les mouvements d''un profil du foyer, pour son titulaire, le plus recent d''abord, vingt a la fois. Rend lignes, total, curseur de la suite et taille.';

CREATE OR REPLACE FUNCTION public.mes_mouvements_eleve_page(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_profil uuid := private.bf1_profil_personnel();
BEGIN
  IF v_profil IS NULL THEN
    RAISE EXCEPTION 'finances reservees a l''eleve adulte sur son profil' USING ERRCODE = '42501';
  END IF;
  RETURN private.bf1_mouvements_page(v_profil, p_curseur, p_taille);
END;
$function$;
COMMENT ON FUNCTION public.mes_mouvements_eleve_page(text, integer) IS
  'Les mouvements de l''eleve adulte connecte, sur son seul profil, le plus recent d''abord, vingt a la fois. Rend lignes, total, curseur de la suite et taille.';

-- ---------------------------------------------------------------------------
-- Les paiements de la famille
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.bf1_paiements_du_foyer(p_foyer uuid)
RETURNS SETOF public.wallet_entries
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT e.*
    FROM public.wallet_entries e
    JOIN public.wallets w ON w.id = e.wallet_id AND w.household_id = p_foyer
   WHERE e.reference_type = 'credit'
     -- H1-TER : le retour d'un remboursement refuse n'est pas un paiement de la famille.
     AND NOT EXISTS (SELECT 1 FROM public.remboursements_echecs x WHERE x.entry_id = e.id);
$function$;

CREATE OR REPLACE FUNCTION private.bf1_paiement_json(e public.wallet_entries)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'id', e.id::text,
           'montantMineur', abs(e.amount_minor),
           'devise', e.currency,
           'statut', CASE WHEN e.confirme_par_prestataire_le IS NOT NULL THEN 'confirme' ELSE 'en_confirmation' END,
           'date', coalesce(e.confirme_par_prestataire_le, e.created_at),
           'justificatifDisponible', private.documents_commande_du_recu(e.id) IS NOT NULL)
         -- H1-SUITE : l'etat du remboursement, seulement quand il existe.
         || CASE WHEN r.etat IS NULL THEN '{}'::jsonb ELSE pg_catalog.jsonb_build_object('remboursement', r.etat) END
    FROM (SELECT private.h1s_remboursement_json(e.id) AS etat) r;
$function$;

CREATE OR REPLACE FUNCTION public.paiements_foyer(p_id bigint DEFAULT NULL::bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'paiements du foyer reserves au titulaire' USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT coalesce(pg_catalog.jsonb_agg(private.bf1_paiement_json(x.ligne) ORDER BY (x.ligne).created_at DESC, (x.ligne).id DESC), '[]'::jsonb)
      FROM (SELECT e AS ligne
              FROM private.bf1_paiements_du_foyer(public.app_household_id()) e
             WHERE p_id IS NULL OR e.id = p_id
             ORDER BY e.created_at DESC, e.id DESC
             LIMIT 200) x);
END;
$function$;

CREATE OR REPLACE FUNCTION public.paiements_foyer_page(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_le timestamptz;
  v_id bigint;
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'paiements du foyer reserves au titulaire' USING ERRCODE = '42501';
  END IF;
  SELECT c.le, c.id INTO v_le, v_id FROM private.bf1_curseur_lire(p_curseur) c;
  RETURN (
    WITH tous AS MATERIALIZED (
      SELECT e AS ligne, e.created_at AS le, e.id FROM private.bf1_paiements_du_foyer(public.app_household_id()) e
    ), page AS MATERIALIZED (
      SELECT t.*, pg_catalog.row_number() OVER (ORDER BY t.le DESC, t.id DESC) AS n
        FROM tous t
       WHERE p_curseur IS NULL OR (t.le, t.id) < (v_le, v_id)
       ORDER BY t.le DESC, t.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(private.bf1_paiement_json(p.ligne) ORDER BY p.n)
                            FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM tous),
      'suivant', (SELECT private.bf1_curseur_coder(p.le, p.id) FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille));
END;
$function$;
COMMENT ON FUNCTION public.paiements_foyer_page(text, integer) IS
  'Les paiements de la famille, pour le titulaire du foyer, le plus recent d''abord, vingt a la fois : les memes lignes que paiements_foyer. Rend lignes, total, curseur de la suite et taille.';

REVOKE ALL ON FUNCTION private.bf1_curseur_coder(timestamptz, bigint), private.bf1_curseur_lire(text),
  private.bf1_mouvements_page(uuid, text, integer), private.bf1_paiements_du_foyer(uuid),
  private.bf1_paiement_json(public.wallet_entries) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.mouvements_profil_foyer_page(uuid, text, integer), public.mes_mouvements_eleve_page(text, integer),
  public.paiements_foyer_page(text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mouvements_profil_foyer_page(uuid, text, integer), public.mes_mouvements_eleve_page(text, integer),
  public.paiements_foyer_page(text, integer) TO authenticated;
