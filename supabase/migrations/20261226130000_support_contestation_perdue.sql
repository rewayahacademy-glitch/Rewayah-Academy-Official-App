-- CANAL-SUPPORTS, correction du 23/12/2026 (relecture de la PR #1055) : une contestation peut commencer par une simple
-- demande de la banque, qui laisse l'acces ouvert, puis se terminer perdue. Le dernier evenement marquait la commande
-- remboursee sans fermer le support : la famille gardait ce que sa banque lui avait rendu. Il le ferme maintenant.
-- Meme fonction, une seule ecriture de plus ; ses droits d'appel ne changent pas. Aucune vente n'existe aujourd'hui.
CREATE OR REPLACE FUNCTION public.support_evenement_stripe(p_evenement text, p_type text, p_environnement text,
    p_commande uuid, p_session text, p_paiement text, p_statut text, p_montant bigint, p_devise text)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c private.supports_commandes;
  v_issue text := 'ignore';
BEGIN
  IF p_evenement IS NULL OR p_type IS NULL OR p_environnement IS NULL OR p_environnement NOT IN ('test', 'live') THEN
    RAISE EXCEPTION 'evenement invalide' USING ERRCODE = '22023';
  END IF;
  INSERT INTO private.supports_evenements (environnement, evenement_id, type, issue)
  VALUES (p_environnement, p_evenement, p_type, 'en_cours') ON CONFLICT DO NOTHING;
  IF NOT FOUND THEN
    RETURN 'doublon';
  END IF;

  IF p_type LIKE 'checkout.session.%' THEN
    SELECT * INTO v_c FROM private.supports_commandes
     WHERE id = p_commande AND session_prestataire = p_session FOR UPDATE;
  ELSIF p_paiement IS NOT NULL THEN
    SELECT * INTO v_c FROM private.supports_commandes WHERE paiement_prestataire = p_paiement FOR UPDATE;
  END IF;

  IF v_c.id IS NULL THEN
    v_issue := 'commande_inconnue';
  ELSIF v_c.environnement IS DISTINCT FROM p_environnement THEN
    v_issue := 'environnement_different';
  ELSIF p_type IN ('checkout.session.completed', 'checkout.session.async_payment_succeeded') THEN
    IF p_statut IS DISTINCT FROM 'paid' THEN
      v_issue := 'paiement_en_attente';
    ELSIF v_c.etat IN ('payee', 'remboursee') THEN
      v_issue := 'deja_ouvert';
    ELSIF p_montant IS DISTINCT FROM v_c.prix_mineur
          OR pg_catalog.upper(coalesce(p_devise, '')) <> v_c.devise THEN
      UPDATE private.supports_commandes SET etat = 'echouee', motif = 'montant_incoherent',
             paiement_prestataire = p_paiement WHERE id = v_c.id;
      v_issue := 'montant_incoherent';
    ELSE
      UPDATE private.supports_commandes
         SET etat = 'payee', motif = NULL, paiement_prestataire = p_paiement, payee_le = pg_catalog.clock_timestamp()
       WHERE id = v_c.id;
      INSERT INTO private.supports_droits (commande_id, resource_id, household_id)
      SELECT v_c.id, x.id, v_c.household_id FROM pg_catalog.unnest(v_c.contenu) x(id);
      PERFORM public.log_sensitive_access('support_achete', 'supports_commandes', v_c.id::text,
        pg_catalog.jsonb_build_object('prix_mineur', v_c.prix_mineur, 'devise', v_c.devise, 'paiement', p_paiement));
      v_issue := 'ouvert';
    END IF;
  ELSIF p_type = 'checkout.session.async_payment_failed' THEN
    UPDATE private.supports_commandes SET etat = 'echouee', motif = 'paiement_refuse'
     WHERE id = v_c.id AND etat IN ('preparation', 'attente');
    v_issue := CASE WHEN FOUND THEN 'echec' ELSE 'etat_' || v_c.etat END;
  ELSIF p_type = 'checkout.session.expired' THEN
    UPDATE private.supports_commandes SET etat = 'perimee', motif = 'session_expiree'
     WHERE id = v_c.id AND etat IN ('preparation', 'attente');
    v_issue := CASE WHEN FOUND THEN 'perime' ELSE 'etat_' || v_c.etat END;
  ELSIF v_c.etat NOT IN ('payee', 'remboursee') THEN
    v_issue := 'etat_' || v_c.etat;
  ELSIF p_type = 'charge.refunded' THEN
    -- Stripe donne le CUMUL remboursé : le droit ne se ferme que si tout est rendu.
    UPDATE private.supports_commandes
       SET rembourse_mineur = LEAST(GREATEST(rembourse_mineur, coalesce(p_montant, 0)), prix_mineur),
           etat = CASE WHEN coalesce(p_montant, 0) >= prix_mineur THEN 'remboursee' ELSE etat END
     WHERE id = v_c.id RETURNING * INTO v_c;
    IF v_c.etat = 'remboursee' THEN
      UPDATE private.supports_droits SET ferme_le = pg_catalog.clock_timestamp(), ferme_motif = 'remboursement'
       WHERE commande_id = v_c.id AND ferme_le IS NULL;
      v_issue := 'rembourse';
    ELSE
      v_issue := 'rembourse_en_partie';
    END IF;
    PERFORM public.log_sensitive_access('support_rembourse', 'supports_commandes', v_c.id::text,
      pg_catalog.jsonb_build_object('cumul_mineur', p_montant, 'issue', v_issue));
  ELSIF p_type = 'charge.dispute.created' THEN
    IF coalesce(p_statut, '') LIKE 'warning%' THEN
      v_issue := 'enquete';
    ELSE
      UPDATE private.supports_commandes SET conteste_le = pg_catalog.clock_timestamp() WHERE id = v_c.id;
      UPDATE private.supports_droits SET ferme_le = pg_catalog.clock_timestamp(), ferme_motif = 'contestation'
       WHERE commande_id = v_c.id AND ferme_le IS NULL;
      v_issue := 'conteste';
    END IF;
  ELSIF p_type = 'charge.dispute.closed' THEN
    IF p_statut = 'won' THEN
      UPDATE private.supports_commandes SET conteste_le = NULL WHERE id = v_c.id;
      UPDATE private.supports_droits SET ferme_le = NULL, ferme_motif = NULL
       WHERE commande_id = v_c.id AND ferme_motif = 'contestation';
      v_issue := 'contestation_gagnee';
    ELSIF p_statut = 'lost' THEN
      UPDATE private.supports_commandes
         SET etat = 'remboursee', motif = 'contestation_perdue', rembourse_mineur = prix_mineur,
             conteste_le = coalesce(conteste_le, pg_catalog.clock_timestamp()) WHERE id = v_c.id;
      -- Une simple demande de la banque laisse l'acces ouvert ; perdue ensuite, elle le ferme ici.
      UPDATE private.supports_droits SET ferme_le = pg_catalog.clock_timestamp(), ferme_motif = 'contestation'
       WHERE commande_id = v_c.id AND ferme_le IS NULL;
      v_issue := 'contestation_perdue';
    END IF;
  END IF;

  UPDATE private.supports_evenements SET issue = v_issue, commande_id = v_c.id
   WHERE environnement = p_environnement AND evenement_id = p_evenement;
  RETURN v_issue;
END;
$function$;
