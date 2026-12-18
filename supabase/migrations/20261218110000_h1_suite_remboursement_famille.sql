-- H1-SUITE (18/12/2026), R2 : celui qui doit recuperer l'argent voit ou en est
-- son remboursement, sur la ligne de son paiement.
-- Carte des consequences : docs/current/HARMONISATION-2026-12-17/H1-SUITE.md §3.
--
-- UPDATE 0, INSERT 0, DROP 0, DELETE 0, TRUNCATE 0 : lecture seulement.
--
-- Les etats existent deja (remboursements_demandes.etat, FN-115c) : `confirmee`
-- (la direction a lance le remboursement : « demande »), `envoyee` (Stripe l'a
-- accepte : reponse de la fonction remboursement-stripe), `remboursee`
-- (charge.refunded traite), `echec` (Stripe l'a refuse tout de suite). Un
-- remboursement fait hors de l'application (tableau de bord Stripe) n'a pas de
-- demande : seul charge.refunded l'ecrit (remboursements_paiement). Aucun etat
-- « recu par votre banque » : personne ne le sait.
--
-- La famille ne lisait aucun de ces etats. Ce fichier ajoute la cle
-- `remboursement` a la ligne du paiement, SEULEMENT quand un remboursement
-- existe : toute autre ligne sort a l'identique.
--   * private.h1s_remboursement_json(entree) : l'etat, le montant, les dates ;
--   * private.bf1_mouvement_json (une ligne « recharge » des mouvements) :
--     appelants mouvements_profil_foyer, mes_mouvements_eleve (par
--     private.bf1_mouvements_profil) et derniers_mouvements_foyer, tous
--     SECURITY DEFINER ;
--   * public.paiements_foyer (Compte > Paiements du titulaire).

-- ---------------------------------------------------------------------------
-- 0. Preflight (md5 du corps de production relu le 18/12, identique au rejeu
--    sur Postgres nu ; ou deja H1-SUITE au rejeu de ce fichier)
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('private.bf1_mouvement_json(public.wallet_entries)', 'e385abe429250a9044874381c8e75148'),
      ('public.paiements_foyer(bigint)', '51ac60cf3543ffa5b74a57378b63ee55')) AS t(f, m)
  LOOP
    IF pg_catalog.to_regprocedure(v.f) IS NULL THEN
      RAISE EXCEPTION 'H1-SUITE : % absente', v.f;
    END IF;
    v_def := pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v.f));
    IF pg_catalog.md5(v_def) <> v.m AND pg_catalog.strpos(v_def, 'H1-SUITE') = 0 THEN
      RAISE EXCEPTION 'H1-SUITE : % a change (md5 %), relire avant de remplacer',
        v.f, pg_catalog.md5(v_def);
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.remboursements_demandes') IS NULL
     OR pg_catalog.to_regclass('public.remboursements_paiement') IS NULL THEN
    RAISE EXCEPTION 'H1-SUITE : tables des remboursements absentes';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. L'etat du remboursement d'une entree de paiement (credit)
