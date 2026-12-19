-- H16-TER (19/12/2026) : la somme qui manque a un remboursement devient une ligne de la file
-- de la direction, visible dans "Finance, Paie des enseignants, Seances a decider", avec une
-- phrase vraie et un seul geste : "J'ai remis la somme", qui ecrit l'apport de la direction dans la
-- tresorerie libre ; la direction est prevenue (cloche et push) quand une telle ligne nait.
-- Decisions du pilote du 19/12/2026 (regle 8 de CLAUDE.md ; la seconde, le meme jour : le geste
-- ECRIT l'apport, et l'avis a la direction) ; suite de H16-BIS
-- (20261220900000, rapport H16BIS-REPRISE.md, par. 0 et 5) ; regle Q11 du directeur
-- (18/12/2026, DIRECTEUR-2026-12-18-MATIN.md). Carte des consequences :
-- docs/current/HARMONISATION-2026-12-17/H16TER-MANQUE-REMBOURSEMENT.md.
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote) :
--   Mots d'effacement : exactement deux dans tout le fichier, deux reecritures de CHECK
--   (seule exception admise par supabase/CLAUDE.md), chacune une suppression suivie de la
--   recreation immediate de la meme contrainte :
--     a. public.tresorerie_a_reprendre_raison_check (section 1) : la liste des raisons,
--        recopiee telle qu'elle est en production (empreinte verifiee par le bloc 0), plus
--        'remboursement_manque' ;
--     b. public.notifications_evenement_check (section 1 bis, dans un EXECUTE) : la
--        contrainte en place, relue, plus 'somme_a_remettre' (comme H13 et H18).
--   Aucune autre contrainte n'est supprimee ; aucune ligne de personne n'est supprimee,
--   videe, modifiee ni ajoutee a l'installation (aucune reprise : en production, aucun
--   remboursement n'a eu de manque, lu le 19/12 : 0 audit 'tresorerie_remboursement_manque',
--   0 transfert 'h16bis_complement_remboursement'). Deux INSERT de routage, rien d'autre :
--   private.notification_courriel ('somme_a_remettre', '*', aucun courriel) et
--   private.push_evenements ('somme_a_remettre', categorie 'paiements').
--   Sept colonnes nullables ajoutees a public.tresorerie_a_reprendre (RLS deja active,
--   politique de lecture finance inchangee) et une contrainte CHECK ajoutee
--   (tresorerie_a_reprendre_manque_check).
--   Trois fonctions remplacees en entier (CREATE OR REPLACE, en repartant de leur corps
--   installe) : private.h16bis_couvrir_remboursement(bigint,text) (H16-BIS),
--   private.h16bis_reprendre_paies(uuid,text) (H16-BIS ; seul ajout : la phrase d'une
--   reprise a l'arrivee d'un apport) et public.paie_seances_a_regler() (H13). Deux fonctions
--   nouvelles : private.h16ter_manque_json(bigint) (aucun droit hors postgres) et
--   public.paie_remboursement_somme_remise(bigint,uuid) (le geste de la direction).
--
-- PREFLIGHT (verifie par le bloc 0, qui refuse d'installer sur un autre corps) :
--   md5(prosrc) du corps actuel, lu en production le 19/12/2026 (lecture seule) et identique
--   a une base neuve rejouee depuis main (Postgres 16) :
--     private.h16bis_couvrir_remboursement(bigint,text)   a4623897b8c0233175040bbca8c423ab
--     private.h16bis_reprendre_paies(uuid,text)           e9dc38cece07503eee3a5e30967a90f9
--     public.paie_seances_a_regler()                      3aa8b424055e6859354d93dd2837fd6c
--   md5(pg_get_constraintdef) de tresorerie_a_reprendre_raison_check :
--     eb7d258407803c5d9f934aefe25fb64d (production et base neuve).
-- ===========================================================================
--
-- La chaine du geste (un seul corps) :
--   1. Un remboursement confirme sort des fonds clients engages (H16-BIS, inchange) ; si
--      ni la caisse ni la tresorerie libre ne le couvrent, il part quand meme et la
--      tresorerie libre passe sous zero du manque (inchange : note du transfert, audit
--      'tresorerie_remboursement_manque', NOTICE). En plus, desormais : une ligne de la
--      file (source 'remboursement', raison 'remboursement_manque') porte le manque (USD,
--      unite mineure), le remboursement (son montant et sa devise), la famille (le foyer du
--      portefeuille) et le moment. Une seule ligne par remboursement (la cle unique de la
--      file) ; le remboursement n'est jamais refuse a cause d'elle. A sa naissance, et une
--      seule fois, la direction est prevenue (private.notifier_direction, evenement
--      'somme_a_remettre', page "/admin/finance/paie") : cloche et push par la file existante
--      (private.push_depuis_notification, private.push_evenements), jamais de courriel
--      (arbitrage du 17/12) ; un echec de l'avis ne refuse jamais le remboursement.
--   2. "Seances a decider" (public.paie_seances_a_regler) rend ces lignes ouvertes sous la
--      cle 'manques', a la direction et a la comptabilite (la capacite finance deja employee
--      par cette liste) ; seule la direction peut decider ('peutDecider', inchange). Lire la
--      liste n'ecrit rien.
--   3. "J'ai remis la somme" (public.paie_remboursement_somme_remise) : la direction, compte
--      valide, double verification (private.h1s_garde_decision, la garde des gestes de cette
--      liste) ; la ligne se ferme en ecrivant sur elle qui et quand (traite_par, traite_le,
--      traite_motif "Somme remise par ... le JJ/MM/AAAA a HH:MI ; apport ecrit dans la
--      tresorerie libre.") et la cle du geste ; dans la meme transaction, une seule fois,
--      un mouvement entrant dans la tresorerie libre, du montant exact de la ligne
--      (public.tresorerie_mouvements, source 'correction', regle 'h16ter_apport_direction',
--      la ligne en source_id, la personne en cree_par ; la cle unique du grand livre le rend
--      unique) : la tresorerie libre remonte d'autant ; la ligne garde ce mouvement
--      (manque_apport_id) ; une ligne audit_logs 'tresorerie_remboursement_somme_remise'.
--      Puis la reprise de H16-BIS (private.h16bis_reprendre_paies, la meme fonction qu'a
--      l'arrivee d'un paiement) paie les seances qui attendaient faute d'argent, de la plus
--      ancienne a la plus recente ; son echec n'annule jamais l'apport. Rejouer le geste
--      (meme cle ou non) sur une ligne fermee n'ecrit rien et rend la ligne telle qu'elle
--      est, avec 'deja' vrai (qui, quand).
--   4. Une ligne fermee ne revient jamais dans la liste. La reprise groupee de la direction
--      (reprendre_alimentation_tresorerie) ne la touche pas (elle ne relit que les raisons
--      'taux_change_absent' et 'montant_invalide' hors seances) ; les gestes par numero de
--      ligne (abandonner_reprise_tresorerie, decider_tresorerie_*) sont refuses par la
--      contrainte ou ne la visent pas : un seul circuit pour la fermer.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v record;
  v_src text;
  v_def text;
BEGIN
  IF pg_catalog.to_regclass('public.tresorerie_a_reprendre') IS NULL
     OR pg_catalog.to_regclass('public.tresorerie_mouvements') IS NULL
     OR pg_catalog.to_regclass('public.wallet_entries') IS NULL
     OR pg_catalog.to_regclass('public.wallets') IS NULL
     OR pg_catalog.to_regclass('public.households') IS NULL THEN
    RAISE EXCEPTION 'H16-TER : tables de la tresorerie ou des familles absentes';
  END IF;
  -- H16-BIS installe : son declencheur de reprise (et donc son plancher des remboursements).
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.tresorerie_mouvements'::regclass
                    AND t.tgname = 'tresorerie_mouvements_h16bis_reprise') THEN
    RAISE EXCEPTION 'H16-TER : H16-BIS (20261220900000) doit etre installe d''abord';
  END IF;
  FOREACH v_src IN ARRAY ARRAY[
      'private.h1s_garde_decision()', 'private.h1s_nom(uuid)', 'private.h1s_seance_json(uuid)',
      'private.bf1_montant(bigint,text)', 'private.bf1_fuseau_comptable()',
      'private.ge_equipe_nom_famille(uuid)', 'private.h16_solde_ref(text)',
      'public.log_sensitive_access(text,text,text,jsonb)',
      'private.notifier_direction(text,jsonb,text,text,text)',
      'private.push1_journaliser(text,text,text)', 'private.h16_fonds_actuel(uuid)',
      'private.h1s_traiter_seance(uuid,uuid,text)', 'private.h1s_deja_payee(text)'] LOOP
    IF pg_catalog.to_regprocedure(v_src) IS NULL THEN
      RAISE EXCEPTION 'H16-TER : % absente', v_src;
    END IF;
  END LOOP;
  -- Chaque fonction remplacee porte le corps relu (md5(prosrc)), ou deja la marque H16-TER
  -- (rejeu de ce fichier).
  FOR v IN SELECT * FROM (VALUES
      ('private.h16bis_couvrir_remboursement(bigint,text)', 'a4623897b8c0233175040bbca8c423ab'),
      ('private.h16bis_reprendre_paies(uuid,text)', 'e9dc38cece07503eee3a5e30967a90f9'),
      ('public.paie_seances_a_regler()', '3aa8b424055e6859354d93dd2837fd6c')) AS t(f, m)
  LOOP
    IF pg_catalog.to_regprocedure(v.f) IS NULL THEN
      RAISE EXCEPTION 'H16-TER : % absente', v.f;
    END IF;
    SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f);
    IF pg_catalog.md5(v_src) <> v.m AND pg_catalog.strpos(v_src, 'H16-TER') = 0 THEN
      RAISE EXCEPTION 'H16-TER : % a change (md5(prosrc) %), relire avant de remplacer',
        v.f, pg_catalog.md5(v_src);
    END IF;
  END LOOP;
  -- La liste des raisons est celle relue (ou deja la liste de ce lot).
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass
     AND c.conname = 'tresorerie_a_reprendre_raison_check';
  IF v_def IS NULL
     OR (pg_catalog.md5(v_def) <> 'eb7d258407803c5d9f934aefe25fb64d'
         AND pg_catalog.strpos(v_def, 'remboursement_manque') = 0) THEN
    RAISE EXCEPTION 'H16-TER : la contrainte des raisons a change (md5 %), relire avant de la reecrire',
      pg_catalog.md5(coalesce(v_def, ''));
  END IF;
  -- L'avis a la direction : la file existante des notifications et du push, et la page de la
  -- paie des enseignants deja admise comme destination.
  IF pg_catalog.to_regclass('public.notifications') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL
     OR pg_catalog.to_regclass('private.push_evenements') IS NULL THEN
    RAISE EXCEPTION 'H16-TER : la file des notifications ou du push est absente';
  END IF;
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_destination_check';
  IF v_def IS NULL OR pg_catalog.strpos(v_def, '''/admin/finance/paie''') = 0 THEN
    RAISE EXCEPTION 'H16-TER : la page de la paie des enseignants n''est pas une destination admise';
  END IF;
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_evenement_check';
  IF v_def IS NULL OR v_def !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'H16-TER : forme inattendue du CHECK des evenements de notification';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La file : la cause 'remboursement_manque' et ce qu'elle porte
