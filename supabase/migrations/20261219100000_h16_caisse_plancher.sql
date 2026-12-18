-- H16-CAISSE (18/12/2026) : les fonds clients engages ne passent jamais sous zero.
-- Decision du directeur du 18/12/2026, Q11 (DIRECTEUR-2026-12-18-MATIN.md) : « le coffre
-- fonds des clients engages ne passe jamais sous zero ; ce qui manque est pris sur la
-- tresorerie libre ; s'il n'y a pas assez, la paie est refusee avec une phrase vraie a la
-- direction ». Carte des consequences : docs/current/HARMONISATION-2026-12-17/H16-CAISSE.md.
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote) :
--   Aucune suppression de ligne ni vidage. Une seule reecriture de CHECK (seule exception
--   admise ; le mot interdit y figure une fois, section 1) : la liste des raisons de
--   public.tresorerie_a_reprendre recoit 'fonds_insuffisants'.
--   Aucune ligne existante n'est modifiee ; aucune donnee de personne n'est ecrite.
--   Cinq colonnes nullables ajoutees a public.tresorerie_a_reprendre (RLS deja active,
--   politique de lecture finance inchangee).
--   Six fonctions privees nouvelles (aucun droit hors postgres). Six fonctions existantes
--   retouchees en place (remplacement d'ancres dans leur definition installee, comme
--   20261218600100) ; le preflight verifie l'empreinte md5(pg_get_functiondef) de chacune,
--   relue en production le 18/12 et identique au rejeu sur Postgres nu.
-- ===========================================================================
--
-- Les chemins de paie qui font sortir de l'argent des fonds clients engages (pg_proc de
-- production, lu le 18/12 : prosrc qui ecrit 'fonds_clients_engages' en sortie) :
--   1. private.pai_due_seance : la paie d'une seance (normale, remplacant et cours
--      partage au prorata H13, montant fixe ou duree retenue par la direction) ;
--   2. private.x217_remuneration_horaire : l'ancien calcul horaire (aucune regle en
--      production, garde au cas ou) ;
--   3. public.paie_examen_decider : la direction fixe le montant d'un cours conteste ou
--      signale (H13), un ecart positif ;
--   4. private.pai_corriger_politique_paie : la correction de decembre (PAIE-SUITE), un
--      ecart positif ; fonction lancee une fois par 20261211260000.
--   Hors lot, laisses tels quels (rapport H16) : le remboursement d'une famille
--   (public.x217_alimenter_wallet_entry et _reprise) sort aussi de ce coffre, sans plancher.
--
-- La regle, une seule fois (private.h16_couvrir) : sous un verrou de la caisse (une paie a
-- la fois), si le solde des fonds clients engages couvre la sortie, rien ne change ; sinon
-- le complement est pris sur la tresorerie libre (un transfert interne, ecrit maintenant) ;
-- si la tresorerie libre ne suffit pas non plus, rien n'est ecrit et la fonction rend ce
-- qui manque (USD, unite mineure, la devise de reference des soldes).
--
-- Une paie refusee (chemins 1 et 2) : la seance entre dans la file existante
-- (tresorerie_a_reprendre, motif 'fonds_insuffisants') avec ce qui est du, ce qui manque
-- et depuis quand ; la direction le lit dans « Seances a decider » (cause
-- 'fonds_insuffisants', geste « reprendre », le meme que paie_seance_reprendre) ;
-- l'enseignant lit dans ses revenus que la seance lui est due et que son versement
-- attend (attente 'direction', cle nouvelle 'attenteFonds'). Aucune reprise automatique
-- n'existe (cron relu le 18/12) : la direction reessaie depuis la file, ou par
-- reprendre_alimentation_tresorerie ; la paie s'ecrit alors si l'argent est la, et la
-- ligne se ferme comme toute ligne de la file (private.h1s_traiter_seance).
-- Chemin 3 : la decision est refusee (22023, 'fonds_insuffisants', DETAIL en JSON) ; rien
-- n'est ecrit, l'examen reste ouvert dans la file. Chemin 4 : la seance n'est pas corrigee
-- (comptee parmi les echecs, NOTICE), rien n'est ecrit.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  IF pg_catalog.to_regclass('public.tresorerie_a_reprendre') IS NULL
     OR pg_catalog.to_regclass('public.tresorerie_mouvements') IS NULL
     OR pg_catalog.to_regclass('public.paie_seance_enseignants') IS NULL
     OR pg_catalog.to_regclass('public.paie_seances_motifs') IS NULL
     OR pg_catalog.to_regclass('public.paie_examens') IS NULL THEN
    RAISE EXCEPTION 'H16-CAISSE : tables de la tresorerie ou de la paie absentes (H13 doit etre installe)';
  END IF;
  FOREACH v_def IN ARRAY ARRAY[
      'private.bf1_montant(bigint,text)', 'private.c29_enseignant_effectif_session(uuid)',
      'public.x217_mettre_en_file(text,text,text)', 'public.x217_montant_ref(bigint,text,timestamptz)',
      'private.h1s_traiter_seance(uuid,uuid,text)', 'public.paie_seance_reprendre(uuid)',
      'private.h13_examens_json(uuid)'] LOOP
    IF pg_catalog.to_regprocedure(v_def) IS NULL THEN
      RAISE EXCEPTION 'H16-CAISSE : % absente', v_def;
    END IF;
  END LOOP;
  -- Chaque fonction retouchee est celle relue en production le 18/12 (md5 identique au
  -- rejeu sur Postgres nu), ou porte deja la marque H16-CAISSE (rejeu de ce fichier).
  FOR v IN SELECT * FROM (VALUES
      ('private.pai_due_seance(uuid,public.politiques_commerciales)', '92c340c408f8684deb796b66f8d722e8'),
      ('private.x217_remuneration_horaire(uuid)', 'b9474845d36d7c2661c38f24cb8210ec'),
      ('public.paie_examen_decider(uuid,bigint,text)', '0e703a82697ef03c806efd20eb634da9'),
      ('private.pai_corriger_politique_paie(date)', '245bd0b230ed22fd796d75002537cd17'),
      ('private.h1s_seance_json(uuid)', '895812a424a9d46876fb124ae50c690f'),
      ('public.mes_revenus_enseignant(date)', 'bf355b4257d7993ac7ac9e888f60ab9f')) AS t(f, m)
  LOOP
    IF pg_catalog.to_regprocedure(v.f) IS NULL THEN
      RAISE EXCEPTION 'H16-CAISSE : % absente', v.f;
    END IF;
    v_def := pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v.f));
    IF pg_catalog.md5(v_def) <> v.m AND pg_catalog.strpos(v_def, 'H16-CAISSE') = 0 THEN
      RAISE EXCEPTION 'H16-CAISSE : % a change (md5 %), relire avant de remplacer',
        v.f, pg_catalog.md5(v_def);
    END IF;
  END LOOP;
