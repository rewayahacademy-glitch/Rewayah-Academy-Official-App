-- VT-PAIEMENT (2/2, 11/12/2026) : les deux regles d'argent que la garantie change, dans les fonctions existantes.
--
-- 1. private.rch_options : une demande vivante qui a deja sa garantie (en reserve, ou affectee a une classe pas encore
--    commencee) ne se voit plus proposer un second mois : le double paiement est refuse au recapitulatif ET au paiement
--    (recharge_verifier_montants et recharge_payer relisent rch_options via rch_ligne_valide). Un double paiement qui
--    passerait quand meme (deux paiements ouverts avant le premier webhook) devient une garantie « a rembourser »
--    (fichier 1/2). Le reste de la fonction est recopie mot pour mot de 20261204000000_recharge_avance_apres_factures.
--
-- 2. private.fn115c_montant_propose : une garantie jamais consommee (en reserve ou a rembourser, ou affectee a une classe
--    ou l'eleve n'a suivi aucune seance) se rend EN ENTIER, a tout moment (VT-STOCK, 01/12/2026 : « si la classe ne
--    commence pas ou si la famille annule avant le premier cours, remboursement integral »), regle « garantie ».
--    Sans garantie, rien ne change : le reste de la fonction est recopie mot pour mot de 20261204100000_rien_de_gratuit.
--    La direction confirme toujours elle-meme chaque remboursement (FN-115c) ; cette fonction ne fait que proposer.
--
-- MOTS D'EFFACEMENT : 0. Aucune donnee de personne modifiee. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.garanties_demande') IS NULL THEN
    RAISE EXCEPTION 'VT-PAIEMENT : installer d''abord 20261211270000_vt_paiement_garantie';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.rch_options(uuid)'::pg_catalog.regprocedure),
                       'Avant le premier mois reel') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.fn115c_montant_propose(uuid,uuid)'::pg_catalog.regprocedure),
                          'Ce que les paiements plus anciens ont deja couvert') = 0 THEN
    RAISE EXCEPTION 'VT-PAIEMENT : rch_options ou fn115c_montant_propose a change depuis la version recopiee';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.rch_options(p_profil uuid)
RETURNS TABLE (nb_mois integer, formule text, montant bigint, dette bigint, avance bigint,
               mois_debut date, avance_detail jsonb)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_m0 date := private.fac_mois_courant();
  v_etat text := private.rch_etat(p_profil);
  v_d bigint := (private.rch_dette(p_profil) ->> 'totalMineur')::bigint;
  v_debut date;
  v_fin_eng date;
  v_fin_fac date;
  v_a jsonb;
  n integer;