-- ---------------------------------------------------------------------------
ALTER TABLE public.tresorerie_a_reprendre
  ADD COLUMN IF NOT EXISTS manque_ref_minor bigint,
  ADD COLUMN IF NOT EXISTS manque_rembourse_minor bigint,
  ADD COLUMN IF NOT EXISTS manque_devise text,
  ADD COLUMN IF NOT EXISTS manque_foyer uuid REFERENCES public.households(id),
  ADD COLUMN IF NOT EXISTS manque_constate_le timestamptz,
  ADD COLUMN IF NOT EXISTS remise_cle uuid,
  ADD COLUMN IF NOT EXISTS manque_apport_id uuid REFERENCES public.tresorerie_mouvements(id);

COMMENT ON COLUMN public.tresorerie_a_reprendre.manque_ref_minor IS
  'H16-TER : raison remboursement_manque, ce qui manquait a la tresorerie libre pour couvrir le remboursement (USD, unite mineure) : la somme a remettre par la direction.';
COMMENT ON COLUMN public.tresorerie_a_reprendre.manque_rembourse_minor IS
  'H16-TER : raison remboursement_manque, le montant du remboursement (unite mineure de manque_devise).';
COMMENT ON COLUMN public.tresorerie_a_reprendre.manque_devise IS
  'H16-TER : raison remboursement_manque, la devise du remboursement.';