END;
$preflight$;

-- Outil de la migration (detruit avec la session), le meme que 20261218600100 : remplace
-- une ancre unique dans la definition installee ; rien si le texte neuf y est deja.
CREATE OR REPLACE FUNCTION pg_temp.h16_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'H16-CAISSE : ancre trouvee % fois dans % (1 attendue) : %',
      v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. La file : le motif 'fonds_insuffisants' et ce qu'il porte
-- ---------------------------------------------------------------------------
-- Ce qui est du (dans la devise de la seance), ce qui manque (USD, unite mineure, la
-- devise de reference des soldes), quand le manque a ete constate pour la derniere fois,
-- et quand un essai de paie a commence pour la derniere fois (un essai qui s'arrete pour
-- une autre cause rend la ligne « depassee » : elle n'est plus la cause en cours).
ALTER TABLE public.tresorerie_a_reprendre
  ADD COLUMN IF NOT EXISTS fonds_du_minor bigint,
  ADD COLUMN IF NOT EXISTS fonds_devise text,
  ADD COLUMN IF NOT EXISTS fonds_manque_ref_minor bigint,
  ADD COLUMN IF NOT EXISTS fonds_constate_le timestamptz,
  ADD COLUMN IF NOT EXISTS fonds_essai_le timestamptz;

-- Reecriture du CHECK des raisons (seule exception admise) : la liste en place, plus
-- 'fonds_insuffisants'. Les 20 lignes de production (18/12) portent deux raisons de la
-- liste : la contrainte se valide.
ALTER TABLE public.tresorerie_a_reprendre
  DROP CONSTRAINT IF EXISTS tresorerie_a_reprendre_raison_check,
  ADD CONSTRAINT tresorerie_a_reprendre_raison_check CHECK (raison = ANY (ARRAY[
    'taux_change_absent'::text, 'regle_remuneration_absente'::text, 'duree_indeterminee'::text,
    'politique_allocation_absente'::text, 'montant_invalide'::text, 'debit_prestation_absent'::text,
    'devise_prestation_multiple'::text, 'montant_prestation_insuffisant'::text,
    'fonds_insuffisants'::text]));

DO $fonds_check$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass
                    AND c.conname = 'tresorerie_a_reprendre_fonds_check') THEN
    ALTER TABLE public.tresorerie_a_reprendre
      ADD CONSTRAINT tresorerie_a_reprendre_fonds_check CHECK (
        (raison <> 'fonds_insuffisants'
          AND fonds_du_minor IS NULL AND fonds_devise IS NULL AND fonds_manque_ref_minor IS NULL
          AND fonds_constate_le IS NULL AND fonds_essai_le IS NULL)
        OR (raison = 'fonds_insuffisants' AND source_type = 'prestation'
          AND fonds_du_minor > 0 AND fonds_devise ~ '^[A-Z]{3}$'
          AND fonds_manque_ref_minor > 0 AND fonds_constate_le IS NOT NULL));
  END IF;
