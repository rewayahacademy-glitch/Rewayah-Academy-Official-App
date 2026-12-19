-- H16-BIS (19/12/2026) : qui doit etre paye l'est des que l'argent arrive ; qui doit etre
-- rembourse l'est sans faire passer la caisse sous zero.
-- Lot confie par le pilote ; regle Q11 du directeur (18/12/2026, DIRECTEUR-2026-12-18-MATIN.md) ;
-- carte des consequences : docs/current/HARMONISATION-2026-12-17/H16BIS-REPRISE.md.
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote) :
--   Aucune suppression de ligne, aucun vidage, aucune suppression d'objet, aucune
--   reecriture de contrainte. Aucune ligne existante n'est modifiee ni ajoutee a
--   l'installation : la reprise ne joue qu'aux entrees d'argent qui suivent.
--   Trois fonctions privees nouvelles (aucun droit hors postgres), un declencheur nouveau
--   sur public.tresorerie_mouvements (apres insertion, entrees d'argent dans les fonds
--   clients engages seulement), deux fonctions existantes remplacees en entier
--   (CREATE OR REPLACE, en repartant du dernier corps : celui de 20261012120101, jamais
--   remplace depuis).
--   Depend de H16-CAISSE (20261219100000) : private.h16_solde_ref, private.h16_fonds_actuel,
--   la cause 'fonds_insuffisants' de la file, le verrou de la caisse.
--
-- PREFLIGHT (verifie par le bloc 0, qui refuse d'installer sur un autre corps) :
--   md5(prosrc) du corps actuel de chaque fonction remplacee, calcule sur une base neuve
--   (stub_auth.sql puis toutes les migrations de main du 19/12/2026, Postgres 16) ; a
--   comparer a la production avant d'installer :
--     public.x217_alimenter_wallet_entry()                 19c1b7d5707e6f344d7837145d0e4363
--     public.x217_alimenter_wallet_entry_reprise(bigint)   c42a0788394bcc9429664b2ccc44a0b0
--   (md5(pg_get_functiondef) au meme moment : 7f76ae28cb90914cc15b4056ad99f4a8 et
--   7276c28c84c4fc7526e681c7d1e676e8 ; proacl {postgres=X/postgres} pour les deux.)
-- ===========================================================================
--
-- 1. La paie repart seule a l'arrivee de l'argent.
--    Chaque fois que de l'argent entre dans les fonds clients engages (encaissement d'une
--    recharge ou d'un paiement saisi par la direction, credit rendu apres un remboursement
--    refuse, entree ecrite en retard par la reprise de la tresorerie, correction de paie a
--    la baisse : toute entree qui n'est pas un transfert interne), le declencheur
--    tresorerie_mouvements_h16bis_reprise appelle private.h16bis_reprendre_paies : sous le
--    verrou de la caisse, les seances dont la paie attend faute d'argent (cause en cours
--    'fonds_insuffisants') sont reprises de la plus ancienne a la plus recente, avec la
--    fonction du bouton "Reessayer la paie de cette seance" (private.h1s_traiter_seance,
--    celle de public.paie_seance_reprendre et de la reprise groupee), jusqu'a la premiere
--    qui manque encore d'argent. Une ligne fermee par la direction (abandonnee) ne se rouvre
--    jamais ; une seance dont une ligne a ete abandonnee n'est jamais payee seule. Une
--    seance que quelqu'un traite au meme moment est laissee (elle n'attend personne).
--    La reprise ne bloque jamais l'entree d'argent : chaque seance est essayee dans son
--    propre sous-bloc, et toute la reprise dans un autre ; en cas d'echec, l'entree reste
--    ecrite et la seance garde sa cause.
--    Sur la ligne de la file fermee : traite_systeme 'reprise automatique (H16-BIS)',
--    traite_motif "Paie de la seance ecrite automatiquement le JJ/MM/AAAA a HH:MI, a
--    l'arrivee d'un paiement." ; une ligne audit_logs par seance payee.
--    Aucun reglage : la regle est decidee (pilote, 19/12) ; aucun reglage de app_config n'en
--    parle.
--
-- 2. Les remboursements aux familles respectent le plancher et le verrou de la caisse.
--    Branche remboursement de public.x217_alimenter_wallet_entry et de sa reprise : sous le
--    meme verrou que la paie, si les fonds clients engages ne couvrent pas le remboursement,
--    ce qui manque est pris sur la tresorerie libre (un transfert interne, comme pour la
--    paie) ; les fonds clients engages ne passent jamais sous zero. Un remboursement du
--    n'est jamais refuse (decision du pilote, interet de la famille) : si la tresorerie
--    libre ne suffit pas, elle est prise quand meme et passe sous zero de ce qui manquait ;
--    ce manque, la somme a reprendre par la direction, s'ecrit sur le transfert (note), dans
--    audit_logs ('tresorerie_remboursement_manque') et dans une NOTICE. Il ne s'ecrit pas dans
--    la file public.tresorerie_a_reprendre : sa contrainte tresorerie_a_reprendre_fonds_check
--    reserve 'fonds_insuffisants' aux seances, et la changer demanderait une reecriture de
--    contrainte que ce lot n'a pas le droit de faire (rapport H16BIS-REPRISE.md, par. 0).
--    Une tresorerie libre sous zero ne paie jamais une seance (private.h16_couvrir ne prend
--    que sa part positive).

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v record;
  v_src text;
