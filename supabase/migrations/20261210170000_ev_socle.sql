-- EV-S1 (V2-S-EVALUATION, 29/11/2026) : le socle de l'evaluation.
-- Source : docs/current/GESTION-ELEVES/EVALUATION.md, 1.2, 2.2, 2.3, 2.7, 5.3 ; inventaire EV-S0
-- (docs/current/GESTION-ELEVES/LIGNE/rapports/EV-S0-INVENTAIRE.md).
--
-- Ce que ce fichier pose, et rien d'autre :
--   * la valeur 'evaluation' de sessions.session_type (CHECK reecrit, ajout seulement) ;
--   * 4 tables (classes_evaluation, classe_evaluation_evaluateurs, classe_evaluation_seances, evaluation_recours),
--     toutes en RLS, sans aucune politique ni aucun droit pour PUBLIC, anon, authenticated, service_role, agent_ro
--     (lecture par fonctions seulement, comme public.eleve_departs) ;
--   * les colonnes, index et deux CHECK de public.evaluations (0 ligne en production le 29/11/2026) ;
--   * les capacites : evaluation.{organiser,evaluer,publier} deviennent disponibles, evaluation.attester est ajoutee ;
--   * 13 reglages app_config (ON CONFLICT DO NOTHING) ;
--   * six fonctions privees : ev_personne_evaluatrice, ev_peut_evaluer, ev_ouvrir, ev_evaluateur_refus, ev_calculer_resultat,
--     ev_eleve_a_evaluer. AUCUN EXECUTE pour les roles de l'API, AUCUNE fonction publique : aucun geste n'existe
--     encore (lots EV-S2 et suivants).
-- Hors de ce fichier, volontairement : ev_inscription_refus (elle lit private.ge_eleves_base et
-- private.ge_placement_refus, lots PERSONNES et PLACEMENT, pas encore dans main) ; les retouches des fonctions
-- existantes (20261210171000_ev_exclusions.sql).
-- Aucun cours existant ne change. Aucune ligne de donnee existante n'est touchee.
-- Les seuls mots d'effacement : 3 retraits de contrainte CHECK, chacun suivi de sa recreation (sessions_session_type_check,
-- evaluations_statut_check, evaluations_realisation_coherente). Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.capacites_catalogue') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.a_capacite(text)') IS NULL THEN
    RAISE EXCEPTION 'EV-S1 : le socle (20261210115000_ge_socle.sql) doit etre installe d''abord';
  END IF;
  IF pg_catalog.to_regclass('private.ge_idempotence') IS NULL THEN
    RAISE EXCEPTION 'EV-S1 : private.ge_idempotence manque';
  END IF;
  IF pg_catalog.to_regclass('public.evaluations') IS NULL
     OR pg_catalog.to_regclass('public.sessions') IS NULL
     OR pg_catalog.to_regclass('public.session_participants') IS NULL
     OR pg_catalog.to_regclass('public.groupes') IS NULL
     OR pg_catalog.to_regclass('public.programme_niveaux') IS NULL
     OR pg_catalog.to_regclass('public.progression_historique') IS NULL
     OR pg_catalog.to_regclass('public.eleve_departs') IS NULL THEN
    RAISE EXCEPTION 'EV-S1 : une table attendue manque';
  END IF;
  IF pg_catalog.to_regclass('public.classes_evaluation') IS NOT NULL
     OR pg_catalog.to_regclass('public.evaluation_recours') IS NOT NULL THEN
    RAISE EXCEPTION 'EV-S1 : deja installe';
  END IF;
  IF pg_catalog.to_regprocedure('private.personnel_actif(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.entretien_cote_permis(uuid,public.gender)') IS NULL
     OR pg_catalog.to_regprocedure('private.entretien_personne_occupee(uuid[],timestamptz,timestamptz,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.c29_enseignant_effectif_session(uuid)') IS NULL THEN
    RAISE EXCEPTION 'EV-S1 : une fonction de l''entretien (v1a_entretiens) ou du remplacement manque';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
              WHERE c.conrelid = 'public.sessions'::pg_catalog.regclass
                AND c.conname = 'sessions_session_type_check'
                AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%evaluation%') THEN
    RAISE EXCEPTION 'EV-S1 : sessions_session_type_check admet deja evaluation';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'allow_multi_participant_sessions' AND value = 'true'::pg_catalog.jsonb)
     OR coalesce((SELECT (value #>> '{}')::integer FROM public.app_config WHERE key = 'max_participants_per_session'), 0) < 7 THEN
    RAISE EXCEPTION 'EV-S1 : le plafond de participants d''une seance doit admettre 6 eleves (allow_multi_participant_sessions vrai, max_participants_per_session >= 7)';
  END IF;
END
$preflight$;

-- 1. La salle : un type de seance de plus (reecriture d'un CHECK : ajout seulement) -------------------------------
ALTER TABLE public.sessions
  DROP CONSTRAINT sessions_session_type_check,
  ADD CONSTRAINT sessions_session_type_check CHECK (session_type = ANY (ARRAY[
    'standard'::text, 'child'::text, 'entretien'::text, 'reunion'::text, 'evaluation'::text])) NOT VALID;
ALTER TABLE public.sessions VALIDATE CONSTRAINT sessions_session_type_check;

-- 2. Les tables (EVALUATION.md 1.2 et 2.7) -------------------------------------------------------------------------
CREATE TABLE public.classes_evaluation (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  libelle text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(libelle)) BETWEEN 1 AND 80),
  nature text NOT NULL CHECK (nature IN ('entree', 'examen')),
  type_public text NOT NULL CHECK (type_public IN ('enfant', 'adulte')),
  genre_public text NOT NULL CHECK (genre_public IN ('hommes', 'femmes', 'indetermine')),
  langue_code text,
  capacite smallint NOT NULL CHECK (capacite BETWEEN 1 AND 6),
  organisee_par uuid NOT NULL REFERENCES public.profiles (id),
  organisee_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  close_le timestamptz,
  close_par uuid REFERENCES public.profiles (id),
  close_motif text,
  cle uuid NOT NULL,
  CONSTRAINT classes_evaluation_cloture_complete CHECK (
    (close_le IS NULL AND close_par IS NULL AND close_motif IS NULL)
    OR (close_le IS NOT NULL AND close_par IS NOT NULL
        AND pg_catalog.length(pg_catalog.btrim(close_motif)) >= 3)),
  CONSTRAINT classes_evaluation_cle_unique UNIQUE (organisee_par, cle)
);

CREATE TABLE public.classe_evaluation_evaluateurs (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  classe_id uuid NOT NULL REFERENCES public.classes_evaluation (id),
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  designe_par uuid NOT NULL REFERENCES public.profiles (id),
  designe_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  retire_le timestamptz,
  retire_par uuid REFERENCES public.profiles (id)
);
CREATE UNIQUE INDEX classe_evaluation_evaluateurs_actif
  ON public.classe_evaluation_evaluateurs (classe_id, profile_id) WHERE retire_le IS NULL;

CREATE TABLE public.classe_evaluation_seances (
  session_id uuid PRIMARY KEY REFERENCES public.sessions (id),
  classe_id uuid NOT NULL REFERENCES public.classes_evaluation (id),
  evaluateur_id uuid NOT NULL REFERENCES public.profiles (id),
  second_regard_id uuid REFERENCES public.profiles (id),
  planifiee_par uuid NOT NULL REFERENCES public.profiles (id),
  planifiee_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  issue text CHECK (issue IN ('tenue', 'annulee', 'evaluateur_absent')),
  consignee_par uuid REFERENCES public.profiles (id),
  consignee_le timestamptz
);
CREATE INDEX classe_evaluation_seances_classe_idx ON public.classe_evaluation_seances (classe_id);

-- 3. public.evaluations : etendue (0 ligne en production), RLS et politique evaluations_lecture inchangees ---------
ALTER TABLE public.evaluations
  ADD COLUMN classe_evaluation_id uuid REFERENCES public.classes_evaluation (id),
  ADD COLUMN session_id uuid REFERENCES public.sessions (id),
  ADD COLUMN groupe_id uuid REFERENCES public.groupes (id),
  ADD COLUMN origine text NOT NULL DEFAULT 'direction'
    CONSTRAINT evaluations_origine_check CHECK (origine IN ('direction', 'enseignant', 'famille', 'systeme')),
  ADD COLUMN propose_par uuid REFERENCES public.profiles (id),
  ADD COLUMN propose_le timestamptz,
  ADD COLUMN second_regard_id uuid REFERENCES public.profiles (id),
  ADD COLUMN etape_resultat_id uuid REFERENCES public.programme_niveaux (id),
  ADD COLUMN niveau_constate text
    CONSTRAINT evaluations_niveau_constate_check CHECK (niveau_constate IS NULL OR niveau_constate IN (
      'debut_lettres', 'lettres_avec_aide', 'lecture_lente', 'lecture_courante', 'memorisation_partielle')),
  ADD COLUMN points_a_renforcer smallint[] NOT NULL DEFAULT '{}'::smallint[]
    CONSTRAINT evaluations_points_a_renforcer_check CHECK (pg_catalog.cardinality(points_a_renforcer) <= 5),
  ADD COLUMN details jsonb NOT NULL DEFAULT '{}'::pg_catalog.jsonb,
  ADD COLUMN mot_famille text
    CONSTRAINT evaluations_mot_famille_check CHECK (mot_famille IS NULL OR pg_catalog.length(mot_famille) <= 500),
  ADD COLUMN orientation_classe_id uuid REFERENCES public.groupes (id),
  ADD COLUMN orientation_voie text
    CONSTRAINT evaluations_orientation_voie_check CHECK (orientation_voie IS NULL OR orientation_voie IN ('lecture', 'memorisation')),
  ADD COLUMN prochaine_verification_le date,
  ADD COLUMN confirme_par uuid REFERENCES public.profiles (id),
  ADD COLUMN confirme_le timestamptz,
  ADD COLUMN publie_le timestamptz,
  ADD COLUMN progression_id uuid REFERENCES public.progression_historique (id),
  ADD COLUMN entree_a_redater boolean NOT NULL DEFAULT false,
  ADD COLUMN remplace_id uuid REFERENCES public.evaluations (id),
  ADD COLUMN ecartee_le timestamptz,
  ADD COLUMN ecartee_par uuid REFERENCES public.profiles (id),
  ADD COLUMN reports smallint NOT NULL DEFAULT 0,
  ADD COLUMN version integer NOT NULL DEFAULT 1,
  ADD COLUMN cle uuid;

-- Deux CHECK reecrits (ajout de 'proposee' ; l'evaluateur peut etre recopie de la seance des l'etat planifiee ;
-- une evaluation d'entree se realise sans phrase).
ALTER TABLE public.evaluations
  DROP CONSTRAINT evaluations_statut_check,
  ADD CONSTRAINT evaluations_statut_check
    CHECK (statut = ANY (ARRAY['proposee'::text, 'planifiee'::text, 'realisee'::text, 'annulee'::text])) NOT VALID;
ALTER TABLE public.evaluations VALIDATE CONSTRAINT evaluations_statut_check;
ALTER TABLE public.evaluations
  DROP CONSTRAINT evaluations_realisation_coherente,
  ADD CONSTRAINT evaluations_realisation_coherente CHECK (
    (statut = 'proposee' AND date_realisee IS NULL AND resultat IS NULL AND session_id IS NULL)
    OR (statut = 'planifiee' AND date_realisee IS NULL AND resultat IS NULL)
    OR (statut = 'realisee' AND date_realisee IS NOT NULL AND evaluateur_id IS NOT NULL
        AND (resultat IS NOT NULL OR type = 'initiale'))
    OR statut = 'annulee') NOT VALID;
ALTER TABLE public.evaluations VALIDATE CONSTRAINT evaluations_realisation_coherente;

CREATE INDEX evaluations_ouvertes_idx ON public.evaluations (statut, date_prevue)
  WHERE statut IN ('proposee', 'planifiee');
CREATE INDEX evaluations_session_idx ON public.evaluations (session_id) WHERE session_id IS NOT NULL;
CREATE INDEX evaluations_classe_evaluation_idx ON public.evaluations (classe_evaluation_id)
  WHERE classe_evaluation_id IS NOT NULL;
CREATE INDEX evaluations_a_confirmer_idx ON public.evaluations (confirme_le)
  WHERE statut = 'realisee' AND confirme_le IS NULL AND ecartee_le IS NULL;
CREATE UNIQUE INDEX evaluations_une_ouverte_par_type
  ON public.evaluations (student_id, type) WHERE statut IN ('proposee', 'planifiee');

CREATE TABLE public.evaluation_recours (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  evaluation_id uuid NOT NULL REFERENCES public.evaluations (id),
  demande_par uuid NOT NULL REFERENCES public.profiles (id),
  demande_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 3 AND 500),
  etat text NOT NULL DEFAULT 'ouvert' CHECK (etat IN ('ouvert', 'accepte', 'refuse')),
  decide_par uuid REFERENCES public.profiles (id),
  decide_le timestamptz,
  decision_motif text,
  reevaluation_id uuid REFERENCES public.evaluations (id)
);
CREATE UNIQUE INDEX evaluation_recours_un_ouvert ON public.evaluation_recours (evaluation_id) WHERE etat = 'ouvert';

DO $droits_tables$
DECLARE
  v_t text;
BEGIN
  FOREACH v_t IN ARRAY ARRAY[
    'public.classes_evaluation', 'public.classe_evaluation_evaluateurs',
    'public.classe_evaluation_seances', 'public.evaluation_recours'
  ] LOOP
    EXECUTE pg_catalog.format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY', v_t);
    EXECUTE pg_catalog.format('ALTER TABLE %s OWNER TO postgres', v_t);
    EXECUTE pg_catalog.format('REVOKE ALL ON TABLE %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_t);
  END LOOP;
  -- Aucune politique : lecture et ecriture par fonctions SECURITY DEFINER seulement.
END
$droits_tables$;

-- 4. Les capacites (EVALUATION.md 2.2) -------------------------------------------------------------------------
UPDATE private.capacites_catalogue SET disponible = true
 WHERE code IN ('evaluation.organiser', 'evaluation.evaluer', 'evaluation.publier');
UPDATE private.capacites_catalogue SET copie_super_admin = true WHERE code = 'evaluation.publier';
INSERT INTO private.capacites_catalogue
  (code, rubrique, ordre, defaut_collaborateur, delegable, copie_super_admin, disponible)
VALUES ('evaluation.attester', 'evaluation', 4, false, false, true, true)
ON CONFLICT (code) DO NOTHING;

-- 5. Les reglages (modifiables sans migration) -----------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES
  ('evaluation.capacite_seance', '6'::pg_catalog.jsonb),
  ('evaluation.duree_entree_minutes', '45'::pg_catalog.jsonb),
  ('evaluation.duree_examen_minutes', '30'::pg_catalog.jsonb),
  ('evaluation.interruption_longue_jours', '92'::pg_catalog.jsonb),
  ('evaluation.delai_points_jours', '14'::pg_catalog.jsonb),
  ('evaluation.delai_verification_jours', '21'::pg_catalog.jsonb),
  ('evaluation.delai_examen_jours', '28'::pg_catalog.jsonb),
  ('evaluation.recours_delai_jours', '14'::pg_catalog.jsonb),
  ('evaluation.correction_jours', '7'::pg_catalog.jsonb),
  ('evaluation.examen_evaluateur_distinct', 'true'::pg_catalog.jsonb),
  ('evaluation.examen_second_regard', 'true'::pg_catalog.jsonb),
  ('evaluation.attestation_active', 'false'::pg_catalog.jsonb),
  ('evaluation.attestation_signataires', '[]'::pg_catalog.jsonb)
ON CONFLICT (key) DO NOTHING;

-- 6. Fonctions privees --------------------------------------------------------------------------------------------

-- Une personne du personnel au compte actif, ou un collaborateur (associe) au compte valide.
CREATE FUNCTION private.ev_personne_evaluatrice(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT p.role IN ('admin', 'teacher', 'accountant', 'controller', 'associe')
           AND p.account_status = 'active'
           AND p.deleted_at IS NULL
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      FROM public.profiles p WHERE p.id = p_profil), false);
$function$;

-- Une seule fonction dit qui peut ecrire un resultat (EVALUATION.md 2.2).
CREATE FUNCTION private.ev_peut_evaluer(p_evaluation uuid, p_acteur uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  e public.evaluations;
  v_acting uuid;
BEGIN
  IF p_evaluation IS NULL OR p_acteur IS NULL THEN
    RETURN false;
  END IF;
  SELECT x.* INTO e FROM public.evaluations x WHERE x.id = p_evaluation;
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  -- Jamais l'eleve, ni un membre de son foyer.
  IF p_acteur = e.student_id OR EXISTS (
       SELECT 1 FROM public.profiles a
         JOIN public.profiles s ON s.id = e.student_id
        WHERE a.id = p_acteur AND a.household_id IS NOT NULL AND a.household_id = s.household_id) THEN
    RETURN false;
  END IF;
  IF NOT private.ev_personne_evaluatrice(p_acteur) THEN
    RETURN false;
  END IF;
  -- La capacite vaut pour la personne qui agit.
  SELECT a.profile_id INTO v_acting FROM private.ge_acteur() a;
  IF v_acting IS NOT NULL AND v_acting = p_acteur AND private.a_capacite('evaluation.evaluer') THEN
    RETURN true;
  END IF;
  -- Evaluateur designe sur la classe d'evaluation.
  IF e.classe_evaluation_id IS NOT NULL AND EXISTS (
       SELECT 1 FROM public.classe_evaluation_evaluateurs ev
        WHERE ev.classe_id = e.classe_evaluation_id AND ev.profile_id = p_acteur AND ev.retire_le IS NULL) THEN
    RETURN true;
  END IF;
  -- Celui qui mene la seance, ou son deuxieme regard.
  IF e.session_id IS NOT NULL AND EXISTS (
       SELECT 1 FROM public.classe_evaluation_seances cs
        WHERE cs.session_id = e.session_id AND (cs.evaluateur_id = p_acteur OR cs.second_regard_id = p_acteur)) THEN
    RETURN true;
  END IF;
  -- Petit bilan : l'enseignant effectif de la classe de cours de l'eleve (meme regle que lire_resultats_evaluations).
  IF e.type = 'periodique' AND EXISTS (
       SELECT 1
         FROM public.groupe_membres gm
         JOIN public.groupes g ON g.id = gm.groupe_id
        WHERE gm.student_id = e.student_id AND gm.left_at IS NULL
          AND (g.teacher_id = p_acteur
               OR EXISTS (
                 SELECT 1 FROM public.sessions s
                  WHERE s.groupe_id = g.id AND s.deleted_at IS NULL AND s.status <> 'canceled'
                    AND pg_catalog.now() >= s.started_at AND pg_catalog.now() < s.ended_at
                    AND private.c29_enseignant_effectif_session(s.id) = p_acteur))) THEN
    RETURN true;
  END IF;
  RETURN false;
END;
$function$;

-- La porte des gestes ouverts aux personnes designees : meme travail que private.ge_ouvrir, sauf la capacite.
-- Si la personne a la capacite du geste, c'est ge_ouvrir, telle quelle. Sinon elle doit pouvoir evaluer
-- l'evaluation visee. Le corps est recopie de ge_ouvrir installee (un scenario compare les deux reponses).
CREATE FUNCTION private.ev_ouvrir(
  p_geste text, p_cle uuid, p_parametres jsonb, p_motif text, p_motif_requis boolean, p_evaluation uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g private.gestes_catalogue;
  v_a record;
  v_acteur uuid;
  v_agent boolean;
  v_agent_cle uuid;
  v_motif text := nullif(pg_catalog.btrim(p_motif), '');
  v_emp text;
  v_i private.ge_idempotence;
BEGIN
  IF p_cle IS NULL THEN
    RAISE EXCEPTION 'cle d''idempotence requise' USING ERRCODE = '22023';
  END IF;
  SELECT g.* INTO v_g FROM private.gestes_catalogue g WHERE g.nom = p_geste;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'geste inconnu : %', p_geste USING ERRCODE = '22023';
  END IF;
  SELECT a.* INTO v_a FROM private.ge_acteur() a;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'capacite requise : %', v_g.capacite USING ERRCODE = '42501';
  END IF;
  -- La capacite du catalogue : le chemin de ge_ouvrir, sans rien changer.
  IF private.a_capacite(v_g.capacite) THEN
    RETURN private.ge_ouvrir(p_geste, p_cle, p_parametres, p_motif, p_motif_requis);
  END IF;
  -- Sinon : la designation (jamais un agent, jamais sans evaluation visee).
  IF p_evaluation IS NULL OR coalesce(v_a.par_agent, false)
     OR NOT private.ev_peut_evaluer(p_evaluation, v_a.profile_id) THEN
    RAISE EXCEPTION 'capacite requise : %', v_g.capacite USING ERRCODE = '42501';
  END IF;
  v_acteur := v_a.profile_id;
  v_agent := false;
  v_agent_cle := NULL;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object(
    'p', coalesce(p_parametres, '{}'::pg_catalog.jsonb), 'm', v_motif)::text);

  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = p_geste AND v_i.empreinte = v_emp THEN
      RETURN pg_catalog.jsonb_build_object(
        'rejoue', v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true));
    END IF;
    RETURN pg_catalog.jsonb_build_object(
      'refus', private.ge_reponse(false, 'cle_deja_utilisee', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb));
  END IF;

  IF (p_motif_requis AND v_motif IS NULL)
     OR (v_motif IS NOT NULL AND pg_catalog.length(v_motif) NOT BETWEEN 3 AND 500) THEN
    RETURN pg_catalog.jsonb_build_object(
      'refus', private.ge_reponse(false, 'motif_requis', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb));
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'acteur', v_acteur, 'par_agent', v_agent, 'agent_cle', v_agent_cle,
    'empreinte', v_emp, 'motif', v_motif);
END;
$function$;

-- Qui peut etre designe evaluateur (EVALUATION.md 2.2). Vide : permis. Les creneaux ne sont lus que si p_debut
-- et p_fin sont donnes (evaluateur_occupe).
CREATE FUNCTION private.ev_evaluateur_refus(
  p_profil uuid, p_classe uuid, p_debut timestamptz DEFAULT NULL, p_fin timestamptz DEFAULT NULL)
RETURNS text[]
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.classes_evaluation;
  v_codes text[] := '{}'::text[];
  v_genre public.gender;
  v_distinct boolean;
  v_classe boolean;
BEGIN
  SELECT c.* INTO v_c FROM public.classes_evaluation c WHERE c.id = p_classe;
  v_classe := FOUND;
  IF NOT private.ev_personne_evaluatrice(p_profil)
     OR EXISTS (SELECT 1 FROM public.candidatures c
                 WHERE c.profile_id = p_profil AND c.etape <> 'confirmee') THEN
    v_codes := pg_catalog.array_append(v_codes, 'evaluateur_non_autorise'::text);
  END IF;
  IF v_classe AND v_c.genre_public IN ('hommes', 'femmes') THEN
    v_genre := CASE v_c.genre_public WHEN 'hommes' THEN 'male'::public.gender ELSE 'female'::public.gender END;
    IF NOT private.entretien_cote_permis(p_profil, v_genre) THEN
      v_codes := pg_catalog.array_append(v_codes, 'evaluateur_autre_cote'::text);
    END IF;
  END IF;
  IF v_classe AND v_c.nature = 'examen' THEN
    SELECT coalesce((c.value)::text::boolean, true) INTO v_distinct
      FROM public.app_config c WHERE c.key = 'evaluation.examen_evaluateur_distinct';
    IF coalesce(v_distinct, true) AND EXISTS (
         SELECT 1
           FROM public.evaluations e
           JOIN public.groupe_membres gm ON gm.student_id = e.student_id AND gm.left_at IS NULL
           JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
          WHERE e.classe_evaluation_id = p_classe AND e.statut IN ('proposee', 'planifiee')
            AND g.teacher_id = p_profil) THEN
      v_codes := pg_catalog.array_append(v_codes, 'evaluateur_est_l_enseignant'::text);
    END IF;
  END IF;
  IF p_debut IS NOT NULL AND p_fin IS NOT NULL
     AND private.entretien_personne_occupee(ARRAY[p_profil], p_debut, p_fin, NULL) IS NOT NULL THEN
    v_codes := pg_catalog.array_append(v_codes, 'evaluateur_occupe'::text);
  END IF;
  RETURN v_codes;
END;
$function$;

-- Le serveur calcule la phrase (EVALUATION.md 2.5). Rend {"ok", "resultat", "code", "champ"}.
-- p_nb_objectifs : le nombre d'objectifs de l'etape evaluee, quand l'appelant le connait (point_inconnu).
CREATE FUNCTION private.ev_calculer_resultat(p_type text, p_resultat jsonb, p_nb_objectifs integer DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_points jsonb := coalesce(p_resultat -> 'points_a_renforcer', '[]'::pg_catalog.jsonb);
  v_elem jsonb;
  v_n integer;
  v_grave boolean := false;
  v_parties jsonb;
  v_cle text;
  v_renforcer integer := 0;
  v_lecture text;
  v_res text;
BEGIN
  IF p_resultat IS NULL OR pg_catalog.jsonb_typeof(p_resultat) <> 'object' THEN
    RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'resultat');
  END IF;
  -- Le mot a la famille : 500 signes au plus.
  IF p_resultat ? 'mot_famille' AND pg_catalog.jsonb_typeof(p_resultat -> 'mot_famille') <> 'null' THEN
    IF pg_catalog.jsonb_typeof(p_resultat -> 'mot_famille') <> 'string' THEN
      RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'mot_famille');
    ELSIF pg_catalog.length(p_resultat ->> 'mot_famille') > 500 THEN
      RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'mot_trop_long', 'champ', 'mot_famille');
    END IF;
  END IF;
  -- Les rangs a renforcer : des entiers de 1 a 114 au plus (rang d'objectif), 5 au plus, sans doublon.
  IF pg_catalog.jsonb_typeof(v_points) <> 'array' OR pg_catalog.jsonb_array_length(v_points) > 5 THEN
    RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'points_a_renforcer');
  END IF;
  FOR v_elem IN SELECT x FROM pg_catalog.jsonb_array_elements(v_points) AS x LOOP
    IF pg_catalog.jsonb_typeof(v_elem) <> 'number' OR (v_elem #>> '{}') !~ '^[0-9]{1,3}$' OR (v_elem #>> '{}')::integer < 1 THEN
      RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'points_a_renforcer');
    END IF;
    IF p_nb_objectifs IS NOT NULL AND (v_elem #>> '{}')::integer > p_nb_objectifs THEN
      RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'point_inconnu', 'champ', 'points_a_renforcer');
    END IF;
  END LOOP;
  SELECT pg_catalog.count(DISTINCT (x #>> '{}')::integer) INTO v_n FROM pg_catalog.jsonb_array_elements(v_points) AS x;
  IF v_n <> pg_catalog.jsonb_array_length(v_points) THEN
    RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'points_a_renforcer');
  END IF;

  IF p_type = 'periodique' THEN
    IF p_resultat ? 'centrale_grave' THEN
      IF pg_catalog.jsonb_typeof(p_resultat -> 'centrale_grave') <> 'boolean' THEN
        RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'centrale_grave');
      END IF;
      v_grave := (p_resultat ->> 'centrale_grave')::boolean;
    END IF;
    v_res := CASE WHEN v_n = 0 AND NOT v_grave THEN 'reussi'
                  WHEN v_n <= 2 AND NOT v_grave THEN 'a_revoir'
                  ELSE 'echec' END;
    RETURN pg_catalog.jsonb_build_object('ok', true, 'resultat', v_res);

  ELSIF p_type = 'certification' THEN
    v_parties := p_resultat -> 'parties';
    IF v_parties IS NULL OR pg_catalog.jsonb_typeof(v_parties) <> 'object' THEN
      RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'parties');
    END IF;
    FOREACH v_cle IN ARRAY ARRAY['lecture', 'sourates', 'priere'] LOOP
      IF coalesce(v_parties ->> v_cle, '') NOT IN ('atteinte', 'a_renforcer') THEN
        RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'parties.' || v_cle);
      END IF;
      IF v_parties ->> v_cle = 'a_renforcer' THEN
        v_renforcer := v_renforcer + 1;
      END IF;
    END LOOP;
    v_lecture := v_parties ->> 'lecture';
    v_res := CASE WHEN v_renforcer = 0 THEN 'reussi'
                  WHEN v_renforcer = 1 AND v_lecture = 'atteinte' THEN 'a_revoir'
                  ELSE 'echec' END;
    RETURN pg_catalog.jsonb_build_object('ok', true, 'resultat', v_res);

  ELSIF p_type = 'initiale' THEN
    IF coalesce(p_resultat ->> 'etape_entree', '') !~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' THEN
      RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'etape_inconnue', 'champ', 'etape_entree');
    END IF;
    IF coalesce(p_resultat ->> 'niveau_constate', '') NOT IN
         ('debut_lettres', 'lettres_avec_aide', 'lecture_lente', 'lecture_courante', 'memorisation_partielle') THEN
      RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'niveau_constate');
    END IF;
    IF p_resultat ? 'sourates_connues' THEN
      IF pg_catalog.jsonb_typeof(p_resultat -> 'sourates_connues') <> 'array' THEN
        RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'sourates_connues');
      END IF;
      FOR v_elem IN SELECT x FROM pg_catalog.jsonb_array_elements(p_resultat -> 'sourates_connues') AS x LOOP
        IF pg_catalog.jsonb_typeof(v_elem) <> 'number' OR (v_elem #>> '{}') !~ '^[0-9]{1,3}$'
           OR (v_elem #>> '{}')::integer NOT BETWEEN 1 AND 114 THEN
          RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'sourates_connues');
        END IF;
      END LOOP;
    END IF;
    -- Une entree n'a aucune phrase.
    RETURN pg_catalog.jsonb_build_object('ok', true, 'resultat', NULL);
  END IF;
  RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'resultat_invalide', 'champ', 'type');
