DO $m$ DECLARE t text := $charge$-- PAIEMENT S2a (24/12/2026) : la bonne somme a rendre.
-- Regles : contrat de la famille, art. 4, 7, 8 et 19 ; DECISION-TARIFS (01/11, 02/11, 23/11/2026) ; decision du
-- 24/12/2026 : une seance suivie se retire au prix paye du mois divise par 13.
--
--   1. Ce qui est revenu (refus de la banque, contestation gagnee) redevient remboursable, et un nouveau
--      remboursement s'ecrit.
--   2. Une seance suivie se retire au prix paye de son mois, divise par le reglage seances_par_mois de la politique
--      (13), arrondi pour la famille ; un mois offert ne retire rien. La paie et le prorata ne changent pas.
--   3. Apres le delai, l'argent pas encore utilise et les mois a venir payes se proposent.
--   4. Si Stripe repond avant l'application, le remboursement est reconnu a sa demande, son paiement et son montant.
--
-- Fonctions retouchees par ancre exacte, sur leur derniere definition : une ancre absente ou en double arrete tout.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun.
-- S'installe en morceaux qui se verifient. Rien ne change pour personne avant le dernier : lui seul retouche ce qui sert.
-- Compatible avec la fonction Edge stripe-webhook d'avant ce lot ; la nouvelle s'installe apres.
-- Must-pass : supabase/tests/scenarios_s2a_somme_a_rendre.sql.

-- Une table occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance le meme morceau.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.rch_accorder_mois_rendus(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_mois_rendu(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.rch_argent_libre(uuid)') IS NULL THEN
    RAISE EXCEPTION 'S2a : installer d''abord S1a, S1b et S1c (20261226390000 a 20261226390200)';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Ce qui est revenu n'est plus rendu
-- ---------------------------------------------------------------------------
-- La part d'un paiement rendue puis revenue a l'academie : remboursement refuse par la banque, contestation gagnee.
CREATE OR REPLACE FUNCTION private.fac_rendu_revenu(p_entry bigint) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                                     WHERE x.commande_id = a.commande_id AND x.profile_id = a.profile_id), 0)
                        + coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                                      JOIN public.litiges_paiement l ON l.id = rp.litige_id AND l.statut = 'gagne'
                                     WHERE rp.commande_id = a.commande_id AND rp.profile_id = a.profile_id), 0)
                     FROM public.commandes_recharge_allocations a WHERE a.entry_id = p_entry LIMIT 1), 0)::bigint;
$f$;
REVOKE ALL ON FUNCTION private.fac_rendu_revenu(bigint) FROM public, anon, authenticated, service_role;

-- Ce qui a vraiment ete rendu d'un paiement.
CREATE OR REPLACE FUNCTION private.fac_rendu_net(p_entry bigint) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest(coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                             WHERE w.refund_of_entry_id = p_entry AND w.reference_type = 'refund'), 0)
                  - private.fac_rendu_revenu(p_entry), 0)::bigint;
$f$;
REVOKE ALL ON FUNCTION private.fac_rendu_net(bigint) FROM public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2. Le prix d'une seance suivie
-- ---------------------------------------------------------------------------
-- Le prix paye de ce mois (sa facture, sans le prorata du premier mois ; sinon le prix en vigueur ce mois-la), divise
-- par le reglage de la politique. Le seul endroit qui divise pour un remboursement.
CREATE OR REPLACE FUNCTION private.fac_prix_seance_a_retirer(p_profil uuid, p_mois date, p public.politiques_commerciales)
RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest(coalesce(
      (SELECT sum((l -> 'montant' ->> 'mineur')::bigint)
         FROM public.factures_mensuelles f
        CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(f.lignes) l
        WHERE f.profile_id = p_profil AND f.mois = p_mois AND f.statut <> 'annulee'
          AND l ->> 'nature' <> 'prorata'),
      (private.fac_mensualite(p_profil, p_mois, p, private.fac_rang_inscription(p_profil, p_mois), false) ->> 'total')::bigint,
      0), 0)::bigint / greatest(p.seances_par_mois, 1);
