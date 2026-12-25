-- PAIEMENT A VERIFIER 2/6 (25/12/2026) : ce que Stripe a encaisse, et comment la direction en sort.
-- Stripe a encaisse une autre somme (ou une autre devise) que celle demandee : rien n'est credite, la somme recue est notee.
-- La direction la rend chez Stripe, la compte avec sa reference, ou clot avec un motif. Le cas se ferme quand
-- rendu + compte >= recu.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun.
-- Rejouable : oui. A installer apres 20261226390215, avant 390225 (blocage), 390230 (avis), 390235 (suites) et 390237.
-- Must-pass : supabase/tests/scenarios_paiement_a_verifier.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.pav_noter_rendu(uuid,bigint,text,text)') IS NULL THEN
    RAISE EXCEPTION 'PAV : installer d''abord 20261226390215 (l''argent)';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261203000000.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0
     AND (pg_catalog.strpos(p_neuf, p_ancre) > 0 OR pg_catalog.strpos(v_def, p_ancre) = 0) THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT S1 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- 1. La somme recue est gardee, que la commande ait ete ouverte ou deja refusee une fois.
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
$a$             paiement_prestataire = p_paiement WHERE id = v_c.id;
      v_issue := 'montant_incoherent';$a$,
$b$             paiement_prestataire = p_paiement WHERE id = v_c.id;
      INSERT INTO public.paiements_a_verifier (commande_id, recu_mineur, recu_devise)  -- PAV
      VALUES (v_c.id, CASE WHEN p_montant > 0 THEN p_montant END,
              pg_catalog.substring(pg_catalog.upper(p_devise), '^[A-Z]{3}$')) ON CONFLICT DO NOTHING;
      v_issue := 'montant_incoherent';$b$);

-- 2. Les gestes. Partout, la commande est reservee avant sa ligne : deux gestes au meme instant passent l'un apres l'autre.
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$  ELSIF v_c.etat <> 'completed' THEN$a$,
$b$  ELSIF v_c.etat = 'failed' AND p_type = 'charge.refunded' THEN  -- PAV
    v_issue := private.pav_noter_rendu(v_c.id, p_montant, p_devise, p_evenement);
  ELSIF v_c.etat <> 'completed' AND NOT private.pav_litige_suivi(v_c.id, p_type) THEN$b$);

-- La contestation d'un paiement a verifier, en argent reel, suit le chemin de tout paiement conteste (suite : 390235).
CREATE OR REPLACE FUNCTION private.pav_litige_suivi(p_commande uuid, p_type text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT p_type IN ('charge.dispute.created', 'charge.dispute.closed')
     AND EXISTS (SELECT 1 FROM public.paiements_a_verifier v JOIN public.commandes_recharge c ON c.id = v.commande_id
                  WHERE v.commande_id = p_commande AND c.environnement = 'live');
$f$;
-- Contestation ouverte ou perdue : la banque a repris cet argent (une demande de renseignement ne le reprend pas).
CREATE OR REPLACE FUNCTION private.pav_conteste(p_commande uuid, p_statuts text[] DEFAULT '{ouvert,perdu}') RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.litiges_paiement l WHERE l.commande_id = p_commande AND l.statut = ANY (p_statuts));
$f$;

-- Compte : « Paiement recu », avec la reference du paiement (RWY-...). Jamais plus que ce qui reste.
CREATE OR REPLACE FUNCTION private.pav_compter(p_reference text, p_profil uuid, p_montant bigint, p_devise text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  c public.commandes_recharge;
  v public.paiements_a_verifier;
BEGIN
  SELECT x.* INTO c FROM public.commandes_recharge x
   WHERE x.reference = pg_catalog.substring(pg_catalog.upper(p_reference), 'RWY-[0-9A-F]{8}') FOR UPDATE;
  SELECT * INTO v FROM public.paiements_a_verifier WHERE commande_id = c.id FOR UPDATE;
  IF v.commande_id IS NULL THEN
    RETURN;  -- une saisie ordinaire
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_profil AND p.household_id = c.household_id) THEN
    RAISE EXCEPTION 'cette reference est celle d''une autre famille' USING ERRCODE = '22023';
  ELSIF c.environnement IS DISTINCT FROM 'live' THEN
    RAISE EXCEPTION 'paiement d''essai : aucun argent recu' USING ERRCODE = '22023';
  ELSIF private.pav_conteste(c.id) THEN
    RAISE EXCEPTION 'paiement conteste : la banque a repris cet argent' USING ERRCODE = 'PV001';
  ELSIF v.clos_le IS NOT NULL THEN
    RAISE EXCEPTION 'ce paiement est deja verifie' USING ERRCODE = '22023';
  ELSIF v.recu_devise IS DISTINCT FROM p_devise THEN
    RAISE EXCEPTION 'paiement recu dans une autre devise' USING ERRCODE = '22023';
  ELSIF coalesce(p_montant > private.pav_reste(v), true) THEN  -- somme recue inconnue : rien ne se compte
    RAISE EXCEPTION 'plus que ce qui reste de ce paiement' USING ERRCODE = '22023';
  END IF;
  UPDATE public.paiements_a_verifier SET compte_mineur = compte_mineur + p_montant WHERE commande_id = c.id;
