DO $m$ DECLARE t text := $charge$-- PAIEMENT S2c (25/12/2026) : un remboursement s'ecrit une fois, pour le bon eleve.
-- Regles : contrat de la famille, art. 7 et 8 ; une decision de la direction, un seul remboursement.
--
--   1. Plusieurs enfants dans un paiement : la part de chacun s'ecrit a partir de sa demande, reconnue par l'identifiant
--      du remboursement Stripe, jamais du seul cumul. L'ordre d'arrivee des avis et leur rejeu ne changent rien.
--   2. Une demande n'est « remboursee » que si la somme est ecrite pour cet enfant.
--   3. Une reponse de Stripe perdue n'est pas un refus : la demande garde son ordre, et l'envoi reprend sans second
--      remboursement.
--   4. La banque renvoie l'argent d'une place payee d'avance : la place n'est plus « remboursee ».
--
-- Fonctions retouchees par ancre exacte, sur leur derniere definition : une ancre absente ou en double arrete tout.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun.
-- S'installe en morceaux qui se verifient. Rien ne change pour personne avant le dernier : lui seul retouche ce qui sert.
-- Compatible avec les fonctions Edge d'avant ce lot ; les nouvelles s'installent juste apres.
-- Must-pass : supabase/tests/scenarios_s2c_une_seule_fois.sql.

-- Une table occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance le meme morceau.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.remboursement_eleves_remboursables(boolean)') IS NULL THEN
    RAISE EXCEPTION 'S2c : installer d''abord S2b (20261226390400 a 20261226390435)';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La part d'un enfant
-- ---------------------------------------------------------------------------
-- La somme de cette demande est-elle ecrite pour cet enfant ? Par son lien, ou, pour un avis d'avant ce lot, par une
-- ecriture sans lien faite depuis la demande.
CREATE OR REPLACE FUNCTION private.fac_demande_ecrite(p_demande uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT (SELECT coalesce(sum(rp.montant_mineur), 0) FROM public.remboursements_paiement rp
                            WHERE rp.origine = 'remboursement' AND (rp.demande_id = d.id
                                  OR (rp.demande_id IS NULL AND rp.commande_id = d.commande_id AND rp.profile_id = d.profile_id
                                      AND rp.cree_le >= d.demande_le))) >= d.montant_mineur
                     FROM public.remboursements_demandes d WHERE d.id = p_demande), false);
$f$;
REVOKE ALL ON FUNCTION private.fac_demande_ecrite(uuid) FROM public, anon, authenticated, service_role;

-- Un refus de la banque dont le remboursement est lie a sa demande : il ne reprend que cette ecriture.
CREATE OR REPLACE FUNCTION private.fac_echec_lie(p_demande uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.remboursements_paiement rp WHERE rp.demande_id = p_demande);
$f$;
REVOKE ALL ON FUNCTION private.fac_echec_lie(uuid) FROM public, anon, authenticated, service_role;

-- Ecrit la somme de cette demande, pour son enfant, une seule fois. Rend ce qui vient d'etre ecrit.
CREATE OR REPLACE FUNCTION private.fac_ecrire_demande(p_demande uuid, p_evenement text) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.remboursements_demandes;
  v_ecrit bigint := 0;
BEGIN
  SELECT * INTO d FROM public.remboursements_demandes WHERE id = p_demande FOR UPDATE;
  IF d.id IS NULL OR d.etat = 'remboursee'
     OR EXISTS (SELECT 1 FROM public.remboursements_paiement rp WHERE rp.demande_id = d.id) THEN
    RETURN 0;
  END IF;
  IF NOT private.fac_demande_ecrite(d.id) THEN
    v_ecrit := private.fac_rendre_commande(d.commande_id, d.montant_mineur, 'remboursement', NULL, p_evenement, d.profile_id);
    UPDATE public.remboursements_paiement SET demande_id = d.id
     WHERE commande_id = d.commande_id AND profile_id = d.profile_id AND origine = 'remboursement'
       AND evenement_id = p_evenement AND demande_id IS NULL;
  END IF;
  IF private.fac_demande_ecrite(d.id) THEN
    UPDATE public.remboursements_demandes SET etat = 'remboursee', erreur = NULL, maj_le = pg_catalog.clock_timestamp()
     WHERE id = d.id;
  END IF;
  RETURN v_ecrit;
END;
$f$;
REVOKE ALL ON FUNCTION private.fac_ecrire_demande(uuid, text) FROM public, anon, authenticated, service_role;

-- Les demandes que cet avis concerne. L'avis lu en entier (public.remboursement_charge_stripe) les nomme toutes. Avec
-- la fonction Edge d'avant : l'eleve qu'elle a reconnu, sinon la demande en route dont la somme est celle de l'avis.
CREATE OR REPLACE FUNCTION private.fac_ecrire_vises(p_commande uuid, p_cumul bigint, p_evenement text,
  INOUT p_profil uuid, OUT p_ecrit bigint, OUT p_en_route bigint)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_lu jsonb := nullif(pg_catalog.current_setting('remb.avis_lu', true), '')::jsonb;
  v_id uuid;
  v_deja bigint;
