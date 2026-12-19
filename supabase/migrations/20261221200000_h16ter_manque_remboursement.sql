-- H16-TER (19/12/2026) : la somme qui manque a un remboursement devient une ligne de la file
-- de la direction, visible dans "Finance, Paie des enseignants, Seances a decider", avec une
-- phrase vraie et un seul geste : "J'ai remis la somme".
-- Decision du pilote du 19/12/2026 (regle 8 de CLAUDE.md) ; suite de H16-BIS
-- (20261220900000, rapport H16BIS-REPRISE.md, par. 0 et 5) ; regle Q11 du directeur
-- (18/12/2026, DIRECTEUR-2026-12-18-MATIN.md). Carte des consequences :
-- docs/current/HARMONISATION-2026-12-17/H16TER-MANQUE-REMBOURSEMENT.md.
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote) :
--   Mots d'effacement : exactement un dans tout le fichier, la suppression suivie de la
--   recreation immediate de la contrainte CHECK public.tresorerie_a_reprendre_raison_check
--   (section 1 ; seule exception admise par supabase/CLAUDE.md). La liste des raisons est
--   recopiee telle qu'elle est en production (empreinte verifiee par le bloc 0) et recoit
--   une valeur de plus : 'remboursement_manque'. Aucune autre contrainte n'est supprimee ;
--   aucune ligne n'est supprimee, videe, modifiee ni ajoutee a l'installation (aucune
--   reprise : en production, aucun remboursement n'a eu de manque, lu le 19/12 : 0 audit
--   'tresorerie_remboursement_manque', 0 transfert 'h16bis_complement_remboursement').
--   Six colonnes nullables ajoutees a public.tresorerie_a_reprendre (RLS deja active,
--   politique de lecture finance inchangee) et une contrainte CHECK ajoutee
--   (tresorerie_a_reprendre_manque_check).
--   Deux fonctions remplacees en entier (CREATE OR REPLACE, en repartant de leur corps
--   installe) : private.h16bis_couvrir_remboursement(bigint,text) (H16-BIS) et
--   public.paie_seances_a_regler() (H13). Deux fonctions nouvelles :
--   private.h16ter_manque_json(bigint) (aucun droit hors postgres) et
--   public.paie_remboursement_somme_remise(bigint,uuid) (le geste de la direction).
--
-- PREFLIGHT (verifie par le bloc 0, qui refuse d'installer sur un autre corps) :
--   md5(prosrc) du corps actuel, lu en production le 19/12/2026 (lecture seule) et identique
--   a une base neuve rejouee depuis main (Postgres 16) :
--     private.h16bis_couvrir_remboursement(bigint,text)   a4623897b8c0233175040bbca8c423ab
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
--      file) ; le remboursement n'est jamais refuse a cause d'elle.
--   2. "Seances a decider" (public.paie_seances_a_regler) rend ces lignes ouvertes sous la
--      cle 'manques', a la direction et a la comptabilite (la capacite finance deja employee
--      par cette liste) ; seule la direction peut decider ('peutDecider', inchange). Lire la
--      liste n'ecrit rien.
--   3. "J'ai remis la somme" (public.paie_remboursement_somme_remise) : la direction, compte
--      valide, double verification (private.h1s_garde_decision, la garde des gestes de cette
--      liste) ; la ligne se ferme en ecrivant sur elle qui et quand (traite_par, traite_le,
--      traite_motif "Somme remise par ... le JJ/MM/AAAA a HH:MI.") et la cle du geste ; une
--      ligne audit_logs 'tresorerie_remboursement_somme_remise'. Aucun mouvement d'argent
--      n'est ecrit : le geste constate ce que la direction a fait. Rejouer le geste (meme
--      cle ou non) sur une ligne fermee n'ecrit rien et rend la ligne telle qu'elle est.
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
      'public.log_sensitive_access(text,text,text,jsonb)'] LOOP
    IF pg_catalog.to_regprocedure(v_src) IS NULL THEN
      RAISE EXCEPTION 'H16-TER : % absente', v_src;
    END IF;
  END LOOP;
  -- Chaque fonction remplacee porte le corps relu (md5(prosrc)), ou deja la marque H16-TER
  -- (rejeu de ce fichier).
  FOR v IN SELECT * FROM (VALUES
      ('private.h16bis_couvrir_remboursement(bigint,text)', 'a4623897b8c0233175040bbca8c423ab'),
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
  ADD COLUMN IF NOT EXISTS remise_cle uuid;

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
-- quand, la phrase et la cle du geste. Chaque branche ecrit IS NOT NULL avant de comparer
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
          AND manque_foyer IS NULL AND manque_constate_le IS NULL AND remise_cle IS NULL)
        OR (raison = 'remboursement_manque' AND source_type = 'remboursement'
          AND manque_ref_minor IS NOT NULL AND manque_ref_minor > 0
          AND manque_rembourse_minor IS NOT NULL AND manque_rembourse_minor > 0
          AND manque_devise IS NOT NULL AND manque_devise ~ '^[A-Z]{3}$'
          AND manque_foyer IS NOT NULL AND manque_constate_le IS NOT NULL
          AND decision_debut IS NULL AND decision_fin IS NULL AND decision_montant_minor IS NULL
          AND decision_devise IS NULL AND decision_motif IS NULL AND abandon_motif IS NULL
          AND decide_par IS NULL AND decide_le IS NULL AND traite_systeme IS NULL
          AND ((traite_le IS NULL AND traite_par IS NULL AND traite_motif IS NULL AND remise_cle IS NULL)
            OR (traite_le IS NOT NULL AND traite_par IS NOT NULL AND traite_motif IS NOT NULL
                AND remise_cle IS NOT NULL))));
  END IF;