END;
$fonds_check$;

COMMENT ON COLUMN public.tresorerie_a_reprendre.fonds_du_minor IS
  'H16-CAISSE : motif fonds_insuffisants, ce qui est du pour la seance (unite mineure de fonds_devise).';
COMMENT ON COLUMN public.tresorerie_a_reprendre.fonds_devise IS
  'H16-CAISSE : motif fonds_insuffisants, la devise de la paie de la seance.';
COMMENT ON COLUMN public.tresorerie_a_reprendre.fonds_manque_ref_minor IS
  'H16-CAISSE : motif fonds_insuffisants, ce qui manquait aux fonds clients engages et a la tresorerie libre (USD, unite mineure) au dernier essai.';
COMMENT ON COLUMN public.tresorerie_a_reprendre.fonds_constate_le IS
  'H16-CAISSE : motif fonds_insuffisants, le dernier essai de paie arrete faute d''argent.';
COMMENT ON COLUMN public.tresorerie_a_reprendre.fonds_essai_le IS
  'H16-CAISSE : motif fonds_insuffisants, le dernier essai de paie commence ; plus recent que fonds_constate_le, la ligne n''est plus la cause en cours.';

-- ---------------------------------------------------------------------------
-- 2. Les fonctions de la caisse
-- ---------------------------------------------------------------------------
-- Le solde d'un coffre, en USD (unite mineure), sur tous ses mouvements.
CREATE OR REPLACE FUNCTION private.h16_solde_ref(p_coffre text)
RETURNS bigint
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT coalesce(sum(CASE WHEN m.sens = 'entree' THEN m.montant_ref_minor
                           ELSE -m.montant_ref_minor END), 0)::bigint
    FROM public.tresorerie_mouvements m
   WHERE m.coffre = p_coffre;
$$;

-- Couvre une sortie de p_besoin_ref (USD, unite mineure) des fonds clients engages : rend
-- 0 quand la sortie peut s'ecrire (le complement eventuel est deja pris sur la tresorerie
-- libre), sinon ce qui manque, et rien n'est ecrit. Le verrou tient jusqu'a la fin de la
-- transaction : deux paies simultanees ne font jamais passer la caisse sous zero.
CREATE OR REPLACE FUNCTION private.h16_couvrir(p_besoin_ref bigint, p_regle text, p_source text, p_motif text)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_caisse bigint;
  v_libre bigint;
  v_complement bigint;
  v_transfert uuid;
  v_n integer;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_note text;
