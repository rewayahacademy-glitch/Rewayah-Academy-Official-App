-- PAIE-45-47 (11/12/2026) : l'enseignant recoit 45 % du prix pour un eleve
-- enfant, 47 % pour un adulte, et un eleve absent a une seance compte pour
-- moitie quand son mois est paye.
--
-- Source : docs/current/DECISION-TARIFS-2026-10-18.md, section « Decision du
-- directeur du 03/12/2026 » (points 1 a 5 et 8 pour la preuve des 15 minutes),
-- valeurs dans docs/current/tarifs-2026-10-18.json. Lignes P1 et P2 de
-- docs/current/CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md.
--
-- CE QUE FAIT CE FICHIER
--   1. Une NOUVELLE version de la politique commerciale, `v2.3.0`, copie de
--      `v2.2.0` : seule la paie de l'enfant change, 1,90 $ par eleve present
--      et par heure (55 x 0,45 / 13 = 1,904 $), plafond egal au taux. L'adulte
--      reste a 1,57 $ (65 x 0,47 / 19,5). Les versions passees ne sont pas
--      touchees : un mois deja ecrit ou verse garde sa version.
--      DATE D'EFFET : le 01/01/2027, premier jour d'un mois, pour ne couper
--      aucun mois en cours en deux (le mois de decembre garde `v2.2.0`). Pour
--      appliquer plus tot, la date de cette seule insertion est a changer
--      avant l'installation (un autre premier jour libre, apres le
--      01/12/2026).
--   2. La part de l'enseignant (`politique_part_enseignant`) : 450 / 470 pour
--      mille ; la repartition montree aux familles (`repartitions_paiement`) :
--      poste « enseignant » a 460 pour mille (moyenne d'un public 50 / 50),
--      10 pour mille de plus au poste « benefice » pour que la somme reste 1000.
--   3. Une table de reglages par version de politique, `politique_regles_paie` :
--      presence payee en entier a partir de 10 minutes connectees ; un absent
--      compte pour 500 pour mille si son mois est paye, 0 sinon ; une classe
--      ou personne n'est venu n'est due que si l'enseignant est arrive a
--      l'heure (tolerance 5 minutes, valeur PROPOSEE, non decidee) et est reste
--      15 minutes. Une version sans ligne ici garde l'ancien calcul a
--      l'identique (v1, v2.0.0 a v2.2.0).
--   4. Deux tables de MOTIFS ecrites par le serveur au moment de la paie :
--      `paie_seances_motifs` (une ligne par seance) et `paie_seance_eleves`
--      (une ligne par eleve : motif, minutes connectees, poids, part en
--      centimes). L'ecran de paie ne calcule rien, il lit ces lignes.
--   5. Le calcul de reference, `private.pai_due_seance` (meme signature, meme
--      contrat, meme ecriture dans `tresorerie_mouvements`) :
--        * present : connecte au moins `presence_minutes_min` minutes (ou
--          presence corrigee a la main par la direction) : poids 1000 ;
--        * absent, mois paye : poids 500 (`absent_mois_paye_pour_mille`) ;
--        * absent, mois non paye : poids 0 ;
--        * un eleve connecte moins de 10 minutes compte absent (motif
--          « presence partielle ») ;
--        * mois paye = une facture mensuelle `financee`, au total strictement
--          positif, pour le mois de la seance (fuseau comptable) : on ne verse
--          jamais un argent qui n'a pas ete recu ;
--        * montant = taux x somme des poids / 1000 x duree payee / 60, arrondi
--          comme avant (tout present : exactement l'ancien montant) ;
--        * classe entiere absente (aucun present) : due seulement si le
--          journal de presence de la salle prouve que l'enseignant etait la a
--          l'heure et y est reste au moins 15 minutes ; sinon rien. Une duree
--          tranchee par la direction vaut preuve des 15 minutes si elle les
--          atteint.
--   6. `private.pai_minutes_payees` : la garde de coherence de la duree payee
--      lit les poids ecrits quand la seance en a (sinon : l'ancien compte).
--   7. `public.mes_motifs_paie_enseignant(mois, enseignant)` : la lecture de
--      l'ecran de paie (regle du mois, motif par seance, motif et part par
--      eleve). Garde identique a `mes_durees_payees_enseignant`.
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * aucun montant deja ecrit n'est recalcule ni reecrit ; aucune ligne
--     existante n'est modifiee ni retiree ;
--   * pas de proratisation d'un remplacement en cours de seance (point 8 de la
--     decision) : la paie reste celle de l'enseignant effectif ;
--   * pas de notification « Seance manquee » a la famille (point 3) ;
--   * pas de changement de `public.mes_revenus_enseignant` : ses champs
--     `present` et `presence` restent ceux d'avant, les motifs viennent de la
--     nouvelle lecture ;
--   * la presence mesuree (`private.presence_temps_reel`) n'est pas modifiee.
--
-- Une absence « excusee » par la direction compte comme une absence (moitie
-- si le mois est paye) : la decision du 03/12 ne la traite pas a part.
--
-- Fichier SANS mot d'effacement (regle B5), sans BEGIN ni COMMIT de premier
-- niveau, rejouable (CREATE OR REPLACE, ON CONFLICT DO NOTHING). Le pilote
-- l'installe. Scenario : supabase/tests/scenarios_paie_45_47.sql.
-- PREREQUIS : 20261125310000 (private.pai_minutes_payees) et les migrations
-- de PAIE-FENETRE et PRESENCE-MINUTES.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.pai_due_seance(uuid,public.politiques_commerciales)',
    'private.pai_minutes_payees(uuid,public.politiques_commerciales)',
    'private.pai_minutes_enseignant(uuid)',
    'private.pai_eleves_presents(uuid)',
    'private.pai_fenetre(uuid)',
    'private.pai_releve_seances(timestamptz,timestamptz)',
    'private.presence_mesure(uuid,uuid,timestamptz,timestamptz)',
    'private.presence_temps_reel(uuid,uuid)',
    'private.c29_enseignant_effectif_session(uuid)',
    'private.bf1_fuseau_comptable()',
    'private.bf1_montant(bigint,text)',
    'private.fac_politique_au(date)',
    'private.fac_politique_immuable()',
    'private.politique_part_version_publiee()',
    'public.x217_mettre_en_file(text,text,text)',
    'public.x217_montant_ref(bigint,text,timestamptz)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'PAIE-45-47 : % absente, installer d''abord PAIE-FENETRE et REVENUS-DUREE-PAYEE', v_f;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM public.politiques_commerciales WHERE version = 'v2.2.0') THEN
    RAISE EXCEPTION 'PAIE-45-47 : la politique v2.2.0 est absente';
  END IF;
  -- pai_due_seance doit etre celle de PAIE-FENETRE (ou deja celle de ce fichier).
  IF NOT EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid = 'private.pai_due_seance(uuid,public.politiques_commerciales)'::pg_catalog.regprocedure
          AND (pg_catalog.strpos(p.prosrc, 'private.pai_fenetre') > 0
               OR pg_catalog.strpos(p.prosrc, 'PAIE-45-47') > 0)) THEN
    RAISE EXCEPTION 'PAIE-45-47 : pai_due_seance n''est pas la definition attendue (PAIE-FENETRE absente)';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La politique v2.3.0 (copie de v2.2.0, paie de l'enfant a 1,90 $)
-- ---------------------------------------------------------------------------
INSERT INTO public.politiques_commerciales
SELECT (pg_catalog.jsonb_populate_record(NULL::public.politiques_commerciales,
          pg_catalog.to_jsonb(p) || pg_catalog.jsonb_build_object(
            'version', 'v2.3.0',
            'date_effet', DATE '2027-01-01',
            'taux_eleve_heure_enfant_mineur', 190,
            'plafond_eleve_heure_enfant_mineur', 190,
            'publiee_par', NULL,
            'publiee_le', pg_catalog.clock_timestamp()))).*
  FROM public.politiques_commerciales p
 WHERE p.version = 'v2.2.0'
   AND DATE '2027-01-01' > (SELECT max(q.date_effet) FROM public.politiques_commerciales q)
ON CONFLICT DO NOTHING;

INSERT INTO public.politique_part_enseignant
  (politique_version, part_enfant_pour_mille, part_adulte_pour_mille, decision_ref)
SELECT 'v2.3.0', 450, 470,
       'DECISION-TARIFS-2026-10-18.md, decision du directeur du 03/12/2026 (45 % enfant, 47 % adulte) ; PAIE-45-47'
 WHERE EXISTS (SELECT 1 FROM public.politiques_commerciales p WHERE p.version = 'v2.3.0')
ON CONFLICT DO NOTHING;

INSERT INTO public.repartitions_paiement
  (politique_version, base_eleves_enfants, base_eleves_adultes, postes)
SELECT 'v2.3.0', r.base_eleves_enfants, r.base_eleves_adultes,
       (SELECT pg_catalog.jsonb_agg(
                 CASE e ->> 'poste'
                   WHEN 'enseignant' THEN pg_catalog.jsonb_build_object('poste', 'enseignant', 'pour_mille', 460)
                   WHEN 'benefice' THEN pg_catalog.jsonb_build_object(
                     'poste', 'benefice', 'pour_mille', (e ->> 'pour_mille')::integer + 10)
                   ELSE e END ORDER BY o)
          FROM pg_catalog.jsonb_array_elements(r.postes) WITH ORDINALITY AS x(e, o))
  FROM public.repartitions_paiement r
 WHERE r.politique_version = 'v2.2.0'
   AND EXISTS (SELECT 1 FROM public.politiques_commerciales p WHERE p.version = 'v2.3.0')
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Les reglages de la paie, par version de politique
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.politique_regles_paie (
  politique_version text PRIMARY KEY CHECK (politique_version ~ '^v[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$'),
  presence_minutes_min integer NOT NULL CHECK (presence_minutes_min BETWEEN 1 AND 120),
  absent_mois_paye_pour_mille integer NOT NULL CHECK (absent_mois_paye_pour_mille BETWEEN 0 AND 1000),
  absent_mois_non_paye_pour_mille integer NOT NULL CHECK (absent_mois_non_paye_pour_mille BETWEEN 0 AND 1000),
  classe_vide_preuve_minutes integer NOT NULL CHECK (classe_vide_preuve_minutes BETWEEN 1 AND 120),
  classe_vide_retard_max_minutes integer NOT NULL CHECK (classe_vide_retard_max_minutes BETWEEN 0 AND 60),
  decision_ref text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(decision_ref)) BETWEEN 1 AND 300),
  enregistre_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