BEGIN
  IF pg_catalog.to_regclass('public.tresorerie_a_reprendre') IS NULL
     OR pg_catalog.to_regclass('public.tresorerie_mouvements') IS NULL
     OR pg_catalog.to_regclass('public.wallet_entries') IS NULL
     OR pg_catalog.to_regclass('public.sessions') IS NULL THEN
    RAISE EXCEPTION 'H16-BIS : tables de la tresorerie absentes';
  END IF;
  -- H16-CAISSE installe : sa colonne, sa cause et ses fonctions.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                  WHERE a.attrelid = 'public.tresorerie_a_reprendre'::regclass
                    AND a.attname = 'fonds_constate_le' AND NOT a.attisdropped)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                     WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass
                       AND c.conname = 'tresorerie_a_reprendre_raison_check'
                       AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), 'fonds_insuffisants') > 0) THEN
    RAISE EXCEPTION 'H16-BIS : H16-CAISSE (20261219100000) doit etre installe d''abord';
  END IF;
  FOREACH v_src IN ARRAY ARRAY[
      'private.h16_solde_ref(text)', 'private.h16_couvrir(bigint,text,text,text)',
      'private.h16_fonds_actuel(uuid)', 'private.h1s_traiter_seance(uuid,uuid,text)',
      'private.h1s_deja_payee(text)', 'private.bf1_fuseau_comptable()',
      'public.x217_montant_ref(bigint,text,timestamptz)',
      'public.log_sensitive_access(text,text,text,jsonb)'] LOOP
    IF pg_catalog.to_regprocedure(v_src) IS NULL THEN
      RAISE EXCEPTION 'H16-BIS : % absente', v_src;
    END IF;
  END LOOP;
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'private.h16_couvrir(bigint,text,text,text)'::regprocedure),
                       'h16_caisse_des_familles') = 0 THEN
    RAISE EXCEPTION 'H16-BIS : le verrou de la caisse de H16-CAISSE est introuvable';
  END IF;
  -- Chaque fonction remplacee porte le corps relu (md5(prosrc)), ou deja la marque H16-BIS
  -- (rejeu de ce fichier).
  FOR v IN SELECT * FROM (VALUES
      ('public.x217_alimenter_wallet_entry()', '19c1b7d5707e6f344d7837145d0e4363'),
      ('public.x217_alimenter_wallet_entry_reprise(bigint)', 'c42a0788394bcc9429664b2ccc44a0b0')) AS t(f, m)
  LOOP
    IF pg_catalog.to_regprocedure(v.f) IS NULL THEN
      RAISE EXCEPTION 'H16-BIS : % absente', v.f;
    END IF;
    SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f);
    IF pg_catalog.md5(v_src) <> v.m AND pg_catalog.strpos(v_src, 'H16-BIS') = 0 THEN
      RAISE EXCEPTION 'H16-BIS : % a change (md5(prosrc) %), relire avant de remplacer',
        v.f, pg_catalog.md5(v_src);
    END IF;
  END LOOP;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Un remboursement couvert sous le verrou de la caisse