BEGIN
  p_ecrit := 0;
  p_en_route := 0;
  IF v_lu ->> 'evenement' = p_evenement THEN
    FOR v_id IN SELECT x::uuid FROM pg_catalog.jsonb_array_elements_text(v_lu -> 'demandes') x LOOP
      p_ecrit := p_ecrit + private.fac_ecrire_demande(v_id, p_evenement);
    END LOOP;
    p_profil := NULL;
    RETURN;
  END IF;
  IF p_profil IS NOT NULL THEN
    SELECT d.id INTO v_id FROM public.remboursements_demandes d
     WHERE d.commande_id = p_commande AND d.profile_id = p_profil AND d.etat = 'envoyee' AND d.stripe_remboursement IS NOT NULL;
    -- Aucune demande connue pour cet eleve : comme avant ce lot. Deja ecrite : l'avis ne la compte pas deux fois.
    IF v_id IS NULL AND NOT EXISTS (SELECT 1 FROM public.remboursements_demandes d WHERE d.commande_id = p_commande
                                       AND d.profile_id = p_profil AND d.stripe_remboursement IS NOT NULL) THEN
      RETURN;
    END IF;
  ELSE
    SELECT coalesce(sum(rp.montant_mineur), 0) - coalesce((SELECT sum(x.montant_repris_mineur)
             FROM public.remboursements_echecs x WHERE x.commande_id = p_commande), 0) INTO v_deja
      FROM public.remboursements_paiement rp WHERE rp.commande_id = p_commande AND rp.origine = 'remboursement';
    SELECT d.id INTO v_id FROM public.remboursements_demandes d
     WHERE d.commande_id = p_commande AND d.etat = 'envoyee' AND d.montant_mineur = p_cumul - v_deja
     ORDER BY d.demande_le LIMIT 1;
  END IF;
  IF v_id IS NOT NULL THEN
    p_ecrit := private.fac_ecrire_demande(v_id, p_evenement);
  END IF;
  -- Le reste du cumul peut etre l'argent d'un autre enfant, deja en route : il s'ecrira a son avis.
  SELECT coalesce(sum(d.montant_mineur), 0) INTO p_en_route FROM public.remboursements_demandes d
   WHERE d.commande_id = p_commande AND (d.etat = 'envoyee' OR (p_profil IS NOT NULL AND d.etat = 'confirmee'));
  p_profil := NULL;
END;
$f$;
REVOKE ALL ON FUNCTION private.fac_ecrire_vises(uuid, bigint, text, uuid) FROM public, anon, authenticated, service_role;