BEGIN
  IF p_besoin_ref IS NULL OR p_besoin_ref <= 0 OR p_source IS NULL
     OR p_regle IS NULL OR p_regle NOT IN ('h16_complement_paie', 'h16_complement_examen',
                                           'h16_complement_correction')
     OR pg_catalog.char_length(pg_catalog.btrim(coalesce(p_motif, ''))) = 0 THEN
    RAISE EXCEPTION 'h16_couvrir : besoin, regle, source ou motif invalide' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('h16_caisse_des_familles', 0));
  v_caisse := private.h16_solde_ref('fonds_clients_engages');
  IF v_caisse >= p_besoin_ref THEN
    RETURN 0;
  END IF;
  -- Apres la sortie, la caisse doit etre a zero au moins : le complement couvre tout ce
  -- qui manque (un solde deja negatif compris).
  v_complement := p_besoin_ref - v_caisse;
  v_libre := greatest(private.h16_solde_ref('tresorerie_libre'), 0);
  IF v_libre < v_complement THEN
    RETURN v_complement - v_libre;
  END IF;
  v_transfert := pg_catalog.gen_random_uuid();
  v_note := pg_catalog.format('caisse %s, sortie %s, complement %s (USD, unite mineure)',
                              v_caisse, p_besoin_ref, v_complement);
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
      survenu_le, transfert_id, source_type, regle, source_id, motif, note)
  VALUES ('tresorerie_libre', 'sortie', v_complement, 'USD', v_complement, 'USD', v_maintenant,
          v_transfert, 'transfert_interne', p_regle, p_source, p_motif, v_note),
         ('fonds_clients_engages', 'entree', v_complement, 'USD', v_complement, 'USD', v_maintenant,
          v_transfert, 'transfert_interne', p_regle, p_source, p_motif, v_note)
  ON CONFLICT (source_type, source_id, regle, coffre, sens) DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n <> 2 THEN
    -- Impossible par construction (la paie qui suit s'ecrit dans la meme transaction) :
    -- rien ne s'ecrit plutot qu'une caisse fausse.
    RAISE EXCEPTION 'h16_couvrir : complement deja ecrit pour % (%)', p_source, p_regle
      USING ERRCODE = '23505';
  END IF;
  RETURN 0;
END;
$$;

-- La seance entre (ou reste) dans la file faute d'argent : ce qui est du, ce qui manque,
-- maintenant. Une ligne fermee (payee, rien du, abandonnee par la direction) ne se rouvre
-- pas.
CREATE OR REPLACE FUNCTION private.h16_mettre_en_file_fonds(p_seance uuid, p_du bigint, p_devise text,
                                                           p_manque_ref bigint)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.tresorerie_a_reprendre AS q
      (source_type, source_id, raison, fonds_du_minor, fonds_devise, fonds_manque_ref_minor, fonds_constate_le)
  VALUES ('prestation', p_seance::text, 'fonds_insuffisants', p_du, p_devise, p_manque_ref,
          pg_catalog.clock_timestamp())
  ON CONFLICT (source_type, source_id, raison) DO UPDATE
     SET fonds_du_minor = EXCLUDED.fonds_du_minor,
         fonds_devise = EXCLUDED.fonds_devise,
         fonds_manque_ref_minor = EXCLUDED.fonds_manque_ref_minor,
         fonds_constate_le = EXCLUDED.fonds_constate_le
   WHERE q.traite_le IS NULL;
END;
$$;

-- Un essai de paie commence : la ligne « fonds insuffisants » ouverte le note.
CREATE OR REPLACE FUNCTION private.h16_essai(p_seance uuid)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  UPDATE public.tresorerie_a_reprendre q
     SET fonds_essai_le = pg_catalog.clock_timestamp()
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text
     AND q.raison = 'fonds_insuffisants' AND q.traite_le IS NULL;
$$;

-- La ligne « fonds insuffisants » d'une seance non payee quand elle est la cause en cours
-- (le dernier essai s'est arrete faute d'argent) ; null sinon.
CREATE OR REPLACE FUNCTION private.h16_fonds_actuel(p_seance uuid)
RETURNS public.tresorerie_a_reprendre
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT q.* FROM public.tresorerie_a_reprendre q
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text
     AND q.raison = 'fonds_insuffisants' AND q.traite_le IS NULL
     AND (q.fonds_essai_le IS NULL OR q.fonds_constate_le >= q.fonds_essai_le)
     AND NOT EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'prestation' AND m.source_id = p_seance::text
                        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser'
                        AND m.sens = 'entree');
$$;

