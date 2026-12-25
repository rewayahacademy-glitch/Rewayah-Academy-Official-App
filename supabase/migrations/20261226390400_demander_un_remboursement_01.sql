DO $m$ DECLARE t text := $charge$-- PAIEMENT S2b (24/12/2026) : la famille demande un remboursement avec une raison, la direction decide, chacun lit ou
-- en est la demande. Regles : contrat de la famille, art. 4 a 8, 10, 15 et 16 ; decisions du 24/12/2026.
--
--   1. Le serveur dit ce que le contrat prevoit et la somme, avant toute demande.
--   2. Une seule demande ouverte par paiement et par eleve. Elle compte a la date ou elle est envoyee.
--   3. La direction la lit dans « A valider ». Aucun argent ne part sans son geste.
--   4. L'eleve qui quitte sa classe la quitte par la fonction existante, dans le meme geste que l'argent rendu.
--   5. Un eleve parti ou supprime : une demande « depart », ses mois a venir ni factures ni relances.
--   6. Un paiement note a la main se rend autrement, avec sa reference, au journal.
--   7. « autre » ou « l'academie arrete » avec l'eleve qui reste : un geste. Le mois reste paye, le solde ne s'en ressent pas.
--   8. Un arret accepte enregistre le depart a la fin du dernier mois paye, par la fonction existante.
--   9. Un remboursement fait directement chez Stripe sort la place payee d'avance de « A rembourser ».
--
-- Les demandes ont leur table : les contraintes de finance_validations ne changent pas, donc ce fichier s'installe
-- avant ou apres 20261226380000 et 20261226380100. Fonctions existantes retouchees par ancre exacte.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun.
-- S'installe en morceaux qui se verifient. Rien ne change pour personne avant le dernier : lui seul retouche ce qui sert.
-- Must-pass : supabase/tests/scenarios_s2b_demande.sql.

-- Une table occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance le meme morceau.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.remboursement_reconnaitre_stripe(text,uuid,text,bigint,text)') IS NULL THEN
    RAISE EXCEPTION 'S2b : installer d''abord S2a (20261226390300 et 20261226390305)';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La demande
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.demandes_remboursement (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  entry_id bigint NOT NULL REFERENCES public.wallet_entries(id),
  commande_id uuid REFERENCES public.commandes_recharge(id),
  profile_id uuid NOT NULL REFERENCES public.profiles(id),
  household_id uuid NOT NULL REFERENCES public.households(id),
  origine text NOT NULL CHECK (origine IN ('famille', 'direction', 'depart')),
  raison text NOT NULL CHECK (raison IN ('retractation', 'pas_commence', 'double', 'mauvaise_somme', 'arret', 'autre',
                                         'academie_arrete', 'depart', 'non_precisee')),
  mot text CHECK (mot IS NULL OR length(mot) BETWEEN 1 AND 1000),
  devise text NOT NULL CHECK (devise ~ '^[A-Z]{3}$'),
  conseille_mineur bigint NOT NULL CHECK (conseille_mineur >= 0),
  dans_delai boolean NOT NULL,
  detail jsonb NOT NULL,
  demande_par uuid NOT NULL REFERENCES public.profiles(id),
  demande_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  cle uuid NOT NULL,
  etat text NOT NULL DEFAULT 'ouverte' CHECK (etat IN ('ouverte', 'acceptee', 'refusee', 'retiree')),
  decideur uuid REFERENCES public.profiles(id),
  decide_le timestamptz,
  cle_decision uuid UNIQUE,
  motif text CHECK (motif IS NULL OR length(motif) BETWEEN 1 AND 500),
  montant_mineur bigint CHECK (montant_mineur > 0),
  reste_en_classe boolean,
  sorti_le timestamptz,
  remboursement_id uuid REFERENCES public.remboursements_demandes(id),
  reference text CHECK (reference IS NULL OR length(reference) BETWEEN 1 AND 200),
  refund_entry_id bigint REFERENCES public.wallet_entries(id),
  garde_entry_id bigint REFERENCES public.wallet_entries(id),
  -- Ce que Stripe avait deja rendu de ce paiement quand la decision a ete prise.
  rendu_avant_mineur bigint NOT NULL DEFAULT 0,
  -- La part du remboursement que l'academie offre : l'eleve reste, son mois reste paye.
  geste_mineur bigint NOT NULL DEFAULT 0 CHECK (geste_mineur >= 0),
  -- La part du remboursement qui payait un mois a venir, lue a la decision.
  a_venir_mineur bigint NOT NULL DEFAULT 0 CHECK (a_venir_mineur >= 0),
  -- Un arret : le dernier jour du dernier mois encore paye.
  fin_le date,
  -- L'eleve est sorti et l'argent est rendu : la part des seances suivies est reglee, une fois.
  cloture_le timestamptz,
  CONSTRAINT demandes_remboursement_cle UNIQUE (demande_par, cle),
  CONSTRAINT demandes_remboursement_decision CHECK ((etat IN ('acceptee', 'refusee')) = (decideur IS NOT NULL)),
  CONSTRAINT demandes_remboursement_montant CHECK ((etat = 'acceptee') = (montant_mineur IS NOT NULL)),
  CONSTRAINT demandes_remboursement_refus CHECK (etat <> 'refusee' OR motif IS NOT NULL),
  CONSTRAINT demandes_remboursement_pas_soi CHECK (decideur IS NULL OR decideur <> demande_par OR origine = 'direction')
);
CREATE UNIQUE INDEX IF NOT EXISTS demandes_remboursement_une_ouverte
  ON public.demandes_remboursement (entry_id) WHERE etat = 'ouverte';
