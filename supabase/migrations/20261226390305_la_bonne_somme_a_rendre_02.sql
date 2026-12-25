DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- ---------------------------------------------------------------------------
-- 5. Ce qui agit : les fonctions deja en service
-- ---------------------------------------------------------------------------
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
    RAISE EXCEPTION 'PAIEMENT S2 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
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

SELECT pg_temp.remplacer('private.fac_reste_remboursable(uuid)',
$a$a.montant_mineur - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                                               WHERE w.refund_of_entry_id = a.entry_id
                                                 AND w.reference_type = 'refund'), 0) AS reste$a$,
$b$a.montant_mineur - private.fac_rendu_net(a.entry_id) AS reste$b$);

SELECT pg_temp.remplacer('private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)',
$a$    FROM (SELECT a.rang,
                 a.montant_mineur - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                                                WHERE w.refund_of_entry_id = a.entry_id
                                                  AND w.reference_type = 'refund'), 0) AS reste$a$,
$b$    FROM (SELECT a.rang, a.montant_mineur - private.fac_rendu_net(a.entry_id) AS reste$b$);

SELECT pg_temp.remplacer('private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)',
$a$             SELECT a.rang, a.profile_id, a.entry_id,
                    a.montant_mineur - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                                                   WHERE w.refund_of_entry_id = a.entry_id
                                                     AND w.reference_type = 'refund'), 0) AS reste$a$,
$b$             SELECT a.rang, a.profile_id, a.entry_id,
                    a.montant_mineur - private.fac_rendu_net(a.entry_id) AS reste$b$);

-- Le controle de la tresorerie : un remboursement ne depasse jamais ce qui reste du paiement, ce qui est revenu compris.
SELECT pg_temp.remplacer('public.x217_alimenter_wallet_entry()',
$a$(SELECT original.amount_minor - coalesce(sum(refund.amount_minor),0)$a$,
$b$(SELECT original.amount_minor + private.fac_rendu_revenu(NEW.refund_of_entry_id) - coalesce(sum(refund.amount_minor),0)$b$);

-- Stripe donne le cumul, sans les remboursements refuses.
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$     WHERE commande_id = v_c.id AND origine = 'remboursement';
    -- PAIEMENT-SUITE$a$,
$b$     WHERE commande_id = v_c.id AND origine = 'remboursement';
    -- S2a : un remboursement refuse par la banque ne compte plus dans le cumul de Stripe.
    v_deja := v_deja - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                                  WHERE x.commande_id = v_c.id), 0);
    -- PAIEMENT-SUITE$b$);

SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$      PERFORM private.fac_notifier_remboursement(v_c.id, 'remboursement_effectue',
        pg_catalog.jsonb_build_object('montant_mineur', v_rendu));$a$,
$b$      -- S2a : l'avis dit la somme vraiment rendue ; rien de rendu, aucun avis.
      IF v_rendu + v_tp + v_dr > 0 THEN
        PERFORM private.fac_notifier_remboursement(v_c.id, 'remboursement_effectue',
          pg_catalog.jsonb_build_object('montant_mineur', v_rendu + v_tp + v_dr));
      END IF;$b$);

SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$    -- au prix mensuel du profil (remise de famille comprise) divise par le nombre reel de seances de sa classe
    -- ce mois-la.
    SELECT count(*)::integer,
           coalesce(sum(pg_catalog.round(
             (private.ind_tarif_seance(p_profil, v_p, s.groupe_id, s.started_at) + coalesce(private.fac_remise_montant(v_p,
                 private.fac_rang_inscription(p_profil, pg_catalog.date_trunc('month', s.started_at)::date),
                 private.ind_tarif_seance(p_profil, v_p, s.groupe_id, s.started_at)), 0))::numeric
             / GREATEST(coalesce(nullif((SELECT count(*) FROM private.rch_seances_mois(s.groupe_id,
                 pg_catalog.date_trunc('month', s.started_at)::date)), 0), v_p.seances_par_mois, 1), 1))), 0)::bigint$a$,