-- Ce que l'enseignant lit d'une seance due dont le versement attend l'argent : sa part
-- (cours partage au prorata, H13) ou tout ce qui est du (enseignant effectif), et depuis
-- quand ; null sinon.
CREATE OR REPLACE FUNCTION private.h16_attente_fonds_json(p_seance uuid, p_enseignant uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_f public.tresorerie_a_reprendre;
  v_s public.sessions;
  v_partage boolean;
  v_du bigint;
BEGIN
  v_f := private.h16_fonds_actuel(p_seance);
  IF v_f.id IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance;
  v_partage := EXISTS (SELECT 1 FROM public.paie_seances_motifs mo
                        WHERE mo.session_id = p_seance AND mo.duree_source = 'partagee');
  v_du := CASE
    WHEN v_partage THEN coalesce((SELECT e.part_mineur FROM public.paie_seance_enseignants e
                                   WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant), 0)
    WHEN p_enseignant = coalesce(private.c29_enseignant_effectif_session(p_seance), v_s.teacher_id)
      THEN v_f.fonds_du_minor
    ELSE 0 END;
  IF coalesce(v_du, 0) <= 0 THEN
    RETURN NULL;
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'du', private.bf1_montant(v_du, v_f.fonds_devise),
    'depuis', v_f.cree_le);
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. Les chemins de paie
-- ---------------------------------------------------------------------------
-- 3.1 private.pai_due_seance : un essai de paie se note, puis le plancher avant l'argent.
SELECT pg_temp.h16_remplacer('private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure,
$a$  v_total_minutes integer;
BEGIN
$a$,
$n$  v_total_minutes integer;
  v_manque bigint; -- H16-CAISSE
BEGIN
$n$);

SELECT pg_temp.h16_remplacer('private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure,
$a$       AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree');

  IF v_montant IS NOT NULL THEN
$a$,
$n$       AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree');
  -- H16-CAISSE : un nouvel essai de paie (une ligne « fonds insuffisants » ouverte cesse
  -- d'etre la cause en cours si cet essai s'arrete ailleurs).
  IF NOT v_deja_ecrit THEN
    PERFORM private.h16_essai(p_seance);
  END IF;

  IF v_montant IS NOT NULL THEN
$n$);

SELECT pg_temp.h16_remplacer('private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure,
$a$  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
      survenu_le, transfert_id, source_type, regle, source_id)
$a$,
$n$  -- H16-CAISSE (directeur, 18/12/2026, Q11) : les fonds clients engages ne passent jamais
  -- sous zero ; ce qui manque est pris sur la tresorerie libre ; s'il n'y a pas assez, rien
  -- n'est ecrit et la seance reste dans la file (motif 'fonds_insuffisants', ce qui est du,
  -- ce qui manque). Une seance deja payee n'est jamais recomptee.
  IF NOT v_deja_ecrit THEN
    v_manque := private.h16_couvrir(v_ref, 'h16_complement_paie', p_seance::text,
      'H16 : complement pris sur la tresorerie libre pour payer une seance');
    IF v_manque > 0 THEN
      PERFORM private.h16_mettre_en_file_fonds(p_seance, v_due, p.devise, v_manque);
      RETURN NULL;
    END IF;
  END IF;
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
      survenu_le, transfert_id, source_type, regle, source_id)
$n$);

-- 3.2 private.x217_remuneration_horaire : la meme regle sur ce qui sort de la caisse.
SELECT pg_temp.h16_remplacer('private.x217_remuneration_horaire(uuid)'::regprocedure,
$a$v_decision_montant bigint; v_decision_devise text; v_zone text;
BEGIN
$a$,
$n$v_decision_montant bigint; v_decision_devise text; v_zone text;
        v_deja_ecrit boolean; v_manque bigint; -- H16-CAISSE
BEGIN
$n$);

SELECT pg_temp.h16_remplacer('private.x217_remuneration_horaire(uuid)'::regprocedure,
$a$  IF NOT FOUND OR v_session.status NOT IN ('ended','tech_failure') THEN RETURN NULL; END IF;
$a$,
$n$  IF NOT FOUND OR v_session.status NOT IN ('ended','tech_failure') THEN RETURN NULL; END IF;
  -- H16-CAISSE : deja payee (jamais recomptee), sinon un nouvel essai de paie.
  v_deja_ecrit:=EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
     WHERE m.source_type='prestation' AND m.source_id=p_seance::text
       AND m.regle='remuneration_due' AND m.coffre='paie_a_decaisser' AND m.sens='entree');
  IF NOT v_deja_ecrit THEN PERFORM private.h16_essai(p_seance); END IF;
