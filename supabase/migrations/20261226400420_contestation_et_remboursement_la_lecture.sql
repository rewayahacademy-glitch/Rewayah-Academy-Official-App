-- PAIEMENT S2k (26/12/2026), suite et fin : un repartage ne montre rien de plus a la famille que ce qui est vrai.
-- Les ecritures d'un compte ne se changent pas : c'est la lecture qui les reunit. Pour chaque eleve, ce que tient une contestation se lit
-- une fois, a son montant d'aujourd'hui ; un remboursement ecrit en deux lignes se lit en une. Les retours d'un repartage ne se lisent pas.
-- La somme des lignes lues reste le solde. Une ligne sans repartage sort a l'identique.
-- Aucune donnee ecrite a l'installation. Mots d'effacement : aucun. Rejouable : oui. A installer juste apres 20261226400410.
-- Must-pass : supabase/tests/scenarios_s2k_contestation.sql.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.litige_tranches(uuid,bigint,bigint,text)') IS NULL THEN
    RAISE EXCEPTION 'S2k : installer d''abord 20261226400410';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261226400400.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT S2 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
END;
$$;

-- Ce que la famille lit d'une ecriture : NULL, elle se lit telle quelle ; 0, elle ne se lit pas ; sinon, la somme a lire.
CREATE OR REPLACE FUNCTION private.litige_lu(e public.wallet_entries) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE e.reference_type
    WHEN 'adjustment' THEN (SELECT 0 FROM public.commandes_recharge c WHERE c.id = e.reference_id)
    WHEN 'refund' THEN (
      SELECT CASE WHEN min(x.entry_id) = e.id THEN coalesce(sum(x.montant_mineur) FILTER (WHERE x.litige_id IS NULL OR x.litige_id NOT LIKE '%:rendu:%'), 0)
                  ELSE 0 END
        FROM public.remboursements_paiement ici
        JOIN public.remboursements_paiement x ON x.commande_id = ici.commande_id AND x.profile_id = ici.profile_id AND x.origine = ici.origine
         AND CASE WHEN ici.origine = 'litige' THEN pg_catalog.split_part(x.litige_id, ':rendu:', 1) = pg_catalog.split_part(ici.litige_id, ':rendu:', 1)
                  ELSE coalesce(x.demande_id::text, x.evenement_id) = coalesce(ici.demande_id::text, ici.evenement_id) END
       WHERE ici.entry_id = e.id HAVING count(*) > 0) END::bigint;
$f$;
REVOKE ALL ON FUNCTION private.litige_lu(public.wallet_entries) FROM PUBLIC, anon, authenticated, service_role;

DO $corps$
BEGIN
  PERFORM pg_temp.remplacer('private.bf1_mouvement_json(public.wallet_entries)', 'private.bf1_montant_signe(e.reference_type, e.amount_minor)',
    'private.bf1_montant_signe(e.reference_type, coalesce(private.litige_lu(e), e.amount_minor))');
  PERFORM pg_temp.remplacer('private.bf1_mouvements_profil(uuid,integer)', 'WHERE e.beneficiaire_id = p_profil',
    'WHERE e.beneficiaire_id = p_profil AND private.litige_lu(e) IS DISTINCT FROM 0');
  PERFORM pg_temp.remplacer('public.derniers_mouvements_foyer(integer)', 'WHERE e.beneficiaire_id IS NOT NULL',
    'WHERE e.beneficiaire_id IS NOT NULL AND private.litige_lu(e) IS DISTINCT FROM 0');
END
$corps$;
