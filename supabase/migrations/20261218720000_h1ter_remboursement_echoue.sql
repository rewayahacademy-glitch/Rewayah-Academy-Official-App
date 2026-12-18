-- H1-TER (18/12/2026), point 3 : un remboursement que Stripe n'a pas pu faire aboutir.
-- Chaine des consequences : docs/current/HARMONISATION-2026-12-17/H1-TER.md §3.
--
-- Avant ce fichier, rien ne traitait un remboursement refuse APRES son envoi (refund.failed, ou
-- refund.updated / charge.refund.updated passe a failed ou canceled). Stripe rend alors la somme au
-- solde Stripe de l'academie et dit qu'il faut rendre l'argent a la famille autrement. Dans
-- l'application, la demande restait « remboursee », le solde de l'eleve restait debite, la famille lisait
-- « Remboursement envoye a votre banque » (faux) et la direction n'etait pas prevenue.
--
-- Ce fichier :
--   1. public.remboursements_echecs : le fait, sur l'objet (le remboursement Stripe, la cause, la somme
--      revenue sur le solde, la phrase qui-quoi-depuis-quand), une ligne par eleve concerne ; lecture
--      direction et comptable seulement ;
--   2. public.remboursement_echec_stripe(...) (service_role, appele par la fonction Edge stripe-webhook) :
--      idempotent par evenement (paiement_webhooks) et par remboursement Stripe. Si la demande de la
--      direction existe, elle passe a `echec` (cause dans `erreur`, « stripe:<cause> ») ; si le
--      remboursement avait deja ete ecrit (demande `remboursee`, ou remboursement fait hors de
--      l'application), la somme revient sur le solde de l'eleve selon la regle de tresorerie existante,
--      celle de la contestation gagnee (remboursement_evenement_stripe, charge.dispute.closed « won ») :
--      un credit confirme par part (wallet_entries, encaissement en tresorerie par
--      x217_alimenter_wallet_entry), puis private.fac_financer_profil. Aucun montant ecrit a la main ;
--   3. la direction est prevenue avec la cause : la notification `remboursement_echec` existante (« A
--      faire ») porte desormais `cause`, `montant_mineur` et `devise` (remplacement ANCRE de
--      private.push1_depuis_remboursement) ; sans demande (remboursement fait depuis Stripe), la meme
--      notification part de la fonction ;
--   4. la famille lit l'echec sur la ligne de son paiement : private.h1s_remboursement_json ne dit plus
--      « envoye » pour la part revenue, et dit l'echec annonce par Stripe (remplacements ANCRES) ; la
--      ligne du retour de la somme se lit « Avoir » (private.bf1_mouvement_json) et n'est pas un paiement
--      dans Compte > Paiements (public.paiements_foyer).
--
-- Limites dites (H1-TER.md) : un remboursement echoue impute sur un trop-percu ou une dette de famille
-- (PAIEMENT-SUITE) n'est pas repris ici (la direction le voit avec sa cause) ; si Stripe retire un
-- remboursement echoue de son cumul (`amount_refunded`), un remboursement suivant sur le meme paiement
-- serait compte trop court par remboursement_evenement_stripe : non prouve, aucun cas en production.
--
-- Rien n'est ecrit a l'installation (0 remboursement en production le 18/12). UPDATE 0, INSERT 0,
-- aucun effacement (ni objet, ni ligne).
--
-- Empreintes relues en production le 18/12/2026 (lecture seule), identiques sur une base rejouee :
--   md5(prosrc) private.h1s_remboursement_json       = 872e4b35b0dfdf140328dc9e1e0c99d1
--   md5(prosrc) private.bf1_mouvement_json           = 39402c6b79eb3994f578b9835363d997
--   md5(prosrc) public.paiements_foyer               = f23c81bdaeae1c5f7178a25499c3073c
--   md5(prosrc) private.push1_depuis_remboursement   = 6a9301512abca507aec505ff712749e7
--
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable. Must-pass : supabase/tests/scenarios_h1ter_facturation.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
  v_f text;
  v_attendu text;
BEGIN
  IF pg_catalog.to_regclass('public.remboursements_demandes') IS NULL
     OR pg_catalog.to_regclass('public.remboursements_paiement') IS NULL
     OR pg_catalog.to_regclass('public.paiement_webhooks') IS NULL
     OR pg_catalog.to_regprocedure('private.notifier_direction(text,jsonb,text,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_portefeuille(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_financer_profil(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.bf1_montant(bigint,text)') IS NULL THEN
    RAISE EXCEPTION 'H1-TER : remboursements (FN-115b/c, PUSH-1, H1-SUITE) absents';
  END IF;
  FOR v_f, v_attendu IN
    SELECT x.f, x.md5 FROM (VALUES
      ('private.h1s_remboursement_json(bigint)', '872e4b35b0dfdf140328dc9e1e0c99d1'),
      ('private.bf1_mouvement_json(public.wallet_entries)', '39402c6b79eb3994f578b9835363d997'),
      ('public.paiements_foyer(bigint)', 'f23c81bdaeae1c5f7178a25499c3073c'),
      ('private.push1_depuis_remboursement()', '6a9301512abca507aec505ff712749e7')) AS x(f, md5)
  LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'H1-TER') > 0 THEN
      CONTINUE;  -- deja retouchee (rejeu)
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = v_f::pg_catalog.regprocedure;
    IF v_md5 IS DISTINCT FROM v_attendu THEN
      RAISE EXCEPTION 'H1-TER : % a change (md5 %), migration a revoir', v_f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_f pg_catalog.regprocedure, p_avant text, p_apres text, p_n integer)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_apres) > 0 THEN
    RETURN;  -- deja remplace (rejeu)
  END IF;
  v_n := (pg_catalog.length(v_def)
          - pg_catalog.length(pg_catalog.replace(v_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION '% : passage trouve % fois au lieu de %, migration a revoir : %',
      p_f, v_n, p_n, pg_catalog.left(p_avant, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_avant, p_apres);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 1. Le fait, sur l'objet
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.remboursements_echecs (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  remboursement_stripe text NOT NULL CHECK (pg_catalog.length(remboursement_stripe) BETWEEN 1 AND 255),
  environnement text NOT NULL CHECK (environnement IN ('test', 'live')),
  commande_id uuid NOT NULL REFERENCES public.commandes_recharge(id),
  demande_id uuid REFERENCES public.remboursements_demandes(id),
  profile_id uuid REFERENCES public.profiles(id),
  montant_mineur bigint NOT NULL CHECK (montant_mineur >= 0),
  devise text NOT NULL CHECK (devise ~ '^[A-Z]{3}$'),
  statut_stripe text NOT NULL CHECK (statut_stripe IN ('failed', 'canceled')),
  cause text NOT NULL CHECK (pg_catalog.length(cause) BETWEEN 1 AND 80),
  montant_repris_mineur bigint NOT NULL DEFAULT 0 CHECK (montant_repris_mineur >= 0),
  entry_id bigint UNIQUE REFERENCES public.wallet_entries(id),
  phrase text NOT NULL CHECK (pg_catalog.length(phrase) BETWEEN 1 AND 400),
  evenement_id text NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CHECK ((entry_id IS NULL) = (montant_repris_mineur = 0)),
  CHECK (montant_repris_mineur = 0 OR profile_id IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS remboursements_echecs_stripe ON public.remboursements_echecs (remboursement_stripe);
CREATE INDEX IF NOT EXISTS remboursements_echecs_commande ON public.remboursements_echecs (commande_id, profile_id);
ALTER TABLE public.remboursements_echecs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.remboursements_echecs FROM PUBLIC, anon, authenticated;
DO $politique$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_policies
                  WHERE schemaname = 'public' AND tablename = 'remboursements_echecs'
                    AND policyname = 'remboursements_echecs_direction_lecture') THEN
    CREATE POLICY remboursements_echecs_direction_lecture ON public.remboursements_echecs
      FOR SELECT TO authenticated
      USING (coalesce((SELECT public.app_role()) IN ('admin', 'accountant')
                      AND (SELECT public.app_account_valid()), false));
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON public.remboursements_echecs FROM agent_ro';
  END IF;
END
$politique$;
GRANT SELECT ON public.remboursements_echecs TO authenticated;
COMMENT ON TABLE public.remboursements_echecs IS
  'H1-TER : remboursement que Stripe n''a pas fait aboutir (refund.failed ou statut failed/canceled), une ligne par eleve concerne : cause, somme revenue sur le solde (entry_id, credit confirme), phrase. Ecrite par remboursement_echec_stripe seulement.';

-- ---------------------------------------------------------------------------
-- 2. L'evenement de Stripe
-- ---------------------------------------------------------------------------
-- p_montant : le montant du remboursement (refund.amount) ; p_statut : refund.status ; p_cause :
-- refund.failure_reason (nul si Stripe n'en donne pas). Rend l'issue, ecrite dans paiement_webhooks :
-- doublon, ignore, commande_inconnue, environnement_different, devise_differente, echec_deja_traite,
-- echec_note (rien n'avait quitte le solde), echec_repris (la somme est revenue sur le solde).
CREATE OR REPLACE FUNCTION public.remboursement_echec_stripe(
  p_evenement text, p_type text, p_environnement text, p_remboursement text, p_paiement text,
  p_montant bigint, p_devise text, p_statut text, p_cause text)
RETURNS text
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.commandes_recharge;
  d public.remboursements_demandes;
  v_issue text;
  v_cause text;
  v_jour text := pg_catalog.to_char(private.fac_aujourdhui(), 'DD/MM/YYYY');
  v_montant bigint;
  v_reste bigint;
  v_part bigint;
  v_net bigint;
  v_w public.wallets;
  v_entry bigint;
  v_repris bigint := 0;
  v_premier bigint;
  r record;
BEGIN
  IF p_evenement IS NULL OR p_environnement IS NULL OR p_environnement NOT IN ('test', 'live') THEN
    RAISE EXCEPTION 'evenement invalide' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.paiement_webhooks (prestataire, environnement, evenement_id, type, issue)
  VALUES ('stripe', p_environnement, p_evenement, coalesce(p_type, '?'), 'en_cours')
  ON CONFLICT DO NOTHING;
  IF NOT FOUND THEN
    RETURN 'doublon';
  END IF;
  v_cause := pg_catalog.left(coalesce(nullif(pg_catalog.btrim(p_cause), ''),
                                      CASE WHEN p_statut = 'canceled' THEN 'canceled' ELSE 'unknown' END), 80);

  IF p_remboursement IS NULL OR coalesce(p_statut, '') NOT IN ('failed', 'canceled') THEN
    v_issue := 'ignore';
  ELSE
    PERFORM pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('remboursement_echec:' || p_remboursement, 0));
    SELECT * INTO v_c FROM public.commandes_recharge
     WHERE paiement_prestataire = p_paiement AND p_paiement IS NOT NULL FOR UPDATE;
    IF EXISTS (SELECT 1 FROM public.remboursements_echecs WHERE remboursement_stripe = p_remboursement) THEN
      v_issue := 'echec_deja_traite';
    ELSIF v_c.id IS NULL THEN
      v_issue := 'commande_inconnue';
    ELSIF v_c.environnement IS DISTINCT FROM p_environnement THEN
      v_issue := 'environnement_different';
    ELSIF pg_catalog.upper(coalesce(p_devise, '')) <> v_c.devise THEN
      v_issue := 'devise_differente';
    ELSE
      v_w := private.fac_portefeuille(v_c.household_id, v_c.devise);
      SELECT * INTO d FROM public.remboursements_demandes
       WHERE stripe_remboursement = p_remboursement AND commande_id = v_c.id FOR UPDATE;
      v_montant := coalesce(p_montant, d.montant_mineur, 0);

      IF d.id IS NOT NULL THEN
        -- Un remboursement decide dans l'application : un seul eleve. La somme n'avait quitte son solde
        -- que si charge.refunded l'avait ecrite (demande soldee, `remboursee`).
        v_net := coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                            WHERE rp.commande_id = v_c.id AND rp.profile_id = d.profile_id
                              AND rp.origine = 'remboursement'), 0)
               - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                            WHERE x.commande_id = v_c.id AND x.profile_id = d.profile_id), 0);
        v_part := CASE WHEN d.etat = 'remboursee' THEN GREATEST(LEAST(v_montant, v_net), 0) ELSE 0 END;
        v_entry := NULL;
        IF v_part > 0 THEN
          INSERT INTO public.wallet_entries
            (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id,
             confirme_par_prestataire_le)
          VALUES (v_w.id, v_part, v_c.devise, 'credit', v_c.id, d.profile_id, pg_catalog.clock_timestamp())
          RETURNING id INTO v_entry;
        END IF;
        INSERT INTO public.remboursements_echecs
          (remboursement_stripe, environnement, commande_id, demande_id, profile_id, montant_mineur, devise,
           statut_stripe, cause, montant_repris_mineur, entry_id, phrase, evenement_id)
        VALUES (p_remboursement, p_environnement, v_c.id, d.id, d.profile_id, v_montant, v_c.devise,
                p_statut, v_cause, v_part, v_entry,
                pg_catalog.format('Remboursement de %s %s refusé par Stripe le %s (cause : %s). %s',
                  pg_catalog.to_char(v_montant / 100.0, 'FM999999990.00'), v_c.devise, v_jour, v_cause,
                  CASE WHEN v_part > 0 THEN 'La somme est revenue sur le solde de l''élève ; la direction la rend autrement.'
                       ELSE 'La somme n''avait pas quitté le solde de l''élève ; la direction la rend autrement.' END),
                p_evenement);
        v_repris := v_part;
        -- La demande dit l'echec ; la notification « A faire » de la direction part de son declencheur
        -- (push1_depuis_remboursement), avec la cause.
        UPDATE public.remboursements_demandes
           SET etat = 'echec', erreur = 'stripe:' || v_cause, maj_le = pg_catalog.clock_timestamp()
         WHERE id = d.id AND etat IN ('confirmee', 'envoyee', 'remboursee');
        IF v_part > 0 THEN
          PERFORM private.fac_financer_profil(d.profile_id);
        END IF;
      ELSE
        -- Un remboursement fait depuis Stripe (sans demande) : il avait ete ecrit au prorata par
        -- charge.refunded ; la somme revient aux eleves dont la part ecrite est la plus recente.
        v_reste := GREATEST(LEAST(v_montant,
                     coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                                WHERE rp.commande_id = v_c.id AND rp.origine = 'remboursement'), 0)
                     - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                                  WHERE x.commande_id = v_c.id), 0)), 0);
        FOR r IN SELECT rp.profile_id, sum(rp.montant_mineur) AS ecrit, max(rp.id) AS dernier
                   FROM public.remboursements_paiement rp
                  WHERE rp.commande_id = v_c.id AND rp.origine = 'remboursement'
                  GROUP BY rp.profile_id
                  ORDER BY max(rp.id) DESC LOOP
          EXIT WHEN v_reste <= 0;
          v_net := r.ecrit - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                                        WHERE x.commande_id = v_c.id AND x.profile_id = r.profile_id), 0);
          v_part := LEAST(v_reste, GREATEST(v_net, 0));
          CONTINUE WHEN v_part <= 0;
          INSERT INTO public.wallet_entries
            (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id,
             confirme_par_prestataire_le)
          VALUES (v_w.id, v_part, v_c.devise, 'credit', v_c.id, r.profile_id, pg_catalog.clock_timestamp())
          RETURNING id INTO v_entry;
          INSERT INTO public.remboursements_echecs
            (remboursement_stripe, environnement, commande_id, profile_id, montant_mineur, devise,
             statut_stripe, cause, montant_repris_mineur, entry_id, phrase, evenement_id)
          VALUES (p_remboursement, p_environnement, v_c.id, r.profile_id, v_part, v_c.devise,
                  p_statut, v_cause, v_part, v_entry,
                  pg_catalog.format('Remboursement de %s %s refusé par Stripe le %s (cause : %s). La somme est revenue sur le solde de l''élève ; la direction la rend autrement.',
                    pg_catalog.to_char(v_part / 100.0, 'FM999999990.00'), v_c.devise, v_jour, v_cause),
                  p_evenement);
          PERFORM private.fac_financer_profil(r.profile_id);
          v_reste := v_reste - v_part;
          v_repris := v_repris + v_part;
        END LOOP;
        IF v_repris = 0 THEN
          INSERT INTO public.remboursements_echecs
            (remboursement_stripe, environnement, commande_id, montant_mineur, devise,
             statut_stripe, cause, phrase, evenement_id)
          VALUES (p_remboursement, p_environnement, v_c.id, v_montant, v_c.devise, p_statut, v_cause,
                  pg_catalog.format('Remboursement de %s %s refusé par Stripe le %s (cause : %s). Aucune somme n''avait été retirée d''un solde ; la direction la rend autrement.',
                    pg_catalog.to_char(v_montant / 100.0, 'FM999999990.00'), v_c.devise, v_jour, v_cause),
                  p_evenement);
        END IF;
        SELECT min(x.id) INTO v_premier FROM public.remboursements_echecs x
         WHERE x.remboursement_stripe = p_remboursement;
        PERFORM private.notifier_direction('remboursement_echec',
          pg_catalog.jsonb_build_object('commande_id', v_c.id, 'cause', v_cause,
            'montant_mineur', v_montant, 'devise', v_c.devise),
          '/admin/finance', '/comptable/tresorerie/paiements-familles', 'echec:' || v_premier::text);
      END IF;
      PERFORM public.log_sensitive_access('remboursement_echoue', 'commandes_recharge', v_c.id::text,
        pg_catalog.jsonb_build_object('remboursement', p_remboursement, 'statut', p_statut,
          'cause', v_cause, 'montant_mineur', v_montant, 'repris_mineur', v_repris,
          'demande', d.id, 'evenement', p_evenement));
      v_issue := CASE WHEN v_repris > 0 THEN 'echec_repris' ELSE 'echec_note' END;
    END IF;
  END IF;

  UPDATE public.paiement_webhooks SET issue = v_issue, commande_id = v_c.id
   WHERE prestataire = 'stripe' AND environnement = p_environnement AND evenement_id = p_evenement;
  RETURN v_issue;