CREATE INDEX IF NOT EXISTS demandes_remboursement_foyer ON public.demandes_remboursement (household_id, demande_le DESC);
CREATE INDEX IF NOT EXISTS demandes_remboursement_profil ON public.demandes_remboursement (profile_id);
ALTER TABLE public.demandes_remboursement ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.demandes_remboursement FROM public, anon, authenticated;
-- Le remboursement ecrit pour chaque demande ; le premier envoi a Stripe, et une reponse perdue (S2c).
ALTER TABLE public.remboursements_paiement ADD COLUMN IF NOT EXISTS demande_id uuid REFERENCES public.remboursements_demandes(id);
ALTER TABLE public.remboursements_demandes ADD COLUMN IF NOT EXISTS envoi_le timestamptz, ADD COLUMN IF NOT EXISTS incertain_le timestamptz;
CREATE INDEX IF NOT EXISTS remboursements_paiement_demande ON public.remboursements_paiement (demande_id) WHERE demande_id IS NOT NULL;
COMMENT ON TABLE public.demandes_remboursement IS
  'PAIEMENT S2b : une demande de remboursement (un paiement, un eleve). Lue et ecrite par les fonctions seulement.';

-- ---------------------------------------------------------------------------
-- 2. Le delai de 14 jours : un seul endroit
-- ---------------------------------------------------------------------------
-- L'instant ou le delai s'arrete : la fin du 14e jour apres le jour du premier paiement confirme (art. 7), en temps
-- universel ou a l'heure de la famille, le plus favorable (art. 19).
CREATE OR REPLACE FUNCTION private.remb_fin_delai(p_profil uuid, p_paiement_le timestamptz, p_jours integer)
RETURNS timestamptz LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  WITH premier AS (
    SELECT least(p_paiement_le,
      (SELECT min(coalesce(c.confirme_le, c.cree_le)) FROM public.commandes_recharge_allocations a
         JOIN public.commandes_recharge c ON c.id = a.commande_id
        WHERE a.profile_id = p_profil AND c.etat = 'completed'),
      (SELECT min(s.saisi_le) FROM public.paiements_saisis s WHERE s.profile_id = p_profil)) AS le
  ), zones AS (
    SELECT 'UTC' AS z
    UNION SELECT h.timezone FROM public.profiles p JOIN public.households h ON h.id = p.household_id
           WHERE p.id = p_profil AND h.timezone IS NOT NULL
  )
  SELECT max((((premier.le AT TIME ZONE zones.z)::date + p_jours + 1)::timestamp) AT TIME ZONE zones.z)
    FROM premier, zones;