END;
$f$;
SELECT pg_temp.remplacer('private.fac_crediter_paiement(uuid,uuid,bigint,text,text,uuid,uuid)',
$a$
  INSERT INTO public.wallet_entries$a$,
$b$  PERFORM private.pav_compter(p_reference, p_profil, p_montant_mineur, p_devise);  -- PAV

  INSERT INTO public.wallet_entries$b$);
-- Le cas se ferme une fois la somme au solde et le mois paye : l'avis dit alors ce qui reste vraiment.
SELECT pg_temp.remplacer('private.fac_crediter_paiement(uuid,uuid,bigint,text,text,uuid,uuid)',
$a$  PERFORM private.fac_financer_profil(p_profil);$a$,
$b$  PERFORM private.fac_financer_profil(p_profil);
  PERFORM private.pav_fermer((SELECT c.id FROM public.commandes_recharge c  -- PAV
      WHERE c.reference = pg_catalog.substring(pg_catalog.upper(p_reference), 'RWY-[0-9A-F]{8}')),
    'compte', coalesce(p_valide_par, p_saisi_par));$b$);

-- Clos avec un motif : la direction seule.
CREATE OR REPLACE FUNCTION public.paiement_a_verifier_clore(p_commande uuid, p_motif text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v public.paiements_a_verifier;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
BEGIN
  IF NOT private.fac_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  ELSIF pg_catalog.length(v_motif) NOT BETWEEN 5 AND 500 THEN
    RAISE EXCEPTION 'motif obligatoire' USING ERRCODE = '22023';
  END IF;
  PERFORM 1 FROM public.commandes_recharge WHERE id = p_commande FOR UPDATE;
  SELECT * INTO v FROM public.paiements_a_verifier WHERE commande_id = p_commande FOR UPDATE;
  IF v.commande_id IS NULL THEN
    RAISE EXCEPTION 'paiement introuvable' USING ERRCODE = 'P0002';
  ELSIF private.pav_conteste(p_commande, '{ouvert}') THEN
    RAISE EXCEPTION 'paiement conteste : attendre la reponse de la banque' USING ERRCODE = 'PV001';
  END IF;
  IF v.clos_le IS NOT NULL AND private.pav_double_possible(v) = 0 THEN
    RETURN pg_catalog.jsonb_build_object('nouveau', false, 'clos_le', v.clos_le);
  END IF;
  UPDATE public.paiements_a_verifier
     SET clos_le = coalesce(clos_le, pg_catalog.clock_timestamp()), clos_comment = 'motif', clos_par = auth.uid(), clos_motif = v_motif
   WHERE commande_id = p_commande RETURNING * INTO v;
  PERFORM public.log_sensitive_access('paiement_a_verifier_clos', 'commandes_recharge', p_commande::text,
    pg_catalog.jsonb_build_object('motif', v_motif, 'recu_mineur', v.recu_mineur, 'devise', v.recu_devise,
      'rendu_mineur', v.rendu_mineur, 'compte_mineur', v.compte_mineur));
  RETURN pg_catalog.jsonb_build_object('nouveau', true, 'clos_le', v.clos_le);
END;
$f$;
REVOKE ALL ON FUNCTION private.pav_compter(text, uuid, bigint, text), private.pav_litige_suivi(uuid, text),
  private.pav_conteste(uuid, text[]), public.paiement_a_verifier_clore(uuid, text) FROM public, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.paiement_a_verifier_clore(uuid, text) TO authenticated;
