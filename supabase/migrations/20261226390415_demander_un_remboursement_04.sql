DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- ---------------------------------------------------------------------------
-- 5. La famille : prevoir, demander, suivre
-- ---------------------------------------------------------------------------
-- Ce que le contrat prevoit pour ce paiement et cet eleve, avant toute demande. La direction lit la meme chose.
CREATE OR REPLACE FUNCTION public.remboursement_prevoir(p_paiement bigint) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  p record;
  v_le timestamptz := pg_catalog.now();
  v_direction boolean := private.fn115c_direction();
  v_r text;
  v_cas jsonb;
  v_dernier jsonb;
  v_raisons jsonb := '[]'::jsonb;
  v_ouverte uuid;
BEGIN
  SELECT * INTO p FROM private.remb_paiement(p_paiement);
  IF p.entry_id IS NULL OR NOT (v_direction OR private.remb_est_payeur(p.household_id, p.profile_id, p.payeur)) THEN
    RAISE EXCEPTION 'paiement introuvable' USING ERRCODE = '42501';
  END IF;
  FOREACH v_r IN ARRAY ARRAY['retractation', 'pas_commence', 'double', 'mauvaise_somme', 'arret', 'autre']
                       || CASE WHEN v_direction THEN ARRAY['academie_arrete'] ELSE ARRAY[]::text[] END LOOP
    v_cas := private.remb_cas(p_paiement, v_r, v_le);
    v_dernier := v_cas;
    v_raisons := v_raisons || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'code', v_r, 'articles', v_cas -> 'article', 'droit', v_cas -> 'droit', 'possible', v_cas -> 'possible',
      'cause', v_cas -> 'cause', 'classe', v_cas -> 'classe', 'finLe', v_cas -> 'fin_le', 'motRequis', v_r = 'autre',
      'seancesSuivies', CASE WHEN v_r = 'retractation' THEN v_cas -> 'detail' -> 'seances_suivies' END,
      -- « autre » n'annonce aucun droit : la famille ne lit aucune somme, la direction lit la somme conseillee.
      'montant', CASE WHEN v_r = 'autre' AND NOT v_direction THEN NULL
                      ELSE private.bf1_montant((v_cas ->> 'montant_mineur')::bigint, p.devise) END)
      || CASE WHEN v_direction AND v_cas ->> 'classe' = 'choisir'
              THEN pg_catalog.jsonb_build_object('issues', private.remb_issues(p_paiement, (v_cas ->> 'montant_mineur')::bigint, p.devise))
              ELSE '{}'::jsonb END);
  END LOOP;
  SELECT d.id INTO v_ouverte FROM public.demandes_remboursement d WHERE d.entry_id = p_paiement AND d.etat = 'ouverte';
  RETURN pg_catalog.jsonb_build_object(
    'paiementId', p.entry_id::text, 'eleveId', p.profile_id,
    'prenom', (SELECT pr.first_name FROM public.profiles pr WHERE pr.id = p.profile_id),
    'payeLe', p.paye_le, 'paye', private.bf1_montant(p.paye, p.devise),
    'dejaRendu', private.bf1_montant(private.fac_rendu_net(p_paiement), p.devise),
    'reste', private.bf1_montant(private.remb_reste(p_paiement), p.devise),
    'moyen', CASE WHEN p.commande_id IS NULL THEN 'autrement' ELSE 'carte' END,
    'enClasse', EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = p.profile_id AND m.left_at IS NULL),
    'dansDelai', v_dernier -> 'dans_delai', 'finDelai', v_dernier -> 'fin_delai',
    'finDuMois', pg_catalog.to_char(private.fac_mois_courant() + interval '1 month' - interval '1 day', 'YYYY-MM-DD'),
    'demande', CASE WHEN v_ouverte IS NOT NULL AND (NOT v_direction OR private.remb_est_payeur(p.household_id, p.profile_id, p.payeur))
                    THEN private.remb_json_famille(v_ouverte)
                    WHEN v_ouverte IS NOT NULL THEN private.remb_json(v_ouverte) END,
    'raisons', v_raisons,
    -- Jamais des raisons : la reponse du contrat (art. 10).
    'jamais', '[{"code": "seance_manquee", "articles": [10]}, {"code": "seance_annulee", "articles": [10]}]'::jsonb);