$n$);

SELECT pg_temp.h16_remplacer('private.x217_remuneration_horaire(uuid)'::regprocedure,
$a$  INSERT INTO public.tresorerie_mouvements(coffre,sens,montant_minor,devise,montant_ref_minor,devise_ref,
      survenu_le,transfert_id,source_type,regle,source_id)
  VALUES ('fonds_clients_engages','sortie',v_charge$a$,
$n$  -- H16-CAISSE : ce qui sort de la caisse (le debit de la seance) ne la fait jamais passer
  -- sous zero ; sinon rien n'est ecrit et la seance reste dans la file.
  IF NOT v_deja_ecrit THEN
    v_manque:=private.h16_couvrir(v_ref,'h16_complement_paie',p_seance::text,
      'H16 : complement pris sur la tresorerie libre pour payer une seance');
    IF v_manque>0 THEN
      PERFORM private.h16_mettre_en_file_fonds(p_seance,v_due,v_currency,v_manque);
      RETURN NULL;
    END IF;
  END IF;
  INSERT INTO public.tresorerie_mouvements(coffre,sens,montant_minor,devise,montant_ref_minor,devise_ref,
      survenu_le,transfert_id,source_type,regle,source_id)
  VALUES ('fonds_clients_engages','sortie',v_charge$n$);

-- 3.3 public.paie_examen_decider : un ecart positif sous le meme plancher ; sinon la
-- decision est refusee, rien n'est ecrit, l'examen reste ouvert.
SELECT pg_temp.h16_remplacer('public.paie_examen_decider(uuid,bigint,text)'::regprocedure,
$a$  v_maintenant timestamptz := pg_catalog.clock_timestamp();
BEGIN
$a$,
$n$  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_manque bigint; -- H16-CAISSE
BEGIN
$n$);

SELECT pg_temp.h16_remplacer('public.paie_examen_decider(uuid,bigint,text)'::regprocedure,
$a$      v_transfert := pg_catalog.gen_random_uuid();
      INSERT INTO public.tresorerie_mouvements$a$,
$n$      -- H16-CAISSE : un ecart positif sort des fonds clients engages, jamais sous zero ; ce
      -- qui manque est pris sur la tresorerie libre ; sinon rien n'est ecrit, l'examen reste
      -- ouvert et la direction lit ce qui manque.
      IF v_ecart > 0 THEN
        v_manque := private.h16_couvrir(v_ref, 'h16_complement_examen', v_e.id::text,
          'H16 : complement pris sur la tresorerie libre pour une decision sur la paie d''un cours');
        IF v_manque > 0 THEN
          RAISE EXCEPTION 'fonds_insuffisants : il manque % (USD, unite mineure) aux fonds clients engages et a la tresorerie libre ; rien n''est ecrit', v_manque
            USING ERRCODE = '22023',
                  DETAIL = pg_catalog.jsonb_build_object('manqueMineur', v_manque, 'devise', 'USD')::text;
        END IF;
      END IF;
      v_transfert := pg_catalog.gen_random_uuid();
      INSERT INTO public.tresorerie_mouvements$n$);

-- 3.4 private.pai_corriger_politique_paie : la correction et son complement ensemble ; si
-- l'argent manque, la seance n'est pas corrigee et rien n'est ecrit.
SELECT pg_temp.h16_remplacer('private.pai_corriger_politique_paie(date)'::regprocedure,
$a$  v_echecs integer := 0;
$a$,
$n$  v_echecs integer := 0;
  v_manque bigint; -- H16-CAISSE
$n$);

SELECT pg_temp.h16_remplacer('private.pai_corriger_politique_paie(date)'::regprocedure,
$a$    INSERT INTO public.paie_corrections_seance
      (session_id, enseignant_id, nature, politique_ancienne, politique_nouvelle,
       montant_ancien_minor, montant_nouveau_minor, ecart_minor, devise, motif, transfert_id)
    VALUES (r.id, v_ens, 'ecart', v_ancienne, v_nouvelle.version,
            v_m.montant_minor, v_nouveau, v_ecart, v_m.devise, c_motif, v_transfert)
    ON CONFLICT (session_id) DO NOTHING;
    IF NOT FOUND THEN
      CONTINUE;
    END IF;
$a$,
$n$    -- H16-CAISSE : la ligne de correction et le complement de la tresorerie libre dans un
    -- meme sous-bloc ; si les fonds clients engages et la tresorerie libre ne suffisent pas,
    -- le sous-bloc entier est annule, rien n'est ecrit et la seance compte parmi les echecs.
    BEGIN
      INSERT INTO public.paie_corrections_seance
        (session_id, enseignant_id, nature, politique_ancienne, politique_nouvelle,
         montant_ancien_minor, montant_nouveau_minor, ecart_minor, devise, motif, transfert_id)
      VALUES (r.id, v_ens, 'ecart', v_ancienne, v_nouvelle.version,
              v_m.montant_minor, v_nouveau, v_ecart, v_m.devise, c_motif, v_transfert)
      ON CONFLICT (session_id) DO NOTHING;
      IF NOT FOUND THEN
        CONTINUE;
      END IF;
      IF v_ecart > 0 THEN
        v_manque := private.h16_couvrir(v_ref, 'h16_complement_correction', r.id::text,
          'H16 : complement pris sur la tresorerie libre pour corriger la paie d''une seance');
        IF v_manque > 0 THEN
          RAISE EXCEPTION USING ERRCODE = 'RWH16';
        END IF;
      END IF;
    EXCEPTION
      WHEN SQLSTATE 'RWH16' THEN
        v_echecs := v_echecs + 1;
        RAISE NOTICE 'H16-CAISSE : seance % non corrigee, il manque % (USD, unite mineure) aux fonds clients engages et a la tresorerie libre',
          r.id, v_manque;
        CONTINUE;
    END;
$n$);

-- ---------------------------------------------------------------------------
-- 4. Ce que lisent la direction et l'enseignant
-- ---------------------------------------------------------------------------
-- 4.1 La file de la direction : la cause 'fonds_insuffisants' (geste « reprendre ») et
-- l'objet 'fonds' : ce qui est du, ce qui manque, depuis quand.
SELECT pg_temp.h16_remplacer('private.h1s_seance_json(uuid)'::regprocedure,
$a$  v_ens uuid;
BEGIN
$a$,
$n$  v_ens uuid;
  v_fonds public.tresorerie_a_reprendre; -- H16-CAISSE
BEGIN
$n$);

SELECT pg_temp.h16_remplacer('private.h1s_seance_json(uuid)'::regprocedure,
$a$  SELECT f.minutes INTO v_fen_minutes FROM private.pai_fenetre(p_seance) f;
$a$,
$n$  SELECT f.minutes INTO v_fen_minutes FROM private.pai_fenetre(p_seance) f;
  -- H16-CAISSE : la ligne « fonds insuffisants » quand elle est la cause en cours.
  v_fonds := private.h16_fonds_actuel(p_seance);
$n$);

SELECT pg_temp.h16_remplacer('private.h1s_seance_json(uuid)'::regprocedure,
$a$    WHEN v_mvt.id IS NOT NULL THEN 'deja_payee'
$a$,
$n$    WHEN v_mvt.id IS NOT NULL THEN 'deja_payee'
    WHEN v_fonds.id IS NOT NULL THEN 'fonds_insuffisants' -- H16-CAISSE
$n$);

SELECT pg_temp.h16_remplacer('private.h1s_seance_json(uuid)'::regprocedure,
$a$    'examens', private.h13_examens_json(p_seance));
$a$,
$n$    'examens', private.h13_examens_json(p_seance),
    -- H16-CAISSE : la paie attend l'argent : ce qui est du (devise de la seance), ce qui
    -- manque (USD), depuis quand la seance attend et quand le manque a ete constate.
    'fonds', CASE WHEN v_fonds.id IS NOT NULL THEN pg_catalog.jsonb_build_object(
               'du', private.bf1_montant(v_fonds.fonds_du_minor, v_fonds.fonds_devise),
               'manque', private.bf1_montant(v_fonds.fonds_manque_ref_minor, 'USD'),
               'depuis', v_fonds.cree_le,
               'constateLe', v_fonds.fonds_constate_le) END);
$n$);

