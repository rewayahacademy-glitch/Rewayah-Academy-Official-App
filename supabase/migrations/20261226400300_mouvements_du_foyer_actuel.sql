-- Un enfant rattaché à une autre famille n'emporte pas les montants payés par l'ancienne (décision du pilote, 26/12/2026).
--
-- « Mouvements » lisait toutes les écritures d'un élève, quel que soit le portefeuille : le nouveau titulaire aurait lu ce que
-- l'ancienne famille avait payé. On ne lit plus que les écritures du portefeuille du foyer où est l'élève aujourd'hui.
--   * Ce que sont les mouvements d'un profil s'écrit une seule fois : private.bf1_mouvements_du_profil.
--   * L'ancienne lecture (private.bf1_mouvements_profil, celle de l'application en ligne) et la nouvelle, page par page
--     (private.bf1_mouvements_page), passent par là : la même règle pour le titulaire et pour l'élève adulte.
-- L'ancienne famille garde les siens dans « Paiements », qui lit son portefeuille : rien n'y change.
-- Pour un élève qui n'a pas changé de famille, les mêmes lignes et le même ordre.
--
-- Après 20261226398970. Aucune donnée écrite, aucun index. Rejouable.
-- Scénario : supabase/tests/scenarios_mouvements_apres_rattachement.sql.

DO $preflight$
DECLARE
  v record;
  v_md5 text;
BEGIN
  -- Les corps du 26/12/2026 (production pour la première, 20261226398970 pour la seconde), ou ceux de ce fichier.
  FOR v IN SELECT * FROM (VALUES
      ('private.bf1_mouvements_profil(uuid,integer)', ARRAY['f79348649da74e56295eab1cc4e0b5ba', 'b1026be99450a32584714ed713b591cf']),
      ('private.bf1_mouvements_page(uuid,text,integer)', ARRAY['92d0e82ceb34fcc87ec5548c31e53f82', '430407d0b070ea7e0e2236e76a6efa56'])) t(f, connus) LOOP
    v_md5 := (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f));
    IF v_md5 IS NULL OR v_md5 <> ALL (v.connus) THEN
      RAISE EXCEPTION '% absente ou changée (%), la relire avant de la remplacer ; rien n''est changé', v.f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.bf1_mouvements_du_profil(p_profil uuid)
RETURNS SETOF public.wallet_entries
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT e.*
    FROM public.profiles p
    JOIN public.wallets w ON w.household_id = p.household_id
    JOIN public.wallet_entries e ON e.wallet_id = w.id AND e.beneficiaire_id = p.id
   WHERE p.id = p_profil;
$function$;

CREATE OR REPLACE FUNCTION private.bf1_mouvements_profil(p_profil uuid, p_limite integer)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.jsonb_agg(private.bf1_mouvement_json(x.ligne) ORDER BY (x.ligne).created_at DESC, (x.ligne).id DESC), '[]'::jsonb)
    FROM (SELECT e AS ligne
            FROM private.bf1_mouvements_du_profil(p_profil) e
           ORDER BY e.created_at DESC, e.id DESC
           LIMIT greatest(1, least(coalesce(p_limite, 50), 200))) x;
$function$;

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
    WITH tous AS MATERIALIZED (
      SELECT e AS ligne, e.created_at AS le, e.id FROM private.bf1_mouvements_du_profil(p_profil) e
    ), page AS MATERIALIZED (
      SELECT t.*, pg_catalog.row_number() OVER (ORDER BY t.le DESC, t.id DESC) AS n
        FROM tous t
       WHERE p_curseur IS NULL OR (t.le, t.id) < (v_le, v_id)
       ORDER BY t.le DESC, t.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(private.bf1_mouvement_json(p.ligne) ORDER BY p.n)
                            FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM tous),
      'suivant', (SELECT private.bf1_curseur_coder(p.le, p.id) FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille));
END;
$function$;

REVOKE ALL ON FUNCTION private.bf1_mouvements_du_profil(uuid) FROM PUBLIC, anon, authenticated, service_role;