END;
$f$;
REVOKE ALL ON FUNCTION public.remboursement_prevoir(bigint) FROM public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.remboursement_demander(p_paiement bigint, p_raison text, p_mot text, p_cle uuid) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  p record;
  v_mot text := nullif(pg_catalog.btrim(coalesce(p_mot, '')), '');
  v_raison text := nullif(pg_catalog.btrim(coalesce(p_raison, '')), '');
  v_id uuid;
  v_le timestamptz := pg_catalog.now();
  v_cas jsonb;
BEGIN
  SELECT * INTO p FROM private.remb_paiement(p_paiement);
  IF p.entry_id IS NULL OR NOT private.remb_est_payeur(p.household_id, p.profile_id, p.payeur) THEN
    RAISE EXCEPTION 'paiement introuvable' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR pg_catalog.length(v_mot) > 1000 THEN
    RAISE EXCEPTION 'demande invalide' USING ERRCODE = '22023';
  END IF;
  -- Un double clic, avec la meme cle ou deux cles, ne fait qu'une demande ; ni une demande et un remboursement a la fois.
  PERFORM private.remb_verrouiller(p.household_id, p_paiement, p.commande_id);
  SELECT d.id INTO v_id FROM public.demandes_remboursement d
   WHERE (d.demande_par = auth.uid() AND d.cle = p_cle) OR (d.entry_id = p_paiement AND d.etat = 'ouverte' AND d.origine = 'famille')
   ORDER BY (d.cle = p_cle) DESC LIMIT 1;
  IF v_id IS NOT NULL THEN
    RETURN private.remb_json_famille(v_id);
  END IF;
  v_cas := private.remb_cas(p_paiement, coalesce(v_raison, 'retractation'), v_le);
  IF v_raison IS NULL THEN
    -- Dans les 14 jours, « sans donner de raison » (art. 7).
    IF NOT (v_cas ->> 'dans_delai')::boolean THEN
      RAISE EXCEPTION 'raison_requise' USING ERRCODE = 'RB001';
    END IF;
    v_raison := 'retractation';
  ELSIF v_raison NOT IN ('retractation', 'pas_commence', 'double', 'mauvaise_somme', 'arret', 'autre') THEN
    RAISE EXCEPTION 'raison inconnue' USING ERRCODE = '22023';
  END IF;
  IF NOT (v_cas ->> 'possible')::boolean THEN
    RAISE EXCEPTION 'raison_non_applicable' USING ERRCODE = 'RB002', DETAIL = v_cas ->> 'cause';
  END IF;
  IF v_raison = 'autre' AND v_mot IS NULL THEN
    RAISE EXCEPTION 'mot_requis' USING ERRCODE = 'RB003';
  END IF;
  -- Un depart attendait deja la direction pour ce paiement : la demande de la famille le remplace.
  UPDATE public.demandes_remboursement SET etat = 'retiree' WHERE entry_id = p_paiement AND etat = 'ouverte';
  INSERT INTO public.demandes_remboursement (entry_id, commande_id, profile_id, household_id, origine, raison, mot, devise,
      conseille_mineur, dans_delai, detail, demande_par, demande_le, cle)
  VALUES (p_paiement, p.commande_id, p.profile_id, p.household_id, 'famille', v_raison, v_mot, p.devise,
      (v_cas ->> 'montant_mineur')::bigint, (v_cas ->> 'dans_delai')::boolean, v_cas -> 'detail', auth.uid(), v_le, p_cle)
  RETURNING id INTO v_id;
  PERFORM private.remb_prevenir_direction(v_id);
  PERFORM public.log_sensitive_access('remboursement_demande', 'demandes_remboursement', v_id::text,
    pg_catalog.jsonb_build_object('raison', v_raison, 'conseille_mineur', v_cas -> 'montant_mineur', 'dans_delai', v_cas -> 'dans_delai'));
  RETURN private.remb_json_famille(v_id);
