-- GESTION-ELEVES V1-S-PLACEMENT (29/11/2026), contrat CONTRAT-V1 §3.3 « Règles de placement ».
--
-- `private.ge_placement_refus(p_eleve, p_classe) -> text[]` : la liste des incompatibilités DURES entre un élève et
-- une classe, vide si le placement est permis. C'est la SEULE source de ces règles : `ajouter_eleve_groupe`,
-- `transferer_eleve`, `fusionner_classes`, `placer_eleve` (migrations suivantes de ce lot) et les moteurs
-- (`classes_conseillees`, champ `conforme`) l'appellent. Lecture seule (STABLE), aucun EXECUTE pour les rôles de l'API.
--
-- Décisions de ce fichier (à relire) :
--   * `eleve_non_officiel` recopie la définition de `private.ge_eleves_base` (CONTRAT-V1 §3.2, lot PERSONNES) au lieu
--     de l'appeler : ce lot ne dépend pas de PERSONNES (qui n'est pas dans sa base de branche). Quand PERSONNES est
--     installée, le corps de cette règle peut passer à `ge_eleves_base` sans changer le résultat.
--   * Genre d'un enfant : réglage `classes.mixite_enfants` faux (défaut) -> une classe d'un genre précis exige le même
--     genre connu ; une classe `indetermine` (ou sans genre) refuse un enfant dont le genre, connu, diffère de celui
--     d'un enfant déjà membre. Réglage vrai -> aucune règle de genre pour les enfants (V11). Adulte : règle D5
--     inchangée (la classe `indetermine` accepte tout le monde ; une classe d'un genre exige le même genre).
--   * Code supplémentaire hors liste du contrat : `classe_introuvable` (la classe n'existe pas).
--
-- FICHIER SANS EFFACEMENT. Additif : une fonction neuve. Sans BEGIN/COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.eleve_departs') IS NULL THEN
    RAISE EXCEPTION 'PL preflight : le socle (public.eleve_departs) manque';
  END IF;
  IF pg_catalog.to_regprocedure('private.fratrie_verifier(uuid,uuid)') IS NULL THEN
    RAISE EXCEPTION 'PL preflight : private.fratrie_verifier manque';
  END IF;
  IF pg_catalog.to_regprocedure('private.ge_placement_refus(uuid,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'PL preflight : ge_placement_refus est deja installee';
  END IF;
END
$preflight$;

-- Qui est dans l'effectif officiel, SANS tenir compte d'un depart (comme private.ge_eleves_base, CONTRAT-V1 3.2) :
-- une fiche d'eleve non retiree d'un profil non supprime, au compte valide, hors comptes officiels, et dont la derniere
-- demande d'admission de la famille est acceptee (ou n'existe pas : comptes d'avant les admissions).
CREATE FUNCTION private.ge_pl_officiel(p_eleve uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p public.profiles%ROWTYPE;
  v_titulaire uuid;
  v_ok boolean;
BEGIN
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_eleve AND p.deleted_at IS NULL;
  IF NOT FOUND
     OR NOT EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL)
     OR v_p.account_status NOT IN ('active'::public.account_status, 'provisional_active'::public.account_status)
     OR EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p_eleve) THEN
    RETURN false;
  END IF;
  SELECT coalesce(h.primary_guardian_id, v_p.id) INTO v_titulaire
    FROM (SELECT 1) x
    LEFT JOIN public.households h ON h.id = v_p.household_id AND h.deleted_at IS NULL;
  SELECT (c.etape = 'confirmee' AND c.issue = 'en_cours') INTO v_ok
    FROM public.candidatures c
   WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = v_titulaire
   ORDER BY c.recue_le DESC, c.id DESC
   LIMIT 1;
  IF FOUND AND NOT coalesce(v_ok, false) THEN
    RETURN false;
  END IF;
  RETURN true;
END;
$function$;
REVOKE ALL ON FUNCTION private.ge_pl_officiel(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION private.ge_pl_officiel(uuid) IS
  'V1-S-PLACEMENT: guard_type=PRIVATE_HELPER; effectif officiel hors depart (definition de ge_eleves_base) ; date=2026-11-29.';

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

  -- eleve_non_officiel : dans l'effectif officiel (comme private.ge_eleves_base) et pas parti.
  v_officiel := private.ge_pl_officiel(p_eleve)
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

  IF v_type = 'autonomous' THEN
    IF (v_g.genre_public = 'hommes' AND v_p.gender IS DISTINCT FROM 'male'::public.gender)
       OR (v_g.genre_public = 'femmes' AND v_p.gender IS DISTINCT FROM 'female'::public.gender) THEN
      v_r := pg_catalog.array_append(v_r, 'genre_incompatible');
    END IF;
  ELSIF v_type = 'minor' AND NOT v_mixite THEN
    IF (v_g.genre_public = 'hommes' AND v_p.gender IS DISTINCT FROM 'male'::public.gender)
       OR (v_g.genre_public = 'femmes' AND v_p.gender IS DISTINCT FROM 'female'::public.gender)
       OR (coalesce(v_g.genre_public, 'indetermine') = 'indetermine' AND v_p.gender IS NOT NULL AND EXISTS (
             SELECT 1 FROM public.groupe_membres m
               JOIN public.profiles a ON a.id = m.student_id
               JOIN public.student_profiles sa ON sa.profile_id = a.id AND sa.deleted_at IS NULL
              WHERE m.groupe_id = p_classe AND m.left_at IS NULL AND m.student_id <> p_eleve
                AND sa.student_type = 'minor' AND a.gender IS NOT NULL AND a.gender <> v_p.gender)) THEN
      v_r := pg_catalog.array_append(v_r, 'genre_incompatible');
    END IF;
  END IF;

  IF v_p.id IS NOT NULL THEN
    BEGIN
      PERFORM private.fratrie_verifier(p_classe, p_eleve);
    EXCEPTION WHEN OTHERS THEN
      v_r := pg_catalog.array_append(v_r, 'fratrie_meme_classe');
    END;
  END IF;

  IF v_type = 'minor' AND coalesce(pg_catalog.btrim(v_p.photo_storage_key), '') = '' THEN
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
