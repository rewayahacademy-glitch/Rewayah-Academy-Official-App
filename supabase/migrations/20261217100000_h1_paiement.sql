-- H1 PAIEMENT (harmonisation du 17/12/2026, docs/current/HARMONISATION-2026-12-17/H1-PAIEMENT.md et
-- H1-ETUDE-SCENARIOS.md). Directeur, 17/12 : « Faire en sorte que celui qui doit payer puisse payer […] On ne veut pas
-- que quelqu'un essaie de payer […] et qu'il se bloque pour un probleme logique ou bug. »
--
-- Constat en production (lecture seule, 17/12) : 43 commandes, 0 payee ; seul `checkout.session.expired` est jamais
-- arrive au webhook. La cause premiere est dans le formulaire (Stripe.js refuse `confirm` tant que la page n'a pas lu
-- le total de la session : corrige dans lib/core/finance/formulaire_stripe_web.dart). Ce fichier ferme les trous du
-- serveur que l'etude a trouves SUR LE MEME CIRCUIT (aucune table, aucun second chemin) :
--
--   1. public.recharge_evenement_stripe : CREATE OR REPLACE, le corps de production (preflight sur son md5), deux
--      differences seulement : une commande `stale` dont la session notee est payee est creditee (avant : issue
--      `etat_stale`, l'argent pris par Stripe restait sans credit ni acces) ; son motif est alors efface.
--   2. public.recharge_commande_service (neuve, service_role seul) : ce que la fonction Edge `recharge-payer` lit
--      d'une commande pour son titulaire (etat, session, recapitulatif, cle) afin de verifier chez Stripe une
--      commande en attente (webhook en retard ou perdu) et de la reprendre apres un rechargement de la page.
--   3. private.recharge_clore_abandonnees (neuve) + tache `recharge-commandes-abandonnees` (toutes les 5 minutes) :
--      FAM-2, aucune commande sans etat final. Une commande jamais partie chez Stripe (`preparing`) est close apres
--      `paiement.commande_delai_minutes` (30) ; une commande en attente dont l'expiration n'est jamais arrivee l'est
--      5 minutes plus tard (la page de Stripe expire a 30 minutes ; son evenement fait foi quand il arrive). Etat
--      `stale`, motif `session_expiree` (valeurs deja admises : aucun CHECK reecrit). Sortie immediate par un EXISTS
--      sur un index partiel quand rien n'est a faire (BAS-1). Un paiement confirme ensuite est credite (point 1).
--   4. Reglage `paiement.commande_delai_minutes` = 30 dans app_config (s'il est absent).
--
-- Aucune donnee de personne ecrite, aucune ligne existante modifiee par ce fichier (la commande restee `preparing`
-- depuis le 01/11 sera close par la premiere execution de la tache, comme prevu par FAM-2).
-- Mots d'effacement : 0 DELETE, 0 DROP, 0 TRUNCATE. Sans BEGIN ni COMMIT de premier niveau. Rejouable : oui.
-- Must-pass : supabase/tests/scenarios_h1_paiement.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight : le corps remplace est celui que ce fichier connait
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  SELECT pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid)) INTO v_md5
    FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure(
           'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)');
  IF v_md5 IS NULL THEN
    RAISE EXCEPTION 'H1 : public.recharge_evenement_stripe absente';
  END IF;
  IF v_md5 NOT IN ('d3644f2906af6dea0b1a8991b831efa5', '9f7a85d12be73b25632f3203fbb10033') THEN
    RAISE EXCEPTION 'H1 : public.recharge_evenement_stripe a change (md5 %), relire avant de remplacer', v_md5;
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Le credit d'une commande perimee dont la session est payee
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.recharge_evenement_stripe(p_evenement text, p_type text, p_environnement text, p_commande uuid, p_session text, p_paiement text, p_statut_paiement text, p_montant bigint, p_devise text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_c public.commandes_recharge;
  v_w public.wallets;
  a public.commandes_recharge_allocations;
  v_entry bigint;
  v_issue text;
  v_suivant date := (private.fac_mois_courant() + interval '1 month')::date;
  v_dette_soldee bigint := 0;
BEGIN
  IF p_evenement IS NULL OR p_environnement NOT IN ('test', 'live') THEN
    RAISE EXCEPTION 'evenement invalide' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.paiement_webhooks (prestataire, environnement, evenement_id, type, issue)
  VALUES ('stripe', p_environnement, p_evenement, coalesce(p_type, '?'), 'en_cours')
  ON CONFLICT DO NOTHING;
  IF NOT FOUND THEN
    RETURN 'doublon';
  END IF;

  SELECT * INTO v_c FROM public.commandes_recharge
   WHERE id = p_commande AND session_prestataire = p_session FOR UPDATE;
  IF v_c.id IS NULL THEN
    v_issue := 'commande_inconnue';
  ELSIF v_c.environnement IS DISTINCT FROM p_environnement THEN
    v_issue := 'environnement_different';
  ELSIF p_type IN ('checkout.session.completed', 'checkout.session.async_payment_succeeded') THEN
    IF p_statut_paiement IS DISTINCT FROM 'paid' THEN
      v_issue := 'paiement_en_attente';
    ELSIF v_c.etat = 'completed' THEN
      v_issue := 'deja_credite';
    -- H1 : une commande « perimee » dont la session notee est PAYEE est creditee comme les autres. « stale » dit
    -- seulement que le delai est passe sans nouvelle ; l'argent pris par Stripe n'est jamais laisse sans credit.
    -- `failed` (montant incoherent) et `cancelled` restent refuses.
    ELSIF v_c.etat NOT IN ('awaiting_confirmation', 'preparing', 'stale') THEN
      v_issue := 'etat_' || v_c.etat;
    ELSIF p_montant IS NULL OR p_montant < v_c.total_mineur
          OR (p_montant > v_c.total_mineur
              AND (NOT coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c
                                  WHERE c.key = 'paiement.taxe_stripe_active'), false)
                   OR p_montant > v_c.total_mineur + (v_c.total_mineur * 3) / 10))
          OR pg_catalog.upper(coalesce(p_devise, '')) <> v_c.devise THEN
      UPDATE public.commandes_recharge SET etat = 'failed', motif = 'montant_incoherent',
             paiement_prestataire = p_paiement WHERE id = v_c.id;
      v_issue := 'montant_incoherent';
    ELSE
      UPDATE public.commandes_recharge
         SET etat = 'allocation_in_progress', paiement_prestataire = p_paiement, motif = NULL,
             confirme_le = pg_catalog.clock_timestamp()
       WHERE id = v_c.id;
      v_w := private.fac_portefeuille(v_c.household_id, v_c.devise);
      FOR a IN SELECT * FROM public.commandes_recharge_allocations
                WHERE commande_id = v_c.id ORDER BY rang LOOP
        INSERT INTO public.wallet_entries
          (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id,
           confirme_par_prestataire_le)
        VALUES (v_w.id, a.montant_mineur, v_c.devise, 'credit', v_c.id, a.profile_id,
                pg_catalog.clock_timestamp())
        RETURNING id INTO v_entry;
        UPDATE public.commandes_recharge_allocations SET entry_id = v_entry
         WHERE commande_id = v_c.id AND profile_id = a.profile_id;
        -- PAIEMENT-FAMILLE-PRIX : N mois (1 a 12) payes d'avance ouvrent un engagement sur EXACTEMENT les mois
        -- figes au recapitulatif (jamais « le mois suivant maintenant ») ; il ne porte que la part « avance »
        -- (jamais la dette). Un surplus eventuel reste au solde du profil, visible.
        IF a.formule IN ('avance', 'trimestriel', 'annuel') AND a.nb_mois IS NOT NULL
           AND a.mois_debut IS NOT NULL AND a.montant_mineur > a.dette_mineur THEN
          INSERT INTO public.engagements_prepaiement
            (profile_id, formule, mois_debut, nb_mois, total_mineur, devise, commande_id, prix_mensuel_mineur)
          VALUES (a.profile_id,
                  CASE WHEN a.nb_mois >= 12 THEN 'annuel' WHEN a.nb_mois >= 3 THEN 'trimestriel' ELSE 'avance' END,
                  a.mois_debut, a.nb_mois, a.montant_mineur - a.dette_mineur, v_c.devise, v_c.id,
                  a.prix_mensuel_mineur);
        END IF;
        PERFORM private.fac_emettre_facture(a.profile_id, private.fac_mois_courant(), v_c.titulaire);
        PERFORM private.fac_financer_profil(a.profile_id);
      END LOOP;
      -- PAIEMENT-CORRECTIF : seules les dettes figees sur la commande sont soldees (UPDATE ... RETURNING). Si moins que
      -- la dette payee l'est effectivement (deux commandes ouvertes, ou la direction l'a deja reglee), l'ecart est un
      -- TROP-PERCU a rendre : colonne de la commande et journal, jamais perdu ni credite en silence.
      IF v_c.dette_famille_mineur > 0 THEN
        WITH s AS (
          UPDATE public.dettes_famille
             SET reglee_le = pg_catalog.clock_timestamp(), reglee_par = v_c.titulaire,
                 regle_motif = 'payee_en_ligne ' || v_c.reference, reglee_par_commande = v_c.id
           WHERE id = ANY (v_c.dettes_famille_ids) AND reglee_le IS NULL
          RETURNING montant_mineur)
        SELECT coalesce(sum(s.montant_mineur), 0) INTO v_dette_soldee FROM s;
        IF v_dette_soldee < v_c.dette_famille_mineur THEN
          UPDATE public.commandes_recharge
             SET dette_famille_trop_percu_mineur = v_c.dette_famille_mineur - v_dette_soldee
           WHERE id = v_c.id;
          PERFORM public.log_sensitive_access('dette_famille_trop_percu', 'commandes_recharge', v_c.id::text,
            pg_catalog.jsonb_build_object('household_id', v_c.household_id, 'paye_mineur', v_c.dette_famille_mineur,
                                          'solde_mineur', v_dette_soldee,
                                          'trop_percu_mineur', v_c.dette_famille_mineur - v_dette_soldee,
                                          'commande', v_c.reference));
        END IF;
        PERFORM public.log_sensitive_access('dette_famille_reglee', 'commandes_recharge', v_c.id::text,
          pg_catalog.jsonb_build_object('household_id', v_c.household_id, 'montant_mineur', v_dette_soldee,
                                        'commande', v_c.reference));
      END IF;
      UPDATE public.commandes_recharge SET etat = 'completed', termine_le = pg_catalog.clock_timestamp()
       WHERE id = v_c.id;
      -- Parcours 7 : la famille est prevenue, une fois par destinataire. Le
      -- declencheur `courriel_notification` met l'e-mail en file.
      INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
      SELECT d.destinataire, d.foyer, 'paiement_recu',
             pg_catalog.jsonb_build_object('montant_mineur', v_c.total_mineur, 'devise', v_c.devise,
                                           'commande_id', v_c.id),
             '/tuteur/foyer/recharge'
        FROM (
          SELECT dd.destinataire, dd.foyer
            FROM public.commandes_recharge_allocations al
            CROSS JOIN LATERAL private.fac_destinataires_paiement(al.profile_id) dd
           WHERE al.commande_id = v_c.id
          UNION
          SELECT v_c.titulaire, v_c.household_id
        ) d
       WHERE d.destinataire IS NOT NULL;
      PERFORM public.log_sensitive_access('recharge_creditee', 'commandes_recharge', v_c.id::text,
        pg_catalog.jsonb_build_object('total_mineur', v_c.total_mineur, 'devise', v_c.devise,
          'prestataire', 'stripe', 'paiement', p_paiement));
      v_issue := 'credite';
    END IF;
  ELSIF p_type = 'checkout.session.async_payment_failed' THEN
    UPDATE public.commandes_recharge SET etat = 'failed', motif = 'paiement_refuse'
     WHERE id = v_c.id AND etat IN ('awaiting_confirmation', 'preparing');
    v_issue := CASE WHEN FOUND THEN 'echec' ELSE 'etat_' || v_c.etat END;
  ELSIF p_type = 'checkout.session.expired' THEN
    UPDATE public.commandes_recharge SET etat = 'stale', motif = 'session_expiree'
     WHERE id = v_c.id AND etat IN ('awaiting_confirmation', 'preparing');
    v_issue := CASE WHEN FOUND THEN 'perime' ELSE 'etat_' || v_c.etat END;
  ELSE
    v_issue := 'ignore';
  END IF;

  UPDATE public.paiement_webhooks SET issue = v_issue, commande_id = v_c.id
   WHERE prestataire = 'stripe' AND environnement = p_environnement AND evenement_id = p_evenement;
  RETURN v_issue;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 2. Ce que `recharge-payer` lit d'une commande, pour son titulaire
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.recharge_commande_service(p_commande uuid, p_titulaire uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'etat', c.etat,
           'session', c.session_prestataire,
           'recapitulatifId', c.recapitulatif_id,
           'cle', c.cle)
    FROM public.commandes_recharge c
   WHERE c.id = p_commande AND c.titulaire = p_titulaire;
