DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- L'eleve quitte ses classes par la fonction existante. L'enseignant lit qu'il a quitte la classe, jamais pourquoi.
CREATE OR REPLACE FUNCTION private.remb_sortir(p_id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
  v_classe uuid;
  v_r jsonb;
BEGIN
  SELECT * INTO d FROM public.demandes_remboursement WHERE id = p_id;
  FOR v_classe IN SELECT m.groupe_id FROM public.groupe_membres m
                   WHERE m.student_id = d.profile_id AND m.left_at IS NULL ORDER BY m.groupe_id LOOP
    v_r := public.retirer_de_classe(d.profile_id, v_classe, 'Sortie de la classe décidée par la direction.',
                                    pg_catalog.md5(p_id::text || v_classe::text)::uuid);
    IF NOT coalesce((v_r ->> 'ok')::boolean, false) THEN
      RAISE EXCEPTION 'sortie_impossible' USING ERRCODE = 'RB011', DETAIL = v_r ->> 'code';
    END IF;
  END LOOP;
  -- Une demande de classe encore ouverte se ferme aussi (art. 4 et 7) : plus rien n'attend cet eleve.
  IF d.raison IN ('retractation', 'pas_commence') THEN
    FOR v_classe IN SELECT x.id FROM public.demandes_horaires_famille x WHERE x.eleve_id = d.profile_id AND x.etat = 'envoyee'
                    UNION ALL
                    SELECT x.id FROM public.matching_requests x
                     WHERE x.subject_profile_id = d.profile_id AND x.kind = 'horaire_insatisfait' AND x.status = 'pending'
                    UNION ALL
                    SELECT x.id FROM public.demandes_creneau_personnalise x
                     WHERE x.eleve_id = d.profile_id AND x.etat = 'en_attente_quota' LOOP
      v_r := public.fermer_demande(v_classe, 'Remboursement accepté : cette demande de classe est fermée.',
                                   pg_catalog.md5(p_id::text || v_classe::text)::uuid);
      IF NOT coalesce((v_r ->> 'ok')::boolean, false) THEN
        RAISE EXCEPTION 'sortie_impossible' USING ERRCODE = 'RB011', DETAIL = v_r ->> 'code';
      END IF;
    END LOOP;
  END IF;
  UPDATE public.demandes_remboursement SET sorti_le = pg_catalog.clock_timestamp(), reste_en_classe = false WHERE id = p_id;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_sortir(uuid) FROM public, anon, authenticated, service_role;

-- Un arret accepte (art. 8) : le depart s'enregistre par la fonction existante, au lendemain du dernier jour paye
-- (« fin_le ») : sa date est le premier jour dehors. Elle previent la famille ; la tournee de ce jour sort l'eleve. Un depart deja enregistre ne se double pas ;
-- prevu apres le dernier mois paye, il est avance, sinon le mois rendu redeviendrait a payer.
CREATE OR REPLACE FUNCTION private.remb_arreter(p_id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
  v_prevu date;
  v_r jsonb;
BEGIN
  -- La fin est deja sur la demande : elle s'est lue avant que l'argent parte (private.remb_accepter).
  SELECT * INTO d FROM public.demandes_remboursement WHERE id = p_id;
  SELECT x.date_effet INTO v_prevu FROM public.eleve_departs x
   WHERE x.eleve_id = d.profile_id AND x.annule_le IS NULL AND x.reinscrit_le IS NULL;
  IF v_prevu <= d.fin_le + 1 THEN
    RETURN;
  END IF;
  IF v_prevu IS NULL AND NOT private.ge_est_officiel(d.profile_id)
     AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = d.profile_id AND m.left_at IS NULL) THEN
    UPDATE public.demandes_remboursement SET fin_le = NULL WHERE id = p_id;
    RETURN;
  END IF;
  -- Un depart ne s'enregistre que 92 jours a l'avance (public.enregistrer_depart). Plus loin, l'argent est rendu quand
  -- meme : la fin reste ecrite sur la demande, et la direction enregistre le depart plus tard.
  IF d.fin_le + 1 > private.jour_academie() + 92 THEN
    RETURN;
  END IF;
  IF v_prevu IS NOT NULL THEN
    v_r := public.annuler_depart(d.profile_id, 'Départ avancé : arrêt demandé par la famille.',
                                 pg_catalog.md5(p_id::text || 'avance')::uuid);
  END IF;
  IF coalesce((v_r ->> 'ok')::boolean, true) THEN
    v_r := public.enregistrer_depart(d.profile_id, d.fin_le + 1, 'depart_famille', 'Arrêt demandé par la famille.',
                                     pg_catalog.md5(p_id::text || 'depart')::uuid);
  END IF;
  PERFORM private.remb_dernier_soir(d.profile_id);
  IF NOT coalesce((v_r ->> 'ok')::boolean, false) THEN
    RAISE EXCEPTION 'sortie_impossible' USING ERRCODE = 'RB011', DETAIL = v_r ->> 'code';
  END IF;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_arreter(uuid) FROM public, anon, authenticated, service_role;

-- Les verrous, toujours dans cet ordre : le foyer, le paiement, la commande.
CREATE OR REPLACE FUNCTION private.remb_verrouiller(p_foyer uuid, p_entry bigint, p_commande uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:foyer:' || p_foyer::text, 0));
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('remboursement:' || p_entry::text, 0));
  PERFORM 1 FROM public.commandes_recharge WHERE id = p_commande FOR UPDATE;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_verrouiller(uuid, bigint, uuid) FROM public, anon, authenticated, service_role;

-- Accepte une demande ouverte : la somme, la classe, l'argent. Tout dans le meme geste, ou rien.
CREATE OR REPLACE FUNCTION private.remb_accepter(p_id uuid, p_montant bigint, p_reste_en_classe boolean, p_motif text,
  p_reference text, p_cle uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
  v_reste bigint;
  v_conseil bigint;
  v_montant bigint;
  v_reference text := nullif(pg_catalog.btrim(coalesce(p_reference, '')), '');
  v_ecrit text := nullif(pg_catalog.btrim(coalesce(p_motif, '')), '');
  v_remb uuid;
  v_entry bigint;
  v_wallet uuid;
  v_a_venir bigint := 0;
  v_fin date;
  v_a_saisir boolean;
BEGIN
  SELECT * INTO d FROM public.demandes_remboursement WHERE id = p_id FOR UPDATE;
  IF private.remb_en_cours(d.entry_id) > 0 THEN
    RAISE EXCEPTION 'remboursement_en_cours' USING ERRCODE = 'RB004';
  END IF;
  v_reste := private.remb_reste(d.entry_id);
  v_conseil := least(d.conseille_mineur, v_reste);
  v_montant := coalesce(p_montant, v_conseil);
  v_a_saisir := d.detail ->> 'regle' = 'a_saisir';
  IF v_a_saisir AND p_montant IS NULL AND v_reste > 0 THEN
    RAISE EXCEPTION 'somme_requise' USING ERRCODE = 'RB014', DETAIL = v_reste::text;
  ELSIF v_montant <= 0 OR v_montant > v_reste THEN
    RAISE EXCEPTION 'somme_trop_haute' USING ERRCODE = 'RB007', DETAIL = v_reste::text;
  ELSIF private.remb_somme_due(d) AND v_montant < v_conseil THEN
    RAISE EXCEPTION 'somme_trop_basse' USING ERRCODE = 'RB006', DETAIL = v_conseil::text;
  ELSIF v_montant > v_conseil AND NOT v_a_saisir AND v_ecrit IS NULL AND (d.origine <> 'direction' OR d.mot IS NULL) THEN
    RAISE EXCEPTION 'motif_obligatoire' USING ERRCODE = 'RV002';
  ELSIF d.raison IN ('autre', 'academie_arrete') AND p_reste_en_classe IS NULL THEN
    RAISE EXCEPTION 'choix_classe_requis' USING ERRCODE = 'RB008';
  ELSIF (private.remb_classe(d.raison) = 'sort' AND p_reste_en_classe) OR (private.remb_classe(d.raison) = 'reste' AND NOT p_reste_en_classe)
     OR (private.remb_classe(d.raison) IN ('fin_du_mois', 'inchangee') AND p_reste_en_classe IS NOT NULL) THEN
    -- La classe suit la raison : un autre choix est une autre raison.
    RAISE EXCEPTION 'choix_classe_impossible' USING ERRCODE = 'RB012';
  ELSIF d.commande_id IS NULL AND v_reference IS NULL THEN
    RAISE EXCEPTION 'reference_requise' USING ERRCODE = 'RB009';
  ELSIF pg_catalog.length(v_ecrit) > 500 OR pg_catalog.length(v_reference) > 200 THEN
    RAISE EXCEPTION 'texte trop long' USING ERRCODE = '22023';
  END IF;

  IF private.remb_classe(d.raison) = 'choisir' THEN
    v_a_venir := private.remb_a_venir(d.entry_id);
  ELSIF d.raison = 'arret' THEN
    v_fin := private.remb_fin_payee(d.entry_id);
  END IF;
  UPDATE public.demandes_remboursement
     SET etat = 'acceptee', decideur = auth.uid(), decide_le = pg_catalog.clock_timestamp(), cle_decision = p_cle,
         montant_mineur = v_montant, motif = v_ecrit, reference = v_reference,
         reste_en_classe = CASE WHEN private.remb_classe(d.raison) = 'reste' THEN true ELSE p_reste_en_classe END,
         rendu_avant_mineur = private.remb_rendu_stripe(d.commande_id, d.profile_id),
         -- L'eleve reste : ce qui avait paye un mois commence est offert ; l'argent d'un mois a venir ne l'est pas.
         geste_mineur = CASE WHEN private.remb_classe(d.raison) = 'choisir' AND p_reste_en_classe
                             THEN greatest(v_montant - v_a_venir, 0) ELSE 0 END,
         a_venir_mineur = least(v_montant, v_a_venir),
         fin_le = v_fin,
         -- Un depart dans les 14 jours : l'eleve est deja sorti, le reste du mois est rendu.
         sorti_le = CASE WHEN d.raison = 'depart' AND d.detail ->> 'regle' = 'delai' THEN pg_catalog.clock_timestamp() END
   WHERE id = d.id;
  IF private.remb_classe(d.raison) = 'sort' OR (private.remb_classe(d.raison) = 'choisir' AND NOT p_reste_en_classe) THEN
    PERFORM private.remb_sortir(d.id);
  END IF;

  IF d.commande_id IS NOT NULL THEN
    v_remb := public.remboursement_confirmer(d.commande_id, d.profile_id, v_montant, p_cle);
    UPDATE public.demandes_remboursement SET remboursement_id = v_remb WHERE id = d.id;
  ELSE
    -- Rendu autrement, hors de l'application : une ecriture au journal, aucun appel a Stripe.
    SELECT e.wallet_id INTO v_wallet FROM public.wallet_entries e WHERE e.id = d.entry_id;
    INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id,
      refund_of_entry_id, confirme_par_prestataire_le)
    VALUES (v_wallet, v_montant, d.devise, 'refund', d.id, d.profile_id, d.entry_id, pg_catalog.clock_timestamp())
    RETURNING id INTO v_entry;
    UPDATE public.demandes_remboursement SET refund_entry_id = v_entry WHERE id = d.id;
    PERFORM private.fac_rouvrir_si_negatif(d.profile_id, 'remboursement');
  END IF;
  IF d.raison = 'arret' THEN
    PERFORM private.remb_arreter(d.id);
  END IF;
  PERFORM private.remb_clore(d.profile_id);
  PERFORM private.remb_prevenir_famille(d.id);
  PERFORM public.log_sensitive_access('remboursement_demande_acceptee', 'demandes_remboursement', d.id::text,
    pg_catalog.jsonb_build_object('raison', d.raison, 'montant_mineur', v_montant, 'conseille_mineur', v_conseil,
      'reste_en_classe', p_reste_en_classe, 'moyen', CASE WHEN d.commande_id IS NULL THEN 'autrement' ELSE 'carte' END));
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_accepter(uuid, bigint, boolean, text, text, uuid) FROM public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.remboursement_demande_decider(p_demande uuid, p_decision text, p_montant bigint,
  p_reste_en_classe boolean, p_motif text, p_reference text, p_cle uuid) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
  v_motif text := nullif(pg_catalog.btrim(coalesce(p_motif, '')), '');
BEGIN
  IF NOT private.fn115c_direction() THEN
    RAISE EXCEPTION 'decision reservee a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR p_decision IS NULL OR p_decision NOT IN ('accepter', 'refuser') THEN
    RAISE EXCEPTION 'decision invalide' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO d FROM public.demandes_remboursement WHERE id = p_demande;
  IF d.id IS NULL THEN
    RAISE EXCEPTION 'demande introuvable' USING ERRCODE = 'P0002';
  END IF;
  PERFORM private.remb_verrouiller(d.household_id, d.entry_id, d.commande_id);
  SELECT * INTO d FROM public.demandes_remboursement WHERE id = p_demande FOR UPDATE;
  IF d.cle_decision = p_cle THEN
    RETURN private.remb_json(d.id);
  END IF;
  -- Celui qui demande ne decide jamais. Une demande de famille n'exige qu'une personne de la direction.
  IF d.demande_par = auth.uid() AND d.origine <> 'direction' THEN
    RAISE EXCEPTION 'demandeur_ne_peut_pas_valider' USING ERRCODE = 'RV001';
  END IF;
  IF d.etat = 'acceptee' AND p_decision = 'accepter' AND d.commande_id IS NOT NULL AND private.remb_etape(d) = 'echec' THEN
    -- La banque a refuse : la meme decision, la meme somme, un nouvel envoi.
    UPDATE public.demandes_remboursement SET cle_decision = p_cle WHERE id = d.id;
    -- Une part a pu etre rendue entre-temps dans le tableau de bord : jamais plus que ce qui reste.
    PERFORM public.remboursement_confirmer(d.commande_id, d.profile_id, least(d.montant_mineur, private.remb_reste(d.entry_id)), p_cle);
    RETURN private.remb_json(d.id);
  END IF;
  IF d.etat <> 'ouverte' THEN
    RAISE EXCEPTION 'deja_decidee' USING ERRCODE = 'RV003';
  END IF;
  IF p_decision = 'refuser' THEN
    IF private.remb_refus_interdit(d) THEN
      RAISE EXCEPTION 'refus_interdit' USING ERRCODE = 'RB005';
    ELSIF v_motif IS NULL THEN
      RAISE EXCEPTION 'motif_obligatoire' USING ERRCODE = 'RV002';
    ELSIF pg_catalog.length(v_motif) > 500 THEN
      RAISE EXCEPTION 'motif trop long' USING ERRCODE = '22023';
    END IF;
    UPDATE public.demandes_remboursement
       SET etat = 'refusee', decideur = auth.uid(), decide_le = pg_catalog.clock_timestamp(), cle_decision = p_cle, motif = v_motif
     WHERE id = d.id;
    PERFORM private.remb_prevenir_famille(d.id);
    PERFORM public.log_sensitive_access('remboursement_demande_refusee', 'demandes_remboursement', d.id::text,
      pg_catalog.jsonb_build_object('raison', d.raison));
  ELSE
    PERFORM private.remb_accepter(d.id, p_montant, p_reste_en_classe, p_motif, p_reference, p_cle);
  END IF;
  RETURN private.remb_json(d.id);
END;
$f$;
REVOKE ALL ON FUNCTION public.remboursement_demande_decider(uuid, text, bigint, boolean, text, text, uuid) FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> '54854806c8149a4825edd6d289322555' THEN RAISE EXCEPTION 'morceau 6 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_lier()') IS NULL THEN
  RAISE EXCEPTION 'morceau 6 : le morceau 5 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('public.remboursement_demande_decider(uuid,text,bigint,boolean,text,text,uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 6 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