-- 4.2 Les revenus de l'enseignant : 'attente' reste 'direction' (un client d'avant le lot
-- le lit) ; 'attenteFonds' dit ce qui lui est du et depuis quand.
SELECT pg_temp.h16_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
$a$           'attente', s.attente,
$a$,
$n$           'attente', s.attente,
           -- H16-CAISSE : la seance lui est due, son versement attend l'argent (null sinon).
           'attenteFonds', CASE WHEN s.attente = 'direction'
                                THEN private.h16_attente_fonds_json(s.seance, v_uid) END,
$n$);

-- ---------------------------------------------------------------------------
-- 5. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'private.h16_solde_ref(text)', 'private.h16_couvrir(bigint,text,text,text)',
      'private.h16_mettre_en_file_fonds(uuid,bigint,text,bigint)', 'private.h16_essai(uuid)',
      'private.h16_fonds_actuel(uuid)', 'private.h16_attente_fonds_json(uuid,uuid)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
  END LOOP;
END;
$droits$;

COMMENT ON FUNCTION private.h16_couvrir(bigint, text, text, text) IS
  'H16-CAISSE (directeur, 18/12/2026, Q11) : couvre une sortie des fonds clients engages (USD, unite mineure) sans jamais les faire passer sous zero ; le complement est pris sur la tresorerie libre (transfert interne) ; rend 0, ou ce qui manque quand la tresorerie libre ne suffit pas (rien n''est ecrit).';