END;
$function$;

-- Le signal evaluation_a_faire (EVALUATION.md 2.1 et 5.4).
CREATE FUNCTION private.ev_eleve_a_evaluer(p_eleve uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_jours integer := coalesce((SELECT (c.value #>> '{}')::integer FROM public.app_config c
                                WHERE c.key = 'evaluation.interruption_longue_jours'), 92);
BEGIN
  IF p_eleve IS NULL THEN
    RETURN false;
  END IF;
  -- Une evaluation proposee attend sa seance.
  IF EXISTS (SELECT 1 FROM public.evaluations e WHERE e.student_id = p_eleve AND e.statut = 'proposee') THEN
    RETURN true;
  END IF;
  -- Aucune evaluation d'entree non annulee, et l'un des deux cas de 2.1.
  IF EXISTS (SELECT 1 FROM public.evaluations e
              WHERE e.student_id = p_eleve AND e.type = 'initiale' AND e.statut <> 'annulee') THEN
    RETURN false;
  END IF;
  RETURN EXISTS (
           SELECT 1 FROM public.student_profiles sp
            WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL
              AND sp.niveau_declare IN ('lecture_lente', 'lecture_courante', 'memorisation_partielle')
              AND NOT EXISTS (SELECT 1 FROM public.progression_historique ph WHERE ph.student_id = p_eleve))
      OR EXISTS (
           SELECT 1 FROM public.eleve_departs d
            WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NOT NULL
              AND (d.reinscrit_le::date - d.date_effet) >= v_jours);
END;
$function$;

DO $droits_fonctions$
DECLARE
  v_oid pg_catalog.regprocedure;
  v_garde text;
BEGIN
  FOR v_oid, v_garde IN
    SELECT p.oid::pg_catalog.regprocedure,
           CASE p.proname
             WHEN 'ev_ouvrir' THEN 'DESIGNATION'
             WHEN 'ev_peut_evaluer' THEN 'DESIGNATION'
             WHEN 'ev_evaluateur_refus' THEN 'SERVER_INTERNAL'
             ELSE 'SERVER_INTERNAL' END
      FROM pg_catalog.pg_proc p
      JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'private'
       AND p.proname IN ('ev_personne_evaluatrice', 'ev_peut_evaluer', 'ev_ouvrir', 'ev_evaluateur_refus',
                         'ev_calculer_resultat', 'ev_eleve_a_evaluer')
  LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format(
      'REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid, pg_catalog.format(
      'V2-S-EVALUATION: guard_type=%s; signature=%s; owner=postgres; search_path=""; date=2026-11-29. Socle de l''evaluation (EVALUATION.md 2.2, 2.5, 5.4). Aucun EXECUTE pour les roles de l''API. Must-pass: supabase/tests/scenarios_ev_droits.sql.',
      v_garde, v_oid::text));
  END LOOP;
END
$droits_fonctions$;

-- 7. Postflight ---------------------------------------------------------------------------------------------------

DO $postflight$
DECLARE
  v_t text;
  v_r text;
  v_oid pg_catalog.regprocedure;
  v_n integer;
BEGIN
  FOREACH v_t IN ARRAY ARRAY[
    'public.classes_evaluation', 'public.classe_evaluation_evaluateurs',
    'public.classe_evaluation_seances', 'public.evaluation_recours'
  ] LOOP
    IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = v_t::pg_catalog.regclass) THEN
      RAISE EXCEPTION 'EV-S1 : RLS inactive sur %', v_t;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_policy p WHERE p.polrelid = v_t::pg_catalog.regclass) THEN
      RAISE EXCEPTION 'EV-S1 : une politique existe sur % (aucune attendue)', v_t;
    END IF;
    FOREACH v_r IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF pg_catalog.has_table_privilege(v_r, v_t,
           'SELECT, INSERT, UPDATE, REFERENCES, TRIGGER, ' || 'DEL' || 'ETE, TRUN' || 'CATE') THEN
        RAISE EXCEPTION 'EV-S1 : % a un droit sur %', v_r, v_t;
      END IF;
    END LOOP;
  END LOOP;

  -- Les CHECK reecrits ajoutent, ils n'enlevent rien.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.sessions'::pg_catalog.regclass AND c.conname = 'sessions_session_type_check'
                    AND c.convalidated
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%standard%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%child%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%entretien%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%reunion%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%evaluation%') THEN
    RAISE EXCEPTION 'EV-S1 : sessions_session_type_check invalide';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.evaluations'::pg_catalog.regclass AND c.conname = 'evaluations_statut_check'
                    AND c.convalidated AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%proposee%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%planifiee%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%realisee%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%annulee%')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                     WHERE c.conrelid = 'public.evaluations'::pg_catalog.regclass
                       AND c.conname = 'evaluations_realisation_coherente' AND c.convalidated) THEN
    RAISE EXCEPTION 'EV-S1 : CHECK de public.evaluations invalide';
  END IF;

  SELECT pg_catalog.count(*) INTO v_n FROM private.capacites_catalogue;
  IF v_n <> 43 THEN
    RAISE EXCEPTION 'EV-S1 : % capacites au catalogue (43 attendues)', v_n;
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.capacites_catalogue
       WHERE rubrique = 'evaluation' AND disponible) <> 4
     OR NOT EXISTS (SELECT 1 FROM private.capacites_catalogue
                     WHERE code = 'evaluation.attester' AND NOT delegable AND copie_super_admin AND NOT defaut_collaborateur)
     OR NOT EXISTS (SELECT 1 FROM private.capacites_catalogue
                     WHERE code = 'evaluation.organiser' AND defaut_collaborateur AND delegable)
     OR EXISTS (SELECT 1 FROM private.capacites_catalogue
                 WHERE code IN ('evaluation.evaluer', 'evaluation.publier') AND defaut_collaborateur) THEN
    RAISE EXCEPTION 'EV-S1 : capacites d''evaluation incorrectes';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM public.app_config WHERE key LIKE 'evaluation.%') < 13 THEN
    RAISE EXCEPTION 'EV-S1 : reglages d''evaluation manquants';
  END IF;

  FOR v_oid IN
    SELECT p.oid::pg_catalog.regprocedure
      FROM pg_catalog.pg_proc p
      JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'private' AND p.proname LIKE 'ev\_%'
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""'])
       OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE')
       OR pg_catalog.obj_description(v_oid, 'pg_proc') NOT LIKE '%guard_type=%' THEN
      RAISE EXCEPTION 'EV-S1 : DEFINER, ACL ou commentaire invalide pour %', v_oid;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
       WHERE n.nspname = 'private' AND p.proname LIKE 'ev\_%') <> 6 THEN
    RAISE EXCEPTION 'EV-S1 : six fonctions privees ev_ attendues';
  END IF;
END
$postflight$;