$b$    -- au prix paye de son mois, divise par le nombre de seances du contrat (S2a, art. 7).
    SELECT count(*)::integer,
           coalesce(sum(private.fac_prix_seance_a_retirer(p_profil,
             pg_catalog.date_trunc('month', s.started_at)::date, v_p)), 0)::bigint$b$);

SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$  SELECT coalesce(sum(w.amount_minor), 0) INTO v_rendu FROM public.wallet_entries w
   WHERE w.refund_of_entry_id = v_a.entry_id AND w.reference_type = 'refund';$a$,
$b$  v_rendu := private.fac_rendu_net(v_a.entry_id);  -- S2a : sans ce qui est revenu$b$);

SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$         coalesce(sum(a2.montant_mineur - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                                                     WHERE w.refund_of_entry_id = a2.entry_id
                                                       AND w.reference_type = 'refund'), 0)) FILTER ($a$,
$b$         coalesce(sum(a2.montant_mineur - private.fac_rendu_net(a2.entry_id)) FILTER ($b$);

-- Un paiement note a la main est un paiement : il ouvre le delai et couvre les seances d'avant.
SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$   WHERE a2.profile_id = p_profil AND c2.etat = 'completed';
$a$,
$b$   WHERE a2.profile_id = p_profil AND c2.etat = 'completed';
  SELECT LEAST(v_premier_le, min(ps.saisi_le)::date),
         v_anterieur + coalesce(sum(ps.montant_mineur - private.fac_rendu_net(ps.entry_id))
           FILTER (WHERE ps.saisi_le < coalesce(v_c.confirme_le, v_c.cree_le)), 0)
    INTO v_premier_le, v_anterieur
    FROM public.paiements_saisis ps WHERE ps.profile_id = p_profil;
$b$);

SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$  v_anterieur bigint;
BEGIN$a$,
$b$  v_anterieur bigint;
  v_inutilise bigint := 0;
BEGIN$b$);

-- Un paiement sans mois d'avance ne se rend en entier que si l'argent au solde est le sien : jamais celui d'un mois
-- commence, ni celui d'un paiement plus recent.
SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$                         AND d.etat IN ('confirmee', 'envoyee')), 0) >= v_reste)
$a$,
$b$                         AND d.etat IN ('confirmee', 'envoyee')), 0) >= v_reste
      AND private.fac_argent_inutilise(p_commande, p_profil) - v_en_cours >= v_reste)  -- S2a
$b$);

-- Un mois d'avance annule ne paie plus rien : son argent, s'il est revenu, est au solde.
SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$     WHERE commande_id = p_commande AND profile_id = p_profil
     ORDER BY cree_le DESC LIMIT 1;$a$,
$b$     WHERE commande_id = p_commande AND profile_id = p_profil AND annule_le IS NULL
     ORDER BY cree_le DESC LIMIT 1;$b$);

SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$      v_regle := 'hors_delai';
      v_montant := 0;
    END IF;$a$,
$b$      v_regle := 'hors_delai';
      v_montant := 0;
    END IF;
    -- S2a : l'argent pas encore utilise se rend aussi apres le delai (02/11/2026, « le reste rendu »).
    v_inutilise := LEAST(GREATEST(private.fac_argent_inutilise(p_commande, p_profil) - v_en_cours, 0), v_reste);
    IF v_inutilise > 0 THEN
      v_regle := 'prepaiement';
      v_montant := v_montant + v_inutilise;
    END IF;$b$);

SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$    'mois_commences', v_mois,$a$,
$b$    'mois_commences', v_mois,
    'inutilise_mineur', v_inutilise, 'credit_parrainage_mineur', private.fac_credit_parrainage(p_profil),$b$);

SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$     OR EXISTS (SELECT 1 FROM public.garanties_demande g
              WHERE g.commande_id = p_commande AND g.profile_id = p_profil
                AND (g.etat IN ('en_reserve', 'a_rembourser')
                     OR (g.etat = 'affectee'
                         AND NOT EXISTS (SELECT 1 FROM public.session_participants sp
                                          WHERE sp.profile_id = p_profil AND sp.role = 'student'
                                            AND sp.deleted_at IS NULL AND sp.entered_at IS NOT NULL)))) THEN$a$,