END;
$function$;
ALTER FUNCTION public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)
  TO service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text) FROM agent_ro';
  END IF;
END
$agent_ro$;
COMMENT ON FUNCTION public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text) IS
  'H1-TER : remboursement Stripe refuse apres son envoi (refund.failed, refund.updated ou charge.refund.updated en failed/canceled). Idempotent par evenement et par remboursement. Demande en echec (cause), somme rendue au solde si elle en etait sortie (credit confirme puis fac_financer_profil, regle de la contestation gagnee), direction prevenue avec la cause. service_role seulement.';

-- ---------------------------------------------------------------------------
-- 3. La direction est prevenue avec la cause (remplacement ancre, 1 passage)
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.push1_depuis_remboursement()'::pg_catalog.regprocedure,
$a$      PERFORM private.notifier_direction('remboursement_echec',
        pg_catalog.jsonb_build_object('remboursement_id', NEW.id, 'commande_id', NEW.commande_id),$a$,
$b$      PERFORM private.notifier_direction('remboursement_echec',
        -- H1-TER (18/12/2026) : la somme et, pour un refus annonce par Stripe apres l'envoi, sa cause.
        pg_catalog.jsonb_build_object('remboursement_id', NEW.id, 'commande_id', NEW.commande_id,
          'montant_mineur', NEW.montant_mineur, 'devise', NEW.devise)
        || CASE WHEN NEW.erreur LIKE 'stripe:%'
                THEN pg_catalog.jsonb_build_object('cause', pg_catalog.substr(NEW.erreur, 8))
                ELSE '{}'::jsonb END,$b$,
1);

-- ---------------------------------------------------------------------------
-- 4. La famille : l'etat du remboursement sur la ligne du paiement (3 remplacements ancres)
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.h1s_remboursement_json(bigint)'::pg_catalog.regprocedure,
$a$     OR e.reference_id IS NULL OR e.beneficiaire_id IS NULL THEN
    RETURN NULL;
  END IF;$a$,
$b$     OR e.reference_id IS NULL OR e.beneficiaire_id IS NULL THEN
    RETURN NULL;
  END IF;
  -- H1-TER : le retour d'un remboursement echoue sur le solde n'est pas un paiement ; il ne porte aucun suivi.
  IF EXISTS (SELECT 1 FROM public.remboursements_echecs x WHERE x.entry_id = e.id) THEN
    RETURN NULL;
  END IF;$b$,
1);