COMMENT ON TABLE public.politique_regles_paie IS
  'PAIE-45-47 : reglages de la paie de l''enseignant par version de la politique commerciale (presence payee en entier a partir de N minutes, part d''un absent selon que son mois est paye, preuve de presence de l''enseignant pour une classe ou personne n''est venu). Ajout seul (une ligne ne se modifie pas) ; une version sans ligne garde l''ancien calcul. Aucune policy : lue par les fonctions du serveur seulement.';
ALTER TABLE public.politique_regles_paie ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.politique_regles_paie FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- Pas de cle etrangere vers politiques_commerciales (meme choix que
-- politique_part_enseignant : des scenarios existants y retirent une version le
-- temps de leur transaction) ; une ligne ne s'ecrit que pour une version
-- publiee (declencheur), et ne se modifie pas : une nouvelle valeur, une
-- nouvelle version.
DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgname = 'politique_regles_paie_version_publiee'
                    AND t.tgrelid = 'public.politique_regles_paie'::pg_catalog.regclass) THEN
    CREATE TRIGGER politique_regles_paie_version_publiee
      BEFORE INSERT ON public.politique_regles_paie
      FOR EACH ROW EXECUTE FUNCTION private.politique_part_version_publiee();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgname = 'politique_regles_paie_immuable'
                    AND t.tgrelid = 'public.politique_regles_paie'::pg_catalog.regclass) THEN
    CREATE TRIGGER politique_regles_paie_immuable
      BEFORE UPDATE ON public.politique_regles_paie
      FOR EACH ROW EXECUTE FUNCTION private.fac_politique_immuable();
  END IF;
