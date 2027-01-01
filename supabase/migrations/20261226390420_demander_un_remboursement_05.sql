DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- Le geste de l'academie : une ecriture au journal, egale a la part offerte tant que l'argent est rendu, nulle sinon (la
-- banque a refuse). Rejouable : elle n'ecrit que la difference.
CREATE OR REPLACE FUNCTION private.remb_gestes(p_profil uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
  v_ecart bigint;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_profil::text, 0));
  FOR d IN SELECT x.* FROM public.demandes_remboursement x WHERE x.profile_id = p_profil
              AND (x.geste_mineur > 0 OR EXISTS (SELECT 1 FROM public.wallet_entries w
                                                  WHERE w.reference_type = 'adjustment' AND w.reference_id = x.id))
            ORDER BY x.decide_le LOOP
    v_ecart := CASE WHEN private.remb_est_rendu(d) THEN d.geste_mineur ELSE 0 END
      - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                   WHERE w.reference_type = 'adjustment' AND w.reference_id = d.id), 0);
    IF v_ecart <> 0 THEN
      INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id)
      SELECT e.wallet_id, v_ecart, d.devise, 'adjustment', d.id, p_profil FROM public.wallet_entries e WHERE e.id = d.entry_id;
      IF v_ecart > 0 AND d.commande_id IS NOT NULL THEN
        -- Le compte est de nouveau couvert : une avance d'un autre paiement, retiree juste avant, est de nouveau payee.
        PERFORM private.rch_accorder_mois_rendus(d.commande_id);
      END IF;
    END IF;
  END LOOP;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_gestes(uuid) FROM public, anon, authenticated, service_role;

-- La somme acceptee a ete rendue dans le tableau de bord de Stripe avant notre envoi : la demande est soldee, rien ne
-- repart. Un refus de Stripe parce que tout etait deja rendu se solde de meme.
CREATE OR REPLACE FUNCTION private.remb_solder(p_profil uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $f$
  UPDATE public.remboursements_demandes r
     SET etat = 'remboursee', erreur = NULL, maj_le = pg_catalog.clock_timestamp()
    FROM public.demandes_remboursement d
   WHERE d.profile_id = p_profil AND d.etat = 'acceptee' AND d.remboursement_id = r.id
     AND r.etat IN ('confirmee', 'echec') AND r.stripe_remboursement IS NULL
     AND private.remb_rendu_stripe(d.commande_id, d.profile_id) - d.rendu_avant_mineur >= d.montant_mineur
     AND NOT EXISTS (SELECT 1 FROM public.remboursements_demandes o
                      WHERE o.commande_id = r.commande_id AND o.profile_id = r.profile_id AND o.demande_le > r.demande_le);
$f$;
REVOKE ALL ON FUNCTION private.remb_solder(uuid) FROM public, anon, authenticated, service_role;

-- La banque refuse apres coup, l'argent revient : le geste s'annule avant que le solde ne paie quoi que ce soit. Seulement
-- ce passage : noter un envoi ne doit pas attendre le verrou du compte (l'avis de Stripe peut arriver au meme instant).
CREATE OR REPLACE FUNCTION private.remb_suivre_argent() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  PERFORM private.remb_gestes(NEW.profile_id);
  RETURN NULL;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_suivre_argent() FROM public, anon, authenticated, service_role;

-- Ferme les factures non payees d'un eleve sorti ou parti, et garde les seances suivies quand le reste est rendu.
CREATE OR REPLACE FUNCTION private.remb_clore(p_profil uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
  v_ferme bigint;
  v_garde bigint;
  v_wallet uuid;
  v_entry bigint;
  g record;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_profil::text, 0));
  FOR d IN SELECT x.* FROM public.demandes_remboursement x
            WHERE x.profile_id = p_profil AND x.sorti_le IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m
                               WHERE m.student_id = p_profil AND (m.left_at IS NULL OR m.joined_at > x.sorti_le))
            ORDER BY x.decide_le LOOP
    WITH u AS (
      UPDATE public.factures_mensuelles f
         SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), annulee_par = d.decideur,
             motif_annulation = 'Élève sorti de sa classe : remboursement accepté par la direction.'
       WHERE f.profile_id = p_profil AND f.statut = 'a_financer'
         -- Le mois de la sortie et la suite, et un mois que ce remboursement vient de rouvrir ; une dette d'avant reste due.
         AND (d.raison NOT IN ('autre', 'academie_arrete') OR f.mois >= pg_catalog.date_trunc('month', d.sorti_le)::date
              OR EXISTS (SELECT 1 FROM public.wallet_entries w
                          WHERE w.reference_type = 'adjustment' AND w.reference_id = f.id
                            AND (w.created_at >= d.decide_le OR w.created_at = pg_catalog.now())))
      RETURNING f.mois, f.total_mineur)
    SELECT coalesce(sum(u.total_mineur) FILTER (WHERE u.mois <= private.fac_mois_courant()), 0) INTO v_ferme FROM u;
    -- L'argent est rendu : la part des seances suivies sort du solde, sans facture (la paie ne la lit pas).
    IF d.cloture_le IS NULL AND private.remb_est_rendu(d) THEN
      UPDATE public.demandes_remboursement SET cloture_le = pg_catalog.clock_timestamp() WHERE id = d.id;
      UPDATE public.engagements_prepaiement SET annule_le = pg_catalog.clock_timestamp()
       WHERE commande_id = d.commande_id AND profile_id = p_profil AND annule_le IS NULL;
      v_garde := least(greatest(private.fac_solde_profil(p_profil), 0),
        (SELECT greatest(o.paye - private.fac_rendu_net(d.entry_id), 0) FROM private.remb_paiement(d.entry_id) o),
        CASE WHEN d.raison = 'pas_commence' THEN 0
             -- L'argent d'un mois a venir ne vient pas en deduction du mois commence.
             WHEN d.raison IN ('autre', 'academie_arrete') THEN greatest(v_ferme - greatest(d.montant_mineur - d.a_venir_mineur, 0), 0)
             ELSE coalesce((d.detail ->> 'seances_deduites_mineur')::bigint, 0) END);
      IF v_garde > 0 THEN
        SELECT e.wallet_id INTO v_wallet FROM public.wallet_entries e WHERE e.id = d.entry_id;
        INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id)
        VALUES (v_wallet, v_garde, d.devise, 'debit', d.id, p_profil) RETURNING id INTO v_entry;
        UPDATE public.demandes_remboursement SET garde_entry_id = v_entry WHERE id = d.id;
      END IF;
      -- Un geste deja fait sur ce meme paiement portait sur un mois qui n'existe plus : il ne laisse pas d'argent au compte.
      FOR g IN SELECT x.id, x.geste_mineur FROM public.demandes_remboursement x
                WHERE x.entry_id = d.entry_id AND x.id <> d.id AND x.geste_mineur > 0 AND private.remb_est_rendu(x) LOOP
        UPDATE public.demandes_remboursement
           SET geste_mineur = g.geste_mineur - least(g.geste_mineur, greatest(private.fac_solde_profil(p_profil), 0)) WHERE id = g.id;
        PERFORM private.remb_gestes(p_profil);
      END LOOP;
    END IF;
  END LOOP;
  UPDATE public.factures_mensuelles f
     SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), annulee_par = x.enregistre_par,
         motif_annulation = 'Élève parti : aucun mois après son départ.'
    FROM public.eleve_departs x
   WHERE x.eleve_id = p_profil AND x.annule_le IS NULL AND x.reinscrit_le IS NULL
     -- Un compte corrige un 1er laisse a la direction le mois qui commence ce jour-la ; les suivants se ferment.
     AND (x.nature <> 'correction_compte' OR f.mois > x.date_effet)
     AND f.profile_id = p_profil AND f.statut = 'a_financer' AND f.mois >= x.date_effet;
  PERFORM private.fac_retablir_acces(p_profil, private.fac_aujourdhui());
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_clore(uuid) FROM public, anon, authenticated, service_role;