END;
$manque_check$;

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
      ON CONFLICT (source_type, source_id, raison) DO NOTHING;
    ELSE
      RAISE WARNING 'H16-TER : remboursement % : portefeuille illisible, le manque de % n''entre pas dans la file (note et audit ecrits)',
        p_source, v_manque;
    END IF;
  END IF;
  RETURN v_manque;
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
-- constate qu'elle a remis la somme. La ligne se ferme en ecrivant qui et quand ; une ligne
-- d'audit. Aucun mouvement d'argent n'est ecrit. Idempotent : une ligne deja fermee (le
-- meme geste rejoue avec sa cle, ou un autre geste arrive le premier) est rendue telle
-- qu'elle est, sans rien ecrire et sans erreur.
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
    RETURN private.h16ter_manque_json(p_ligne);
  END IF;
  -- L'heure du fuseau comptable ; un reglage illisible ne bloque pas le geste (UTC, dit).
  v_zone := private.bf1_fuseau_comptable();
  IF v_zone IS NULL OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_timezone_names z WHERE z.name = v_zone) THEN
    v_zone := 'UTC';
  END IF;
  v_motif := pg_catalog.left(
    'Somme remise par ' || coalesce(private.h1s_nom(auth.uid()), 'la direction')
    || ' le ' || pg_catalog.to_char(v_maintenant AT TIME ZONE v_zone, 'DD/MM/YYYY')
    || U&' \00e0 ' || pg_catalog.to_char(v_maintenant AT TIME ZONE v_zone, 'HH24:MI')
    || CASE WHEN v_zone = 'UTC' THEN ' (UTC).' ELSE '.' END, 500);
  UPDATE public.tresorerie_a_reprendre q
     SET traite_le = v_maintenant, traite_par = auth.uid(), traite_motif = v_motif,
         remise_cle = p_cle_idempotence
   WHERE q.id = p_ligne AND q.traite_le IS NULL;
  PERFORM public.log_sensitive_access('tresorerie_remboursement_somme_remise', 'tresorerie_a_reprendre',
    p_ligne::text,
    pg_catalog.jsonb_build_object(
      'quoi', 'la direction dit avoir remis la somme qui manquait a la tresorerie libre ; aucun mouvement d''argent n''est ecrit',
      'manqueMineur', v.manque_ref_minor, 'devise', 'USD',
      'remboursement', v.source_id, 'cle', p_cle_idempotence));
  RETURN private.h16ter_manque_json(p_ligne);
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
  'H16-TER (pilote, 19/12/2026) : "J''ai remis la somme" ; la direction (double verification) ferme la ligne en ecrivant qui et quand ; aucun mouvement d''argent ; idempotent.';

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
                       'H16-TER') = 0
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'public.paie_seances_a_regler()'::regprocedure),
                          'private.h16ter_manque_json(') = 0 THEN
    RAISE EXCEPTION 'H16-TER postflight : une fonction remplacee n''a pas son nouveau corps';
  END IF;
  -- Le plancher des remboursements passe toujours par la fonction remplacee.
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'public.x217_alimenter_wallet_entry()'::regprocedure),
                       'private.h16bis_couvrir_remboursement(') = 0 THEN
    RAISE EXCEPTION 'H16-TER postflight : le remboursement ne passe plus par le plancher';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)',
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