END;
$declencheur$;

INSERT INTO public.politique_regles_paie
  (politique_version, presence_minutes_min, absent_mois_paye_pour_mille, absent_mois_non_paye_pour_mille,
   classe_vide_preuve_minutes, classe_vide_retard_max_minutes, decision_ref)
SELECT 'v2.3.0', 10, 500, 0, 15, 5,
       'DECISION-TARIFS-2026-10-18.md, decision du directeur du 03/12/2026, points 1 a 5 et 8 ; tolerance de retard de 5 minutes proposee par l''agent, a confirmer'
 WHERE EXISTS (SELECT 1 FROM public.politiques_commerciales p WHERE p.version = 'v2.3.0')
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- 3. Les motifs ecrits par le serveur au moment de la paie
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.paie_seances_motifs (
  session_id uuid PRIMARY KEY,
  politique_version text NOT NULL,
  motif text NOT NULL CHECK (motif IN (
    'normale', 'classe_absente_comptee', 'classe_absente_sans_preuve',
    'classe_absente_aucun_eleve_a_jour', 'decidee_direction')),
  enseignant_minutes integer,
  ecrit_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
COMMENT ON TABLE public.paie_seances_motifs IS
  'PAIE-45-47 : le motif de la paie de chaque seance, ecrit par private.pai_due_seance avec le montant (normale, classe entiere absente comptee ou non, montant decide par la direction). Lu par public.mes_motifs_paie_enseignant. Aucune policy.';
ALTER TABLE public.paie_seances_motifs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.paie_seances_motifs FROM PUBLIC, anon, authenticated, service_role, agent_ro;

CREATE TABLE IF NOT EXISTS public.paie_seance_eleves (
  session_id uuid NOT NULL,
  profile_id uuid NOT NULL,
  motif text NOT NULL CHECK (motif IN (
    'present', 'absent_moitie', 'absent_rien', 'partielle_moitie', 'partielle_rien')),
  minutes integer NOT NULL CHECK (minutes >= 0),
  mois_paye boolean NOT NULL,
  poids_pour_mille integer NOT NULL CHECK (poids_pour_mille BETWEEN 0 AND 1000),
  part_mineur bigint NOT NULL CHECK (part_mineur >= 0),
  ecrit_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  PRIMARY KEY (session_id, profile_id)
);
COMMENT ON TABLE public.paie_seance_eleves IS
  'PAIE-45-47 : pour chaque eleve d''une seance payee, le motif (present, absent mois paye : moitie, absent mois non paye : rien, presence partielle), ses minutes connectees, le poids retenu (pour mille) et sa part du montant, en centimes. Ecrit par private.pai_due_seance. Aucune policy.';
ALTER TABLE public.paie_seance_eleves ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.paie_seance_eleves FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- ---------------------------------------------------------------------------
-- 4. Les poids des eleves d'une seance
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.pai_poids_eleves(p_seance uuid, r public.politique_regles_paie)
RETURNS TABLE (profile_id uuid, minutes integer, motif text, mois_paye boolean, poids_pour_mille integer)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_zone text := private.bf1_fuseau_comptable();
  v_mois date;
BEGIN
  SELECT pg_catalog.date_trunc('month', (s.started_at AT TIME ZONE v_zone))::date INTO v_mois
    FROM public.sessions s WHERE s.id = p_seance;
  RETURN QUERY
  WITH base AS (
    SELECT sp.profile_id AS pid, t.minutes AS mins, t.statut AS statut,
           (t.statut <> 'excusee'
            AND (t.statut = 'presente' OR t.minutes >= r.presence_minutes_min)) AS present,
           EXISTS (SELECT 1 FROM public.factures_mensuelles f
                    WHERE f.profile_id = sp.profile_id AND f.mois = v_mois
                      AND f.statut = 'financee' AND f.total_mineur > 0) AS paye
      FROM public.session_participants sp
      CROSS JOIN LATERAL private.presence_temps_reel(sp.session_id, sp.profile_id) t
     WHERE sp.session_id = p_seance AND sp.role = 'student' AND sp.deleted_at IS NULL
  )
  SELECT DISTINCT ON (b.pid)
         b.pid, coalesce(b.mins, 0),
         CASE WHEN b.present THEN 'present'
              WHEN b.statut = 'partielle' AND b.paye THEN 'partielle_moitie'
              WHEN b.statut = 'partielle' THEN 'partielle_rien'
              WHEN b.paye THEN 'absent_moitie'
              ELSE 'absent_rien' END,
         b.paye,
         CASE WHEN b.present THEN 1000
              WHEN b.paye THEN r.absent_mois_paye_pour_mille
              ELSE r.absent_mois_non_paye_pour_mille END
    FROM base b
   ORDER BY b.pid;
END;
$function$;

-- La preuve qu'un enseignant etait dans la salle a l'heure et y est reste le
-- temps voulu (classe entiere absente). Journal de presence de la salle
-- seulement, jamais une declaration. Duree tranchee par la direction : p_decidee
-- (minutes) tient lieu de mesure.
CREATE OR REPLACE FUNCTION private.pai_preuve_classe_vide(
  p_seance uuid, r public.politique_regles_paie, p_decidee numeric DEFAULT NULL)
RETURNS TABLE (preuve boolean, enseignant_minutes integer)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s public.sessions;
  v_f record;
  v_m record;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance;
  IF NOT FOUND THEN
    preuve := false;
    RETURN NEXT;
    RETURN;
  END IF;
  IF p_decidee IS NOT NULL THEN
    enseignant_minutes := pg_catalog.floor(p_decidee)::integer;
    preuve := p_decidee >= r.classe_vide_preuve_minutes;
    RETURN NEXT;
    RETURN;
  END IF;
  SELECT f.debut, f.fin INTO v_f FROM private.pai_fenetre(p_seance) f;
  IF v_f.fin IS NULL THEN
    preuve := false;
    RETURN NEXT;
    RETURN;
  END IF;
  SELECT x.arrivee, x.secondes INTO v_m
    FROM private.presence_mesure(
           p_seance, coalesce(private.c29_enseignant_effectif_session(p_seance), v_s.teacher_id),
           v_f.debut, least(v_f.fin, coalesce(v_s.finance_ended_at, pg_catalog.now()))) x;
  enseignant_minutes := pg_catalog.floor(coalesce(v_m.secondes, 0) / 60)::integer;
  preuve := v_m.arrivee IS NOT NULL
            AND v_m.arrivee <= v_f.debut + pg_catalog.make_interval(mins => r.classe_vide_retard_max_minutes)
            AND enseignant_minutes >= r.classe_vide_preuve_minutes;
  RETURN NEXT;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Le calcul de reference d'une seance
-- ---------------------------------------------------------------------------
-- Corps de 20261124900000 (PAIE-FENETRE). Changent : le compte des eleves
-- presents devient la somme des poids quand la version de la politique porte
-- des reglages (politique_regles_paie), et les motifs sont ecrits. Une version
-- sans reglages garde l'ancien calcul, ligne pour ligne.
CREATE OR REPLACE FUNCTION private.pai_due_seance(p_seance uuid, p public.politiques_commerciales)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_s public.sessions;
  v_public text;
  v_taux bigint;
  v_duree_due integer;
  v_fenetre numeric;
  v_tenues numeric;
  v_payees numeric;
  v_presents integer;
  v_due bigint;
  v_ref bigint;
  v_debut timestamptz;
  v_fin timestamptz;
  v_montant bigint;
  v_devise text;
  v_decide boolean;
  v_transfert uuid := pg_catalog.gen_random_uuid();
  v_minutes_ens integer;
  -- PAIE-45-47
  v_regle public.politique_regles_paie;
  v_nb_presents integer;
  v_poids_brut integer;
  v_poids integer;
  v_motif text;
  v_preuve boolean;
  v_min_preuve integer;
  v_deja_ecrit boolean;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance FOR UPDATE;
  IF NOT FOUND OR v_s.status NOT IN ('ended', 'tech_failure') THEN
    RETURN NULL;
  END IF;
  SELECT q.decision_debut, q.decision_fin, q.decision_montant_minor, q.decision_devise
    INTO v_debut, v_fin, v_montant, v_devise
    FROM public.tresorerie_a_reprendre q
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text
     AND q.raison = 'duree_indeterminee' AND q.traite_le IS NULL
     AND (q.decision_debut IS NOT NULL OR q.decision_montant_minor IS NOT NULL)
   ORDER BY q.id DESC LIMIT 1;
  v_decide := v_debut IS NOT NULL;
  IF NOT v_decide THEN
    v_debut := v_s.finance_started_at;
    v_fin := v_s.finance_ended_at;
  END IF;

  SELECT * INTO v_regle FROM public.politique_regles_paie g WHERE g.politique_version = p.version;
  v_deja_ecrit := EXISTS (
    SELECT 1 FROM public.tresorerie_mouvements m
     WHERE m.source_type = 'prestation' AND m.source_id = p_seance::text
       AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree');

  IF v_montant IS NOT NULL THEN
    IF v_devise IS DISTINCT FROM p.devise OR v_montant < 0 THEN
      PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'montant_invalide');
      RETURN NULL;
    END IF;
    v_due := v_montant;
    -- PAIE-45-47 : un montant decide par la direction n'a pas de detail par eleve.
    IF v_regle.politique_version IS NOT NULL AND NOT v_deja_ecrit THEN
      INSERT INTO public.paie_seances_motifs (session_id, politique_version, motif)
      VALUES (p_seance, p.version, 'decidee_direction')
      ON CONFLICT (session_id) DO UPDATE
        SET politique_version = EXCLUDED.politique_version, motif = EXCLUDED.motif,
            enseignant_minutes = NULL, ecrit_le = pg_catalog.clock_timestamp();
    END IF;
  ELSE
    -- PAIE-FENETRE : la fenetre payable (private.pai_fenetre). Reglage de la
    -- duree absent ou invalide : la seance part a la direction.
    SELECT f.minutes INTO v_fenetre FROM private.pai_fenetre(p_seance) f;
    IF NOT coalesce(v_fenetre > 0, false) THEN
      PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'regle_remuneration_absente');
      RETURN NULL;
    END IF;
    -- PRESENCE-MINUTES : la duree tenue est celle ou l'enseignant effectif
    -- etait reellement connecte, jamais finance_started_at ; sans connexion
    -- mesuree (et sans decision de la direction), la seance part a la
    -- direction comme avant. PAIE-FENETRE : connexion DANS la fenetre payable.
    v_minutes_ens := CASE WHEN v_decide THEN NULL ELSE private.pai_minutes_enseignant(p_seance) END;
    IF (v_s.status = 'tech_failure' AND NOT v_decide)
       OR (v_decide AND (v_fin IS NULL OR v_fin <= v_debut))
       OR (NOT v_decide AND coalesce(v_minutes_ens, 0) <= 0) THEN
      PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'duree_indeterminee');
      RETURN NULL;
    END IF;
    SELECT g.type_public INTO v_public FROM public.groupes g WHERE g.id = v_s.groupe_id;
    v_taux := CASE v_public WHEN 'adulte' THEN p.taux_eleve_heure_adulte_mineur
                            ELSE p.taux_eleve_heure_enfant_mineur END;
    v_duree_due := CASE v_public WHEN 'adulte' THEN p.duree_due_adulte_minutes
                                 ELSE p.duree_due_enfant_minutes END;
    IF v_taux IS NULL THEN
      PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'regle_remuneration_absente');
      RETURN NULL;
    END IF;
    v_tenues := CASE WHEN v_decide THEN extract(epoch FROM (v_fin - v_debut)) / 60
                     ELSE v_minutes_ens END;
    -- Duree due atteinte : toute la fenetre est payee. Sinon : les minutes
    -- tenues, jamais plus que la fenetre (une duree decidee par la direction
    -- est plafonnee de la meme facon).
    v_payees := CASE WHEN v_duree_due IS NULL OR v_tenues >= v_duree_due THEN v_fenetre
                     ELSE least(v_tenues, v_fenetre) END;

    IF v_regle.politique_version IS NULL THEN
      -- Versions sans reglages (v1 a v2.2.0) : l'ancien calcul, a l'identique.
      v_presents := private.pai_eleves_presents(p_seance);
      v_due := pg_catalog.round(v_taux * v_presents * v_payees / 60)::bigint;
    ELSE
      -- PAIE-45-47 : somme des poids des eleves (present 1000, absent mois paye
      -- 500, absent mois non paye 0).
      SELECT count(*) FILTER (WHERE w.poids_pour_mille = 1000)::integer,
             coalesce(sum(w.poids_pour_mille), 0)::integer
        INTO v_nb_presents, v_poids_brut
        FROM private.pai_poids_eleves(p_seance, v_regle) w;
      v_poids := v_poids_brut;
      v_min_preuve := NULL;
      IF v_nb_presents > 0 THEN
        v_motif := 'normale';
      ELSIF v_poids_brut = 0 THEN
        v_motif := 'classe_absente_aucun_eleve_a_jour';
      ELSE
        -- Classe entiere absente avec au moins un eleve a jour : la preuve de
        -- presence de l'enseignant (journal de la salle).
        SELECT x.preuve, x.enseignant_minutes INTO v_preuve, v_min_preuve
          FROM private.pai_preuve_classe_vide(p_seance, v_regle,
                 CASE WHEN v_decide THEN v_tenues END) x;
        IF coalesce(v_preuve, false) THEN
          v_motif := 'classe_absente_comptee';
        ELSE
          v_motif := 'classe_absente_sans_preuve';
          v_poids := 0;
        END IF;
      END IF;
      v_due := pg_catalog.round(v_taux * v_poids * v_payees / 60000)::bigint;

      -- Les motifs, ecrits une seule fois avec l'argent (aucune relecture ne
      -- les change une fois le montant ecrit).
      IF NOT v_deja_ecrit THEN
        INSERT INTO public.paie_seances_motifs (session_id, politique_version, motif, enseignant_minutes)
        VALUES (p_seance, p.version, v_motif, v_min_preuve)
        ON CONFLICT (session_id) DO UPDATE
          SET politique_version = EXCLUDED.politique_version, motif = EXCLUDED.motif,
              enseignant_minutes = EXCLUDED.enseignant_minutes, ecrit_le = pg_catalog.clock_timestamp();
        INSERT INTO public.paie_seance_eleves
          (session_id, profile_id, motif, minutes, mois_paye, poids_pour_mille, part_mineur)
        SELECT p_seance, y.profile_id, y.motif, y.minutes, y.mois_paye, y.poids,
               y.base + CASE WHEN y.rang <= (v_due - pg_catalog.sum(y.base) OVER ()) THEN 1 ELSE 0 END
          FROM (
            SELECT z.profile_id, z.motif, z.minutes, z.mois_paye, z.poids,
                   CASE WHEN v_poids = 0 THEN 0::bigint
                        ELSE pg_catalog.floor(v_due::numeric * z.poids / v_poids)::bigint END AS base,
                   pg_catalog.row_number() OVER (ORDER BY z.poids DESC, z.profile_id) AS rang
              FROM (
                SELECT w.profile_id, w.motif, w.minutes, w.mois_paye,
                       CASE WHEN v_poids = 0 THEN 0 ELSE w.poids_pour_mille END AS poids
                  FROM private.pai_poids_eleves(p_seance, v_regle) w) z) y
        ON CONFLICT (session_id, profile_id) DO UPDATE
          SET motif = EXCLUDED.motif, minutes = EXCLUDED.minutes, mois_paye = EXCLUDED.mois_paye,
              poids_pour_mille = EXCLUDED.poids_pour_mille, part_mineur = EXCLUDED.part_mineur,
              ecrit_le = pg_catalog.clock_timestamp();
      END IF;
    END IF;
  END IF;

  IF v_due = 0 THEN
    RETURN 0;
  END IF;
  v_fin := coalesce(v_fin, v_s.finance_ended_at, v_s.ended_at);
  v_ref := public.x217_montant_ref(v_due, p.devise, v_fin);
  IF v_ref IS NULL OR v_ref <= 0 THEN
    PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'taux_change_absent');
    RETURN NULL;
  END IF;
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
      survenu_le, transfert_id, source_type, regle, source_id)
  VALUES ('fonds_clients_engages', 'sortie', v_due, p.devise, v_ref, 'USD', v_fin,
          v_transfert, 'prestation', 'session_debit', p_seance::text),
         ('paie_a_decaisser', 'entree', v_due, p.devise, v_ref, 'USD', v_fin,
          v_transfert, 'prestation', 'remuneration_due', p_seance::text)
  ON CONFLICT (source_type, source_id, regle, coffre, sens) DO NOTHING;
  RETURN v_due;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. La duree payee : garde de coherence lue sur les poids ecrits