-- ---------------------------------------------------------------------------
-- Couvre la sortie d'un remboursement de p_besoin_ref (USD, unite mineure) des fonds clients
-- engages : sous le verrou de la caisse (celui de la paie, H16-CAISSE), si la caisse ne
-- suffit pas, tout ce qui manque est pris sur la tresorerie libre (un transfert interne,
-- ecrit maintenant), meme si elle ne suffit pas : un remboursement du n'est jamais refuse.
-- Rend la part que la tresorerie libre n'avait pas (la somme a reprendre par la direction),
-- 0 sinon ; quand elle est positive, elle est ecrite dans la note du transfert et dans
-- audit_logs. Apres la sortie qui suit, les fonds clients engages sont a zero au moins.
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
  END IF;
  RETURN v_manque;
END;
$$;

-- ---------------------------------------------------------------------------
-- 2. La reprise des paies qui attendent l'argent
-- ---------------------------------------------------------------------------
-- p_origine : le mouvement qui fait entrer l'argent ; p_origine_type : son source_type.
-- Rend le nombre de seances dont la paie vient d'etre ecrite. lock_timeout borne toute
-- attente de verrou (le verrou de la caisse tenu par une autre paie, ou une autre reprise) :
-- une reprise qui attendrait plus de 5 secondes s'arrete (le declencheur la rattrape),
-- l'entree d'argent reste ecrite, et les seances attendent l'argent suivant ou le bouton.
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

-- Le declencheur : toute entree d'argent dans les fonds clients engages qui n'est pas un
-- transfert interne. La reprise ne bloque jamais l'entree : tout echec (verrou trop long,
-- erreur, delai de l'instruction) est rattrape ici, l'entree reste ecrite.
CREATE OR REPLACE FUNCTION private.h16bis_apres_entree()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  BEGIN
    PERFORM private.h16bis_reprendre_paies(NEW.id, NEW.source_type);
  EXCEPTION WHEN OTHERS OR query_canceled THEN
    RAISE WARNING 'H16-BIS : reprise des paies non faite a l''arrivee de % (% %) ; l''entree reste ecrite, les seances gardent leur cause',
      NEW.id, SQLSTATE, SQLERRM;
  END;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE TRIGGER tresorerie_mouvements_h16bis_reprise
  AFTER INSERT ON public.tresorerie_mouvements
  FOR EACH ROW
  WHEN (NEW.coffre = 'fonds_clients_engages' AND NEW.sens = 'entree' AND NEW.source_type <> 'transfert_interne')
  EXECUTE FUNCTION private.h16bis_apres_entree();

-- ---------------------------------------------------------------------------
-- 3. Les deux chemins du remboursement (corps de 20261012120101, branche remboursement
--    sous le plancher ; le reste mot pour mot)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.x217_alimenter_wallet_entry()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE v_type text; v_sens text; v_coffre text; v_source_type text; v_ref bigint;
        v_amount bigint; v_currency text; v_occurred timestamptz; v_id text;