$f$;
REVOKE ALL ON FUNCTION private.fac_prix_seance_a_retirer(uuid, date, public.politiques_commerciales)
  FROM public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3. Apres le delai : l'argent pas encore utilise
-- ---------------------------------------------------------------------------
-- La part des mois a venir qu'un paiement a payes d'avance et qui court encore.
CREATE OR REPLACE FUNCTION private.fac_avance_a_venir(p_commande uuid, p_profil uuid) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce(sum(private.fac_part_engagement(e, m::date)), 0)::bigint
    FROM public.engagements_prepaiement e
   CROSS JOIN LATERAL pg_catalog.generate_series(e.mois_debut::timestamp,
     e.mois_debut + pg_catalog.make_interval(months => e.nb_mois - 1), interval '1 month') m
   WHERE e.commande_id = p_commande AND e.profile_id = p_profil AND e.annule_le IS NULL
     AND m::date > private.fac_mois_courant();
$f$;
REVOKE ALL ON FUNCTION private.fac_avance_a_venir(uuid, uuid) FROM public, anon, authenticated, service_role;

-- Le credit de parrainage qui est peut-etre encore au compte. Il n'est « pas convertible en argent » (offre et tarifs,
-- 18/10/2026). Aucun texte ne dit qui, du credit ou de l'argent verse, paie un mois en premier : on compte ici ce qui peut
-- en rester au plus, et la direction lit les deux nombres. Un mois a venir deja facture n'est pas encore employe.
CREATE OR REPLACE FUNCTION private.fac_credit_parrainage(p_profil uuid) RETURNS bigint
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  e record;
  v_solde bigint := 0;
  v_credit bigint := 0;
BEGIN
  FOR e IN
    SELECT private.bf1_montant_signe(w.reference_type, w.amount_minor) AS signe,
           w.reference_type = 'credit' AND w.reference_id IS NULL
             AND NOT EXISTS (SELECT 1 FROM public.paiements_saisis s WHERE s.entry_id = w.id)
             AND NOT EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a WHERE a.entry_id = w.id)
             AND EXISTS (SELECT 1 FROM public.wallets o
                           JOIN public.parrainages p ON o.household_id IN (p.parrain_household_id, p.filleul_household_id)
                          WHERE o.id = w.wallet_id
                            AND w.confirme_par_prestataire_le BETWEEN p.credite_le - interval '1 minute' AND p.credite_le) AS parrainage
      FROM public.wallet_entries w
     WHERE w.beneficiaire_id = p_profil AND private.bf1_compte(w.reference_type, w.confirme_par_prestataire_le)
       AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                        WHERE f.debit_entry_id = w.id AND f.statut = 'financee' AND f.mois > private.fac_mois_courant())
     ORDER BY w.id
  LOOP
    v_solde := v_solde + e.signe;
    v_credit := least(v_credit + CASE WHEN e.parrainage THEN e.signe ELSE 0 END, greatest(v_solde, 0));
  END LOOP;
  RETURN v_credit;
END;
$f$;
REVOKE ALL ON FUNCTION private.fac_credit_parrainage(uuid) FROM public, anon, authenticated, service_role;