COMMENT ON COLUMN public.tresorerie_a_reprendre.manque_foyer IS
  'H16-TER : raison remboursement_manque, la famille remboursee (le foyer du portefeuille).';
COMMENT ON COLUMN public.tresorerie_a_reprendre.manque_constate_le IS
  'H16-TER : raison remboursement_manque, le moment ou le remboursement a ete ecrit et le manque constate.';
COMMENT ON COLUMN public.tresorerie_a_reprendre.manque_apport_id IS
  'H16-TER : raison remboursement_manque, le mouvement entrant de la tresorerie libre ecrit par le geste "J''ai remis la somme" (l''apport de la direction).';
COMMENT ON COLUMN public.tresorerie_a_reprendre.remise_cle IS
  'H16-TER : raison remboursement_manque, la cle du geste "J''ai remis la somme" qui a ferme la ligne.';

-- Reecriture du CHECK des raisons (seule exception admise) : la liste en place, recopiee
-- telle quelle, plus 'remboursement_manque'. Les 20 lignes de production (19/12) portent
-- deux raisons de la liste : la contrainte se valide.
ALTER TABLE public.tresorerie_a_reprendre
  DROP CONSTRAINT IF EXISTS tresorerie_a_reprendre_raison_check,
  ADD CONSTRAINT tresorerie_a_reprendre_raison_check CHECK (raison = ANY (ARRAY[
    'taux_change_absent'::text, 'regle_remuneration_absente'::text, 'duree_indeterminee'::text,
    'politique_allocation_absente'::text, 'montant_invalide'::text, 'debit_prestation_absent'::text,
    'devise_prestation_multiple'::text, 'montant_prestation_insuffisant'::text,
    'fonds_insuffisants'::text, 'remboursement_manque'::text]));

-- Ce que porte une ligne 'remboursement_manque', et elle seule : jamais une decision, un
-- abandon ou une fermeture par le systeme ; ouverte, rien de la fermeture ; fermee, qui,
-- quand, la phrase, la cle du geste et l'apport. Chaque branche ecrit IS NOT NULL avant de comparer
-- (un CHECK qui vaut NULL passe).
DO $manque_check$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass
                    AND c.conname = 'tresorerie_a_reprendre_manque_check') THEN
    ALTER TABLE public.tresorerie_a_reprendre
      ADD CONSTRAINT tresorerie_a_reprendre_manque_check CHECK (
        (raison <> 'remboursement_manque'
          AND manque_ref_minor IS NULL AND manque_rembourse_minor IS NULL AND manque_devise IS NULL
          AND manque_foyer IS NULL AND manque_constate_le IS NULL AND remise_cle IS NULL
          AND manque_apport_id IS NULL)
        OR (raison = 'remboursement_manque' AND source_type = 'remboursement'
          AND manque_ref_minor IS NOT NULL AND manque_ref_minor > 0
          AND manque_rembourse_minor IS NOT NULL AND manque_rembourse_minor > 0
          AND manque_devise IS NOT NULL AND manque_devise ~ '^[A-Z]{3}$'
          AND manque_foyer IS NOT NULL AND manque_constate_le IS NOT NULL
          AND decision_debut IS NULL AND decision_fin IS NULL AND decision_montant_minor IS NULL
          AND decision_devise IS NULL AND decision_motif IS NULL AND abandon_motif IS NULL
          AND decide_par IS NULL AND decide_le IS NULL AND traite_systeme IS NULL
          AND ((traite_le IS NULL AND traite_par IS NULL AND traite_motif IS NULL AND remise_cle IS NULL
                AND manque_apport_id IS NULL)
            OR (traite_le IS NOT NULL AND traite_par IS NOT NULL AND traite_motif IS NOT NULL
                AND remise_cle IS NOT NULL AND manque_apport_id IS NOT NULL))));
  END IF;
END;
$manque_check$;