BEGIN
  IF TG_OP='UPDATE' THEN
    IF OLD.confirme_par_prestataire_le IS NOT NULL THEN RETURN NEW; END IF;
  END IF;
  IF NEW.confirme_par_prestataire_le IS NULL THEN RETURN NEW; END IF;
  IF NEW.reference_type='credit' THEN
    v_type:='encaissement'; v_sens:='entree'; v_coffre:='fonds_clients_engages';
  ELSIF NEW.reference_type='refund' THEN
    v_type:='remboursement'; v_sens:='sortie'; v_coffre:='fonds_clients_engages';
    IF NOT EXISTS (SELECT 1 FROM public.wallet_entries original
       WHERE original.id=NEW.refund_of_entry_id AND original.reference_type='credit'
         AND original.confirme_par_prestataire_le IS NOT NULL
         AND original.wallet_id=NEW.wallet_id AND original.currency=NEW.currency)
       OR NEW.amount_minor<=0
       OR NEW.amount_minor > (SELECT original.amount_minor - coalesce(sum(refund.amount_minor),0)
          FROM public.wallet_entries original LEFT JOIN public.wallet_entries refund
            ON refund.refund_of_entry_id=original.id AND refund.reference_type='refund'
           AND refund.confirme_par_prestataire_le IS NOT NULL AND refund.id<>NEW.id
          WHERE original.id=NEW.refund_of_entry_id GROUP BY original.amount_minor) THEN
      RAISE EXCEPTION 'remboursement_source_invalide' USING ERRCODE='23514';
    END IF;
  ELSE RETURN NEW;
  END IF;
  IF NEW.amount_minor<=0 THEN
    PERFORM public.x217_mettre_en_file(v_type,NEW.id::text,'montant_invalide');
    RETURN NEW;
  END IF;
  v_ref:=public.x217_montant_ref(abs(NEW.amount_minor),NEW.currency,NEW.confirme_par_prestataire_le);
  IF v_ref IS NULL THEN
    PERFORM public.x217_mettre_en_file(v_type,NEW.id::text,'taux_change_absent');
    RETURN NEW;
  END IF;
  IF v_ref<=0 THEN
    PERFORM public.x217_mettre_en_file(v_type,NEW.id::text,'montant_invalide');
    RETURN NEW;
  END IF;
  -- H16-BIS (pilote, 19/12/2026) : un remboursement sort des fonds clients engages sous le
  -- verrou de la caisse et sans jamais les faire passer sous zero ; ce qui manque est pris
  -- sur la tresorerie libre ; il n'est jamais refuse (private.h16bis_couvrir_remboursement).
  IF v_type='remboursement' AND NOT EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
       WHERE m.source_type='remboursement' AND m.source_id=NEW.id::text
         AND m.regle='confirmation_prestataire' AND m.coffre='fonds_clients_engages' AND m.sens='sortie') THEN
    PERFORM private.h16bis_couvrir_remboursement(v_ref,NEW.id::text);
  END IF;
  INSERT INTO public.tresorerie_mouvements
    (coffre,sens,montant_minor,devise,montant_ref_minor,devise_ref,survenu_le,
     source_type,regle,source_id,cree_par)
  VALUES(v_coffre,v_sens,abs(NEW.amount_minor),NEW.currency,v_ref,'USD',
    NEW.confirme_par_prestataire_le,v_type,'confirmation_prestataire',NEW.id::text,NULL)
  ON CONFLICT(source_type,source_id,regle,coffre,sens) DO NOTHING;
  RETURN NEW;
END;
$function$;

-- Reutilise le meme chemin transactionnel et la meme cle de deduplication que le declencheur.
CREATE OR REPLACE FUNCTION public.x217_alimenter_wallet_entry_reprise(p_id bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE v_entry public.wallet_entries%ROWTYPE; v_ref bigint;
BEGIN
  SELECT * INTO v_entry FROM public.wallet_entries WHERE id=p_id;
  IF NOT FOUND OR v_entry.confirme_par_prestataire_le IS NULL THEN RETURN; END IF;
  IF v_entry.reference_type='credit' THEN
    INSERT INTO public.tresorerie_mouvements(coffre,sens,montant_minor,devise,montant_ref_minor,devise_ref,survenu_le,source_type,regle,source_id)
    VALUES('fonds_clients_engages','entree',abs(v_entry.amount_minor),v_entry.currency,
      public.x217_montant_ref(abs(v_entry.amount_minor),v_entry.currency,v_entry.confirme_par_prestataire_le),'USD',
      v_entry.confirme_par_prestataire_le,'encaissement','confirmation_prestataire',v_entry.id::text)
    ON CONFLICT(source_type,source_id,regle,coffre,sens) DO NOTHING;
  ELSIF v_entry.reference_type='refund' THEN
    -- H16-BIS : le meme plancher et le meme verrou que le declencheur ; une sortie deja
    -- ecrite ne se recouvre pas ; sans taux de change, rien n'est ecrit (la ligne de la file
    -- reste ouverte).
    v_ref:=public.x217_montant_ref(abs(v_entry.amount_minor),v_entry.currency,v_entry.confirme_par_prestataire_le);
    IF v_ref IS NULL OR v_ref<=0 THEN RETURN; END IF;
    IF NOT EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
         WHERE m.source_type='remboursement' AND m.source_id=v_entry.id::text
           AND m.regle='confirmation_prestataire' AND m.coffre='fonds_clients_engages' AND m.sens='sortie') THEN
      PERFORM private.h16bis_couvrir_remboursement(v_ref,v_entry.id::text);
    END IF;
    INSERT INTO public.tresorerie_mouvements(coffre,sens,montant_minor,devise,montant_ref_minor,devise_ref,survenu_le,source_type,regle,source_id)
    VALUES('fonds_clients_engages','sortie',abs(v_entry.amount_minor),v_entry.currency,
      v_ref,'USD',
      v_entry.confirme_par_prestataire_le,'remboursement','confirmation_prestataire',v_entry.id::text)
    ON CONFLICT(source_type,source_id,regle,coffre,sens) DO NOTHING;
  END IF;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)',
      'private.h16bis_reprendre_paies(uuid,text)',
      'private.h16bis_apres_entree()',
      'public.x217_alimenter_wallet_entry()',
      'public.x217_alimenter_wallet_entry_reprise(bigint)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