-- ---------------------------------------------------------------------------
-- Corps de 20261125310000. Seule la garde change : quand la seance a des
-- poids ecrits (PAIE-45-47), le montant attendu est taux x somme des poids /
-- 1000 x duree payee / 60 ; sinon, l'ancien compte des eleves presents.
CREATE OR REPLACE FUNCTION private.pai_minutes_payees(p_seance uuid, p public.politiques_commerciales)
RETURNS integer
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_type text;
  v_fenetre numeric;
  v_tenues numeric;
  v_taux bigint;
  v_due integer;
  v_ecrit bigint;
  v_presents integer;
  v_poids bigint;
  v_payees numeric;
  v_debut timestamptz;
  v_fin timestamptz;
BEGIN
  IF p.version IS NULL THEN
    RETURN NULL;
  END IF;
  IF pg_catalog.to_regprocedure('private.pai_fenetre(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.pai_minutes_enseignant(uuid)') IS NULL THEN
    RAISE EXCEPTION 'duree payee : la fenetre payable (PAIE-FENETRE) n''est pas installee'
      USING ERRCODE = '55000';
  END IF;
  SELECT g.type_public INTO v_type
    FROM public.sessions s JOIN public.groupes g ON g.id = s.groupe_id
   WHERE s.id = p_seance;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  SELECT m.montant_minor INTO v_ecrit
    FROM public.tresorerie_mouvements m
   WHERE m.source_type = 'prestation' AND m.source_id = p_seance::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree';
  -- Rien d'ecrit et la direction doit trancher : pas de duree payee.
  IF v_ecrit IS NULL AND EXISTS (
       SELECT 1 FROM public.tresorerie_a_reprendre a
        WHERE a.source_type = 'prestation' AND a.source_id = p_seance::text
          AND a.traite_le IS NULL) THEN
    RETURN NULL;
  END IF;
  SELECT f.minutes INTO v_fenetre FROM private.pai_fenetre(p_seance) f;
  IF NOT coalesce(v_fenetre > 0, false) THEN
    RETURN NULL;
  END IF;
  -- Les minutes tenues : la duree tranchee par la direction, sinon la
  -- connexion de l'enseignant effectif dans la fenetre (comme pai_due_seance).
  SELECT a.decision_debut, a.decision_fin INTO v_debut, v_fin
    FROM public.tresorerie_a_reprendre a
   WHERE a.source_type = 'prestation' AND a.source_id = p_seance::text
     AND a.raison = 'duree_indeterminee' AND a.decision_debut IS NOT NULL
   ORDER BY a.id DESC LIMIT 1;
  IF v_debut IS NOT NULL THEN
    IF v_fin IS NULL OR v_fin <= v_debut THEN
      RETURN NULL;
    END IF;
    v_tenues := extract(epoch FROM (v_fin - v_debut)) / 60;
  ELSE
    v_tenues := private.pai_minutes_enseignant(p_seance);
    IF coalesce(v_tenues, 0) <= 0 THEN
      RETURN NULL;
    END IF;
  END IF;
  v_taux := CASE v_type WHEN 'adulte' THEN p.taux_eleve_heure_adulte_mineur
                        ELSE p.taux_eleve_heure_enfant_mineur END;
  v_due := CASE v_type WHEN 'adulte' THEN p.duree_due_adulte_minutes
                       ELSE p.duree_due_enfant_minutes END;
  IF v_taux IS NULL THEN
    RETURN NULL;
  END IF;
  v_payees := CASE WHEN v_due IS NULL OR v_tenues >= v_due THEN v_fenetre
                   ELSE least(v_tenues, v_fenetre) END;
  -- PAIE-45-47 : les poids ecrits avec la paie, quand il y en a.
  SELECT sum(e.poids_pour_mille) INTO v_poids
    FROM public.paie_seance_eleves e WHERE e.session_id = p_seance;
  IF v_poids IS NULL THEN
    v_presents := private.pai_eleves_presents(p_seance);
    v_poids := v_presents * 1000;
  END IF;
  -- Garde de coherence : la duree n'est affirmee que si elle redonne le
  -- montant que le serveur a ecrit.
  IF pg_catalog.round(v_taux * v_poids * v_payees / 60000)::bigint
       IS DISTINCT FROM coalesce(v_ecrit, 0) THEN
    RETURN NULL;
  END IF;
  RETURN pg_catalog.round(v_payees)::integer;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. La lecture de l'ecran de paie
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.mes_motifs_paie_enseignant(
  p_mois date DEFAULT NULL,
  p_enseignant uuid DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_cible uuid;
  v_zone text;
  v_mois date;
  v_debut timestamptz;
  v_fin timestamptz;
  v_pol public.politiques_commerciales;
  v_regle public.politique_regles_paie;
  v_seances jsonb;
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'motifs de paie reserves aux comptes valides' USING ERRCODE = '42501';
  END IF;
  v_role := public.app_role();
  IF v_role = 'teacher' THEN
    IF p_enseignant IS NOT NULL AND p_enseignant <> v_uid THEN
      RAISE EXCEPTION 'motifs de paie : seulement les siens' USING ERRCODE = '42501';
    END IF;
    v_cible := v_uid;
  ELSIF v_role = 'admin' THEN
    IF p_enseignant IS NULL THEN
      RAISE EXCEPTION 'motifs de paie : enseignant a preciser' USING ERRCODE = '22023';
    END IF;
    v_cible := p_enseignant;
  ELSE
    RAISE EXCEPTION 'motifs de paie reserves a l''enseignant et a la direction' USING ERRCODE = '42501';
  END IF;

  v_zone := private.bf1_fuseau_comptable();
  v_mois := pg_catalog.date_trunc('month',
    coalesce(p_mois, (pg_catalog.now() AT TIME ZONE v_zone)::date))::date;
  v_debut := v_mois::timestamp AT TIME ZONE v_zone;
  v_fin := (v_mois + interval '1 month')::timestamp AT TIME ZONE v_zone;
  v_pol := private.fac_politique_au(v_mois);
  SELECT * INTO v_regle FROM public.politique_regles_paie g WHERE g.politique_version = v_pol.version;

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'seanceId', r.seance,
           'motif', m.motif,
           'enseignantMinutes', m.enseignant_minutes,
           'eleves', coalesce((
             SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                      'eleveId', e.profile_id,
                      'motif', e.motif,
                      'minutes', e.minutes,
                      'poidsPourMille', e.poids_pour_mille,
                      'part', private.bf1_montant(e.part_mineur, v_pol.devise))
                    ORDER BY e.poids_pour_mille DESC, e.profile_id)
               FROM public.paie_seance_eleves e WHERE e.session_id = r.seance), '[]'::jsonb))
           ORDER BY r.debut DESC, r.seance), '[]'::jsonb)
    INTO v_seances
    FROM private.pai_releve_seances(v_debut, v_fin) r
    JOIN public.paie_seances_motifs m ON m.session_id = r.seance
   WHERE r.enseignant = v_cible;

  RETURN pg_catalog.jsonb_build_object(
    'regle', CASE WHEN v_regle.politique_version IS NULL THEN NULL
                  ELSE pg_catalog.jsonb_build_object(
                    'presenceMinutes', v_regle.presence_minutes_min,
                    'absentMoisPayePourMille', v_regle.absent_mois_paye_pour_mille,
                    'absentMoisNonPayePourMille', v_regle.absent_mois_non_paye_pour_mille,
                    'classeVideMinutes', v_regle.classe_vide_preuve_minutes) END,
    'seances', v_seances);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 8. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_oid IN ARRAY ARRAY[
    'private.pai_poids_eleves(uuid,public.politique_regles_paie)'::pg_catalog.regprocedure,
    'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)'::pg_catalog.regprocedure,
    'private.pai_due_seance(uuid,public.politiques_commerciales)'::pg_catalog.regprocedure,
    'private.pai_minutes_payees(uuid,public.politiques_commerciales)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_oid);
  END LOOP;
END;
$droits$;

ALTER FUNCTION public.mes_motifs_paie_enseignant(date, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.mes_motifs_paie_enseignant(date, uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.mes_motifs_paie_enseignant(date, uuid) FROM anon;
REVOKE ALL ON FUNCTION public.mes_motifs_paie_enseignant(date, uuid) FROM service_role;
GRANT EXECUTE ON FUNCTION public.mes_motifs_paie_enseignant(date, uuid) TO authenticated;

COMMENT ON FUNCTION private.pai_poids_eleves(uuid, public.politique_regles_paie) IS
  'PAIE-45-47 : le motif et le poids (pour mille) de chaque eleve d''une seance : present (connecte au moins le seuil, ou corrige a la main) 1000, absent mois paye (facture financee au total positif) 500, absent mois non paye 0. Privee.';
COMMENT ON FUNCTION private.pai_preuve_classe_vide(uuid, public.politique_regles_paie, numeric) IS
  'PAIE-45-47 : preuve, par le journal de presence de la salle, que l''enseignant effectif etait la a l''heure (tolerance du reglage) et y est reste la duree voulue ; une duree tranchee par la direction tient lieu de mesure. Privee.';
COMMENT ON FUNCTION private.pai_due_seance(uuid, public.politiques_commerciales) IS
  'PAIE-FENETRE, PAIE-45-47 : montant du a l''enseignant pour une seance close, ecrit dans tresorerie_mouvements ; sous une version de politique qui porte des reglages (politique_regles_paie), somme des poids des eleves et motifs ecrits (paie_seances_motifs, paie_seance_eleves) ; sinon l''ancien calcul. Privee.';
COMMENT ON FUNCTION private.pai_minutes_payees(uuid, public.politiques_commerciales) IS
  'REVENUS-DUREE-PAYEE, PAIE-45-47 : duree payee d''une seance, meme regle que private.pai_due_seance, affirmee seulement si elle redonne exactement le montant ecrit (poids ecrits quand ils existent) ; sinon null. Privee, lecture seule.';
COMMENT ON FUNCTION public.mes_motifs_paie_enseignant(date, uuid) IS
  'PAIE-45-47 : la regle de paie du mois (seuils) et, par seance du mois, le motif de la paie, puis par eleve son motif, ses minutes et sa part, tels qu''ecrits par le serveur. Garde : compte valide ; enseignant = ses seances, direction = l''enseignant designe. Lecture seule, aucun calcul.';

-- ---------------------------------------------------------------------------
-- 9. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF NOT EXISTS (
       SELECT 1 FROM public.politiques_commerciales p
        WHERE p.version = 'v2.3.0' AND p.taux_eleve_heure_enfant_mineur = 190
          AND p.taux_eleve_heure_adulte_mineur = 157
          AND p.plafond_eleve_heure_enfant_mineur = 190 AND p.plafond_eleve_heure_adulte_mineur = 157) THEN
    RAISE EXCEPTION 'PAIE-45-47 postflight : la politique v2.3.0 ne porte pas 1,90 $ et 1,57 $';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.politique_part_enseignant x
                  WHERE x.politique_version = 'v2.3.0' AND x.part_enfant_pour_mille = 450
                    AND x.part_adulte_pour_mille = 470)
     OR NOT EXISTS (SELECT 1 FROM public.politique_regles_paie g
                     WHERE g.politique_version = 'v2.3.0' AND g.presence_minutes_min = 10
                       AND g.classe_vide_preuve_minutes = 15)
     OR NOT EXISTS (SELECT 1 FROM public.repartitions_paiement r WHERE r.politique_version = 'v2.3.0') THEN
    RAISE EXCEPTION 'PAIE-45-47 postflight : part, reglages ou repartition de v2.3.0 absents';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_class c
              JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
             WHERE n.nspname = 'public'
               AND c.relname IN ('politique_regles_paie', 'paie_seances_motifs', 'paie_seance_eleves')
               AND NOT c.relrowsecurity) THEN
    RAISE EXCEPTION 'PAIE-45-47 postflight : une table nouvelle sans ENABLE ROW LEVEL SECURITY';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.pai_due_seance(uuid,public.politiques_commerciales)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_poids_eleves(uuid,public.politique_regles_paie)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_minutes_payees(uuid,public.politiques_commerciales)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mes_motifs_paie_enseignant(date,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'public.mes_motifs_paie_enseignant(date,uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.mes_motifs_paie_enseignant(date,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'PAIE-45-47 postflight : droits EXECUTE incorrects';
  END IF;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid IN ('public.mes_motifs_paie_enseignant(date,uuid)'::pg_catalog.regprocedure,
                        'private.pai_poids_eleves(uuid,public.politique_regles_paie)'::pg_catalog.regprocedure,
                        'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)'::pg_catalog.regprocedure)
          AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']::text[]
                   AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres')) THEN
    RAISE EXCEPTION 'PAIE-45-47 postflight : SECURITY DEFINER, search_path ou proprietaire incorrect';
  END IF;
END;
$postflight$;