-- L'argent de l'eleve qui ne paie aucun mois commence, rattache a CE paiement : le solde et les mois a venir deja
-- factures, moins ce que doivent les mois commences, moins les mois payes d'avance (ils ont leur propre regle).
-- L'argent sort dans l'ordre ou il est entre : ce qui reste appartient aux derniers paiements.
CREATE OR REPLACE FUNCTION private.fac_argent_inutilise(p_commande uuid, p_profil uuid) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  WITH ici AS (
    SELECT coalesce(c.confirme_le, c.cree_le) AS le FROM public.commandes_recharge c WHERE c.id = p_commande
  ), avance AS (
    -- Les mois a venir payes d'avance dont l'argent est encore au solde.
    SELECT coalesce(sum(private.fac_part_engagement(e, m::date)), 0) AS mineur
      FROM public.engagements_prepaiement e
     CROSS JOIN LATERAL pg_catalog.generate_series(e.mois_debut::timestamp,
       e.mois_debut + pg_catalog.make_interval(months => e.nb_mois - 1), interval '1 month') m
     WHERE e.profile_id = p_profil AND e.annule_le IS NULL
       AND m::date > private.fac_mois_courant()
       AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                        WHERE f.profile_id = p_profil AND f.mois = m::date AND f.statut = 'financee')
  ), a_venir AS (
    -- Les mois a venir deja factures et payes, sans paiement d'avance.
    SELECT coalesce(sum(f.total_mineur), 0) AS mineur
      FROM public.factures_mensuelles f
     WHERE f.profile_id = p_profil AND f.statut = 'financee' AND f.mois > private.fac_mois_courant()
       AND NOT EXISTS (SELECT 1 FROM public.engagements_prepaiement e
                        WHERE e.profile_id = p_profil AND e.annule_le IS NULL
                          AND f.mois >= e.mois_debut
                          AND f.mois < (e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date)
  ), dette AS (
    SELECT coalesce(sum((x -> 'montant' ->> 'mineur')::bigint), 0) AS mineur
      FROM pg_catalog.jsonb_array_elements(private.rch_dette(p_profil) -> 'mois') x
     WHERE (x ->> 'mois')::date <= private.fac_mois_courant()
  ), autres AS (
    SELECT coalesce(sum(greatest(
             CASE WHEN (coalesce(c.confirme_le, c.cree_le), c.id) > (ici.le, p_commande)
                  THEN a.montant_mineur - private.fac_rendu_net(a.entry_id)
                  ELSE coalesce((SELECT sum(d.montant_mineur) FROM public.remboursements_demandes d
                                  WHERE d.commande_id = c.id AND d.profile_id = p_profil
                                    AND d.etat IN ('confirmee', 'envoyee')), 0) END
             - private.fac_avance_a_venir(c.id, p_profil), 0)), 0) AS mineur
      FROM ici, public.commandes_recharge_allocations a
      JOIN public.commandes_recharge c ON c.id = a.commande_id
     WHERE a.profile_id = p_profil AND a.entry_id IS NOT NULL AND c.etat = 'completed' AND c.id <> p_commande
  ), a_la_main AS (
    SELECT coalesce(sum(ps.montant_mineur - private.fac_rendu_net(ps.entry_id)), 0) AS mineur
      FROM ici, public.paiements_saisis ps
     WHERE ps.profile_id = p_profil AND ps.saisi_le > ici.le
  )
  SELECT greatest(private.fac_solde_profil(p_profil) + a_venir.mineur - avance.mineur - dette.mineur
                  - autres.mineur - a_la_main.mineur
                  - private.fac_credit_parrainage(p_profil), 0)::bigint
    FROM avance, a_venir, dette, autres, a_la_main;
$f$;
REVOKE ALL ON FUNCTION private.fac_argent_inutilise(uuid, uuid) FROM public, anon, authenticated, service_role;

-- Une place payee d'avance pour une demande de creneau, et jamais employee : elle se rend en entier (VT-STOCK).
CREATE OR REPLACE FUNCTION private.fac_place_a_rendre(p_commande uuid, p_profil uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.garanties_demande g
              WHERE g.commande_id = p_commande AND g.profile_id = p_profil
                AND (g.etat IN ('en_reserve', 'a_rembourser')
                     OR (g.etat = 'affectee'
                         AND NOT EXISTS (SELECT 1 FROM public.session_participants sp
                                          WHERE sp.profile_id = p_profil AND sp.role = 'student'
                                            AND sp.deleted_at IS NULL AND sp.entered_at IS NOT NULL))));
$f$;
REVOKE ALL ON FUNCTION private.fac_place_a_rendre(uuid, uuid) FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> 'd52d96c9dcf803a85f18d9b1d56239ab' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.fac_place_a_rendre(uuid,uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 1 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