$f$;
REVOKE ALL ON FUNCTION private.remb_fin_delai(uuid, timestamptz, integer) FROM public, anon, authenticated, service_role;

-- Dans le delai ? Maintenant, ou au moment que private.remb_calcul_au a pose pour son calcul.
CREATE OR REPLACE FUNCTION private.remb_dans_delai(p_profil uuid, p_paiement_le timestamptz, p_jours integer)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE coalesce(pg_catalog.current_setting('remb.au', true), '')
           WHEN 'delai' THEN true
           WHEN 'hors_delai' THEN false
           WHEN '' THEN pg_catalog.now() < private.remb_fin_delai(p_profil, p_paiement_le, p_jours)
           ELSE pg_catalog.current_setting('remb.au', true)::timestamptz
                  < private.remb_fin_delai(p_profil, p_paiement_le, p_jours) END;
$f$;
REVOKE ALL ON FUNCTION private.remb_dans_delai(uuid, timestamptz, integer) FROM public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3. La somme
-- ---------------------------------------------------------------------------
-- Le paiement d'un eleve : par carte (une commande) ou note a la main. Rien pour toute autre ecriture.
CREATE OR REPLACE FUNCTION private.remb_paiement(p_entry bigint)
RETURNS TABLE (entry_id bigint, commande_id uuid, profile_id uuid, household_id uuid, devise text, paye bigint,
               paye_le timestamptz, payeur uuid, reference text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT a.entry_id, c.id, a.profile_id, c.household_id, c.devise, a.montant_mineur,
         coalesce(c.confirme_le, c.cree_le), c.titulaire, c.reference
    FROM public.commandes_recharge_allocations a JOIN public.commandes_recharge c ON c.id = a.commande_id
   WHERE a.entry_id = p_entry AND c.etat = 'completed' AND c.paiement_prestataire IS NOT NULL
  UNION ALL
  SELECT s.entry_id, NULL, s.profile_id, w.household_id, s.devise, s.montant_mineur, s.saisi_le, NULL, s.reference
    FROM public.paiements_saisis s
    JOIN public.wallet_entries e ON e.id = s.entry_id
    JOIN public.wallets w ON w.id = e.wallet_id
   WHERE s.entry_id = p_entry;
$f$;
REVOKE ALL ON FUNCTION private.remb_paiement(bigint) FROM public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.remb_en_cours(p_entry bigint) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce(sum(d.montant_mineur), 0)::bigint
    FROM public.commandes_recharge_allocations a
    JOIN public.remboursements_demandes d ON d.commande_id = a.commande_id AND d.profile_id = a.profile_id
     AND d.etat IN ('confirmee', 'envoyee')
   WHERE a.entry_id = p_entry;
$f$;
REVOKE ALL ON FUNCTION private.remb_en_cours(bigint) FROM public, anon, authenticated, service_role;

-- Paye, pas encore rendu, et pas deja en route : jamais un cent de plus ne part.
CREATE OR REPLACE FUNCTION private.remb_reste(p_entry bigint) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT greatest(p.paye - private.fac_rendu_net(p.entry_id) - private.remb_en_cours(p.entry_id), 0)
                     FROM private.remb_paiement(p_entry) p), 0)::bigint;
$f$;
REVOKE ALL ON FUNCTION private.remb_reste(bigint) FROM public, anon, authenticated, service_role;