BEGIN
  IF v_d > 0 THEN
    RETURN QUERY SELECT 0, 'libre'::text, v_d, v_d, 0::bigint, NULL::date, NULL::jsonb;
  END IF;
  IF v_etat = 'en_classe' THEN
    -- Les mois payes d'avance commencent le mois suivant, apres tout engagement deja ouvert.
    SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) INTO v_fin_eng
      FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;
    -- Et apres le dernier mois deja facture : une facture emise est dans la dette, jamais payee deux fois.
    SELECT max((x.mois + interval '1 month')::date) INTO v_fin_fac
      FROM public.factures_mensuelles x WHERE x.profile_id = p_profil AND x.statut <> 'annulee';
    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
    FOR n IN 1..12 LOOP
      v_a := private.rch_prix_avance(p_profil, v_debut, n);
      EXIT WHEN v_a IS NULL;
      RETURN QUERY SELECT n, v_a ->> 'formule', v_d + (v_a ->> 'totalMineur')::bigint, v_d,
                          (v_a ->> 'totalMineur')::bigint, v_debut, v_a;
    END LOOP;
  ELSIF v_etat = 'avant_premier_mois' THEN
    -- VT-PAIEMENT : la demande vivante a deja sa garantie (en reserve, ou affectee a une classe pas encore commencee) :
    -- aucun second mois, le double paiement est refuse.
    IF EXISTS (SELECT 1 FROM public.garanties_demande g
                 JOIN public.demandes_horaires_famille d ON d.id = g.demande_id
                WHERE g.profile_id = p_profil AND g.etat IN ('en_reserve', 'affectee')
                  AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')) THEN
      RETURN;
    END IF;
    -- Avant le premier mois reel : un mois seulement, sans engagement (le mois couvert n'est pas connu).
    v_a := private.rch_prix_avance(p_profil, v_m0, 1);
    IF v_a IS NOT NULL THEN
      RETURN QUERY SELECT 1, 'mois'::text, v_d + (v_a ->> 'totalMineur')::bigint, v_d,
                          (v_a ->> 'totalMineur')::bigint, NULL::date, (v_a - 'debut' - 'fin');
    END IF;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION private.fn115c_montant_propose(p_commande uuid, p_profil uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.commandes_recharge;
  v_a public.commandes_recharge_allocations;
  v_p public.politiques_commerciales;
  v_e public.engagements_prepaiement;
  v_paye bigint;
  v_rendu bigint;
  v_en_cours bigint;
  v_reste bigint;
  v_mensuel bigint;
  v_prix_seance bigint := 0;
  v_deduit bigint := 0;
  v_suivies integer := 0;
  v_mois integer := 0;
  v_jours integer;
  v_regle text;
  v_montant bigint := 0;
  v_premier_le date;
  v_anterieur bigint;
BEGIN
  SELECT * INTO v_c FROM public.commandes_recharge WHERE id = p_commande;
  SELECT * INTO v_a FROM public.commandes_recharge_allocations
   WHERE commande_id = p_commande AND profile_id = p_profil;
  IF v_c.id IS NULL OR v_a.commande_id IS NULL OR v_c.etat <> 'completed'
     OR v_a.entry_id IS NULL OR v_c.paiement_prestataire IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('montant_mineur', 0, 'regle', 'non_remboursable');
  END IF;

  v_paye := v_a.montant_mineur;
  SELECT coalesce(sum(w.amount_minor), 0) INTO v_rendu FROM public.wallet_entries w
   WHERE w.refund_of_entry_id = v_a.entry_id AND w.reference_type = 'refund';
  SELECT coalesce(sum(d.montant_mineur), 0) INTO v_en_cours FROM public.remboursements_demandes d
   WHERE d.commande_id = p_commande AND d.profile_id = p_profil
     AND d.etat IN ('confirmee', 'envoyee');
  v_reste := GREATEST(v_paye - v_rendu - v_en_cours, 0);

  -- VT-PAIEMENT : une garantie jamais consommee se rend en entier, a tout moment (VT-STOCK, 01/12/2026).
  IF EXISTS (SELECT 1 FROM public.garanties_demande g
              WHERE g.commande_id = p_commande AND g.profile_id = p_profil
                AND (g.etat IN ('en_reserve', 'a_rembourser')
                     OR (g.etat = 'affectee'
                         AND NOT EXISTS (SELECT 1 FROM public.session_participants sp
                                          WHERE sp.profile_id = p_profil AND sp.role = 'student'
                                            AND sp.deleted_at IS NULL AND sp.entered_at IS NOT NULL)))) THEN
    v_p := private.fac_politique_au((coalesce(v_c.confirme_le, v_c.cree_le))::date);
    RETURN pg_catalog.jsonb_build_object(
      'montant_mineur', v_reste,
      'regle', 'garantie',
      'devise', v_c.devise,
      'paye_mineur', v_paye,
      'deja_rendu_mineur', v_rendu,
      'en_cours_mineur', v_en_cours,
      'seances_suivies', 0,
      'prix_seance_mineur', 0,
      'seances_deduites_mineur', 0,
      'mois_commences', 0,
      'prix_mensuel_mineur', coalesce(private.fac_tarif_profil(p_profil, v_p), 0),
      'jours_depuis_paiement', (pg_catalog.now()::date - (coalesce(v_c.confirme_le, v_c.cree_le))::date),
      'delai_jours', v_p.remboursement_delai_jours,
      'politique', v_p.version);
  END IF;

  v_p := private.fac_politique_au((coalesce(v_c.confirme_le, v_c.cree_le))::date);
  v_mensuel := coalesce(private.fac_tarif_profil(p_profil, v_p), 0);
  v_jours := (pg_catalog.now()::date - (coalesce(v_c.confirme_le, v_c.cree_le))::date);
  -- Le delai legal vaut pour un nouvel inscrit : il court a partir du PREMIER paiement complete du profil, et
  -- couvre tout paiement fait pendant ce delai. Les paiements anterieurs a celui-ci absorbent d'abord les seances
  -- suivies (chaque seance n'est retiree qu'une fois, sur le paiement le plus ancien).
  SELECT min(coalesce(c2.confirme_le, c2.cree_le))::date,
         -- net de ce qui en a deja ete rendu : un paiement rembourse ne couvre plus rien.
         coalesce(sum(a2.montant_mineur - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                                                     WHERE w.refund_of_entry_id = a2.entry_id
                                                       AND w.reference_type = 'refund'), 0)) FILTER (
           WHERE (coalesce(c2.confirme_le, c2.cree_le), c2.id) < (coalesce(v_c.confirme_le, v_c.cree_le), v_c.id)), 0)
    INTO v_premier_le, v_anterieur
    FROM public.commandes_recharge_allocations a2
    JOIN public.commandes_recharge c2 ON c2.id = a2.commande_id
   WHERE a2.profile_id = p_profil AND c2.etat = 'completed';

  IF pg_catalog.now()::date - coalesce(v_premier_le, (coalesce(v_c.confirme_le, v_c.cree_le))::date)
       <= v_p.remboursement_delai_jours THEN
    -- Toutes les seances suivies par le profil (le premier paiement couvre aussi celles d'avant lui), chacune
    -- au prix mensuel du profil (remise de famille comprise) divise par le nombre reel de seances de sa classe
    -- ce mois-la.
    SELECT count(*)::integer,
           coalesce(sum(pg_catalog.round(
             (v_mensuel + coalesce(private.fac_remise_montant(v_p,
                 private.fac_rang_inscription(p_profil, pg_catalog.date_trunc('month', s.started_at)::date),
                 v_mensuel), 0))::numeric
             / GREATEST(coalesce(nullif((SELECT count(*) FROM private.rch_seances_mois(s.groupe_id,
                 pg_catalog.date_trunc('month', s.started_at)::date)), 0), v_p.seances_par_mois, 1), 1))), 0)::bigint
      INTO v_suivies, v_deduit
      FROM (SELECT DISTINCT ON (x.id) x.id, x.started_at, x.groupe_id
              FROM public.session_participants sp
              JOIN public.sessions x ON x.id = sp.session_id
             WHERE sp.profile_id = p_profil AND sp.role = 'student'
               AND sp.deleted_at IS NULL AND sp.entered_at IS NOT NULL
               AND x.deleted_at IS NULL) s;
    v_prix_seance := CASE WHEN v_suivies > 0 THEN v_deduit / v_suivies ELSE 0 END;
    -- Ce que les paiements plus anciens ont deja couvert ne se retire pas une seconde fois.
    v_deduit := GREATEST(v_deduit - v_anterieur, 0);
    v_regle := 'delai';
    v_montant := GREATEST(v_paye - v_deduit - v_rendu - v_en_cours, 0);
  ELSE
    SELECT * INTO v_e FROM public.engagements_prepaiement
     WHERE commande_id = p_commande AND profile_id = p_profil
     ORDER BY cree_le DESC LIMIT 1;
    IF v_e.id IS NOT NULL THEN
      v_mois := LEAST(GREATEST(
        (EXTRACT(YEAR FROM pg_catalog.age(pg_catalog.date_trunc('month', pg_catalog.now())::date, v_e.mois_debut))::integer * 12
         + EXTRACT(MONTH FROM pg_catalog.age(pg_catalog.date_trunc('month', pg_catalog.now())::date, v_e.mois_debut))::integer
         + 1), 0), v_e.nb_mois);
      v_regle := 'prepaiement';
      v_montant := GREATEST(v_e.total_mineur - v_mois * coalesce(v_e.prix_mensuel_mineur, v_mensuel)
                            - v_rendu - v_en_cours, 0);
    ELSE
      v_regle := 'hors_delai';
      v_montant := 0;
    END IF;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'montant_mineur', LEAST(v_montant, v_reste),
    'regle', v_regle,
    'devise', v_c.devise,
    'paye_mineur', v_paye,
    'deja_rendu_mineur', v_rendu,
    'en_cours_mineur', v_en_cours,
    'seances_suivies', v_suivies,
    'prix_seance_mineur', v_prix_seance,
    'seances_deduites_mineur', v_deduit,
    'mois_commences', v_mois,
    'prix_mensuel_mineur', v_mensuel,
    'jours_depuis_paiement', v_jours,
    'delai_jours', v_p.remboursement_delai_jours,
    'politique', v_p.version);
END;
$function$;