$b$     OR private.fac_place_a_rendre(p_commande, p_profil) THEN$b$);

-- La raison, pour la phrase de la direction : une place payee d'avance, ou de l'argent qui ne paie aucun mois.
SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$      'regle', 'garantie',$a$,
$b$      'regle', 'garantie',
      'pour_une_demande', private.fac_place_a_rendre(p_commande, p_profil),$b$);

-- Deux paiements du meme eleve ne proposent jamais deux fois le meme argent.
SELECT pg_temp.remplacer('public.remboursement_confirmer(uuid,uuid,bigint,uuid)',
$a$  v_d := private.fn115c_montant_propose(p_commande, p_profil);$a$,
$b$  -- S2a : un seul calcul a la fois pour l'argent de cet eleve.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_profil::text, 0));
  v_d := private.fn115c_montant_propose(p_commande, p_profil);$b$);

-- L'eleve d'un remboursement annonce par Stripe. La demande nommee n'est crue que si la base la connait, sans autre
-- identifiant, pour ce paiement, ce montant et cet environnement ; l'identifiant est alors note, comme l'aurait fait
-- la fonction Edge, meme si l'envoi avait ete note en echec. Sinon NULL : un remboursement fait hors de l'application.
CREATE OR REPLACE FUNCTION public.remboursement_reconnaitre_stripe(p_remboursement text, p_demande uuid,
  p_paiement text, p_montant bigint, p_environnement text)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_profil uuid;
BEGIN
  IF p_remboursement IS NULL OR p_paiement IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT d.profile_id INTO v_profil FROM public.remboursements_demandes d WHERE d.stripe_remboursement = p_remboursement;
  IF v_profil IS NOT NULL OR p_demande IS NULL THEN
    RETURN v_profil;
  END IF;
  UPDATE public.remboursements_demandes d
     SET stripe_remboursement = p_remboursement, erreur = NULL, maj_le = pg_catalog.clock_timestamp(),
         etat = CASE WHEN EXISTS (SELECT 1 FROM public.remboursements_demandes o
                                   WHERE o.commande_id = d.commande_id AND o.profile_id = d.profile_id AND o.id <> d.id
                                     AND o.etat IN ('confirmee', 'envoyee')) THEN d.etat ELSE 'envoyee' END
    FROM public.commandes_recharge c
   WHERE d.id = p_demande AND d.etat IN ('confirmee', 'echec') AND d.stripe_remboursement IS NULL
     AND d.montant_mineur = p_montant
     AND c.id = d.commande_id AND c.paiement_prestataire = p_paiement AND c.environnement = p_environnement
     AND NOT EXISTS (SELECT 1 FROM public.remboursements_demandes o WHERE o.stripe_remboursement = p_remboursement)
  RETURNING d.profile_id INTO v_profil;
  RETURN v_profil;
END;
$f$;

REVOKE ALL ON FUNCTION public.remboursement_reconnaitre_stripe(text, uuid, text, bigint, text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.remboursement_reconnaitre_stripe(text, uuid, text, bigint, text) TO service_role;

DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.fac_credit_parrainage(uuid)', 'private.fac_rendu_revenu(bigint)', 'private.fac_rendu_net(bigint)',
      'private.fac_prix_seance_a_retirer(uuid,date,public.politiques_commerciales)', 'private.fac_avance_a_venir(uuid,uuid)',
      'private.fac_argent_inutilise(uuid,uuid)', 'private.fac_place_a_rendre(uuid,uuid)', 'private.fn115c_montant_propose(uuid,uuid)',
      'public.remboursement_reconnaitre_stripe(text,uuid,text,bigint,text)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'S2a : % executable par un client', v_f;
    END IF;
  END LOOP;
END
$postflight$;
$charge$; BEGIN IF pg_catalog.md5(t) <> 'a7984aec060d506445507102d2d7b61e' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.fac_place_a_rendre(uuid,uuid)') IS NULL THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('public.remboursement_reconnaitre_stripe(text,uuid,text,bigint,text)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