-- Un paiement note a la main : la meme regle que private.fn115c_montant_propose, sans commande.
CREATE OR REPLACE FUNCTION private.remb_saisi_propose(p_entry bigint) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  s public.paiements_saisis;
  v_p public.politiques_commerciales;
  v_reste bigint := private.remb_reste(p_entry);
  v_suivies integer := 0;
  v_deduit bigint := 0;
  v_anterieur bigint;
  v_apres bigint;
  v_montant bigint;
  v_regle text;
BEGIN
  SELECT * INTO s FROM public.paiements_saisis WHERE entry_id = p_entry;
  IF s.entry_id IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('montant_mineur', 0, 'regle', 'non_remboursable');
  END IF;
  v_p := private.fac_politique_au(s.saisi_le::date);
  SELECT coalesce(sum(x.net) FILTER (WHERE x.le < s.saisi_le), 0),
         -- Ce que les paiements d'apres gardent, et ce qui est deja en route pour ceux d'avant.
         coalesce(sum(CASE WHEN x.le < s.saisi_le THEN x.en_cours ELSE greatest(x.net - x.avance, 0) END), 0)
    INTO v_anterieur, v_apres
    FROM (SELECT coalesce(c.confirme_le, c.cree_le) AS le, a.montant_mineur - private.fac_rendu_net(a.entry_id) AS net,
                 private.remb_en_cours(a.entry_id) AS en_cours, private.fac_avance_a_venir(c.id, a.profile_id) AS avance
            FROM public.commandes_recharge_allocations a JOIN public.commandes_recharge c ON c.id = a.commande_id
           WHERE a.profile_id = s.profile_id AND a.entry_id IS NOT NULL AND c.etat = 'completed'
          UNION ALL
          SELECT o.saisi_le, o.montant_mineur - private.fac_rendu_net(o.entry_id), 0, 0
            FROM public.paiements_saisis o WHERE o.profile_id = s.profile_id AND o.entry_id <> s.entry_id) x;
  IF private.remb_dans_delai(s.profile_id, s.saisi_le, v_p.remboursement_delai_jours) THEN
    SELECT count(*)::integer, coalesce(sum(private.fac_prix_seance_a_retirer(s.profile_id,
             pg_catalog.date_trunc('month', x.started_at)::date, v_p)), 0)::bigint
      INTO v_suivies, v_deduit
      FROM (SELECT DISTINCT ON (y.id) y.id, y.started_at FROM public.session_participants sp
              JOIN public.sessions y ON y.id = sp.session_id
             WHERE sp.profile_id = s.profile_id AND sp.role = 'student' AND sp.deleted_at IS NULL
               AND sp.entered_at IS NOT NULL AND y.deleted_at IS NULL) x;
    v_deduit := greatest(v_deduit - v_anterieur, 0);
    v_regle := 'delai';
    v_montant := greatest(v_reste - v_deduit, 0);
  ELSE
    v_montant := least(greatest(private.fac_argent_inutilise(NULL, s.profile_id) - v_apres, 0), v_reste);
    v_regle := CASE WHEN v_montant > 0 THEN 'prepaiement' ELSE 'hors_delai' END;
  END IF;
  RETURN pg_catalog.jsonb_build_object('montant_mineur', v_montant, 'regle', v_regle, 'devise', s.devise,
    'paye_mineur', s.montant_mineur, 'deja_rendu_mineur', private.fac_rendu_net(p_entry), 'en_cours_mineur', 0,
    'seances_suivies', v_suivies, 'seances_deduites_mineur', v_deduit,
    'inutilise_mineur', CASE WHEN v_regle = 'prepaiement' THEN v_montant ELSE 0 END,
    'credit_parrainage_mineur', private.fac_credit_parrainage(s.profile_id),
    'delai_jours', v_p.remboursement_delai_jours, 'politique', v_p.version);
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_saisi_propose(bigint) FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> '157fd741260080414fc99a036a41b461' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_saisi_propose(bigint)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 1 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