-- L'eleve est sorti et ce paiement est regle : ses mois d'avance ne redeviennent payes que si la banque renvoie l'argent.
CREATE OR REPLACE FUNCTION private.remb_avance_close(p_engagement uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.engagements_prepaiement e
                   JOIN public.demandes_remboursement d ON d.commande_id = e.commande_id AND d.profile_id = e.profile_id
                  WHERE e.id = p_engagement AND d.cloture_le IS NOT NULL AND private.remb_est_rendu(d));
$f$;
REVOKE ALL ON FUNCTION private.remb_avance_close(uuid) FROM public, anon, authenticated, service_role;

-- Le journal du compte dit un geste de l'academie, et la demande qui l'explique.
CREATE OR REPLACE FUNCTION private.remb_geste_json(p_type text, p_reference uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE WHEN p_type = 'adjustment' AND EXISTS (SELECT 1 FROM public.demandes_remboursement d WHERE d.id = p_reference)
              THEN pg_catalog.jsonb_build_object('geste', true, 'demandeRemboursement', p_reference) ELSE '{}'::jsonb END;
$f$;
REVOKE ALL ON FUNCTION private.remb_geste_json(text, uuid) FROM public, anon, authenticated, service_role;
-- Le debit d'une facture est celui d'un mois, pas d'une seance : l'application sait deja lire « debit_periode ».
CREATE OR REPLACE FUNCTION private.fac_debit_mois_json(p_type text, p_reference uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT pg_catalog.jsonb_build_object('nature', 'debit_periode', 'periode', pg_catalog.to_char(f.mois, 'YYYY-MM-DD'))
                     FROM public.factures_mensuelles f WHERE p_type = 'debit' AND f.id = p_reference), '{}'::jsonb);