SELECT pg_temp.remplacer('private.h1s_remboursement_json(bigint)'::pg_catalog.regprocedure,
$a$   WHERE rp.commande_id = e.reference_id AND rp.profile_id = e.beneficiaire_id
     AND rp.origine = 'remboursement';
  SELECT r.* INTO d FROM public.remboursements_demandes r$a$,
$b$   WHERE rp.commande_id = e.reference_id AND rp.profile_id = e.beneficiaire_id
     AND rp.origine = 'remboursement';
  -- H1-TER : la part revenue sur le solde apres un refus de Stripe n'est pas partie.
  v_montant := v_montant - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                                      WHERE x.commande_id = e.reference_id AND x.profile_id = e.beneficiaire_id), 0);
  IF v_montant <= 0 THEN
    v_montant := NULL;
  END IF;
  SELECT r.* INTO d FROM public.remboursements_demandes r$b$,
1);

SELECT pg_temp.remplacer('private.h1s_remboursement_json(bigint)'::pg_catalog.regprocedure,
$a$  -- 3. Un echec, seulement s'il n'existe rien d'autre.$a$,
$b$  -- 3. Un echec, seulement s'il n'existe rien d'autre.
  -- H1-TER : d'abord un refus annonce par Stripe apres l'envoi (le jour de cet avis).
  SELECT sum(x.montant_mineur), max(x.cree_le), min(dd.demande_le) INTO v_montant, v_le, v_premier
    FROM public.remboursements_echecs x
    LEFT JOIN public.remboursements_demandes dd ON dd.id = x.demande_id
   WHERE x.commande_id = e.reference_id AND x.profile_id = e.beneficiaire_id;
  IF v_montant IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object(
      'etat', 'echec',
      'montant', private.bf1_montant(v_montant, e.currency),
      'demandeLe', v_premier,
      'envoyeLe', NULL,
      'echecLe', v_le);
  END IF;$b$,
1);

