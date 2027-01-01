DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- ---------------------------------------------------------------------------
-- 3. L'envoi : un refus certain, ou une reponse perdue
-- ---------------------------------------------------------------------------
-- La fonction Edge l'appelle juste avant Stripe. « premier » : aucun envoi n'a encore ete tente. Sinon, elle relit
-- d'abord les remboursements du paiement chez Stripe. L'argent deja rendu a cet enfant ne repart jamais.
CREATE OR REPLACE FUNCTION public.remboursement_envoi_commencer(p_demande uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.remboursements_demandes;
  v_reste bigint;
BEGIN
  PERFORM 1 FROM public.commandes_recharge c JOIN public.remboursements_demandes r ON r.commande_id = c.id
   WHERE r.id = p_demande FOR UPDATE OF c;
  SELECT * INTO d FROM public.remboursements_demandes WHERE id = p_demande FOR UPDATE;
  IF d.id IS NULL OR d.etat <> 'confirmee' THEN
    RETURN pg_catalog.jsonb_build_object('etat', d.etat, 'premier', false);
  END IF;
  SELECT a.montant_mineur - private.fac_rendu_net(a.entry_id) INTO v_reste FROM public.commandes_recharge_allocations a
   WHERE a.commande_id = d.commande_id AND a.profile_id = d.profile_id;
  IF d.envoi_le IS NULL AND coalesce(v_reste, 0) < d.montant_mineur THEN
    UPDATE public.remboursements_demandes SET etat = 'echec', erreur = 'deja_rendu', maj_le = pg_catalog.clock_timestamp()
     WHERE id = d.id;
    RETURN '{"etat": "echec", "premier": false}'::jsonb;
  END IF;
  UPDATE public.remboursements_demandes SET envoi_le = coalesce(envoi_le, pg_catalog.clock_timestamp()) WHERE id = d.id;
  RETURN pg_catalog.jsonb_build_object('etat', d.etat, 'premier', d.envoi_le IS NULL);
END;
$f$;
REVOKE ALL ON FUNCTION public.remboursement_envoi_commencer(uuid) FROM public, anon, authenticated, service_role;

-- La reponse de Stripe s'est perdue : l'argent est peut-etre parti. La demande reste la meme, sous la meme cle.
CREATE OR REPLACE FUNCTION public.remboursement_envoi_incertain(p_demande uuid, p_erreur text) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_etat text;
BEGIN
  UPDATE public.remboursements_demandes
     SET incertain_le = coalesce(incertain_le, pg_catalog.clock_timestamp()), erreur = pg_catalog.left(coalesce(p_erreur, '?'), 500)
   WHERE id = p_demande AND etat = 'confirmee' AND envoi_le IS NOT NULL;
  SELECT etat INTO v_etat FROM public.remboursements_demandes WHERE id = p_demande;
  RETURN v_etat;
END;
$f$;
REVOKE ALL ON FUNCTION public.remboursement_envoi_incertain(uuid, text) FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> '4958374e4111069883d92e9d5265e4d8' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('public.remboursement_charge_stripe(text,text,text,text,jsonb)') IS NULL THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('public.remboursement_envoi_incertain(uuid,text)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