$f$;
REVOKE ALL ON FUNCTION private.fac_debit_mois_json(text, uuid) FROM public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 7. La direction decide
-- ---------------------------------------------------------------------------
-- Le plafond de private.fn115c_montant_propose vaut pour un geste sans demande (l'ancienne application). Une demande
-- acceptee va jusqu'a ce qui a ete paye et pas encore rendu, sa raison ecrite.
CREATE OR REPLACE FUNCTION private.remb_calcul(p_propose jsonb, p_commande uuid, p_profil uuid, p_cle uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
BEGIN
  SELECT * INTO d FROM public.demandes_remboursement
   WHERE cle_decision = p_cle AND etat = 'acceptee' AND commande_id = p_commande AND profile_id = p_profil;
  IF d.id IS NULL THEN
    RETURN p_propose || '{"raison": "non_precisee"}'::jsonb;
  END IF;
  RETURN d.detail || pg_catalog.jsonb_build_object('montant_mineur', private.remb_reste(d.entry_id), 'devise', d.devise,
    'conseille_mineur', d.conseille_mineur, 'raison', d.raison, 'demande', d.id);
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_calcul(jsonb, uuid, uuid, uuid) FROM public, anon, authenticated, service_role;

-- Un remboursement decide sans passer par la demande.
CREATE OR REPLACE FUNCTION private.remb_lier() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
BEGIN
  SELECT * INTO d FROM public.demandes_remboursement WHERE cle_decision = NEW.cle;
  IF d.id IS NULL THEN
    SELECT * INTO d FROM public.demandes_remboursement
     WHERE commande_id = NEW.commande_id AND profile_id = NEW.profile_id AND etat = 'ouverte' FOR UPDATE;
    IF d.id IS NOT NULL AND d.origine = 'famille' THEN
      -- La famille attend une reponse a sa raison : elle se donne dans « A valider ».
      RAISE EXCEPTION 'demande_ouverte' USING ERRCODE = 'RB010', DETAIL = d.id::text;
    ELSIF d.id IS NOT NULL THEN
      UPDATE public.demandes_remboursement
         SET etat = 'acceptee', decideur = NEW.demande_par, decide_le = pg_catalog.clock_timestamp(),
             cle_decision = NEW.cle, montant_mineur = NEW.montant_mineur, remboursement_id = NEW.id,
             rendu_avant_mineur = private.remb_rendu_stripe(NEW.commande_id, NEW.profile_id),
             sorti_le = CASE WHEN detail ->> 'regle' = 'delai' THEN pg_catalog.clock_timestamp() END
       WHERE id = d.id;
      RETURN NULL;
    END IF;
    -- Un remboursement refuse par la banque, demande de nouveau : la meme demande le suit.
    SELECT x.* INTO d FROM public.demandes_remboursement x JOIN public.remboursements_demandes r ON r.id = x.remboursement_id
     WHERE x.commande_id = NEW.commande_id AND x.profile_id = NEW.profile_id AND x.etat = 'acceptee' AND r.etat = 'echec'
     ORDER BY x.decide_le DESC LIMIT 1;
  END IF;
  IF d.id IS NOT NULL THEN
    UPDATE public.demandes_remboursement
       SET remboursement_id = NEW.id, montant_mineur = NEW.montant_mineur, geste_mineur = least(geste_mineur, NEW.montant_mineur),
           rendu_avant_mineur = private.remb_rendu_stripe(NEW.commande_id, NEW.profile_id)
     WHERE id = d.id;
  ELSE
    -- Confirme par l'application d'avant : la decision se lit dans « A valider », et un envoi perdu se renvoie de la.
    INSERT INTO public.demandes_remboursement (entry_id, commande_id, profile_id, household_id, origine, raison, devise,
        conseille_mineur, dans_delai, detail, demande_par, cle, etat, decideur, decide_le, cle_decision, montant_mineur,
        remboursement_id, rendu_avant_mineur)
    SELECT p.entry_id, NEW.commande_id, NEW.profile_id, p.household_id, 'direction', 'non_precisee', NEW.devise,
           NEW.montant_propose_mineur, coalesce(NEW.detail ->> 'regle' = 'delai', false), NEW.detail, NEW.demande_par, NEW.cle,
           'acceptee', NEW.demande_par, pg_catalog.clock_timestamp(), NEW.cle, NEW.montant_mineur, NEW.id,
           private.remb_rendu_stripe(NEW.commande_id, NEW.profile_id)
      FROM public.commandes_recharge_allocations a CROSS JOIN LATERAL private.remb_paiement(a.entry_id) p
     WHERE a.commande_id = NEW.commande_id AND a.profile_id = NEW.profile_id;
  END IF;
  RETURN NULL;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_lier() FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> '3f7d97d95dad264f16ab9c2a7a5f3956' THEN RAISE EXCEPTION 'morceau 5 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_est_rendu(public.demandes_remboursement)') IS NULL THEN
  RAISE EXCEPTION 'morceau 5 : le morceau 4 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_lier()') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 5 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