END;
$f$;
REVOKE ALL ON FUNCTION public.remboursement_demander(bigint, text, text, uuid) FROM public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.mes_demandes_remboursement() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF NOT private.bf1_est_titulaire()
     AND NOT coalesce(public.app_role() = 'student' AND public.app_account_valid()
                      AND EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = auth.uid()
                                     AND s.student_type = 'autonomous' AND s.deleted_at IS NULL), false) THEN
    RAISE EXCEPTION 'demandes reservees a la personne qui paie' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((SELECT pg_catalog.jsonb_agg(private.remb_json_famille(x.id) ORDER BY x.demande_le DESC, x.id)
    FROM (SELECT d.id, d.demande_le FROM public.demandes_remboursement d
           CROSS JOIN LATERAL private.remb_paiement(d.entry_id) p
           WHERE private.remb_est_payeur(d.household_id, d.profile_id, p.payeur) AND d.etat <> 'retiree'
             -- Une demande « depart » que la direction n'a pas acceptee ne vient pas de la famille.
             AND (d.origine <> 'depart' OR d.etat = 'acceptee')
             AND d.household_id = coalesce(public.app_household_id(), d.household_id)
           ORDER BY d.demande_le DESC LIMIT 100) x), '[]'::jsonb);
END;
$f$;
REVOKE ALL ON FUNCTION public.mes_demandes_remboursement() FROM public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 6. L'eleve sorti ou parti : rien ne reste a payer
-- ---------------------------------------------------------------------------
-- Ce mois n'est plus facturable : un depart est enregistre avant lui, ou un remboursement accepte a sorti l'eleve, et
-- il n'est pas revenu.
CREATE OR REPLACE FUNCTION private.remb_parti(p_profil uuid, p_mois date) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.eleve_departs d WHERE d.eleve_id = p_profil AND d.annule_le IS NULL
                    AND d.reinscrit_le IS NULL AND d.date_effet < p_mois)
      OR EXISTS (SELECT 1 FROM public.demandes_remboursement d WHERE d.profile_id = p_profil AND d.sorti_le IS NOT NULL
                    AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m
                                     WHERE m.student_id = p_profil AND (m.left_at IS NULL OR m.joined_at > d.sorti_le)));
$f$;
REVOKE ALL ON FUNCTION private.remb_parti(uuid, date) FROM public, anon, authenticated, service_role;

-- Ce que Stripe a rendu de ce paiement pour cet eleve, moins ce qui est revenu ; une contestation n'est pas comptee.
CREATE OR REPLACE FUNCTION private.remb_rendu_stripe(p_commande uuid, p_profil uuid) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest(coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                             WHERE rp.commande_id = p_commande AND rp.profile_id = p_profil AND rp.origine = 'remboursement'), 0)
                  - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                               WHERE x.commande_id = p_commande AND x.profile_id = p_profil), 0), 0)::bigint;
$f$;
REVOKE ALL ON FUNCTION private.remb_rendu_stripe(uuid, uuid) FROM public, anon, authenticated, service_role;

-- L'argent de cette demande est-il parti et inscrit au compte ?
CREATE OR REPLACE FUNCTION private.remb_est_rendu(d public.demandes_remboursement) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT d.etat = 'acceptee' AND (d.refund_entry_id IS NOT NULL OR coalesce((
    SELECT r.etat = 'remboursee'
           OR (r.etat IN ('envoyee', 'echec') AND private.remb_rendu_stripe(d.commande_id, d.profile_id) - d.rendu_avant_mineur >= d.montant_mineur)
      FROM public.remboursements_demandes r WHERE r.id = d.remboursement_id), false));
$f$;
REVOKE ALL ON FUNCTION private.remb_est_rendu(public.demandes_remboursement) FROM public, anon, authenticated, service_role;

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
$charge$; BEGIN IF pg_catalog.md5(t) <> 'f85d8dd7b0576ab5c797f1d3221856e9' THEN RAISE EXCEPTION 'morceau 4 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_prevenir_direction(uuid)') IS NULL THEN
  RAISE EXCEPTION 'morceau 4 : le morceau 3 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_solder(uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 4 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