END;
$droits$;

COMMENT ON FUNCTION private.h16bis_reprendre_paies(uuid, text) IS
  'H16-BIS (pilote, 19/12/2026) : a chaque entree d''argent dans les fonds clients engages, reprend les paies en attente faute d''argent, de la plus ancienne seance a la plus recente, par private.h1s_traiter_seance (le bouton "Reessayer la paie"), jusqu''a ce que l''argent manque de nouveau ; jamais une ligne abandonnee ; ne bloque jamais l''entree.';
COMMENT ON FUNCTION private.h16bis_couvrir_remboursement(bigint, text) IS
  'H16-BIS (pilote, 19/12/2026) : un remboursement sort des fonds clients engages sous le verrou de la caisse, sans les faire passer sous zero ; ce qui manque est pris sur la tresorerie libre, meme au-dela de son solde (un remboursement du n''est jamais refuse) ; rend la somme a reprendre par la direction.';
COMMENT ON TRIGGER tresorerie_mouvements_h16bis_reprise ON public.tresorerie_mouvements IS
  'H16-BIS : toute entree d''argent dans les fonds clients engages (hors transfert interne) reprend les paies qui attendent l''argent.';

-- ---------------------------------------------------------------------------
-- 5. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.x217_alimenter_wallet_entry()',
                             'public.x217_alimenter_wallet_entry_reprise(bigint)'] LOOP
    IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                           WHERE p.oid = pg_catalog.to_regprocedure(v_f)),
                         'private.h16bis_couvrir_remboursement(') = 0 THEN
      RAISE EXCEPTION 'H16-BIS postflight : % ne passe pas par le plancher', v_f;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.tresorerie_mouvements'::regclass
                    AND t.tgname = 'tresorerie_mouvements_h16bis_reprise' AND t.tgenabled = 'O'
                    AND t.tgfoid = 'private.h16bis_apres_entree()'::regprocedure) THEN
    RAISE EXCEPTION 'H16-BIS postflight : declencheur de reprise absent ou inactif';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.wallet_entries'::regclass
                    AND t.tgname = 'wallet_entries_tresorerie_confirmation' AND t.tgenabled = 'O'
                    AND t.tgfoid = 'public.x217_alimenter_wallet_entry()'::regprocedure) THEN
    RAISE EXCEPTION 'H16-BIS postflight : declencheur des encaissements absent ou inactif';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)',
      'private.h16bis_reprendre_paies(uuid,text)',
      'private.h16bis_apres_entree()',
      'public.x217_alimenter_wallet_entry()',
      'public.x217_alimenter_wallet_entry_reprise(bigint)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
       OR (EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro')
           AND pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE')) THEN
      RAISE EXCEPTION 'H16-BIS postflight : % executable hors postgres', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_f) AND p.prosecdef
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'H16-BIS postflight : % sans SECURITY DEFINER ou sans search_path vide', v_f;
    END IF;
  END LOOP;
END;
$postflight$;