-- Ce qui reste a rendre de la part de chaque enfant, sans l'argent deja promis par une demande en cours.
CREATE OR REPLACE FUNCTION private.fac_parts_libres(p_commande uuid) RETURNS TABLE (rang integer, profil uuid, libre bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT a.rang::integer, a.profile_id, (a.montant_mineur - private.fac_rendu_net(a.entry_id) - private.remb_en_cours(a.entry_id))::bigint
    FROM public.commandes_recharge_allocations a WHERE a.commande_id = p_commande AND a.entry_id IS NOT NULL;
$f$;
REVOKE ALL ON FUNCTION private.fac_parts_libres(uuid) FROM public, anon, authenticated, service_role;

-- Un remboursement fait hors de l'application, au prorata des enfants. L'argent promis a un enfant par une demande en
-- cours n'est pris qu'en dernier.
CREATE OR REPLACE FUNCTION private.fac_rendre_hors_application(p_commande uuid, p_montant bigint, p_evenement text)
RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  v_total bigint;
  v_dernier integer;
  v_a_rendre bigint;
  v_part bigint;
  v_rendu bigint := 0;
BEGIN
  SELECT sum(x.libre), max(x.rang) INTO v_total, v_dernier FROM private.fac_parts_libres(p_commande) x WHERE x.libre > 0;
  v_a_rendre := least(p_montant, v_total);
  FOR r IN SELECT x.* FROM private.fac_parts_libres(p_commande) x WHERE x.libre > 0 AND v_a_rendre > 0 ORDER BY x.rang LOOP
    v_part := CASE WHEN r.rang = v_dernier THEN least(r.libre, v_a_rendre - v_rendu)
                   ELSE least(r.libre, (v_a_rendre * r.libre) / v_total) END;
    IF v_part > 0 THEN
      v_rendu := v_rendu + private.fac_rendre_commande(p_commande, v_part, 'remboursement', NULL, p_evenement, r.profil);
    END IF;
  END LOOP;
  RETURN v_rendu + private.fac_rendre_commande(p_commande, p_montant - v_rendu, 'remboursement', NULL, p_evenement, NULL);
END;
$f$;
REVOKE ALL ON FUNCTION private.fac_rendre_hors_application(uuid, bigint, text) FROM public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2. L'avis de Stripe, lu en entier
-- ---------------------------------------------------------------------------
-- p_remboursements : tous les remboursements de ce paiement chez Stripe ({id, montant, statut, demande, cause}). Un
-- refus de la banque s'ecrit d'abord ; puis chaque demande de l'application, a son eleve ; puis le reste, fait hors de
-- l'application. Tout ou rien, dans la meme transaction.
CREATE OR REPLACE FUNCTION public.remboursement_charge_stripe(p_evenement text, p_environnement text, p_paiement text,
  p_devise text, p_remboursements jsonb)
RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  x record;
  v_d uuid;
  v_ids jsonb := '[]'::jsonb;
  v_total bigint;
  v_issue text;
BEGIN
  IF p_evenement IS NULL OR pg_catalog.jsonb_typeof(p_remboursements) IS DISTINCT FROM 'array'
     OR pg_catalog.jsonb_array_length(p_remboursements) = 0
     OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(p_remboursements) e
                 WHERE e ->> 'id' IS NULL OR coalesce(e ->> 'montant', '') !~ '^[0-9]{1,15}$') THEN
    RAISE EXCEPTION 'avis illisible' USING ERRCODE = '22023';
  END IF;
  -- Une commande refusee se reserve aussi, avant toute autre, comme le font les autres avis.
  PERFORM 1 FROM public.commandes_recharge WHERE paiement_prestataire = p_paiement AND environnement = p_environnement
     AND etat = 'failed' FOR UPDATE;
  -- Un seul avis a la fois pour ce paiement ; un avis deja traite ne refait rien.
  PERFORM 1 FROM public.commandes_recharge WHERE paiement_prestataire = p_paiement AND environnement = p_environnement
     AND etat = 'completed' AND devise = pg_catalog.upper(coalesce(p_devise, '')) FOR UPDATE;
  IF FOUND AND NOT EXISTS (SELECT 1 FROM public.paiement_webhooks w
                            WHERE w.prestataire = 'stripe' AND w.environnement = p_environnement AND w.evenement_id = p_evenement) THEN
    FOR x IN SELECT e ->> 'id' AS id, (e ->> 'montant')::bigint AS montant, e ->> 'statut' AS statut, e ->> 'cause' AS cause,
                    CASE WHEN e ->> 'demande' ~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN (e ->> 'demande')::uuid END AS demande
               FROM pg_catalog.jsonb_array_elements(p_remboursements) e
              ORDER BY coalesce(e ->> 'statut' IN ('failed', 'canceled'), false) DESC, e ->> 'id' LOOP
      CONTINUE WHEN EXISTS (SELECT 1 FROM public.remboursements_echecs k WHERE k.remboursement_stripe = x.id);
      PERFORM public.remboursement_reconnaitre_stripe(x.id, x.demande, p_paiement, x.montant, p_environnement);
      IF x.statut IN ('failed', 'canceled') THEN
        PERFORM public.remboursement_echec_stripe('avis:' || x.id, 'refund.failed', p_environnement, x.id, p_paiement,
          x.montant, p_devise, x.statut, x.cause);
        CONTINUE;
      END IF;
      SELECT d.id INTO v_d FROM public.remboursements_demandes d WHERE d.stripe_remboursement = x.id;
      IF v_d IS NOT NULL THEN
        v_ids := v_ids || pg_catalog.to_jsonb(v_d);
      END IF;
    END LOOP;
  END IF;
  SELECT coalesce(sum((e ->> 'montant')::bigint), 0) INTO v_total FROM pg_catalog.jsonb_array_elements(p_remboursements) e
   WHERE coalesce(e ->> 'statut' NOT IN ('failed', 'canceled'), true)
     AND NOT EXISTS (SELECT 1 FROM public.remboursements_echecs k WHERE k.remboursement_stripe = e ->> 'id');
  PERFORM pg_catalog.set_config('remb.avis_lu',
    pg_catalog.jsonb_build_object('evenement', p_evenement, 'demandes', v_ids)::text, true);
  v_issue := public.remboursement_evenement_stripe(p_evenement, 'charge.refunded', p_environnement, p_paiement, v_total, p_devise);
  PERFORM pg_catalog.set_config('remb.avis_lu', '', true);
  RETURN v_issue;
END;
$f$;
REVOKE ALL ON FUNCTION public.remboursement_charge_stripe(text, text, text, text, jsonb) FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> '542e6495f397d277be4b9bdfd34c4a9a' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('public.remboursement_charge_stripe(text,text,text,text,jsonb)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 1 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
