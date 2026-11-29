-- GESTION-ELEVES V1-S-PLACEMENT (29/11/2026), contrat CONTRAT-V1 §3.3 « Règles de placement ».
--
-- `private.ge_placement_refus(p_eleve, p_classe) -> text[]` : la liste des incompatibilités DURES entre un élève et
-- une classe, vide si le placement est permis. C'est la SEULE source de ces règles : `ajouter_eleve_groupe`,
-- `transferer_eleve`, `fusionner_classes`, `placer_eleve` (migrations suivantes de ce lot) et les moteurs
-- (`classes_conseillees`, champ `conforme`) l'appellent. Lecture seule (STABLE), aucun EXECUTE pour les rôles de l'API.
--
-- Décisions de ce fichier (à relire) :
--   * `eleve_non_officiel` lit `private.ge_est_officiel` (lot PERSONNES, installe avant celui-ci : CONTRAT-V1 §6.2) et
--     y ajoute le depart echu (un depart ouvert dont la date est arrivee).
--   * Genre et mixité, alignés sur MOTEURS.md §3.3 (D2, D3, D4 ; correction du 29/11 après relecture Fable) :
--       - `genre_incompatible` (D2) : classe `hommes` ou `femmes` et élève (enfant ou adulte) de l'autre genre, ou de
--         genre inconnu ;
--       - `genre_classe_a_regler` (D3, décision du directeur du 29/10 : « tant que la direction n'a pas choisi, on n'y
--         ajoute personne ») : `genre_public` nul, ou `indetermine` avec `groupes.mixte` faux, ET classe NON vide ;
--       - arbitrage M4 bis (29/11) : une classe VIDE dans ce cas n'est plus refusée, son genre est fixé par le premier
--         élève (`private.ge_fixer_genre_classe`, appelée par les portes après les règles, sous le verrou de la classe,
--         avec une ligne au journal) ; un élève de genre inconnu y est refusé : `genre_eleve_inconnu` ;
--       - `mixite_enfants_fermee` (D4, V11) : classe `mixte`, `type_public = 'enfant'`, réglage `classes.mixite_enfants`
--         faux (éteint par défaut).
--   * Photo (F1) : exigée pour placer un enfant tant que le réglage `placement.photo_enfant_obligatoire` est vrai
--     (semé à vrai ci-dessous, sans écraser une valeur existante). La direction peut l'éteindre.
--   * Code supplémentaire hors liste du contrat : `classe_introuvable` (la classe n'existe pas).
--
-- FICHIER SANS EFFACEMENT. Additif : une fonction neuve et une ligne de réglage (semée sans écraser).
-- Sans BEGIN/COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.eleve_departs') IS NULL THEN
    RAISE EXCEPTION 'PL preflight : le socle (public.eleve_departs) manque';
  END IF;
  IF pg_catalog.to_regprocedure('private.ge_est_officiel(uuid)') IS NULL THEN
    RAISE EXCEPTION 'PL preflight : private.ge_est_officiel (lot PERSONNES) manque';
  END IF;
  IF pg_catalog.to_regprocedure('private.fratrie_verifier(uuid,uuid)') IS NULL THEN
    RAISE EXCEPTION 'PL preflight : private.fratrie_verifier manque';
  END IF;
  IF pg_catalog.to_regprocedure('private.ge_placement_refus(uuid,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'PL preflight : ge_placement_refus est deja installee';
  END IF;
END
$preflight$;

INSERT INTO public.app_config (key, value)
VALUES ('placement.photo_enfant_obligatoire', 'true'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE FUNCTION private.ge_placement_refus(p_eleve uuid, p_classe uuid)
RETURNS text[]
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_r text[] := ARRAY[]::text[];
  v_g public.groupes%ROWTYPE;
  v_p public.profiles%ROWTYPE;
  v_type public.student_type;
  v_jour date;
  v_mixite boolean;
  v_photo_obligatoire boolean;
  v_vide boolean;
  v_officiel boolean;
  v_duree integer;
BEGIN
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = p_classe;
  IF NOT FOUND THEN
    RETURN ARRAY['classe_introuvable'];
  END IF;
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_eleve AND p.deleted_at IS NULL;
  SELECT sp.student_type INTO v_type FROM public.student_profiles sp
   WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL;

  v_jour := (pg_catalog.now() AT TIME ZONE coalesce(
              (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC'))::date;
  v_mixite := coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c
                         WHERE c.key = 'classes.mixite_enfants'), false);
  v_photo_obligatoire := coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c
                                    WHERE c.key = 'placement.photo_enfant_obligatoire'), true);

  -- eleve_non_officiel : dans l'effectif officiel (comme private.ge_eleves_base) et pas parti.
  v_officiel := private.ge_est_officiel(p_eleve)
    AND NOT EXISTS (SELECT 1 FROM public.eleve_departs d
                     WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
                       AND d.date_effet <= v_jour);
  IF NOT v_officiel THEN
    v_r := pg_catalog.array_append(v_r, 'eleve_non_officiel');
  END IF;

  IF v_g.ended_at IS NOT NULL THEN
    v_r := pg_catalog.array_append(v_r, 'classe_fermee');
  END IF;

  IF (SELECT pg_catalog.count(*) FROM public.groupe_membres m
       WHERE m.groupe_id = p_classe AND m.left_at IS NULL AND m.student_id <> p_eleve) >= v_g.seuil_max THEN
    v_r := pg_catalog.array_append(v_r, 'classe_pleine');
  END IF;

  IF EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = p_eleve AND m.left_at IS NULL) THEN
    v_r := pg_catalog.array_append(v_r, 'deja_en_classe');
  END IF;

  IF (v_type = 'minor' AND v_g.type_public = 'adulte') OR (v_type = 'autonomous' AND v_g.type_public = 'enfant') THEN
    v_r := pg_catalog.array_append(v_r, 'type_incompatible');
  END IF;

  -- D2 : une classe d'un genre precis exige le meme genre (enfant ou adulte) ; genre inconnu = refus.
  IF (v_g.genre_public = 'hommes' AND v_p.gender IS DISTINCT FROM 'male'::public.gender)
     OR (v_g.genre_public = 'femmes' AND v_p.gender IS DISTINCT FROM 'female'::public.gender) THEN
    v_r := pg_catalog.array_append(v_r, 'genre_incompatible');
  END IF;

  -- D3 : tant que la direction n'a pas choisi le genre de la classe, on n'y ajoute personne (decision du 29/10).
  -- M4 bis : une classe vide (hors l'eleve lui-meme) prendra le genre du premier eleve, s'il est connu.
  IF v_g.genre_public IS NULL OR (v_g.genre_public = 'indetermine' AND NOT coalesce(v_g.mixte, false)) THEN
    v_vide := NOT EXISTS (SELECT 1 FROM public.groupe_membres m
                           WHERE m.groupe_id = p_classe AND m.left_at IS NULL AND m.student_id <> p_eleve);
    IF NOT v_vide THEN
      v_r := pg_catalog.array_append(v_r, 'genre_classe_a_regler');
    ELSIF v_p.gender IS NULL THEN
      v_r := pg_catalog.array_append(v_r, 'genre_eleve_inconnu');
    END IF;
  END IF;

  -- D4 : une classe d'enfants mixte reste fermee tant que le reglage de mixite des enfants est eteint (V11).
  IF coalesce(v_g.mixte, false) AND v_g.type_public = 'enfant' AND NOT v_mixite THEN
    v_r := pg_catalog.array_append(v_r, 'mixite_enfants_fermee');
  END IF;

  IF v_p.id IS NOT NULL THEN
    BEGIN
      PERFORM private.fratrie_verifier(p_classe, p_eleve);
    EXCEPTION WHEN OTHERS THEN
      v_r := pg_catalog.array_append(v_r, 'fratrie_meme_classe');
    END;
  END IF;

  IF v_photo_obligatoire AND v_type = 'minor' AND coalesce(pg_catalog.btrim(v_p.photo_storage_key), '') = '' THEN
    v_r := pg_catalog.array_append(v_r, 'photo_manquante');
  END IF;

  -- horaire_impossible : meme calcul que R5 de transferer_eleve (seances a venir de l'eleve, hors la classe).
  IF v_p.id IS NOT NULL THEN
    v_duree := app_private.duree_seance_minutes(v_g.offre_id, v_g.type_public);
    IF EXISTS (
      SELECT 1
        FROM public.session_participants sp
        JOIN public.sessions s ON s.id = sp.session_id
       CROSS JOIN LATERAL app_private.creneaux_de_classe(p_classe) slot
       WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL
         AND s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
         AND s.ended_at > pg_catalog.now()
         AND s.groupe_id IS DISTINCT FROM p_classe
         AND app_private.creneau_recurrent_chevauche_session(
               slot.jour, slot.heure, v_g.timezone_iana, slot.duree, s.started_at, s.ended_at)
    ) THEN
      v_r := pg_catalog.array_append(v_r, 'horaire_impossible');
    END IF;
  END IF;

  RETURN v_r;
END;
$function$;

REVOKE ALL ON FUNCTION private.ge_placement_refus(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

COMMENT ON FUNCTION private.ge_placement_refus(uuid, uuid) IS
  'V1-S-PLACEMENT: guard_type=PRIVATE_HELPER; les incompatibilites dures eleve-classe (CONTRAT-V1 3.3), seule source ; lecture seule ; aucun EXECUTE pour les roles de l''API; date=2026-11-29.';

-- M4 bis : le premier eleve d'une classe vide, non reglee, fixe son genre. A appeler APRES ge_placement_refus (qui a laisse
-- passer), sous le verrou de la classe. Une classe non vide, deja reglee ou mixte n'est pas touchee. Une ligne au journal.
CREATE FUNCTION private.ge_fixer_genre_classe(p_eleve uuid, p_classe uuid)
RETURNS text
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g public.groupes%ROWTYPE;
  v_genre text;
BEGIN
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = p_classe FOR UPDATE;
  IF NOT FOUND OR v_g.ended_at IS NOT NULL THEN
    RETURN NULL;
  END IF;
  IF NOT (v_g.genre_public IS NULL OR (v_g.genre_public = 'indetermine' AND NOT coalesce(v_g.mixte, false))) THEN
    RETURN NULL;
  END IF;
  IF EXISTS (SELECT 1 FROM public.groupe_membres m
              WHERE m.groupe_id = p_classe AND m.left_at IS NULL AND m.student_id <> p_eleve) THEN
    RETURN NULL;
  END IF;
  SELECT CASE p.gender WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END INTO v_genre
    FROM public.profiles p WHERE p.id = p_eleve;
  IF v_genre IS NULL THEN
    RETURN NULL;
  END IF;
  UPDATE public.groupes SET genre_public = v_genre WHERE id = p_classe;
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, motif, details)
  VALUES ('genre_fixe_par_premier_eleve', (SELECT a.profile_id FROM private.ge_acteur() a LIMIT 1), 'classe', p_classe,
          'fait', 'genre_fixe', 'genre fixé par le premier élève',
          pg_catalog.jsonb_build_object('eleve', p_eleve, 'avant', v_g.genre_public, 'apres', v_genre));
  RETURN v_genre;
END;
$function$;
REVOKE ALL ON FUNCTION private.ge_fixer_genre_classe(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION private.ge_fixer_genre_classe(uuid, uuid) IS
  'V1-S-PLACEMENT: guard_type=PRIVATE_HELPER; M4 bis : fixe le genre d''une classe vide non reglee sur celui du premier eleve, journalise ; date=2026-11-29.';

DO $postflight$
DECLARE
  v_f regprocedure := 'private.ge_placement_refus(uuid,uuid)'::regprocedure;
  v_p pg_catalog.pg_proc%ROWTYPE;
BEGIN
  SELECT p.* INTO v_p FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
  IF NOT v_p.prosecdef OR v_p.provolatile <> 's'
     OR pg_catalog.pg_get_userbyid(v_p.proowner) <> 'postgres'
     OR v_p.proconfig IS NULL OR NOT ('search_path=""' = ANY (v_p.proconfig)) THEN
    RAISE EXCEPTION 'PL postflight : ge_placement_refus mal formee';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'PL postflight : un role de l''API peut executer ge_placement_refus';
  END IF;
END
$postflight$;