-- ---------------------------------------------------------------------------
-- Une entree « credit » porte la commande (reference_id) et l'eleve
-- (beneficiaire_id) ; les demandes de la direction et les faits de
-- remboursement visent le meme couple. Ordre de verite (l'argent parti n'est
-- jamais cache par un echec) :
--   1. une demande en cours (`confirmee` : « demande » ; `envoyee` :
--      « envoye »), la plus recente ;
--   2. sinon, un fait de remboursement : charge.refunded ecrit
--      (remboursements_paiement, origine 'remboursement'), ou une demande
--      `remboursee` : « envoye » ;
--   3. sinon seulement, une demande en `echec` : « echec ».
-- Les dates : aucune colonne ne garde le passage a `envoyee` (maj_le change a
-- chaque reponse de Stripe, puis a l'arrivee de charge.refunded) ; « envoye »
-- porte donc la date du fait ecrit par charge.refunded
-- (remboursements_paiement.cree_le, qui ne change plus), sinon aucune date.
-- L'echec porte maj_le, pose une fois au passage de `confirmee` a `echec`.
CREATE OR REPLACE FUNCTION private.h1s_remboursement_json(p_entree bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  e public.wallet_entries;
  d public.remboursements_demandes;
  v_montant bigint;
  v_premier timestamptz;
  v_le timestamptz;
BEGIN
  SELECT w.* INTO e FROM public.wallet_entries w WHERE w.id = p_entree;
  IF NOT FOUND OR e.reference_type IS DISTINCT FROM 'credit'
     OR e.reference_id IS NULL OR e.beneficiaire_id IS NULL THEN
    RETURN NULL;
  END IF;

  -- 1. Une demande en cours, la plus recente.
  SELECT r.* INTO d FROM public.remboursements_demandes r
   WHERE r.commande_id = e.reference_id AND r.profile_id = e.beneficiaire_id
     AND r.etat IN ('confirmee', 'envoyee')
   ORDER BY r.demande_le DESC, r.id DESC
   LIMIT 1;
  IF d.id IS NOT NULL THEN
    IF d.etat = 'envoyee' THEN
      -- Le premier fait de remboursement ecrit depuis cette demande.
      SELECT min(rp.cree_le) INTO v_le
        FROM public.remboursements_paiement rp
       WHERE rp.commande_id = e.reference_id AND rp.profile_id = e.beneficiaire_id
         AND rp.origine = 'remboursement' AND rp.cree_le >= d.demande_le;
    END IF;
    RETURN pg_catalog.jsonb_build_object(
      'etat', CASE d.etat WHEN 'confirmee' THEN 'demande' ELSE 'envoye' END,
      'montant', private.bf1_montant(d.montant_mineur, d.devise),
      'demandeLe', d.demande_le,
      'envoyeLe', v_le,
      'echecLe', NULL);
  END IF;

  -- 2. Un fait de remboursement : l'argent est parti.
  SELECT sum(rp.montant_mineur), min(rp.cree_le), max(rp.cree_le) INTO v_montant, v_premier, v_le
    FROM public.remboursements_paiement rp
   WHERE rp.commande_id = e.reference_id AND rp.profile_id = e.beneficiaire_id
     AND rp.origine = 'remboursement';
  SELECT r.* INTO d FROM public.remboursements_demandes r
   WHERE r.commande_id = e.reference_id AND r.profile_id = e.beneficiaire_id
     AND r.etat = 'remboursee'
   ORDER BY r.demande_le DESC, r.id DESC
   LIMIT 1;
  IF v_montant IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object(
      'etat', 'envoye',
      'montant', private.bf1_montant(v_montant, e.currency),
      'demandeLe', CASE WHEN d.demande_le <= v_premier THEN d.demande_le END,
      'envoyeLe', v_le,
      'echecLe', NULL);
  END IF;
  IF d.id IS NOT NULL THEN
    -- Soldee sans trace de charge.refunded lisible ici : l'argent est parti,
    -- sans date stable.
    SELECT sum(r.montant_mineur) INTO v_montant FROM public.remboursements_demandes r
     WHERE r.commande_id = e.reference_id AND r.profile_id = e.beneficiaire_id
       AND r.etat = 'remboursee';
    RETURN pg_catalog.jsonb_build_object(
      'etat', 'envoye',
      'montant', private.bf1_montant(v_montant, d.devise),
      'demandeLe', d.demande_le,
      'envoyeLe', NULL,
      'echecLe', NULL);
  END IF;

  -- 3. Un echec, seulement s'il n'existe rien d'autre.
  SELECT r.* INTO d FROM public.remboursements_demandes r
   WHERE r.commande_id = e.reference_id AND r.profile_id = e.beneficiaire_id
     AND r.etat = 'echec'
   ORDER BY r.demande_le DESC, r.id DESC
   LIMIT 1;
  IF d.id IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object(
      'etat', 'echec',
      'montant', private.bf1_montant(d.montant_mineur, d.devise),
      'demandeLe', d.demande_le,
      'envoyeLe', NULL,
      'echecLe', d.maj_le);
  END IF;
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.h1s_remboursement_json(bigint) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h1s_remboursement_json(bigint) FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.h1s_remboursement_json(bigint) FROM agent_ro';
  END IF;
END;
$agent_ro$;
COMMENT ON FUNCTION private.h1s_remboursement_json(bigint) IS
  'H1-SUITE : l''etat du remboursement d''une entree de paiement (credit), pour la famille : une demande en cours d''abord (demande, envoye), puis un fait de remboursement (envoye), puis seulement un echec ; montant et dates stables (envoye : remboursements_paiement.cree_le, sinon aucune). Null sans remboursement. Privee.';

-- ---------------------------------------------------------------------------
-- 2. La ligne « recharge » des mouvements
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.bf1_mouvement_json(e public.wallet_entries)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'id', e.id::text,
    'date', coalesce(e.confirme_par_prestataire_le, e.created_at),
    'nature', CASE e.reference_type
      WHEN 'credit' THEN 'recharge'
      WHEN 'debit' THEN 'debit'
      WHEN 'refund' THEN 'remboursement'
      WHEN 'payout' THEN 'payout'
      ELSE CASE WHEN e.amount_minor >= 0 THEN 'avoir' ELSE 'correction' END END,
    'montant', private.bf1_montant(private.bf1_montant_signe(e.reference_type, e.amount_minor), e.currency),
    'statut', CASE WHEN private.bf1_compte(e.reference_type, e.confirme_par_prestataire_le)
                   THEN 'enregistre' ELSE 'en_confirmation' END,
    'periode', NULL,
    'recu', NULL)
  -- H1-SUITE : l'etat du remboursement, sur la ligne du paiement seulement
  -- quand il existe (toute autre ligne sort a l'identique).
  || CASE WHEN e.reference_type = 'credit' AND private.h1s_remboursement_json(e.id) IS NOT NULL
          THEN pg_catalog.jsonb_build_object('remboursement', private.h1s_remboursement_json(e.id))
          ELSE '{}'::jsonb END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Compte > Paiements du titulaire
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.paiements_foyer(p_id bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'paiements du foyer reserves au titulaire' USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', x.id::text,
             'montantMineur', abs(x.amount_minor),
             'devise', x.currency,
             'statut', CASE WHEN x.confirme_par_prestataire_le IS NOT NULL
                            THEN 'confirme' ELSE 'en_confirmation' END,
             'date', coalesce(x.confirme_par_prestataire_le, x.created_at),
             'justificatifDisponible', false)
             -- H1-SUITE : l'etat du remboursement, seulement quand il existe.
             || CASE WHEN x.remboursement IS NULL THEN '{}'::jsonb
                     ELSE pg_catalog.jsonb_build_object('remboursement', x.remboursement) END
             ORDER BY x.created_at DESC, x.id DESC), '[]'::jsonb)
      FROM (SELECT e.*, private.h1s_remboursement_json(e.id) AS remboursement
              FROM public.wallet_entries e
              JOIN public.wallets w ON w.id = e.wallet_id AND w.household_id = public.app_household_id()
             WHERE e.reference_type = 'credit' AND (p_id IS NULL OR e.id = p_id)
             ORDER BY e.created_at DESC, e.id DESC
             LIMIT 200) x);
END;
$function$;

-- ---------------------------------------------------------------------------
-- Postflight : droits inchanges
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.paiements_foyer(bigint)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.paiements_foyer(bigint)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H1-SUITE : droits inattendus sur paiements_foyer';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.h1s_remboursement_json(bigint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.h1s_remboursement_json(bigint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.bf1_mouvement_json(public.wallet_entries)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.bf1_mouvement_json(public.wallet_entries)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H1-SUITE : fonction privee ouverte a un role client';
  END IF;
END;
$postflight$;