-- ---------------------------------------------------------------------------
-- 1 bis. L'avis a la direction : un evenement de plus (reecriture du CHECK des
--        evenements, seule exception admise ; la contrainte en place est relue, comme
--        20261218600100 et 20261219400000), cloche et push, jamais de courriel
-- ---------------------------------------------------------------------------
DO $evenements$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                   AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev IS NULL OR v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'H16-TER : forme inattendue du CHECK des evenements de notification';
  END IF;
  IF pg_catalog.strpos(v_ev, '''somme_a_remettre''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L]))) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'somme_a_remettre');
  END IF;
END
$evenements$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

-- Aucun courriel, quelle que soit la portee (arbitrage du 17/12) ; le push dans la categorie
-- des paiements (la personne peut la couper dans ses reglages, la cloche garde l'avis).
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('somme_a_remettre', '*', false)
ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('somme_a_remettre', 'paiements', NULL)
ON CONFLICT (evenement) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Le remboursement couvert : le manque devient une ligne de la file
--    (corps de 20261220900000 recopie ; seul ajout : l'ecriture de la ligne)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.h16bis_couvrir_remboursement(p_besoin_ref bigint, p_source text)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_caisse bigint;
  v_libre bigint;
  v_complement bigint;
  v_manque bigint;
  v_transfert uuid;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_note text;
  v_montant bigint;
  v_devise text;
  v_foyer uuid;
  v_ligne bigint;
BEGIN
  IF p_besoin_ref IS NULL OR p_besoin_ref <= 0 OR p_source IS NULL
     OR pg_catalog.char_length(pg_catalog.btrim(p_source)) = 0 THEN
    RAISE EXCEPTION 'h16bis_couvrir_remboursement : besoin ou source invalide' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('h16_caisse_des_familles', 0));
  v_caisse := private.h16_solde_ref('fonds_clients_engages');
  IF v_caisse >= p_besoin_ref THEN
    RETURN 0;
  END IF;
  -- Le complement couvre tout ce qui manque a la caisse (un solde deja negatif compris).
  v_complement := p_besoin_ref - v_caisse;
  v_libre := private.h16_solde_ref('tresorerie_libre');
  v_manque := greatest(v_complement - greatest(v_libre, 0), 0);
  v_transfert := pg_catalog.gen_random_uuid();
  v_note := pg_catalog.left(CASE WHEN v_manque > 0 THEN pg_catalog.format(
      'caisse %s, remboursement %s, complement %s, tresorerie libre %s : il manquait %s a la tresorerie libre, somme a reprendre par la direction (USD, unite mineure)',
      v_caisse, p_besoin_ref, v_complement, v_libre, v_manque)
    ELSE pg_catalog.format('caisse %s, remboursement %s, complement %s, tresorerie libre %s (USD, unite mineure)',
      v_caisse, p_besoin_ref, v_complement, v_libre) END, 500);
  -- Une seule fois par remboursement (la cle unique de la tresorerie) ; un second appel
  -- pour la meme source n'ecrit rien de plus et ne refuse jamais le remboursement.
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
      survenu_le, transfert_id, source_type, regle, source_id, motif, note)
  VALUES ('tresorerie_libre', 'sortie', v_complement, 'USD', v_complement, 'USD', v_maintenant,
          v_transfert, 'transfert_interne', 'h16bis_complement_remboursement', p_source,
          'H16-BIS : complement pris sur la tresorerie libre pour un remboursement a une famille', v_note),
         ('fonds_clients_engages', 'entree', v_complement, 'USD', v_complement, 'USD', v_maintenant,
          v_transfert, 'transfert_interne', 'h16bis_complement_remboursement', p_source,
          'H16-BIS : complement pris sur la tresorerie libre pour un remboursement a une famille', v_note)
  ON CONFLICT (source_type, source_id, regle, coffre, sens) DO NOTHING;
  IF v_manque > 0 THEN
    PERFORM public.log_sensitive_access('tresorerie_remboursement_manque', 'wallet_entries', p_source,
      pg_catalog.jsonb_build_object(
        'par', 'systeme : remboursement d''une famille (H16-BIS)',
        'quoi', 'remboursement ecrit ; la tresorerie libre ne suffisait pas, elle passe sous zero',
        'manqueMineur', v_manque, 'devise', 'USD',
        'remboursementMineur', p_besoin_ref, 'caisseAvantMineur', v_caisse,
        'tresorerieLibreAvantMineur', v_libre, 'complementMineur', v_complement,
        'pourquoi', 'un remboursement du n''est jamais refuse (decision du pilote du 19/12/2026) ; la somme est a reprendre par la direction'));
    RAISE NOTICE 'H16-BIS : remboursement % : il manquait % (USD, unite mineure) a la tresorerie libre, somme a reprendre par la direction',
      p_source, v_manque;
    -- H16-TER (pilote, 19/12/2026) : le manque devient une ligne de la file de la direction
    -- ("Seances a decider") : la somme, le remboursement, la famille, le moment. Une seule
    -- ligne par remboursement ; sans portefeuille lisible, rien n'est ecrit dans la file
    -- (la note et l'audit ci-dessus restent) et le remboursement n'est jamais refuse.
    IF p_source ~ '^[0-9]{1,18}$' THEN
      SELECT pg_catalog.abs(w.amount_minor), w.currency, wl.household_id
        INTO v_montant, v_devise, v_foyer
        FROM public.wallet_entries w
        JOIN public.wallets wl ON wl.id = w.wallet_id
       WHERE w.id = p_source::bigint;
    END IF;
    IF v_foyer IS NOT NULL AND v_montant > 0 THEN
      INSERT INTO public.tresorerie_a_reprendre
          (source_type, source_id, raison, manque_ref_minor, manque_rembourse_minor, manque_devise,
           manque_foyer, manque_constate_le)
      VALUES ('remboursement', p_source, 'remboursement_manque', v_manque, v_montant, v_devise,
              v_foyer, v_maintenant)
      ON CONFLICT (source_type, source_id, raison) DO NOTHING
      RETURNING id INTO v_ligne;
      -- H16-TER (pilote, 19/12/2026) : la direction est prevenue, une seule fois, a la naissance
      -- de la ligne (une ligne deja la n'est jamais annoncee de nouveau) : cloche et push par la
      -- file existante, jamais de courriel. Ni nom ni montant dans l'avis : le detail se lit
      -- dans "Seances a decider". Un echec de l'avis ne refuse jamais le remboursement.
      IF v_ligne IS NOT NULL THEN
        BEGIN
          PERFORM private.notifier_direction('somme_a_remettre',
            pg_catalog.jsonb_build_object('ligne', v_ligne),
            '/admin/finance/paie', NULL, 'somme_a_remettre:' || v_ligne::text);
        EXCEPTION WHEN OTHERS THEN
          PERFORM private.push1_journaliser('somme_a_remettre', v_ligne::text, SQLSTATE);
          RAISE WARNING 'H16-TER : la direction n''a pas pu etre prevenue de la somme a remettre % (%) ; la ligne est ecrite',
            v_ligne, SQLSTATE;
        END;
      END IF;
    ELSE
      RAISE WARNING 'H16-TER : remboursement % : portefeuille illisible, le manque de % n''entre pas dans la file (note et audit ecrits)',
        p_source, v_manque;
    END IF;
  END IF;
  RETURN v_manque;
END;
$$;

-- ---------------------------------------------------------------------------
-- 2 bis. La reprise des paies de H16-BIS dit aussi l'arrivee d'un apport
--        (corps de 20261220900000 recopie ; seul ajout : la phrase 'apport_direction')
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.h16bis_reprendre_paies(p_origine uuid, p_origine_type text)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET lock_timeout = '5s'
AS $$
DECLARE
  c_systeme constant text := 'reprise automatique (H16-BIS)';
  r record;
  v_payees integer := 0;
  v_ouvertes integer;
  v_prises integer;
  v_montant public.tresorerie_mouvements;
  v_zone text := private.bf1_fuseau_comptable();
  v_motif text;
BEGIN
  -- Jamais une reprise dans une reprise (une paie n'ecrit qu'un transfert interne dans la
  -- caisse, deja ecarte par le declencheur ; garde en plus).
  IF pg_catalog.current_setting('h16bis.reprise_en_cours', true) = 'oui' THEN
    RETURN 0;
  END IF;
  PERFORM pg_catalog.set_config('h16bis.reprise_en_cours', 'oui', true);
  -- Le verrou de la caisse d'abord, puis les seances sans jamais attendre : aucun ordre de
  -- verrous croise avec le bouton de la direction (seance, ligne, caisse).
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('h16_caisse_des_familles', 0));
  v_motif := U&'Paie de la s\00e9ance \00e9crite automatiquement le '
    || pg_catalog.to_char(pg_catalog.now() AT TIME ZONE v_zone, 'DD/MM/YYYY')
    || U&' \00e0 ' || pg_catalog.to_char(pg_catalog.now() AT TIME ZONE v_zone, 'HH24:MI')
    || CASE WHEN p_origine_type = 'encaissement' THEN U&', \00e0 l''arriv\00e9e d''un paiement.'
            -- H16-TER (19/12/2026) : l'apport de la direction ("J'ai remis la somme").
            WHEN p_origine_type = 'apport_direction'
              THEN U&', \00e0 l''arriv\00e9e d''un apport de la direction dans la tr\00e9sorerie libre.'
            ELSE U&', \00e0 l''arriv\00e9e d''argent dans les fonds clients engag\00e9s.' END;
  FOR r IN
    SELECT q.source_id::uuid AS seance
      FROM public.tresorerie_a_reprendre q
      JOIN public.sessions s ON s.id::text = q.source_id
     WHERE q.source_type = 'prestation' AND q.raison = 'fonds_insuffisants' AND q.traite_le IS NULL
       -- la cause en cours (private.h16_fonds_actuel) : le dernier essai s'est arrete faute d'argent
       AND (q.fonds_essai_le IS NULL OR q.fonds_constate_le >= q.fonds_essai_le)
       -- une seance dont la direction a abandonne une ligne n'est jamais payee seule
       AND NOT EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre a
                        WHERE a.source_type = 'prestation' AND a.source_id = q.source_id
                          AND a.abandon_motif IS NOT NULL)
     -- de la plus ancienne a la plus recente, dans l'ordre de "Seances a decider"
     ORDER BY s.started_at NULLS LAST, s.id
  LOOP
    BEGIN
      -- Une seance que quelqu'un traite en ce moment (la direction, une cloture) est
      -- laissee : jamais d'attente, jamais de verrou croise.
      PERFORM 1 FROM public.sessions s WHERE s.id = r.seance FOR UPDATE SKIP LOCKED;
      IF NOT FOUND THEN
        CONTINUE;
      END IF;
      SELECT count(*)::integer INTO v_ouvertes FROM public.tresorerie_a_reprendre q
       WHERE q.source_type = 'prestation' AND q.source_id = r.seance::text AND q.traite_le IS NULL;
      SELECT count(*)::integer INTO v_prises FROM (
        SELECT q.id FROM public.tresorerie_a_reprendre q
         WHERE q.source_type = 'prestation' AND q.source_id = r.seance::text AND q.traite_le IS NULL
           FOR UPDATE SKIP LOCKED) x;
      IF v_prises < v_ouvertes THEN
        CONTINUE;
      END IF;
      -- Toujours la cause en cours, toujours pas payee (relu sous les verrous).
      IF (private.h16_fonds_actuel(r.seance)).id IS NULL THEN
        CONTINUE;
      END IF;
      -- La fonction du bouton "Reessayer la paie de cette seance".
      PERFORM private.h1s_traiter_seance(r.seance, NULL, c_systeme);
      IF private.h1s_deja_payee(r.seance::text) THEN
        UPDATE public.tresorerie_a_reprendre q
           SET traite_motif = v_motif
         WHERE q.source_type = 'prestation' AND q.source_id = r.seance::text
           AND q.traite_systeme = c_systeme AND q.traite_par IS NULL
           AND q.traite_le = pg_catalog.now();
        SELECT m.* INTO v_montant FROM public.tresorerie_mouvements m
         WHERE m.source_type = 'prestation' AND m.source_id = r.seance::text
           AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree';
        PERFORM public.log_sensitive_access('tresorerie_seance_reprise_auto', 'sessions', r.seance::text,
          pg_catalog.jsonb_build_object(
            'par', 'systeme : reprise automatique a l''arrivee d''argent (H16-BIS)',
            'quoi', 'paie de la seance ecrite',
            'montantMineur', v_montant.montant_minor, 'devise', v_montant.devise,
            'origine', p_origine, 'origineType', p_origine_type));
        v_payees := v_payees + 1;
      ELSIF (private.h16_fonds_actuel(r.seance)).id IS NOT NULL THEN
        -- L'argent manque de nouveau : les seances plus recentes attendent leur tour.
        EXIT;
      END IF;
      -- Une autre cause (reglage absent, taux de change...) : la seance garde sa ligne,
      -- la suivante est essayee.
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'H16-BIS : la paie de la seance % n''a pas pu etre reprise (% %) ; rien n''est ecrit pour elle, elle garde sa cause',
        r.seance, SQLSTATE, SQLERRM;
    END;
  END LOOP;
  PERFORM pg_catalog.set_config('h16bis.reprise_en_cours', '', true);
  RETURN v_payees;
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. Ce que lit la direction : une somme a remettre, ouverte ou fermee
-- ---------------------------------------------------------------------------
-- 'famille' : le nom de la famille (celui du responsable du foyer), sinon celui de la
-- personne qui avait paye, sinon null (l'ecran dit "une famille"). 'remisePar' : le nom de
-- la personne qui a dit avoir remis la somme.
CREATE OR REPLACE FUNCTION private.h16ter_manque_json(p_ligne bigint)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object(
      'id', q.id,
      'remboursementId', q.source_id,
      'remboursement', private.bf1_montant(q.manque_rembourse_minor, q.manque_devise),
      'manque', private.bf1_montant(q.manque_ref_minor, 'USD'),
      'famille', coalesce(nullif(private.ge_equipe_nom_famille(q.manque_foyer), ''),
                          nullif(pg_catalog.btrim(coalesce(payeur.last_name, '')), '')),
      'le', q.manque_constate_le,
      'etat', CASE WHEN q.traite_le IS NULL THEN 'a_remettre' ELSE 'remise' END,
      'remisePar', CASE WHEN q.traite_le IS NOT NULL THEN private.h1s_nom(q.traite_par) END,
      'remiseLe', q.traite_le,
      'traiteMotif', q.traite_motif)
    FROM public.tresorerie_a_reprendre q
    LEFT JOIN public.wallet_entries w
      ON q.source_id ~ '^[0-9]{1,18}$' AND w.id = (CASE WHEN q.source_id ~ '^[0-9]{1,18}$'
                                                        THEN q.source_id END)::bigint
    LEFT JOIN public.wallet_entries o ON o.id = w.refund_of_entry_id
    LEFT JOIN public.profiles payeur ON payeur.id = o.beneficiaire_id
   WHERE q.id = p_ligne AND q.raison = 'remboursement_manque';
$$;

-- ---------------------------------------------------------------------------
-- 4. La liste "Seances a decider" rend aussi les sommes a remettre
--    (corps de 20261218600100 recopie ; seul ajout : la cle 'manques')
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.paie_seances_a_regler()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() IN ('admin', 'accountant'), false) THEN
    RAISE EXCEPTION 'seances a regler reservees a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    -- La capacite de decider, lue par l'ecran (jamais le role).
    'peutDecider', coalesce(public.app_role() = 'admin', false),
    -- H13-EXAMEN : un cours conteste ou signale, examen ouvert, entre dans
    -- la file comme un cours dont la paie attend.
    'seances', coalesce((
      SELECT pg_catalog.jsonb_agg(private.h1s_seance_json(x.sid) ORDER BY x.debut, x.sid)
        FROM (SELECT s.id AS sid, s.started_at AS debut
                FROM public.tresorerie_a_reprendre q
                JOIN public.sessions s ON s.id::text = q.source_id
               WHERE q.source_type = 'prestation' AND q.traite_le IS NULL
              UNION
              SELECT s.id, s.started_at
                FROM public.paie_examens e
                JOIN public.sessions s ON s.id = e.session_id
               WHERE e.statut = 'ouvert') x), '[]'::jsonb),
    -- H16-TER : les sommes qui manquaient a un remboursement, a remettre par la direction,
    -- de la plus ancienne a la plus recente ; une ligne fermee n'y revient jamais.
    'manques', coalesce((
      SELECT pg_catalog.jsonb_agg(private.h16ter_manque_json(q.id) ORDER BY q.manque_constate_le, q.id)
        FROM public.tresorerie_a_reprendre q
       WHERE q.raison = 'remboursement_manque' AND q.traite_le IS NULL), '[]'::jsonb));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Le geste : "J'ai remis la somme"
-- ---------------------------------------------------------------------------
-- La direction (compte valide, double verification : la garde des gestes de cette liste)
-- dit qu'elle a remis la somme. Dans la meme transaction, une seule fois : l'apport de la
-- direction, un mouvement entrant dans la tresorerie libre du montant exact de la ligne (le
-- grand livre existant : source 'correction', motif obligatoire, regle
-- 'h16ter_apport_direction', la ligne en source_id ; sa cle unique interdit un second
-- apport pour la meme ligne) ; la ligne se ferme en ecrivant qui, quand, la phrase, la cle du
-- geste et l'apport ; une ligne d'audit. Puis la reprise de H16-BIS paie les seances qui
-- attendaient faute d'argent (son echec n'annule jamais l'apport ni la fermeture).
-- Idempotent : une ligne deja fermee (le meme geste rejoue avec sa cle, ou un autre geste
-- arrive le premier) est rendue telle qu'elle est, avec 'deja' vrai, sans rien ecrire et
-- sans erreur. Aucun montant n'est saisi : celui de la ligne.
CREATE OR REPLACE FUNCTION public.paie_remboursement_somme_remise(p_ligne bigint, p_cle_idempotence uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v public.tresorerie_a_reprendre;
  v_zone text;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_motif text;
  v_apport uuid;
  v_payees integer := 0;
BEGIN
  PERFORM private.h1s_garde_decision();
  IF p_ligne IS NULL OR p_cle_idempotence IS NULL THEN
    RAISE EXCEPTION 'ligne_ou_cle_absente : la ligne et la cle du geste sont exigees ; rien n''est ecrit'
      USING ERRCODE = '22023';
  END IF;
  SELECT q.* INTO v FROM public.tresorerie_a_reprendre q
   WHERE q.id = p_ligne AND q.raison = 'remboursement_manque'
   FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'manque_introuvable : cette ligne n''est pas une somme a remettre ; rien n''est ecrit'
      USING ERRCODE = '22023';
  END IF;
  IF v.traite_le IS NOT NULL THEN
    -- Deja remise : qui et quand, tels qu'ecrits sur la ligne ; rien de plus.
    RETURN private.h16ter_manque_json(p_ligne) || pg_catalog.jsonb_build_object('deja', true);
  END IF;
  -- L'heure du fuseau comptable ; un reglage illisible ne bloque pas le geste (UTC, dit).
  v_zone := private.bf1_fuseau_comptable();
  -- Valide par app_private.fuseau_connu, jamais par la vue des fuseaux (H28, ~300 ms par lecture).
  IF NOT app_private.fuseau_connu(v_zone) THEN
    v_zone := 'UTC';
  END IF;
  v_motif := pg_catalog.left(
    'Somme remise par ' || coalesce(private.h1s_nom(auth.uid()), 'la direction')
    || ' le ' || pg_catalog.to_char(v_maintenant AT TIME ZONE v_zone, 'DD/MM/YYYY')
    || U&' \00e0 ' || pg_catalog.to_char(v_maintenant AT TIME ZONE v_zone, 'HH24:MI')
    || CASE WHEN v_zone = 'UTC' THEN ' (UTC)' ELSE '' END
    || U&' ; apport \00e9crit dans la tr\00e9sorerie libre.', 500);
  -- Le verrou de la caisse (celui des paies et des remboursements) : l'apport et la reprise
  -- qui suit lisent des soldes stables. Ordre des verrous : la ligne, puis la caisse ; aucun
  -- autre chemin ne prend la caisse puis cette ligne.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('h16_caisse_des_familles', 0));
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
      survenu_le, source_type, regle, source_id, motif, note, cree_par)
  VALUES ('tresorerie_libre', 'entree', v.manque_ref_minor, 'USD', v.manque_ref_minor, 'USD', v_maintenant,
          'correction', 'h16ter_apport_direction', v.id::text,
          'H16-TER : apport de la direction, la somme qui manquait a un remboursement a une famille',
          pg_catalog.left(pg_catalog.format(
            'somme a remettre %s, remboursement %s : %s remis par la direction (USD, unite mineure), cle du geste %s',
            v.id, v.source_id, v.manque_ref_minor, p_cle_idempotence), 500),
          auth.uid())
  ON CONFLICT (source_type, source_id, regle, coffre, sens) DO NOTHING
  RETURNING id INTO v_apport;
  IF v_apport IS NULL THEN
    -- Impossible tant que la ligne est ouverte (l'apport ne s'ecrit qu'avec sa fermeture) ;
    -- s'il existe, il est repris, jamais double.
    SELECT m.id INTO v_apport FROM public.tresorerie_mouvements m
     WHERE m.source_type = 'correction' AND m.source_id = v.id::text AND m.regle = 'h16ter_apport_direction'
       AND m.coffre = 'tresorerie_libre' AND m.sens = 'entree';
  END IF;
  UPDATE public.tresorerie_a_reprendre q
     SET traite_le = v_maintenant, traite_par = auth.uid(), traite_motif = v_motif,
         remise_cle = p_cle_idempotence, manque_apport_id = v_apport
   WHERE q.id = p_ligne AND q.traite_le IS NULL;
  PERFORM public.log_sensitive_access('tresorerie_remboursement_somme_remise', 'tresorerie_a_reprendre',
    p_ligne::text,
    pg_catalog.jsonb_build_object(
      'quoi', 'la direction dit avoir remis la somme qui manquait a la tresorerie libre ; l''apport y est ecrit',
      'manqueMineur', v.manque_ref_minor, 'devise', 'USD',
      'remboursement', v.source_id, 'cle', p_cle_idempotence, 'apport', v_apport));
  -- La paie qui attendait faute d'argent repart sans autre geste : la reprise de H16-BIS (la
  -- meme qu'a l'arrivee d'un paiement). Son echec n'annule ni l'apport ni la fermeture.
  BEGIN
    v_payees := private.h16bis_reprendre_paies(v_apport, 'apport_direction');
  EXCEPTION WHEN OTHERS OR query_canceled THEN
    RAISE WARNING 'H16-TER : reprise des paies non faite apres l''apport % (% %) ; l''apport reste ecrit, les seances gardent leur cause',
      v_apport, SQLSTATE, SQLERRM;
  END;
  RETURN private.h16ter_manque_json(p_ligne)
    || pg_catalog.jsonb_build_object('deja', false, 'seancesPayees', coalesce(v_payees, 0));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
BEGIN
  -- Privees : rien hors postgres.
  FOREACH v_f IN ARRAY ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)',
      'private.h16bis_reprendre_paies(uuid,text)',
      'private.h16ter_manque_json(bigint)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
  -- Publiques : un compte connecte seulement (la garde dit qui entre) ; jamais anon.
  FOREACH v_f IN ARRAY ARRAY[
      'public.paie_seances_a_regler()',
      'public.paie_remboursement_somme_remise(bigint,uuid)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END;
$droits$;

COMMENT ON FUNCTION private.h16ter_manque_json(bigint) IS
  'H16-TER (pilote, 19/12/2026) : une somme qui manquait a un remboursement, telle que la lit la direction (remboursement, manque, famille, moment, et qui l''a dite remise).';
COMMENT ON FUNCTION public.paie_remboursement_somme_remise(bigint, uuid) IS
  'H16-TER (pilote, 19/12/2026) : "J''ai remis la somme" ; la direction (double verification) ecrit l''apport du montant exact de la ligne dans la tresorerie libre (une fois), ferme la ligne en ecrivant qui et quand, puis la reprise de H16-BIS paie les seances qui attendaient l''argent ; idempotent (deja : vrai).';

-- ---------------------------------------------------------------------------
-- 7. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
  v_def text;
BEGIN
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass
     AND c.conname = 'tresorerie_a_reprendre_raison_check';
  IF v_def IS NULL OR pg_catalog.strpos(v_def, 'remboursement_manque') = 0
     OR pg_catalog.strpos(v_def, 'fonds_insuffisants') = 0
     OR pg_catalog.strpos(v_def, 'montant_prestation_insuffisant') = 0
     OR pg_catalog.strpos(v_def, 'taux_change_absent') = 0 THEN
    RAISE EXCEPTION 'H16-TER postflight : CHECK des raisons incomplet';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass
                    AND c.conname IN ('tresorerie_a_reprendre_manque_check', 'tresorerie_a_reprendre_fonds_check',
                                      'tresorerie_a_reprendre_check', 'tresorerie_a_reprendre_source_type_check')
                  HAVING count(*) = 4) THEN
    RAISE EXCEPTION 'H16-TER postflight : une contrainte de la file manque';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.tresorerie_a_reprendre'::regclass) THEN
    RAISE EXCEPTION 'H16-TER postflight : RLS inactive sur tresorerie_a_reprendre';
  END IF;
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'private.h16bis_couvrir_remboursement(bigint,text)'::regprocedure),
                       'private.notifier_direction(''somme_a_remettre''') = 0
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'private.h16bis_reprendre_paies(uuid,text)'::regprocedure),
                          'apport_direction') = 0
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'public.paie_seances_a_regler()'::regprocedure),
                          'private.h16ter_manque_json(') = 0
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'public.paie_remboursement_somme_remise(bigint,uuid)'::regprocedure),
                          'private.h16bis_reprendre_paies(v_apport, ''apport_direction'')') = 0 THEN
    RAISE EXCEPTION 'H16-TER postflight : une fonction remplacee n''a pas son nouveau corps';
  END IF;
  -- La reprise a l'arrivee d'un paiement passe toujours par la fonction remplacee.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.tresorerie_mouvements'::regclass
                    AND t.tgname = 'tresorerie_mouvements_h16bis_reprise' AND t.tgenabled = 'O')
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'private.h16bis_apres_entree()'::regprocedure),
                          'private.h16bis_reprendre_paies(') = 0 THEN
    RAISE EXCEPTION 'H16-TER postflight : la reprise a l''arrivee d''un paiement n''est plus branchee';
  END IF;
  -- La ligne fermee porte son apport ; l'avis est admis, sans courriel, avec son push.
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass AND c.conname = 'tresorerie_a_reprendre_manque_check';
  IF v_def IS NULL OR pg_catalog.strpos(v_def, 'manque_apport_id IS NOT NULL') = 0 THEN
    RAISE EXCEPTION 'H16-TER postflight : la contrainte des sommes a remettre ne porte pas l''apport';
  END IF;
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_evenement_check';
  IF v_def IS NULL OR pg_catalog.strpos(v_def, '''somme_a_remettre''') = 0
     OR pg_catalog.strpos(v_def, '''paie_contestation_deposee''') = 0
     OR pg_catalog.strpos(v_def, '''seance_annulee''') = 0 THEN
    RAISE EXCEPTION 'H16-TER postflight : CHECK des evenements de notification incomplet';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.notification_courriel c
                  WHERE c.evenement = 'somme_a_remettre' AND c.portee = '*' AND NOT c.courriel)
     OR EXISTS (SELECT 1 FROM private.notification_courriel c
                 WHERE c.evenement = 'somme_a_remettre' AND c.courriel)
     OR NOT EXISTS (SELECT 1 FROM private.push_evenements e
                     WHERE e.evenement = 'somme_a_remettre' AND e.categorie = 'paiements')
     OR NOT private.notification_avec_push('somme_a_remettre', 'direction')
     OR private.notification_avec_courriel('somme_a_remettre', 'direction') THEN
    RAISE EXCEPTION 'H16-TER postflight : l''avis somme_a_remettre n''est pas route en cloche et push sans courriel';
  END IF;
  IF 'somme_a_remettre' = ANY (private.app_config_liste('courriels.repli_sans_push')) THEN
    RAISE EXCEPTION 'H16-TER postflight : l''avis somme_a_remettre ne doit jamais partir par courriel de repli';
  END IF;
  -- Le plancher des remboursements passe toujours par la fonction remplacee.
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'public.x217_alimenter_wallet_entry()'::regprocedure),
                       'private.h16bis_couvrir_remboursement(') = 0 THEN
    RAISE EXCEPTION 'H16-TER postflight : le remboursement ne passe plus par le plancher';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)',
      'private.h16bis_reprendre_paies(uuid,text)',
      'private.h16ter_manque_json(bigint)',
      'public.paie_seances_a_regler()',
      'public.paie_remboursement_somme_remise(bigint,uuid)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR (EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro')
           AND pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE')) THEN
      RAISE EXCEPTION 'H16-TER postflight : % executable par anon ou agent_ro', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_f) AND p.prosecdef
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'H16-TER postflight : % sans SECURITY DEFINER ou sans search_path vide', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)',
      'private.h16bis_reprendre_paies(uuid,text)',
      'private.h16ter_manque_json(bigint)'] LOOP
    IF pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H16-TER postflight : % executable hors postgres', v_f;
    END IF;
  END LOOP;
  IF NOT pg_catalog.has_function_privilege('authenticated', 'public.paie_seances_a_regler()', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated',
              'public.paie_remboursement_somme_remise(bigint,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H16-TER postflight : la liste ou le geste ne s''ouvrent pas a un compte connecte';
  END IF;
END;
$postflight$;