-- ---------------------------------------------------------------------------
-- 5. La ligne du retour se lit « Avoir » ; elle n'est pas un paiement (2 remplacements ancres)
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.bf1_mouvement_json(public.wallet_entries)'::pg_catalog.regprocedure,
$a$      WHEN 'credit' THEN 'recharge'$a$,
$b$      -- H1-TER : le retour d'un remboursement refuse par Stripe credite le solde, ce n'est pas une recharge.
      WHEN 'credit' THEN CASE WHEN EXISTS (SELECT 1 FROM public.remboursements_echecs x WHERE x.entry_id = e.id)
                              THEN 'avoir' ELSE 'recharge' END$b$,
1);

SELECT pg_temp.remplacer('public.paiements_foyer(bigint)'::pg_catalog.regprocedure,
$a$             WHERE e.reference_type = 'credit' AND (p_id IS NULL OR e.id = p_id)$a$,
$b$             WHERE e.reference_type = 'credit' AND (p_id IS NULL OR e.id = p_id)
               -- H1-TER : le retour d'un remboursement refuse n'est pas un paiement de la famille.
               AND NOT EXISTS (SELECT 1 FROM public.remboursements_echecs x WHERE x.entry_id = e.id)$b$,
1);

-- ---------------------------------------------------------------------------
-- Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.remboursements_echecs'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'H1-TER : RLS inactive sur remboursements_echecs';
  END IF;
  IF pg_catalog.has_table_privilege('anon', 'public.remboursements_echecs', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.remboursements_echecs', 'INSERT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.remboursements_echecs', 'UPDATE') THEN
    RAISE EXCEPTION 'H1-TER : droits inattendus sur remboursements_echecs';
  END IF;
  v_f := 'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)';
  IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'H1-TER : droits inattendus sur remboursement_echec_stripe';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.paiements_foyer(bigint)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.paiements_foyer(bigint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.h1s_remboursement_json(bigint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.h1s_remboursement_json(bigint)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H1-TER : droits inattendus apres remplacement';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['private.h1s_remboursement_json(bigint)',
                             'private.bf1_mouvement_json(public.wallet_entries)',
                             'public.paiements_foyer(bigint)',
                             'private.push1_depuis_remboursement()'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'H1-TER') = 0 THEN
      RAISE EXCEPTION 'H1-TER : % non retouchee', v_f;
    END IF;
  END LOOP;
END
$postflight$;