-- ---------------------------------------------------------------------------
-- 6. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
  v_def text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'private.pai_due_seance(uuid,public.politiques_commerciales)',
      'private.x217_remuneration_horaire(uuid)', 'public.paie_examen_decider(uuid,bigint,text)',
      'private.pai_corriger_politique_paie(date)', 'private.h1s_seance_json(uuid)',
      'public.mes_revenus_enseignant(date)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v_f)), 'H16-CAISSE') = 0 THEN
      RAISE EXCEPTION 'H16-CAISSE postflight : % sans la marque H16-CAISSE', v_f;
    END IF;
  END LOOP;
  -- Chaque chemin qui sort de l'argent de la caisse passe par le plancher.
  FOREACH v_f IN ARRAY ARRAY[
      'private.pai_due_seance(uuid,public.politiques_commerciales)',
      'private.x217_remuneration_horaire(uuid)', 'public.paie_examen_decider(uuid,bigint,text)',
      'private.pai_corriger_politique_paie(date)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v_f)),
                         'private.h16_couvrir(') = 0 THEN
      RAISE EXCEPTION 'H16-CAISSE postflight : % ne passe pas par le plancher', v_f;
    END IF;
  END LOOP;
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass
     AND c.conname = 'tresorerie_a_reprendre_raison_check';
  IF v_def IS NULL OR pg_catalog.strpos(v_def, 'fonds_insuffisants') = 0
     OR pg_catalog.strpos(v_def, 'montant_prestation_insuffisant') = 0 THEN
    RAISE EXCEPTION 'H16-CAISSE postflight : CHECK des raisons sans fonds_insuffisants';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.tresorerie_a_reprendre'::regclass
                    AND c.conname = 'tresorerie_a_reprendre_fonds_check') THEN
    RAISE EXCEPTION 'H16-CAISSE postflight : CHECK des colonnes fonds absent';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.tresorerie_a_reprendre'::regclass) THEN
    RAISE EXCEPTION 'H16-CAISSE postflight : RLS inactive sur tresorerie_a_reprendre';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
      'private.h16_solde_ref(text)', 'private.h16_couvrir(bigint,text,text,text)',
      'private.h16_mettre_en_file_fonds(uuid,bigint,text,bigint)', 'private.h16_essai(uuid)',
      'private.h16_fonds_actuel(uuid)', 'private.h16_attente_fonds_json(uuid,uuid)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H16-CAISSE postflight : % executable hors postgres', v_f;
    END IF;
  END LOOP;
  -- Les deux gestes publics gardent leurs droits : anon jamais.
  IF pg_catalog.has_function_privilege('anon', 'public.paie_examen_decider(uuid,bigint,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mes_revenus_enseignant(date)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.paie_examen_decider(uuid,bigint,text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.mes_revenus_enseignant(date)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H16-CAISSE postflight : droits des fonctions publiques changes';
  END IF;
END;
$postflight$;
