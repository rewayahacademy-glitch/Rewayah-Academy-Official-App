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
-- (beneficiaire_id) ; la demande de la direction vise le meme couple. La plus
-- recente decide (un echec suivi d'une nouvelle demande dit la nouvelle).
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
  v_le timestamptz;
BEGIN
  SELECT w.* INTO e FROM public.wallet_entries w WHERE w.id = p_entree;
  IF NOT FOUND OR e.reference_type IS DISTINCT FROM 'credit'
     OR e.reference_id IS NULL OR e.beneficiaire_id IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT r.* INTO d FROM public.remboursements_demandes r
   WHERE r.commande_id = e.reference_id AND r.profile_id = e.beneficiaire_id
   ORDER BY r.demande_le DESC, r.id DESC
   LIMIT 1;
  IF d.id IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object(
      'etat', CASE d.etat WHEN 'confirmee' THEN 'demande' WHEN 'echec' THEN 'echec' ELSE 'envoye' END,
      'montant', private.bf1_montant(d.montant_mineur, d.devise),
      'demandeLe', d.demande_le,
      'envoyeLe', CASE WHEN d.etat IN ('envoyee', 'remboursee') THEN d.maj_le END,
      'echecLe', CASE WHEN d.etat = 'echec' THEN d.maj_le END);
  END IF;
  -- Rembourse hors de l'application : seul charge.refunded l'a ecrit.
  SELECT sum(rp.montant_mineur), max(rp.cree_le) INTO v_montant, v_le
    FROM public.remboursements_paiement rp
   WHERE rp.commande_id = e.reference_id AND rp.profile_id = e.beneficiaire_id
     AND rp.origine = 'remboursement';
  IF v_montant IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object(
      'etat', 'envoye',
      'montant', private.bf1_montant(v_montant, e.currency),
      'demandeLe', NULL,
      'envoyeLe', v_le,
      'echecLe', NULL);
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
  'H1-SUITE : l''etat du remboursement d''une entree de paiement (credit), pour la famille : demande (la direction l''a lance), envoye (Stripe l''a accepte, ou charge.refunded), echec ; montant et dates. Null sans remboursement. Privee.';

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