$function$;

REVOKE ALL ON FUNCTION public.recharge_commande_service(uuid, uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.recharge_commande_service(uuid, uuid) FROM anon;
REVOKE ALL ON FUNCTION public.recharge_commande_service(uuid, uuid) FROM authenticated;
GRANT EXECUTE ON FUNCTION public.recharge_commande_service(uuid, uuid) TO service_role;

COMMENT ON FUNCTION public.recharge_commande_service(uuid, uuid) IS
  'H1 : etat, session, recapitulatif et cle d''une commande pour son titulaire ; service_role seul (recharge-payer).';

-- ---------------------------------------------------------------------------
-- 3. Aucune commande sans etat final (FAM-2)
-- ---------------------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES
  ('paiement.commande_delai_minutes', '30'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE INDEX IF NOT EXISTS commandes_recharge_ouvertes_idx
  ON public.commandes_recharge (cree_le)
  WHERE etat IN ('preparing', 'awaiting_confirmation');

CREATE OR REPLACE FUNCTION private.recharge_clore_abandonnees()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_delai integer;
  v_limite timestamptz;
  v_n integer;
BEGIN
  -- Le delai est un reglage de la direction ; une valeur illisible ou hors bornes vaut 30 (jamais moins que la
  -- duree de la page de Stripe : une commande ne se clot pas pendant que sa page de paiement est ouverte).
  BEGIN
    SELECT (c.value #>> '{}')::integer INTO v_delai
      FROM public.app_config c WHERE c.key = 'paiement.commande_delai_minutes';
  EXCEPTION WHEN OTHERS THEN
    v_delai := NULL;
  END;
  IF v_delai IS NULL OR v_delai < 30 OR v_delai > 1440 THEN
    v_delai := 30;
  END IF;
  v_limite := pg_catalog.clock_timestamp() - pg_catalog.make_interval(mins => v_delai);
  -- BAS-1 : rien a faire, rien n'est lu au-dela de l'index partiel.
  IF NOT EXISTS (SELECT 1 FROM public.commandes_recharge c
                  WHERE c.etat IN ('preparing', 'awaiting_confirmation') AND c.cree_le < v_limite) THEN
    RETURN 0;
  END IF;
  UPDATE public.commandes_recharge c
     SET etat = 'stale', motif = 'session_expiree'
   WHERE c.etat IN ('preparing', 'awaiting_confirmation')
     AND c.cree_le < CASE WHEN c.etat = 'preparing' THEN v_limite
                          ELSE v_limite - interval '5 minutes' END;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
END;
$function$;

REVOKE ALL ON FUNCTION private.recharge_clore_abandonnees() FROM PUBLIC;
REVOKE ALL ON FUNCTION private.recharge_clore_abandonnees() FROM anon;
REVOKE ALL ON FUNCTION private.recharge_clore_abandonnees() FROM authenticated;

DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    EXECUTE $cron$SELECT cron.schedule('recharge-commandes-abandonnees', '*/5 * * * *',
      'SELECT private.recharge_clore_abandonnees()')$cron$;
  ELSE
    RAISE NOTICE 'H1 : pg_cron absente, rien n''est planifie';
  END IF;
END;
$planification$;
