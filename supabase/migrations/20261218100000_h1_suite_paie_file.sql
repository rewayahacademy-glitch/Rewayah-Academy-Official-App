-- H1-SUITE (18/12/2026), E2 : celui qui doit etre paye peut etre paye.
-- Ordre du directeur du 17/12 ; carte des consequences :
-- docs/current/HARMONISATION-2026-12-17/H1-SUITE.md.
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote, 18/12) :
--   UPDATE 2 attendus, DROP 0, DELETE 0, TRUNCATE 0.
--   INSERT : 1 ligne de reglage (app_config 'paie.seance_montant_max_mineur'
--   = 10000, soit 100 $, ON CONFLICT (key) DO NOTHING : une valeur deja
--   posee par la direction n'est jamais ecrasee) et 1 ligne d'audit_logs par
--   ligne fermee (2).
--   Les 2 UPDATE : le bloc 9, geste explicite de l'installation (pas une
--   regle : apres elle, une seance ou personne n'est mesure reste dans la
--   file pour la direction), ferme dans public.tresorerie_a_reprendre les
--   lignes « duree indeterminee » ouvertes, sans decision humaine, des
--   seances closes (`ended`), sans paie ecrite, d'une politique a taux par
--   eleve, ou PERSONNE n'a ete mesure : ni l'enseignant (aucune minute dans
--   la fenetre payable) ni aucun eleve (aucun compte). Le 18/12 en
--   production : les seances du 14/11 (0 inscrit) et du 26/11 (3 inscrits,
--   aucun evenement d'eleve), une ligne chacune. Trace ecrite sur la ligne :
--   traite_le, traite_motif (phrase lisible), traite_systeme = 'migration
--   H1-SUITE' (auteur : systeme) ; et une ligne d'audit_logs par ligne
--   fermee (qui, quoi, pourquoi). Rejouable : une seconde passe ne trouve
--   plus rien. Plafond : plus de 2 lignes a fermer au moment de
--   l'installation => RAISE EXCEPTION, rien n'est installe. Le nombre est dit
--   par RAISE NOTICE. Aucune donnee de personne n'est ecrite.
--   Aucun montant n'est fixe ici : les 10 seances d'octobre restent dans la
--   file, a la decision de la direction.
-- ===========================================================================
--
-- Constat en production (lecture seule, 18/12) : 20 lignes ouvertes, 12
-- seances, depuis le 24/10 ; aucun ecran n'appelait les gestes serveur.
--   * 10 seances d'octobre : la politique de leur date (v1.0.0) n'a pas de taux
--     par eleve ; l'ancien calcul horaire veut une regle
--     (regles_remuneration_enseignant : 0 ligne) et un debit par seance dans le
--     portefeuille (jamais ecrit depuis la facture mensuelle). Un montant
--     decide tombait sur « debit absent », et decider_tresorerie_montant
--     refusait la ligne « regle absente ». Personne ne pouvait les payer.
--   * 2 seances de novembre : personne n'a ete mesure (ni l'enseignant dans
--     la fenetre payable, ni aucun eleve ; 14/11 : 0 inscrit, 26/11 : 3
--     inscrits sans aucun evenement) ; la file attend une duree. Le pilote
--     les ferme a l'installation (bloc 9), geste trace. Et
--     reprendre_alimentation_tresorerie ne fermait jamais une ligne sans
--     mouvement : un 0 certain (enseignant mesure present, aucun eleve)
--     restait ouvert a jamais.
--   * mes_revenus_enseignant rendait `regle: null` pour octobre : l'ecran des
--     revenus de l'enseignant levait « indisponible ».
--
-- Ce fichier (additif ; fonctions existantes retouchees avec preflight md5 du
-- corps de production, identique au rejeu sur Postgres nu le 18/12) :
--   1. tresorerie_a_reprendre : colonnes decision_motif, traite_par,
--      traite_systeme, traite_motif (la verite du geste sur l'objet).
--   2. decider_tresorerie_montant : accepte aussi la ligne « regle absente » ;
--      refuse un montant absent, au-dessus du plafond d'une seance (reglage
--      de la direction, 10), ou sur une seance deja payee.
--   3. pai_due_seance : lit un montant decide sur l'une ou l'autre ligne ; ecrit
--      le motif « decidee_direction » quelle que soit la version. Une seance
--      ou personne n'est mesure part toujours a la direction (une panne de
--      mesure ne se confond jamais avec « rien n'est du »).
--   4. remuneration_due_seance : un montant decide passe par pai_due_seance,
--      meme sous une politique sans taux (plus de debit par seance exige).
--   5. private.h1s_traiter_seance : recalcul d'une seance et fermeture de ses
--      lignes quand la paie est ecrite (ou l'etait deja) ou que rien n'est du.
--      reprendre_alimentation_tresorerie s'en sert pour toute ligne de seance.
--   6. Lecture public.paie_seances_a_regler() (direction) : par seance, la
--      cause en une phrase (cle), la proposition du serveur, le plafond, et
--      pour une politique sans taux le montant « au tarif d'aujourd'hui »
--      (information calculee par le serveur avec la regle de paie de ce jour,
--      private.pai_politique_au, qui suit politique_paie_effet ; la version
--      employee est rendue dans tarifAujourdhui.politique et l'ecran la
--      nomme ; jamais appliquee seule).
--   7. Gestes par seance (direction, compte valide, aal2) :
--      paie_seance_fixer_montant, paie_seance_retenir_duree,
--      paie_seance_reprendre. Chacun rend l'objet tel qu'il est ecrit. Sur
--      une seance deja payee, aucun geste n'ecrit de decision : la ligne
--      restee ouverte se ferme avec « Deja payee le ... », journalisee.
--   8. mes_revenus_enseignant : `regle` non nulle des que le mois a des
--      seances (octobre n'est plus « indisponible »), et une devise meme avant
--      toute decision (la devise de la politique, jamais `null`).
--   9. Le rattrapage des deux lignes de novembre (voir l'encadre).
--  10. Le plafond d'un montant fixe a la main pour une seance :
--      app_config 'paie.seance_montant_max_mineur' (reglage de la direction,
--      page des reglages, « Paie des enseignants »), garde par un
--      declencheur (entier de 100 a 100000) ; absent ou illisible, le geste
--      est refuse (jamais de valeur en dur).

-- ---------------------------------------------------------------------------
-- 0. Preflight : chaque fonction retouchee est celle relue en production le
--    18/12 (md5 de pg_get_functiondef), ou porte deja la marque H1-SUITE
--    (rejeu de ce fichier).
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('public.decider_tresorerie_montant(bigint,bigint,text)', '2fdc4f9a7fd91545d34563f3b5753a0e'),
      ('public.decider_tresorerie_duree(bigint,timestamptz,timestamptz)', '5a4f95adece97554b70e1423c1ba81d9'),
      ('public.reprendre_alimentation_tresorerie()', 'dc99b6b73211809ec97a4f73b707e950'),
      ('public.remuneration_due_seance(uuid)', 'f08112859f88d22ee5f5e28dfd69c5e4'),
      ('private.pai_due_seance(uuid,public.politiques_commerciales)', '94b0df790c7e98a846f9ea9086dbcc8a'),
      ('public.mes_revenus_enseignant(date)', 'bd65f9a697bd9b9f50a8388e140ce34d')) AS t(f, m)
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
  FOREACH v_def IN ARRAY ARRAY[
      'private.pai_politique_au(date)', 'private.pai_fenetre(uuid)',
      'private.pai_minutes_enseignant(uuid)', 'private.pai_eleves_presents(uuid)',
      'private.pai_poids_eleves(uuid,public.politique_regles_paie)',
      'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)',
      'private.c29_enseignant_effectif_session(uuid)', 'private.bf1_fuseau_comptable()',
      'private.bf1_montant(bigint,text)', 'public.log_sensitive_access(text,text,text,jsonb)'] LOOP
    IF pg_catalog.to_regprocedure(v_def) IS NULL THEN
      RAISE EXCEPTION 'H1-SUITE : % absente', v_def;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.paie_seances_motifs') IS NULL THEN
    RAISE EXCEPTION 'H1-SUITE : public.paie_seances_motifs absente (PAIE-45-47 d''abord)';
  END IF;
END;
$preflight$;

-- Outil de la migration (detruit avec la session) : remplace l'unique
-- occurrence de [p_ancre] par [p_neuf] dans la definition actuelle de
-- [p_fonction]. Deja applique (rejeu) : rien n'est fait. Ancre absente ou en
-- double : refus.
CREATE OR REPLACE FUNCTION pg_temp.h1s_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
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
    RAISE EXCEPTION 'H1-SUITE : ancre trouvee % fois dans % (1 attendue) : %',
      v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. La verite du geste sur la ligne de la file
-- ---------------------------------------------------------------------------
ALTER TABLE public.tresorerie_a_reprendre
  ADD COLUMN IF NOT EXISTS decision_motif text
    CHECK (decision_motif IS NULL OR pg_catalog.char_length(pg_catalog.btrim(decision_motif)) BETWEEN 5 AND 500),
  ADD COLUMN IF NOT EXISTS traite_par uuid REFERENCES public.profiles(id),
  ADD COLUMN IF NOT EXISTS traite_systeme text
    CHECK (traite_systeme IS NULL OR pg_catalog.char_length(pg_catalog.btrim(traite_systeme)) BETWEEN 1 AND 100),
  ADD COLUMN IF NOT EXISTS traite_motif text
    CHECK (traite_motif IS NULL OR pg_catalog.char_length(pg_catalog.btrim(traite_motif)) BETWEEN 1 AND 500);
COMMENT ON COLUMN public.tresorerie_a_reprendre.decision_motif IS
  'H1-SUITE : pourquoi la direction a fixe ce montant (saisi avec le geste paie_seance_fixer_montant).';
COMMENT ON COLUMN public.tresorerie_a_reprendre.traite_par IS
  'H1-SUITE : qui a ferme la ligne (geste de la direction) ; null quand le systeme l''a fermee (traite_systeme).';
COMMENT ON COLUMN public.tresorerie_a_reprendre.traite_systeme IS
  'H1-SUITE : le systeme qui a ferme la ligne sans geste humain (ex. « migration H1-SUITE ») ; null pour un geste.';
COMMENT ON COLUMN public.tresorerie_a_reprendre.traite_motif IS
  'H1-SUITE : la phrase lisible de la fermeture (paie ecrite, ou rien n''est du et pourquoi).';

-- ---------------------------------------------------------------------------
-- 1 bis. Le plafond d'un montant fixe a la main pour une seance (reglage de la
--        direction, jamais une constante)
-- ---------------------------------------------------------------------------
-- La valeur : un entier en unite mineure de la devise de la politique de la
-- seance (USD), de 100 (1 $) a 100000 (1000 $). Le declencheur la garde ;
-- une autre cle passe sans controle.
CREATE OR REPLACE FUNCTION private.h1s_valider_plafond_seance()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v numeric;
BEGIN
  IF NEW.key IS DISTINCT FROM 'paie.seance_montant_max_mineur' THEN
    RETURN NEW;
  END IF;
  IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number' THEN
    RAISE EXCEPTION 'plafond d''une seance : un entier en unite mineure attendu' USING ERRCODE = '22023';
  END IF;
  v := (NEW.value #>> '{}')::numeric;
  IF v <> pg_catalog.trunc(v) OR v < 100 OR v > 100000 THEN
    RAISE EXCEPTION 'plafond d''une seance : un entier de 100 a 100000 (de 1 a 1000 dans la devise)' USING ERRCODE = '22023';
  END IF;
  NEW.value := pg_catalog.to_jsonb(v::bigint);
  RETURN NEW;
END;
$function$;
ALTER FUNCTION private.h1s_valider_plafond_seance() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h1s_valider_plafond_seance() FROM PUBLIC, anon, authenticated, service_role;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.app_config'::pg_catalog.regclass
                    AND t.tgname = 'app_config_paie_seance_montant_max') THEN
    CREATE TRIGGER app_config_paie_seance_montant_max
      BEFORE INSERT OR UPDATE ON public.app_config
      FOR EACH ROW EXECUTE FUNCTION private.h1s_valider_plafond_seance();
  END IF;
END;
$declencheur$;

-- La valeur de depart, 10000 (100 $), decidee par le pilote le 18/12 ; une
-- valeur deja posee n'est jamais ecrasee.
INSERT INTO public.app_config (key, value)
VALUES ('paie.seance_montant_max_mineur', '10000'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- Le plafond lu, ou null quand le reglage est absent ou illisible (le geste
-- est alors refuse : jamais de valeur par defaut en dur).
CREATE OR REPLACE FUNCTION private.h1s_plafond_seance()
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'number'
                   AND (c.value #>> '{}')::numeric = pg_catalog.trunc((c.value #>> '{}')::numeric)
                   AND (c.value #>> '{}')::numeric BETWEEN 1 AND 1000000000
              THEN (c.value #>> '{}')::numeric::bigint END
    FROM public.app_config c
   WHERE c.key = 'paie.seance_montant_max_mineur';
$function$;

-- Le refus d'un montant au-dessus du plafond, en une phrase vraie (la cle
-- d'abord, lue par l'ecran).
CREATE OR REPLACE FUNCTION private.h1s_verifier_plafond(p_montant_minor bigint)
RETURNS void
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_max bigint := private.h1s_plafond_seance();
BEGIN
  IF v_max IS NULL THEN
    RAISE EXCEPTION 'plafond_absent : le plafond d''une seance (reglage paie.seance_montant_max_mineur) est absent ou illisible ; aucun montant n''est ecrit'
      USING ERRCODE = '22023';
  END IF;
  IF p_montant_minor > v_max THEN
    RAISE EXCEPTION 'montant_au_dessus_du_plafond : % depasse le plafond d''une seance, % (unite mineure, reglage paie.seance_montant_max_mineur) ; aucun montant n''est ecrit',
      p_montant_minor, v_max
      USING ERRCODE = '22023';
  END IF;
END;
$function$;

-- Une seance dont la paie est deja ecrite (le mouvement « remuneration_due »).
CREATE OR REPLACE FUNCTION private.h1s_deja_payee(p_seance text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.tresorerie_mouvements m
     WHERE m.source_type = 'prestation' AND m.source_id = p_seance
       AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree');
$function$;

-- ---------------------------------------------------------------------------
-- 2. Le geste existant « decider le montant » accepte la ligne « regle absente »
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.decider_tresorerie_montant(p_id bigint, p_montant_minor bigint, p_devise text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_seance text;
BEGIN
  -- H1-SUITE : un montant absent (null) est refuse comme un montant nul
  -- (avant : il passait et posait une decision sans montant).
  IF NOT coalesce(public.app_account_valid() AND public.app_role()='admin'
      AND auth.jwt()->>'aal'='aal2',false)
     OR coalesce(p_montant_minor, 0)<=0 OR p_devise IS NULL OR p_devise !~ '^[A-Z]{3}$' THEN
    RAISE EXCEPTION 'decision_tresorerie_refusee' USING ERRCODE='42501';
  END IF;
  -- H1-SUITE : jamais au-dessus du plafond d'une seance (reglage de la
  -- direction), jamais sur une seance deja payee (la paie ecrite ne change
  -- pas, une decision ecrite mentirait).
  PERFORM private.h1s_verifier_plafond(p_montant_minor);
  SELECT q.source_id INTO v_seance FROM public.tresorerie_a_reprendre q
   WHERE q.id = p_id AND q.source_type = 'prestation';
  IF v_seance IS NOT NULL AND private.h1s_deja_payee(v_seance) THEN
    RAISE EXCEPTION 'seance_deja_payee : la paie de cette seance est deja ecrite ; aucune decision n''est ecrite'
      USING ERRCODE = '22023';
  END IF;
  -- H1-SUITE : une seance d'une politique sans taux n'a qu'une ligne « regle
  -- absente » ; le montant fixe par la direction s'y pose aussi.
  UPDATE public.tresorerie_a_reprendre SET decision_montant_minor=p_montant_minor,
    decision_devise=p_devise,decision_debut=NULL,decision_fin=NULL,abandon_motif=NULL,
    decide_par=auth.uid(),decide_le=now()
  WHERE id=p_id AND source_type='prestation'
    AND raison IN ('duree_indeterminee','regle_remuneration_absente') AND traite_le IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'decision_tresorerie_introuvable' USING ERRCODE='22023'; END IF;
  PERFORM public.log_sensitive_access('tresorerie_montant_decide','tresorerie_a_reprendre',p_id::text,
    jsonb_build_object('montant_minor',p_montant_minor,'devise',p_devise));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Le calcul de reference d'une seance (deux retouches, ancre par ancre)
-- ---------------------------------------------------------------------------
-- Aucun eleve compte : ancienne regle (sans reglages), aucun present ; regle
-- de decembre (politique_regles_paie), aucun poids. Sert seulement au bloc 9
-- (les deux lignes de novembre) : une seance ou personne n'est mesure n'est
-- jamais fermee par une regle, elle part a la direction (une panne de mesure
-- de toute une seance ressemble exactement a « personne n'etait la »).
CREATE OR REPLACE FUNCTION private.h1s_aucun_eleve_compte(p_seance uuid, p_version text)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_regle public.politique_regles_paie;
BEGIN
  SELECT * INTO v_regle FROM public.politique_regles_paie g WHERE g.politique_version = p_version;
  IF v_regle.politique_version IS NULL THEN
    RETURN private.pai_eleves_presents(p_seance) = 0;
  END IF;
  RETURN NOT EXISTS (SELECT 1 FROM private.pai_poids_eleves(p_seance, v_regle) w
                      WHERE w.poids_pour_mille > 0);
END;
$function$;

-- Un montant decide se lit sur la ligne « duree indeterminee » ou sur la
-- ligne « regle absente » (politique sans taux).
SELECT pg_temp.h1s_remplacer('private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure,
$a$     AND q.raison = 'duree_indeterminee' AND q.traite_le IS NULL$a$,
$n$     AND q.raison IN ('duree_indeterminee', 'regle_remuneration_absente') AND q.traite_le IS NULL -- H1-SUITE$n$);

-- Le motif « montant fixe par la direction » s'ecrit quelle que soit la
-- version (octobre compris).
SELECT pg_temp.h1s_remplacer('private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure,
$a$    IF v_regle.politique_version IS NOT NULL AND NOT v_deja_ecrit THEN$a$,
$n$    -- H1-SUITE : le motif est ecrit quelle que soit la version (octobre compris).
    IF NOT v_deja_ecrit THEN$n$);

-- ---------------------------------------------------------------------------
-- 4. Un montant decide passe par le calcul de reference, sans taux ni debit
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.remuneration_due_seance(p_seance uuid)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_s public.sessions;
  v_zone text := private.bf1_fuseau_comptable();
  p public.politiques_commerciales;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  p := private.pai_politique_au((coalesce(v_s.finance_started_at, v_s.started_at) AT TIME ZONE v_zone)::date);
  -- H1-SUITE : un montant fixe par la direction (seance ouverte) se paie par
  -- private.pai_due_seance meme sous une politique sans taux par eleve
  -- (octobre) : l'ancien calcul horaire exigeait un debit par seance qui
  -- n'existe plus.
  IF v_s.groupe_id IS NOT NULL AND p.version IS NOT NULL
     AND (p.taux_eleve_heure_enfant_mineur IS NOT NULL OR p.taux_eleve_heure_adulte_mineur IS NOT NULL
          OR EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
                      WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text
                        AND q.traite_le IS NULL AND q.decision_montant_minor IS NOT NULL
                        AND q.raison IN ('duree_indeterminee', 'regle_remuneration_absente'))) THEN
    RETURN private.pai_due_seance(p_seance, p);
  END IF;
  RETURN private.x217_remuneration_horaire(p_seance);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Traiter une seance : recalcul, puis fermeture de ses lignes quand la paie
--    est ecrite ou que rien n'est du
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.h1s_traiter_seance(
  p_seance uuid, p_par uuid, p_systeme text)
RETURNS TABLE (due bigint, fermees integer)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_avant public.tresorerie_mouvements;
  v_paye boolean;
  v_motif text;
BEGIN
  fermees := 0;
  -- Deja payee avant ce traitement : rien n'est recalcule ni decide ; les
  -- lignes restees ouvertes se ferment en le disant.
  SELECT m.* INTO v_avant FROM public.tresorerie_mouvements m
   WHERE m.source_type = 'prestation' AND m.source_id = p_seance::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree';
  IF v_avant.id IS NOT NULL THEN
    due := v_avant.montant_minor;
    v_paye := true;
    v_motif := 'Déjà payée le '
      || pg_catalog.to_char(v_avant.cree_le AT TIME ZONE private.bf1_fuseau_comptable(), 'DD/MM/YYYY')
      || ' : aucune décision écrite, la paie reste celle écrite ce jour-là.';
  ELSE
    due := public.remuneration_due_seance(p_seance);
    v_paye := private.h1s_deja_payee(p_seance::text);
  END IF;
  -- « Rien n'est du » sans la direction : seulement quand le calcul de
  -- reference rend 0, c'est-a-dire l'enseignant mesure present (ou une duree
  -- decidee) et aucun eleve compte ; personne de mesure rend null (file).
  IF v_paye OR due = 0 THEN
    IF v_motif IS NULL THEN
      SELECT CASE
               WHEN v_paye THEN 'Paie de la séance écrite.'
               WHEN x.motif = 'classe_absente_sans_preuve'
                 THEN 'Rien n''est dû : classe absente, présence de l''enseignant non prouvée.'
               WHEN x.motif = 'classe_absente_aucun_eleve_a_jour'
                 THEN 'Rien n''est dû : aucun élève compté (aucun n''est à jour de son mois).'
               ELSE 'Rien n''est dû : aucun élève compté présent.' END
        INTO v_motif
        FROM (SELECT 1) u
        LEFT JOIN public.paie_seances_motifs x ON x.session_id = p_seance;
    END IF;
    UPDATE public.tresorerie_a_reprendre q
       SET traite_le = pg_catalog.now(), traite_par = p_par, traite_systeme = p_systeme,
           traite_motif = v_motif
     WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text AND q.traite_le IS NULL;
    GET DIAGNOSTICS fermees = ROW_COUNT;
  END IF;
  RETURN NEXT;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reprendre_alimentation_tresorerie()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE v_row public.tresorerie_a_reprendre%ROWTYPE; v_processed integer:=0;
        v_entry public.wallet_entries%ROWTYPE; v_n integer;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role()='admin'
      AND auth.jwt()->>'aal'='aal2',false) THEN
    RAISE EXCEPTION 'reprise_tresorerie_refusee' USING ERRCODE='42501';
  END IF;
  FOR v_row IN SELECT * FROM public.tresorerie_a_reprendre WHERE traite_le IS NULL ORDER BY id FOR UPDATE LOOP
    IF v_row.source_type IN ('encaissement','remboursement') AND v_row.raison='taux_change_absent' THEN
      SELECT * INTO v_entry FROM public.wallet_entries WHERE id=v_row.source_id::bigint;
      IF FOUND AND public.x217_montant_ref(abs(v_entry.amount_minor),v_entry.currency,v_entry.confirme_par_prestataire_le) IS NOT NULL THEN
        PERFORM public.x217_alimenter_wallet_entry_reprise(v_entry.id);
        IF EXISTS (SELECT 1 FROM public.tresorerie_mouvements m WHERE m.source_type=v_row.source_type AND m.source_id=v_row.source_id) THEN
        UPDATE public.tresorerie_a_reprendre SET traite_le=now(), traite_par=auth.uid() WHERE id=v_row.id;
        v_processed:=v_processed+1;
        END IF;
      END IF;
    ELSIF v_row.source_type='payout' AND v_row.raison IN ('taux_change_absent','montant_invalide') THEN
      UPDATE public.payouts SET status=status WHERE id=v_row.source_id::uuid;
      IF EXISTS (SELECT 1 FROM public.tresorerie_mouvements m WHERE m.source_type='payout' AND m.source_id=v_row.source_id) THEN
        UPDATE public.tresorerie_a_reprendre SET traite_le=now(), traite_par=auth.uid() WHERE id=v_row.id;
        v_processed:=v_processed+1;
      END IF;
    ELSIF v_row.source_type='prestation' THEN
      -- H1-SUITE : toute ligne de seance encore ouverte est relue (une seance
      -- peut en avoir deux) ; la seance se ferme quand la paie est ecrite ou
      -- que rien n'est du (avant : un 0 restait ouvert a jamais).
      IF EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.id=v_row.id AND q.traite_le IS NULL) THEN
        SELECT t.fermees INTO v_n FROM private.h1s_traiter_seance(v_row.source_id::uuid, auth.uid(), NULL) t;
        v_processed:=v_processed+coalesce(v_n,0);
      END IF;
    END IF;
  END LOOP;
  RETURN v_processed;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. La lecture de la direction : les seances a regler
-- ---------------------------------------------------------------------------
-- Le montant qu'une politique donnerait pour une seance, sans rien ecrire : le
-- meme calcul que private.pai_due_seance (fenetre payable, duree due, ancienne
-- regle ou poids), [p_minutes] tenant lieu de mesure quand il est donne.
-- Information seulement : jamais appliquee par elle-meme.
CREATE OR REPLACE FUNCTION private.h1s_due_estimee(
  p_seance uuid, p public.politiques_commerciales, p_minutes numeric DEFAULT NULL)
RETURNS TABLE (montant bigint, presents integer, minutes_payees numeric, taux bigint)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s public.sessions;
  v_public text;
  v_fenetre numeric;
  v_duree_due integer;
  v_tenues numeric;
  v_regle public.politique_regles_paie;
  v_nb integer;
  v_poids_brut integer;
  v_poids integer;
  v_preuve boolean;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance;
  IF NOT FOUND OR p.version IS NULL THEN
    RETURN;
  END IF;
  SELECT g.type_public INTO v_public FROM public.groupes g WHERE g.id = v_s.groupe_id;
  taux := CASE v_public WHEN 'adulte' THEN p.taux_eleve_heure_adulte_mineur
                        ELSE p.taux_eleve_heure_enfant_mineur END;
  v_duree_due := CASE v_public WHEN 'adulte' THEN p.duree_due_adulte_minutes
                               ELSE p.duree_due_enfant_minutes END;
  SELECT f.minutes INTO v_fenetre FROM private.pai_fenetre(p_seance) f;
  IF taux IS NULL OR NOT coalesce(v_fenetre > 0, false) THEN
    RETURN;
  END IF;
  v_tenues := coalesce(p_minutes, private.pai_minutes_enseignant(p_seance), 0);
  minutes_payees := CASE WHEN v_duree_due IS NULL OR v_tenues >= v_duree_due THEN v_fenetre
                         ELSE least(v_tenues, v_fenetre) END;
  SELECT * INTO v_regle FROM public.politique_regles_paie g WHERE g.politique_version = p.version;
  IF v_regle.politique_version IS NULL THEN
    presents := private.pai_eleves_presents(p_seance);
    montant := pg_catalog.round(taux * presents * minutes_payees / 60)::bigint;
  ELSE
    SELECT count(*) FILTER (WHERE w.poids_pour_mille = 1000)::integer,
           coalesce(sum(w.poids_pour_mille), 0)::integer
      INTO v_nb, v_poids_brut
      FROM private.pai_poids_eleves(p_seance, v_regle) w;
    v_poids := v_poids_brut;
    IF v_nb = 0 AND v_poids_brut > 0 THEN
      SELECT x.preuve INTO v_preuve FROM private.pai_preuve_classe_vide(p_seance, v_regle, p_minutes) x;
      IF NOT coalesce(v_preuve, false) THEN
        v_poids := 0;
      END IF;
    END IF;
    presents := v_nb;
    montant := pg_catalog.round(taux * v_poids * minutes_payees / 60000)::bigint;
  END IF;
  RETURN NEXT;
END;
$function$;

-- Le nom d'une personne, pour dire qui a fait le geste.
CREATE OR REPLACE FUNCTION private.h1s_nom(p_id uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT nullif(pg_catalog.btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')), '')
    FROM public.profiles p WHERE p.id = p_id;
$function$;

-- Une seance de la file, telle qu'elle est ecrite : sa cause, la proposition du
-- serveur, et une fois reglee, qui, quoi, depuis quand.
CREATE OR REPLACE FUNCTION private.h1s_seance_json(p_seance uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s public.sessions;
  v_g public.groupes;
  v_zone text := private.bf1_fuseau_comptable();
  p public.politiques_commerciales;
  v_auj public.politiques_commerciales;
  v_sans_taux boolean;
  v_raisons text[];
  v_ouvertes integer;
  v_dec public.tresorerie_a_reprendre;
  v_ferme public.tresorerie_a_reprendre;
  v_mvt public.tresorerie_mouvements;
  v_fen_minutes numeric;
  v_etat text;
  v_cause text;
  v_geste text;
  v_est_montant bigint;
  v_auj_montant bigint;
  v_auj_taux bigint;
  v_auj_presents integer;
  v_auj_minutes numeric;
  v_ens uuid;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_s.groupe_id;
  p := private.pai_politique_au((coalesce(v_s.finance_started_at, v_s.started_at) AT TIME ZONE v_zone)::date);
  v_sans_taux := p.version IS NULL
    OR (p.taux_eleve_heure_enfant_mineur IS NULL AND p.taux_eleve_heure_adulte_mineur IS NULL);
  v_ens := coalesce(private.c29_enseignant_effectif_session(v_s.id), v_s.teacher_id);

  SELECT pg_catalog.array_agg(q.raison ORDER BY q.id), count(*)::integer
    INTO v_raisons, v_ouvertes
    FROM public.tresorerie_a_reprendre q
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text AND q.traite_le IS NULL;
  SELECT q.* INTO v_dec FROM public.tresorerie_a_reprendre q
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text AND q.decide_par IS NOT NULL
   ORDER BY q.decide_le DESC, q.id DESC LIMIT 1;
  SELECT q.* INTO v_ferme FROM public.tresorerie_a_reprendre q
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text AND q.traite_le IS NOT NULL
   ORDER BY q.traite_le DESC, q.id DESC LIMIT 1;
  SELECT m.* INTO v_mvt FROM public.tresorerie_mouvements m
   WHERE m.source_type = 'prestation' AND m.source_id = p_seance::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree';
  SELECT f.minutes INTO v_fen_minutes FROM private.pai_fenetre(p_seance) f;

  -- La paie ecrite d'abord : une seance payee dont une ligne est restee
  -- ouverte ne se dit jamais « en file » (elle ne l'est pas).
  v_etat := CASE WHEN v_mvt.id IS NOT NULL THEN 'payee'
                 WHEN v_ouvertes > 0 THEN 'en_file'
                 WHEN v_ferme.abandon_motif IS NOT NULL THEN 'abandonnee'
                 ELSE 'rien_du' END;
  v_cause := CASE
    WHEN v_ouvertes = 0 THEN NULL
    WHEN v_mvt.id IS NOT NULL THEN 'deja_payee'
    WHEN v_g.id IS NULL THEN 'autre'
    WHEN v_sans_taux THEN 'politique_sans_taux'
    WHEN 'duree_indeterminee' = ANY (v_raisons) AND v_s.status = 'tech_failure' THEN 'echec_technique'
    WHEN 'duree_indeterminee' = ANY (v_raisons) THEN 'duree_non_mesuree'
    WHEN 'regle_remuneration_absente' = ANY (v_raisons) THEN 'reglage_duree_absent'
    WHEN 'taux_change_absent' = ANY (v_raisons) THEN 'taux_change_absent'
    ELSE 'autre' END;
  v_geste := CASE
    WHEN v_cause IS NULL THEN NULL
    WHEN v_cause = 'politique_sans_taux' THEN 'fixer_montant'
    WHEN v_cause IN ('duree_non_mesuree', 'echec_technique') AND coalesce(v_fen_minutes > 0, false)
      THEN 'retenir_duree'
    WHEN v_cause IN ('duree_non_mesuree', 'echec_technique') THEN 'fixer_montant'
    ELSE 'reprendre' END;

  IF v_geste = 'retenir_duree' THEN
    SELECT e.montant INTO v_est_montant FROM private.h1s_due_estimee(p_seance, p, v_fen_minutes) e;
  END IF;
  IF v_cause = 'politique_sans_taux' THEN
    v_auj := private.pai_politique_au((pg_catalog.now() AT TIME ZONE v_zone)::date);
    SELECT e.montant, e.taux, e.presents, e.minutes_payees
      INTO v_auj_montant, v_auj_taux, v_auj_presents, v_auj_minutes
      FROM private.h1s_due_estimee(p_seance, v_auj, NULL) e;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'seanceId', v_s.id,
    'debut', v_s.started_at,
    'fin', v_s.ended_at,
    'classeId', v_g.id,
    'classe', v_g.libelle,
    'public', CASE v_g.type_public WHEN 'adulte' THEN 'adulte' ELSE 'enfant' END,
    'enseignant', pg_catalog.jsonb_build_object('id', v_ens, 'nom', private.h1s_nom(v_ens)),
    'politique', p.version,
    'devise', p.devise,
    'etat', v_etat,
    'cause', v_cause,
    'geste', v_geste,
    'raisons', coalesce(pg_catalog.to_jsonb(v_raisons), '[]'::jsonb),
    'enseignantMinutes', pg_catalog.floor(coalesce(private.pai_minutes_enseignant(v_s.id), 0))::integer,
    'elevesPresents', private.pai_eleves_presents(v_s.id),
    'elevesInscrits', (SELECT count(DISTINCT sp.profile_id)::integer FROM public.session_participants sp
                        WHERE sp.session_id = v_s.id AND sp.role = 'student' AND sp.deleted_at IS NULL),
    'fenetreMinutes', CASE WHEN v_fen_minutes > 0 THEN pg_catalog.floor(v_fen_minutes)::integer END,
    'montantDuree', CASE WHEN v_est_montant IS NOT NULL
                         THEN private.bf1_montant(v_est_montant, p.devise) END,
    'tarifAujourdhui', CASE WHEN v_auj_montant IS NOT NULL THEN pg_catalog.jsonb_build_object(
                         'politique', v_auj.version,
                         'montant', private.bf1_montant(v_auj_montant, v_auj.devise),
                         'taux', private.bf1_montant(v_auj_taux, v_auj.devise),
                         'presents', v_auj_presents,
                         'minutes', pg_catalog.floor(v_auj_minutes)::integer) END,
    'decision', CASE WHEN v_dec.id IS NOT NULL THEN pg_catalog.jsonb_build_object(
                  'montant', CASE WHEN v_dec.decision_montant_minor IS NOT NULL
                                  THEN private.bf1_montant(v_dec.decision_montant_minor, v_dec.decision_devise) END,
                  'minutes', CASE WHEN v_dec.decision_debut IS NOT NULL
                                  THEN pg_catalog.floor(extract(epoch FROM (v_dec.decision_fin - v_dec.decision_debut)) / 60)::integer END,
                  'abandon', v_dec.abandon_motif,
                  'motif', v_dec.decision_motif,
                  'par', private.h1s_nom(v_dec.decide_par),
                  'le', v_dec.decide_le) END,
    'montant', CASE WHEN v_mvt.id IS NOT NULL THEN private.bf1_montant(v_mvt.montant_minor, v_mvt.devise) END,
    -- Quand la paie a ete ecrite.
    'payeeLe', v_mvt.cree_le,
    -- Le plafond d'un montant fixe a la main (reglage de la direction), dans
    -- la devise de la seance ; null si le reglage manque (le geste refuse).
    'montantMax', CASE WHEN private.h1s_plafond_seance() IS NOT NULL AND p.devise IS NOT NULL
                       THEN private.bf1_montant(private.h1s_plafond_seance(), p.devise) END,
    'traiteLe', CASE WHEN v_ouvertes = 0 THEN v_ferme.traite_le END,
    'traitePar', CASE WHEN v_ouvertes = 0 THEN private.h1s_nom(v_ferme.traite_par) END,
    'traiteSysteme', CASE WHEN v_ouvertes = 0 THEN v_ferme.traite_systeme END,
    'traiteMotif', CASE WHEN v_ouvertes = 0 THEN v_ferme.traite_motif END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.paie_seances_a_regler()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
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
    'seances', coalesce((
      SELECT pg_catalog.jsonb_agg(private.h1s_seance_json(x.sid) ORDER BY x.debut, x.sid)
        FROM (SELECT DISTINCT s.id AS sid, s.started_at AS debut
                FROM public.tresorerie_a_reprendre q
                JOIN public.sessions s ON s.id::text = q.source_id
               WHERE q.source_type = 'prestation' AND q.traite_le IS NULL) x), '[]'::jsonb));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. Les gestes par seance
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.h1s_garde_decision()
RETURNS void
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() = 'admin' AND auth.jwt() ->> 'aal' = 'aal2', false) THEN
    RAISE EXCEPTION 'decision_tresorerie_refusee' USING ERRCODE = '42501';
  END IF;
END;
$function$;

-- Une seance deja payee quand un geste arrive (une ligne restee ouverte, ou
-- une paie ecrite entre la lecture et le geste) : aucune decision n'est
-- ecrite ; les lignes ouvertes se ferment avec « Deja payee le ... », le geste
-- est journalise, et la seance est rendue telle qu'elle est, avec
-- « dejaPayee » pour que l'ecran le dise.
CREATE OR REPLACE FUNCTION private.h1s_geste_sur_seance_payee(p_seance uuid, p_geste text, p_saisie jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_fermees integer;
BEGIN
  SELECT t.fermees INTO v_fermees FROM private.h1s_traiter_seance(p_seance, auth.uid(), NULL) t;
  PERFORM public.log_sensitive_access('tresorerie_seance_deja_payee', 'sessions', p_seance::text,
    pg_catalog.jsonb_build_object('geste', p_geste, 'saisie', p_saisie, 'lignes_fermees', v_fermees,
                                  'quoi', 'aucune decision ecrite : la paie de la seance etait deja ecrite'));
  RETURN private.h1s_seance_json(p_seance) || pg_catalog.jsonb_build_object('dejaPayee', true);
END;
$function$;

-- Payer une seance au montant fixe par la direction, avec son motif.
CREATE OR REPLACE FUNCTION public.paie_seance_fixer_montant(p_seance uuid, p_montant_minor bigint, p_motif text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s public.sessions;
  p public.politiques_commerciales;
  v_id bigint;
BEGIN
  PERFORM private.h1s_garde_decision();
  IF p_montant_minor IS NULL OR p_montant_minor <= 0 THEN
    RAISE EXCEPTION 'montant_invalide' USING ERRCODE = '22023';
  END IF;
  -- Jamais au-dessus du plafond d'une seance (reglage de la direction).
  PERFORM private.h1s_verifier_plafond(p_montant_minor);
  IF pg_catalog.char_length(pg_catalog.btrim(coalesce(p_motif, ''))) NOT BETWEEN 5 AND 500 THEN
    RAISE EXCEPTION 'motif_requis' USING ERRCODE = '22023';
  END IF;
  -- La seance verrouillee d'abord, dans l'ordre de private.pai_due_seance.
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'decision_tresorerie_introuvable' USING ERRCODE = '22023';
  END IF;
  p := private.pai_politique_au((coalesce(v_s.finance_started_at, v_s.started_at)
                                 AT TIME ZONE private.bf1_fuseau_comptable())::date);
  IF p.devise IS NULL THEN
    RAISE EXCEPTION 'politique_absente' USING ERRCODE = '22023';
  END IF;
  SELECT q.id INTO v_id FROM public.tresorerie_a_reprendre q
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text AND q.traite_le IS NULL
     AND q.raison IN ('duree_indeterminee', 'regle_remuneration_absente')
   ORDER BY (q.raison = 'duree_indeterminee') DESC, q.id
   LIMIT 1
   FOR UPDATE;
  IF v_id IS NULL THEN
    RAISE EXCEPTION 'decision_tresorerie_introuvable' USING ERRCODE = '22023';
  END IF;
  IF private.h1s_deja_payee(p_seance::text) THEN
    RETURN private.h1s_geste_sur_seance_payee(p_seance, 'fixer_montant',
      pg_catalog.jsonb_build_object('montant_minor', p_montant_minor));
  END IF;
  -- Le geste existant, corrige (bloc 2), puis le motif sur la meme ligne.
  PERFORM public.decider_tresorerie_montant(v_id, p_montant_minor, p.devise);
  UPDATE public.tresorerie_a_reprendre SET decision_motif = pg_catalog.btrim(p_motif) WHERE id = v_id;
  PERFORM private.h1s_traiter_seance(p_seance, auth.uid(), NULL);
  RETURN private.h1s_seance_json(p_seance);
END;
$function$;

-- Retenir la fenetre payable de la seance comme duree (proposition du serveur).
CREATE OR REPLACE FUNCTION public.paie_seance_retenir_duree(p_seance uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_id bigint;
  v_debut timestamptz;
  v_fin timestamptz;
BEGIN
  PERFORM private.h1s_garde_decision();
  PERFORM 1 FROM public.sessions s WHERE s.id = p_seance FOR UPDATE;
  SELECT q.id INTO v_id FROM public.tresorerie_a_reprendre q
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text AND q.traite_le IS NULL
     AND q.raison = 'duree_indeterminee'
   ORDER BY q.id
   LIMIT 1
   FOR UPDATE;
  IF v_id IS NULL THEN
    RAISE EXCEPTION 'decision_tresorerie_introuvable' USING ERRCODE = '22023';
  END IF;
  IF private.h1s_deja_payee(p_seance::text) THEN
    RETURN private.h1s_geste_sur_seance_payee(p_seance, 'retenir_duree', '{}'::jsonb);
  END IF;
  SELECT f.debut, f.fin INTO v_debut, v_fin FROM private.pai_fenetre(p_seance) f;
  IF v_debut IS NULL OR v_fin IS NULL OR v_fin <= v_debut THEN
    RAISE EXCEPTION 'fenetre_absente' USING ERRCODE = '22023';
  END IF;
  PERFORM public.decider_tresorerie_duree(v_id, v_debut, v_fin);
  PERFORM private.h1s_traiter_seance(p_seance, auth.uid(), NULL);
  RETURN private.h1s_seance_json(p_seance);
END;
$function$;

-- Relire une seance dont la cause a ete corrigee ailleurs (ou deja payee).
CREATE OR REPLACE FUNCTION public.paie_seance_reprendre(p_seance uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.h1s_garde_decision();
  PERFORM 1 FROM public.sessions s WHERE s.id = p_seance FOR UPDATE;
  IF NOT EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
                  WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text
                    AND q.traite_le IS NULL) THEN
    RAISE EXCEPTION 'decision_tresorerie_introuvable' USING ERRCODE = '22023';
  END IF;
  IF private.h1s_deja_payee(p_seance::text) THEN
    RETURN private.h1s_geste_sur_seance_payee(p_seance, 'reprendre', '{}'::jsonb);
  END IF;
  PERFORM private.h1s_traiter_seance(p_seance, auth.uid(), NULL);
  PERFORM public.log_sensitive_access('tresorerie_seance_reprise', 'sessions', p_seance::text, '{}'::jsonb);
  RETURN private.h1s_seance_json(p_seance);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 8. Les revenus de l'enseignant : `regle` non nulle des que le mois a des
--    seances (octobre, politique sans taux, n'est plus « indisponible »)
-- ---------------------------------------------------------------------------
SELECT pg_temp.h1s_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
$a$                  WHEN v_regle.id IS NULL THEN NULL$a$,
$n$                  WHEN v_regle.id IS NULL AND pg_catalog.jsonb_array_length(v_seances) = 0 THEN NULL -- H1-SUITE$n$);

-- Le mois d'une politique sans taux (octobre) n'a ni regle horaire ni
-- mouvement avant la decision de la direction : la devise restait nulle et
-- l'ecran refusait de lire le mois. Elle se lit alors dans la politique du
-- mois (toutes les politiques ont une devise, colonne NOT NULL).
SELECT pg_temp.h1s_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
$a$  v_devise := coalesce(v_devise, CASE WHEN v_par_eleve THEN v_pol.devise ELSE v_regle.devise END);$a$,
$n$  v_devise := coalesce(v_devise, CASE WHEN v_par_eleve THEN v_pol.devise ELSE v_regle.devise END, v_pol.devise); -- H1-SUITE$n$);

-- ---------------------------------------------------------------------------
-- Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'private.h1s_aucun_eleve_compte(uuid,text)',
      'private.h1s_traiter_seance(uuid,uuid,text)',
      'private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)',
      'private.h1s_nom(uuid)',
      'private.h1s_seance_json(uuid)',
      'private.h1s_garde_decision()',
      'private.h1s_plafond_seance()',
      'private.h1s_verifier_plafond(bigint)',
      'private.h1s_deja_payee(text)',
      'private.h1s_geste_sur_seance_payee(uuid,text,jsonb)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY[
      'public.paie_seances_a_regler()',
      'public.paie_seance_fixer_montant(uuid,bigint,text)',
      'public.paie_seance_retenir_duree(uuid)',
      'public.paie_seance_reprendre(uuid)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role', v_f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.h1s_aucun_eleve_compte(uuid,text), private.h1s_traiter_seance(uuid,uuid,text), private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric), private.h1s_nom(uuid), private.h1s_seance_json(uuid), private.h1s_garde_decision(), private.h1s_plafond_seance(), private.h1s_verifier_plafond(bigint), private.h1s_deja_payee(text), private.h1s_geste_sur_seance_payee(uuid,text,jsonb), private.h1s_valider_plafond_seance(), public.paie_seances_a_regler(), public.paie_seance_fixer_montant(uuid,bigint,text), public.paie_seance_retenir_duree(uuid), public.paie_seance_reprendre(uuid) FROM agent_ro';
  END IF;
END;
$droits$;

COMMENT ON FUNCTION public.paie_seances_a_regler() IS
  'H1-SUITE : les seances dont la paie attend la direction (tresorerie_a_reprendre ouverte), une par seance : cause, proposition du serveur, montant « au tarif d''aujourd''hui » pour une politique sans taux (information), et peutDecider. Direction et comptable, compte valide.';
COMMENT ON FUNCTION public.paie_seance_fixer_montant(uuid, bigint, text) IS
  'H1-SUITE : la direction (aal2) fixe le montant d''une seance de la file, avec son motif, jamais au-dessus du plafond paie.seance_montant_max_mineur ; passe par decider_tresorerie_montant, recalcule et ferme la seance quand la paie est ecrite. Seance deja payee : aucune decision ecrite, la ligne ouverte se ferme (« Deja payee le ... »), dejaPayee. Rend la seance telle qu''ecrite.';
COMMENT ON FUNCTION public.paie_seance_retenir_duree(uuid) IS
  'H1-SUITE : la direction (aal2) retient la fenetre payable de la seance (private.pai_fenetre) comme duree ; passe par decider_tresorerie_duree, recalcule et ferme la seance quand la paie est ecrite ou que rien n''est du. Seance deja payee : aucune decision ecrite, dejaPayee.';
COMMENT ON FUNCTION public.paie_seance_reprendre(uuid) IS
  'H1-SUITE : la direction (aal2) relit une seance de la file dont la cause a ete corrigee ailleurs ; ferme la seance quand la paie est ecrite (ou l''etait deja) ou que rien n''est du. Personne de mesure : la seance reste dans la file.';
COMMENT ON FUNCTION private.h1s_traiter_seance(uuid, uuid, text) IS
  'H1-SUITE : recalcule une seance (remuneration_due_seance) et ferme ses lignes ouvertes quand la paie est ecrite ou que rien n''est du, avec la trace (traite_par ou traite_systeme, traite_motif). Privee.';
COMMENT ON FUNCTION private.h1s_due_estimee(uuid, public.politiques_commerciales, numeric) IS
  'H1-SUITE : le montant qu''une politique donnerait pour une seance, meme calcul que private.pai_due_seance, sans rien ecrire. Information seulement. Privee.';
COMMENT ON FUNCTION private.h1s_plafond_seance() IS
  'H1-SUITE : le plafond d''un montant fixe a la main pour une seance (app_config paie.seance_montant_max_mineur, unite mineure), ou null si le reglage manque : le geste est alors refuse. Privee.';
COMMENT ON FUNCTION private.h1s_valider_plafond_seance() IS
  'H1-SUITE : garde la cle paie.seance_montant_max_mineur d''app_config (entier de 100 a 100000).';

-- ---------------------------------------------------------------------------
-- 9. Rattrapage : les deux lignes de novembre ou personne n'a ete mesure
-- ---------------------------------------------------------------------------
-- Geste explicite de l'installation, decide par le pilote le 18/12 : il ne
-- devient jamais une regle (apres l'installation, une seance ou personne
-- n'est mesure reste dans la file pour la direction). Predicat strict : ligne
-- « duree indeterminee » ouverte, sans decision humaine, seule ligne ouverte
-- de sa seance ; seance close (`ended`), de classe, sans paie ecrite, d'une
-- politique a taux par eleve (octobre exclu : la direction fixe le montant) ;
-- enseignant non mesure dans la fenetre payable ; aucun eleve compte. Trace :
-- la ligne (traite_le, traite_motif, traite_systeme) et une ligne
-- d'audit_logs par ligne fermee (qui, quoi, pourquoi). Plafond : 2 lignes.
-- La fonction vit le temps de la session (pg_temp) ; le scenario du lot la
-- rejoue.
CREATE OR REPLACE FUNCTION pg_temp.h1s_rattrapage()
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
  r record;
  v_n integer := 0;
  c_motif constant text := 'Rien n''est dû : personne n''a été mesuré présent (ni l''enseignant ni aucun élève). '
    || 'Ligne fermée à l''installation de H1-SUITE, décision du pilote du 18/12/2026.';
BEGIN
  FOR r IN
    UPDATE public.tresorerie_a_reprendre q
       SET traite_le = pg_catalog.now(), traite_par = NULL,
           traite_systeme = 'migration H1-SUITE', traite_motif = c_motif
      FROM public.sessions s
           CROSS JOIN LATERAL private.pai_politique_au(
             (coalesce(s.finance_started_at, s.started_at) AT TIME ZONE private.bf1_fuseau_comptable())::date) p
     WHERE s.id::text = q.source_id
       AND q.source_type = 'prestation' AND q.raison = 'duree_indeterminee'
       AND q.traite_le IS NULL AND q.decide_par IS NULL
       AND NOT EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre o
                        WHERE o.source_type = 'prestation' AND o.source_id = q.source_id
                          AND o.traite_le IS NULL AND o.id <> q.id)
       AND s.status = 'ended' AND s.groupe_id IS NOT NULL
       AND NOT private.h1s_deja_payee(q.source_id)
       AND (p.taux_eleve_heure_enfant_mineur IS NOT NULL OR p.taux_eleve_heure_adulte_mineur IS NOT NULL)
       AND coalesce(private.pai_minutes_enseignant(s.id), 0) <= 0
       AND private.h1s_aucun_eleve_compte(s.id, p.version)
    RETURNING q.id, q.source_id, s.started_at
  LOOP
    v_n := v_n + 1;
    PERFORM public.log_sensitive_access('tresorerie_ligne_fermee_installation', 'tresorerie_a_reprendre',
      r.id::text, pg_catalog.jsonb_build_object(
        'par', 'systeme : migration H1-SUITE (decision du pilote du 18/12/2026)',
        'seance', r.source_id,
        'seance_debut', r.started_at,
        'quoi', 'ligne « duree indeterminee » fermee sans paie ecrite',
        'pourquoi', 'personne n''a ete mesure present (ni l''enseignant ni aucun eleve) : rien n''est du'));
  END LOOP;
  RAISE NOTICE 'H1-SUITE : % ligne(s) de tresorerie_a_reprendre fermee(s) a l''installation (personne de mesure)', v_n;
  IF v_n > 2 THEN
    RAISE EXCEPTION 'H1-SUITE : % lignes seraient fermees, 2 au plus attendues : relire la production avant d''installer', v_n;
  END IF;
  RETURN v_n;
END;
$$;

DO $rattrapage$
BEGIN
  PERFORM pg_temp.h1s_rattrapage();
END;
$rattrapage$;

-- ---------------------------------------------------------------------------
-- Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  -- pai_due_seance porte ses deux retouches, et aucune regle « rien n'est du »
  -- quand personne n'est mesure.
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'private.pai_due_seance(uuid,public.politiques_commerciales)'::pg_catalog.regprocedure), 'H1-SUITE') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'private.pai_due_seance(uuid,public.politiques_commerciales)'::pg_catalog.regprocedure), 'v_rien_du') > 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.mes_revenus_enseignant(date)'::pg_catalog.regprocedure), 'H1-SUITE') = 0 THEN
    RAISE EXCEPTION 'H1-SUITE : retouche absente apres remplacement';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
      'private.h1s_aucun_eleve_compte(uuid,text)', 'private.h1s_traiter_seance(uuid,uuid,text)',
      'private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)', 'private.h1s_nom(uuid)',
      'private.h1s_seance_json(uuid)', 'private.h1s_garde_decision()',
      'private.h1s_plafond_seance()', 'private.h1s_verifier_plafond(bigint)', 'private.h1s_deja_payee(text)',
      'private.h1s_geste_sur_seance_payee(uuid,text,jsonb)', 'private.h1s_valider_plafond_seance()'] LOOP
    IF pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H1-SUITE : % ouverte a un role client', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY[
      'public.paie_seances_a_regler()', 'public.paie_seance_fixer_montant(uuid,bigint,text)',
      'public.paie_seance_retenir_duree(uuid)', 'public.paie_seance_reprendre(uuid)',
      'public.decider_tresorerie_montant(bigint,bigint,text)', 'public.reprendre_alimentation_tresorerie()'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H1-SUITE : droits inattendus sur %', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'public.remuneration_due_seance(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.remuneration_due_seance(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H1-SUITE : remuneration_due_seance ouverte a un role client';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.tresorerie_a_reprendre'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'H1-SUITE : RLS absente sur tresorerie_a_reprendre';
  END IF;
  -- Le plafond d'une seance existe, se lit, et son declencheur le garde.
  IF private.h1s_plafond_seance() IS NULL
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                     WHERE t.tgrelid = 'public.app_config'::pg_catalog.regclass
                       AND t.tgname = 'app_config_paie_seance_montant_max' AND t.tgenabled <> 'D') THEN
    RAISE EXCEPTION 'H1-SUITE : plafond d''une seance absent ou non garde';
  END IF;
END;
$postflight$;
