-- OFFRES-I5 : le créneau personnalisé reste invisible avant le quota,
-- s'ouvre à 6 adultes (app_config), ne révèle aucun vivier et reste réessayable.
-- Rejoué après toutes les migrations sur une base jetable.
BEGIN;

SET LOCAL TIME ZONE 'Europe/Paris';

INSERT INTO auth.users (id, email)
SELECT ('f1490000-0000-0000-0000-' || lpad(g.n::text, 12, '0'))::uuid,
       'f1-adulte-' || g.n::text || '@example.test'
FROM generate_series(1, public.app_config_int('groupe.capacite_adulte', 6) + 4) AS g(n);

INSERT INTO public.households (id, timezone)
VALUES
  ('f1480000-0000-0000-0000-000000000001', 'Europe/Paris'),
  ('f1480000-0000-0000-0000-000000000002', 'Europe/Paris'),
  ('f1480000-0000-0000-0000-000000000003', 'Europe/Paris');

INSERT INTO public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT
  ('f1490000-0000-0000-0000-' || lpad(g.n::text, 12, '0'))::uuid,
  'F1-ADULTE-' || g.n::text,
  'student',
  CASE WHEN g.n = 2
       THEN 'f1480000-0000-0000-0000-000000000002'::uuid
       ELSE 'f1480000-0000-0000-0000-000000000003'::uuid END,
  'Adulte', g.n::text,
  'active'::public.account_status,
  'male'
FROM generate_series(1, public.app_config_int('groupe.capacite_adulte', 6) + 4) AS g(n);

INSERT INTO public.student_profiles
  (profile_id, student_type, interface_mode, camera_policy,
   langue_cours, cohorte, niveau_declare, objectif)
SELECT
  ('f1490000-0000-0000-0000-' || lpad(g.n::text, 12, '0'))::uuid,
  'autonomous', 'standard', 'forbidden',
  'francais', 'adulte_18_plus', 'lecture_lente', 'apprendre_a_lire'
FROM generate_series(1, public.app_config_int('groupe.capacite_adulte', 6) + 4) AS g(n);

INSERT INTO auth.users (id, email)
VALUES
  ('f1490000-0000-0000-0000-000000000996', 'f1-controller@example.test'),
  ('f1490000-0000-0000-0000-000000000997', 'f1-teacher@example.test'),
  ('f1490000-0000-0000-0000-000000000998', 'f1-guardian@example.test'),
  ('f1490000-0000-0000-0000-000000000999', 'f1-admin@example.test'),
  ('f1490000-0000-0000-0000-000000000994', 'f1-disabled-admin@example.test'),
  ('f1490000-0000-0000-0000-000000000995', 'f1-admin-no-profile@example.test');

INSERT INTO public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('f1490000-0000-0000-0000-000000000996', 'F1-CONTROLLER', 'controller', NULL,
   'Controleur', 'Test', 'active', 'male'),
  ('f1490000-0000-0000-0000-000000000997', 'F1-TEACHER', 'teacher', NULL,
   'Enseignant', 'Test', 'provisional_active', 'male'),
  ('f1490000-0000-0000-0000-000000000998', 'F1-GUARDIAN', 'guardian',
   'f1480000-0000-0000-0000-000000000003', 'Foyer', 'Titulaire', 'active', 'female'),
  ('f1490000-0000-0000-0000-000000000999', 'F1-ADMIN', 'admin', NULL,
   'Admin', 'Test', 'active', 'male'),
  ('f1490000-0000-0000-0000-000000000994', 'F1-ADMIN-DISABLED', 'admin', NULL,
   'Admin', 'Disabled', 'disabled', 'female');

INSERT INTO public.teacher_profiles
  (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana)
VALUES
  ('f1490000-0000-0000-0000-000000000997', ARRAY['francais'], 10, 'approved', 'Europe/Paris');

-- Les Classes de ce scenario sont des Classes d'adultes, qui durent 90
-- minutes : chaque jour demande les heures 18 ET 19 (CLASSES-DUREE, 22/10 ;
-- avant, l'heure 18 seule suffisait, la seance etant comptee 60 minutes).
INSERT INTO public.weekly_availability
  (profile_id, weekday, hour_local, timezone_iana)
VALUES
  ('f1490000-0000-0000-0000-000000000997', 2, 18, 'Europe/Paris'),
  ('f1490000-0000-0000-0000-000000000997', 2, 19, 'Europe/Paris'),
  ('f1490000-0000-0000-0000-000000000997', 4, 18, 'Europe/Paris'),
  ('f1490000-0000-0000-0000-000000000997', 4, 19, 'Europe/Paris'),
  ('f1490000-0000-0000-0000-000000000997', 6, 18, 'Europe/Paris'),
  ('f1490000-0000-0000-0000-000000000997', 6, 19, 'Europe/Paris');

UPDATE public.households
   SET primary_guardian_id = 'f1490000-0000-0000-0000-000000000998'
 WHERE id = 'f1480000-0000-0000-0000-000000000003';

DO $request_account_one$
DECLARE
  v_reponse jsonb;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000001', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'student'))::text, true);
  v_reponse := public.demander_creneau_personnalise(
    'f1490000-0000-0000-0000-000000000001',
    'Europe/Paris', ARRAY[2,4,6]::smallint[], 18::smallint
  );
  IF v_reponse->>'etat' <> 'envoyee' THEN
    RAISE EXCEPTION 'F1 fixture: première demande valide absente';
  END IF;
END
$request_account_one$;

DO $request_account_two$
DECLARE
  v_reponse jsonb;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000002', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'student'))::text, true);
  v_reponse := public.demander_creneau_personnalise(
    'f1490000-0000-0000-0000-000000000002',
    'Europe/Paris', ARRAY[2,4,6]::smallint[], 18::smallint
  );
  IF v_reponse->>'etat' <> 'envoyee' THEN
    RAISE EXCEPTION 'F1 fixture: seconde demande valide absente';
  END IF;
END
$request_account_two$;

-- Les changements de statut privilégiés passent par le contexte admin du fixture.
SELECT set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000999', true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
UPDATE public.profiles SET account_status = 'disabled'
 WHERE id = 'f1490000-0000-0000-0000-000000000001';
UPDATE public.households SET status = 'suspended'
 WHERE id = 'f1480000-0000-0000-0000-000000000002';

DO $request_disabled_account$
DECLARE
  v_ok boolean := false;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000001', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'student'))::text, true);
  BEGIN
    PERFORM public.demander_creneau_personnalise(
      'f1490000-0000-0000-0000-000000000001',
      'Europe/Paris', ARRAY[2,4,6]::smallint[], 18::smallint
    );
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM = 'ce profil n''est pas le votre ni celui de votre foyer' THEN
      v_ok := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'F1: un compte désactivé a été accepté'; END IF;
END
$request_disabled_account$;

DO $request_suspended_household$
DECLARE
  v_ok boolean := false;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000002', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'student'))::text, true);
  BEGIN
    PERFORM public.demander_creneau_personnalise(
      'f1490000-0000-0000-0000-000000000002',
      'Europe/Paris', ARRAY[2,4,6]::smallint[], 18::smallint
    );
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM LIKE 'profil d''apprentissage incomplet%' THEN
      v_ok := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'F1: un foyer suspendu a été accepté'; END IF;
END
$request_suspended_household$;

DO $quota$
DECLARE
  v_i integer;
  v_capacite integer;
  v_id uuid;
  v_reponse jsonb;
  v_repetee jsonb;
  v_ok boolean;
  v_count integer;
  v_quota integer;
  v_pret boolean;
  v_jours smallint[];
  v_heures smallint[];
  v_regroupement uuid;
  v_regroupement_admin jsonb;
  v_offre uuid;
  v_result uuid;
  v_groupe uuid;
  v_groupe_rejoue uuid;
  v_sessions integer;
  v_f86_refuse boolean;
BEGIN
  v_capacite := public.app_config_int('groupe.capacite_adulte', 6);
  IF v_capacite < 1 THEN
    RAISE EXCEPTION 'F1 test fixture: capacité adulte invalide';
  END IF;

  -- Une demande sans jour ou sans heure est refusée avant toute écriture.
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000003', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'student'))::text, true);
  v_ok := false;
  BEGIN
    PERFORM public.demander_creneau_personnalise(
      'f1490000-0000-0000-0000-000000000003',
      'Europe/Paris', ARRAY[]::smallint[], 18::smallint
    );
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM = 'jours invalides' THEN v_ok := true; ELSE RAISE; END IF;
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'F1: les jours vides ont été acceptés'; END IF;

  v_ok := false;
  BEGIN
    PERFORM public.demander_creneau_personnalise(
      'f1490000-0000-0000-0000-000000000003',
      'Europe/Paris', ARRAY[2,4,6]::smallint[], NULL
    );
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM = 'heure locale invalide' THEN v_ok := true; ELSE RAISE; END IF;
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'F1: une heure absente a été acceptée'; END IF;

  -- Un même tuteur peut envoyer les demandes de plusieurs élèves de son foyer.
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000998', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object(
      'role', 'guardian',
      'household_id', 'f1480000-0000-0000-0000-000000000003'
    ))::text, true);

  -- Tous les élèves valides partagent un seul foyer. Le quota compte les élèves.
  FOR v_i IN 1..v_capacite LOOP
    v_id := ('f1490000-0000-0000-0000-' || lpad((v_i + 2)::text, 12, '0'))::uuid;
    v_reponse := public.demander_creneau_personnalise(
      v_id, 'Europe/Paris',
      CASE WHEN v_i = 1 THEN ARRAY[6,4,2,2]::smallint[]
           ELSE ARRAY[2,4,6]::smallint[] END,
      18::smallint
    );
    IF v_reponse->>'etat' <> 'envoyee' THEN
      RAISE EXCEPTION 'F1: demande non transmise à l''administration: %', v_reponse;
    END IF;
  END LOOP;

  -- Une répétition réseau renvoie la même demande sans compter deux fois.
  v_repetee := public.demander_creneau_personnalise(
    'f1490000-0000-0000-0000-000000000003',
    'Europe/Paris', ARRAY[2,4,6]::smallint[], 18::smallint
  );
  IF v_repetee->>'etat' <> 'envoyee' THEN
    RAISE EXCEPTION 'F1 idempotence: la demande répétée a changé d''état';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.offres_horaires
    WHERE type_public = 'adulte' AND langue_code = 'francais'
      AND fuseau_iana = 'Europe/Paris'
      AND jours = ARRAY[2,4,6]::smallint[] AND heure_locale = 18
      AND origine = 'quota_familial'
  ) THEN
    RAISE EXCEPTION 'F1: une demande familiale a publié une offre vitrine';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000999', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
  SELECT item INTO v_regroupement_admin
    FROM public.regroupements_c11bis_admin() AS regroupements(item)
   WHERE item->>'type_public' = 'adulte'
     AND item->>'langue_code' = 'francais'
     AND item->>'fuseau_iana' = 'Europe/Paris'
     AND item->>'niveau' = 'lecture_lente';
  v_regroupement := (v_regroupement_admin->>'regroupement_id')::uuid;
  v_count := (v_regroupement_admin->>'nombre_eleves')::integer;
  v_quota := (v_regroupement_admin->>'quota')::integer;
  v_pret := (v_regroupement_admin->>'peut_creer_classe')::boolean;
  SELECT array_agg((heure->>'jour_iso')::smallint ORDER BY position),
         array_agg((heure->>'heure')::smallint ORDER BY position)
    INTO v_jours, v_heures
    FROM jsonb_array_elements(v_regroupement_admin->'occurrences')
      WITH ORDINALITY AS horaires(heure, position);
  IF v_count <> v_capacite OR v_quota <> v_capacite OR NOT v_pret THEN
    RAISE EXCEPTION 'F1 quota: regroupement=% eleves=% quota=% pret=%',
      v_regroupement, v_count, v_quota, v_pret;
  END IF;
  IF v_jours IS DISTINCT FROM ARRAY[2,4,6]::smallint[] THEN
    RAISE EXCEPTION 'F1 normalisation des jours incorrecte: %', v_jours;
  END IF;
  IF v_heures IS DISTINCT FROM ARRAY[18,18,18]::smallint[] THEN
    RAISE EXCEPTION 'F1 heures Europe/Paris incorrectes: %', v_heures;
  END IF;

  v_groupe := public.creer_classe_depuis_regroupement(
    v_regroupement, 'c1201000-0000-0000-0000-000000000001'::uuid, 'Classe F1 C-12'
  );
  v_groupe_rejoue := public.creer_classe_depuis_regroupement(
    v_regroupement, 'c1201000-0000-0000-0000-000000000001'::uuid, 'Classe F1 C-12'
  );
  IF v_groupe_rejoue <> v_groupe
     OR NOT EXISTS (
       SELECT 1 FROM public.groupes
       WHERE id = v_groupe AND teacher_id IS NULL
         AND etat = 'en_attente_enseignant'
     )
     OR (SELECT count(*) FROM public.groupe_membres
         WHERE groupe_id = v_groupe AND left_at IS NULL) <> v_quota THEN
    RAISE EXCEPTION 'C-12: classe en attente, membres ou idempotence invalides';
  END IF;
  SELECT count(*) INTO v_sessions FROM public.sessions WHERE groupe_id = v_groupe;
  IF v_sessions <> 0 THEN
    RAISE EXCEPTION 'C-12: séances matérialisées avant affectation: %', v_sessions;
  END IF;

  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000997', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'teacher'))::text, true);
  PERFORM set_config('test.uid', 'f1490000-0000-0000-0000-000000000997', true);
  PERFORM set_config('test.jwt',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'teacher'))::text, true);
  IF EXISTS (SELECT 1 FROM public.mes_groupes_v WHERE groupe_id = v_groupe) THEN
    RAISE EXCEPTION 'C-12: mes_groupes_v expose une classe sans enseignant';
  END IF;
  v_ok := false;
  BEGIN
    PERFORM public.autoriser_jeton_video(
      'c1200000-0000-0000-0000-000000000099',
      'f1490000-0000-0000-0000-000000000003',
      'wss://cloud.example.test', 'wss://self.example.test'
    );
  EXCEPTION WHEN OTHERS THEN
    v_ok := SQLERRM = 'seance introuvable';
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'C-12: jeton vidéo accordé sans séance'; END IF;
  IF public.brouillon_cahier('c1200000-0000-0000-0000-000000000099') IS NOT NULL THEN
    RAISE EXCEPTION 'C-12: cahier de séance rendu sans séance';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000996', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('aal', 'aal2', 'app_metadata', jsonb_build_object('role', 'controller'))::text, true);
  v_ok := false;
  BEGIN
    PERFORM public.rejoindre_observation('c1200000-0000-0000-0000-000000000099');
  EXCEPTION WHEN OTHERS THEN
    v_ok := SQLERRM = 'seance introuvable';
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'C-12: observation possible sans séance affectée'; END IF;

  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000998', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object(
      'role', 'guardian', 'household_id', 'f1480000-0000-0000-0000-000000000003'
    ))::text, true);
  PERFORM set_config('test.uid', 'f1490000-0000-0000-0000-000000000998', true);
  PERFORM set_config('test.jwt',
    jsonb_build_object('app_metadata', jsonb_build_object(
      'role', 'guardian', 'household_id', 'f1480000-0000-0000-0000-000000000003'
    ))::text, true);
  -- F86 class-assignment split the same null-safe admin gate from null-argument
  -- validation; the authorization outcome is intentionally unchanged.
  v_ok := false;
  BEGIN
    PERFORM public.affecter_enseignant_classe(
      v_groupe, 'f1490000-0000-0000-0000-000000000997'
    );
  EXCEPTION WHEN raise_exception THEN
    v_ok := SQLERRM = 'affectation reservee a l''administration';
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'C-12: un tuteur a affecté un enseignant'; END IF;

  IF NOT v_ok OR NOT EXISTS (
    SELECT 1 FROM public.groupes
     WHERE id = v_groupe AND teacher_id IS NULL AND etat = 'en_attente_enseignant'
  ) THEN
    RAISE EXCEPTION 'F86 ECHEC : le refus d''affectation n''est pas protege';
  END IF;

  v_ok := false;
  BEGIN
    PERFORM public.affecter_enseignant_classe_c11bis(
      v_groupe, 'f1490000-0000-0000-0000-000000000997'
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_ok := SQLERRM = 'affectation reservee a l''administration';
  END;
  IF NOT v_ok THEN
    RAISE EXCEPTION 'F86 ECHEC : le refus d''affectation C11bis manque';
  END IF;

  -- F86 normalise la garde admin-actif deja equivalente; ce scénario
  -- documente le refus sans attribuer un changement de resultat a la migration.
  v_ok := false;
  BEGIN
  PERFORM public.definir_politique_observation_groupe(
    v_groupe, 'groupe', 3::smallint, 600, 120
  );
  EXCEPTION WHEN insufficient_privilege THEN
    v_ok := SQLERRM = 'reserve a l''administration';
  END;
  IF NOT v_ok OR NOT EXISTS (
    SELECT 1 FROM public.groupes
     WHERE id = v_groupe AND observation_source IS DISTINCT FROM 'groupe'
  ) THEN
    RAISE EXCEPTION 'F86 ECHEC : un tuteur a modifie la politique d''observation';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000999', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('test.uid', 'f1490000-0000-0000-0000-000000000999', true);
  PERFORM set_config('test.jwt',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
  PERFORM public.affecter_enseignant_classe(
    v_groupe, 'f1490000-0000-0000-0000-000000000997'
  );
  IF NOT EXISTS (
    SELECT 1 FROM public.groupes
    WHERE id = v_groupe AND teacher_id = 'f1490000-0000-0000-0000-000000000997'
      AND etat = 'active'
  ) THEN
    RAISE EXCEPTION 'C-12: affectation ne rend pas la classe active';
  END IF;
  SELECT count(*) INTO v_sessions FROM public.sessions WHERE groupe_id = v_groupe;
  IF v_sessions < 1 OR EXISTS (
    SELECT 1 FROM public.sessions
    WHERE groupe_id = v_groupe AND teacher_id <> 'f1490000-0000-0000-0000-000000000997'
  ) THEN
    RAISE EXCEPTION 'C-12: séances absentes ou sans enseignant affecté';
  END IF;
  v_ok := false;
  BEGIN
    PERFORM public.affecter_enseignant_classe(
      v_groupe, 'f1490000-0000-0000-0000-000000000997'
    );
  EXCEPTION WHEN OTHERS THEN
    v_ok := true;
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'C-12: une double affectation a été acceptée'; END IF;

  -- Une garde F86 doit refuser un admin désactivé avant la logique métier.
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000994', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('test.uid', 'f1490000-0000-0000-0000-000000000994', true);
  PERFORM set_config('test.jwt',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
  v_ok := false;
  BEGIN
    PERFORM public.affecter_enseignant_classe(
      v_groupe, 'f1490000-0000-0000-0000-000000000997'
    );
  EXCEPTION WHEN OTHERS THEN
    v_ok := SQLERRM = 'affectation reservee a l''administration';
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'F86: admin disabled accepted by affecter_enseignant_classe'; END IF;
  BEGIN
    PERFORM public.affecter_enseignant_classe_c11bis(
      v_groupe, 'f1490000-0000-0000-0000-000000000997'
    );
    RAISE EXCEPTION 'F86: admin disabled accepted by affecter_enseignant_classe_c11bis';
  EXCEPTION WHEN insufficient_privilege THEN
    IF SQLERRM <> 'affectation reservee a l''administration' THEN RAISE; END IF;
  END;
  BEGIN
    PERFORM public.definir_politique_observation_groupe(
      v_groupe, 'groupe', 3::smallint, 600, 120
    );
    RAISE EXCEPTION 'F86: admin disabled accepted by definir_politique_observation_groupe';
  EXCEPTION WHEN insufficient_privilege THEN
    IF SQLERRM <> 'reserve a l''administration' THEN RAISE; END IF;
  END;

  -- A JWT admin with no matching profile must fail at the same guards.
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000995', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('test.uid', 'f1490000-0000-0000-0000-000000000995', true);
  PERFORM set_config('test.jwt',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
  v_ok := false;
  BEGIN
    PERFORM public.affecter_enseignant_classe(
      v_groupe, 'f1490000-0000-0000-0000-000000000997'
    );
  EXCEPTION WHEN OTHERS THEN
    v_ok := SQLERRM = 'affectation reservee a l''administration';
  END;
  IF NOT v_ok THEN RAISE EXCEPTION 'F86: admin without profile accepted by affecter_enseignant_classe'; END IF;
  BEGIN
    PERFORM public.affecter_enseignant_classe_c11bis(
      v_groupe, 'f1490000-0000-0000-0000-000000000997'
    );
    RAISE EXCEPTION 'F86: admin without profile accepted by affecter_enseignant_classe_c11bis';
  EXCEPTION WHEN insufficient_privilege THEN
    IF SQLERRM <> 'affectation reservee a l''administration' THEN RAISE; END IF;
  END;
  BEGIN
    PERFORM public.definir_politique_observation_groupe(
      v_groupe, 'groupe', 3::smallint, 600, 120
    );
    RAISE EXCEPTION 'F86: admin without profile accepted by definir_politique_observation_groupe';
  EXCEPTION WHEN insufficient_privilege THEN
    IF SQLERRM <> 'reserve a l''administration' THEN RAISE; END IF;
  END;

  -- Le tuteur ne reçoit que l'état de l'élève de son foyer.
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000998', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object(
      'role', 'guardian',
      'household_id', 'f1480000-0000-0000-0000-000000000003'
    ))::text, true);
  v_reponse := public.mes_demandes_horaires(
    'f1490000-0000-0000-0000-000000000003');
  IF jsonb_array_length(v_reponse) <> 1
     OR v_reponse::text LIKE '%nombre_eleves%'
     OR v_reponse::text LIKE '%regroupement_id%' THEN
    RAISE EXCEPTION 'F1 confidentialité: réponse famille trop large: %', v_reponse;
  END IF;
  IF pg_catalog.has_table_privilege(
       'authenticated', 'public.demandes_horaires_famille', 'SELECT')
     OR pg_catalog.has_function_privilege(
       'anon', 'public.demander_creneau_personnalise(uuid,text,smallint[],smallint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege(
       'anon', 'public.regroupements_demandes_horaires_admin()', 'EXECUTE') THEN
    RAISE EXCEPTION 'F1 ACL: table_select=%, demande_anon=%, admin_group_anon=%, owner=%, acl=%',
      pg_catalog.has_table_privilege(
        'authenticated', 'public.demandes_horaires_famille', 'SELECT'),
      pg_catalog.has_function_privilege(
        'anon', 'public.demander_creneau_personnalise(uuid,text,smallint[],smallint)', 'EXECUTE'),
      pg_catalog.has_function_privilege(
        'anon', 'public.regroupements_demandes_horaires_admin()', 'EXECUTE'),
      (SELECT pg_catalog.pg_get_userbyid(relowner)
         FROM pg_catalog.pg_class WHERE oid = 'public.demandes_horaires_famille'::regclass),
      (SELECT relacl::text
         FROM pg_catalog.pg_class WHERE oid = 'public.demandes_horaires_famille'::regclass);
  END IF;

  -- La carte publiée par l'administration crée aussi une demande privée,
  -- sans exposer de disponibilité ou publier à nouveau la vitrine.
  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000999', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'admin'))::text, true);
  v_offre := public.creer_offre_horaire(
    'adulte', 'francais', 'Europe/Paris', ARRAY[1,3,5]::smallint[], 20::smallint, NULL
  );
  PERFORM public.publier_offre_horaire(v_offre);

  -- Le profil autonome reste autorise par le helper via son titulaire, meme
  -- quand le JWT omet role. La garde F86 doit donc provoquer le refus.
  UPDATE public.student_profiles
     SET titulaire_profile_id = profile_id
   WHERE profile_id = ('f1490000-0000-0000-0000-' || lpad((v_capacite + 3)::text, 12, '0'))::uuid;
  v_id := ('f1490000-0000-0000-0000-' || lpad((v_capacite + 3)::text, 12, '0'))::uuid;
  PERFORM set_config('request.jwt.claim.sub', v_id::text, true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object('role', 'student'))::text, true);
  PERFORM public.demander_creneau_personnalise(
    v_id, 'Europe/Paris', ARRAY[2,4,6]::smallint[], 18::smallint
  );
  PERFORM set_config('request.jwt.claims', '{"app_metadata":{}}', true);
  v_f86_refuse := false;
  BEGIN
    PERFORM public.demander_creneau_personnalise(
      v_id, 'Europe/Paris', ARRAY[2,4,6]::smallint[], 18::smallint
    );
  EXCEPTION WHEN raise_exception THEN
    v_f86_refuse := SQLERRM = 'ce profil n''est pas le votre ni celui de votre foyer';
  END;
  IF NOT v_f86_refuse THEN
    RAISE EXCEPTION 'F86 ECHEC : demander_creneau_personnalise a accepte un JWT sans role';
  END IF;

  v_f86_refuse := false;
  BEGIN
    PERFORM public.choisir_offre_horaire(v_id, v_offre, 'Europe/Paris');
  EXCEPTION WHEN raise_exception THEN
    v_f86_refuse := SQLERRM = 'ce profil n''est pas le votre ni celui de votre foyer';
  END;
  IF NOT v_f86_refuse THEN
    RAISE EXCEPTION 'F86 ECHEC : choisir_offre_horaire a accepte un JWT sans role';
  END IF;

  v_f86_refuse := false;
  BEGIN
    PERFORM public.retirer_demande_horaire(v_id, 'retrait_test_f86');
  EXCEPTION WHEN insufficient_privilege THEN v_f86_refuse := true;
  END;
  IF NOT v_f86_refuse THEN
    RAISE EXCEPTION 'F86 ECHEC : retirer_demande_horaire a accepte un JWT sans role';
  END IF;

  v_f86_refuse := false;
  BEGIN
    PERFORM public.retirer_creneau_personnalise(v_id);
  EXCEPTION WHEN insufficient_privilege THEN v_f86_refuse := true;
  END;
  IF NOT v_f86_refuse THEN
    RAISE EXCEPTION 'F86 ECHEC : retirer_creneau_personnalise a accepte un JWT sans role';
  END IF;

  v_f86_refuse := false;
  BEGIN
    PERFORM public.renoncer_intention_horaire(v_id, 'retrait_test_f86');
  EXCEPTION WHEN insufficient_privilege THEN v_f86_refuse := true;
  END;
  IF NOT v_f86_refuse THEN
    RAISE EXCEPTION 'F86 ECHEC : renoncer_intention_horaire a accepte un JWT sans role';
  END IF;

  v_f86_refuse := false;
  BEGIN
    PERFORM public.signaler_horaire_insatisfait(v_id, '{}'::jsonb);
  EXCEPTION WHEN insufficient_privilege THEN v_f86_refuse := true;
  END;
  IF NOT v_f86_refuse THEN
    RAISE EXCEPTION 'F86 ECHEC : signaler_horaire_insatisfait a accepte un JWT sans role';
  END IF;

  -- Nettoyage de cette fixture synthétique pour laisser le test historique
  -- de choix d'offre utiliser ce même apprenant après ces sondes.
  UPDATE public.demandes_horaires_famille
     SET etat = 'retiree'
   WHERE eleve_id = v_id AND source = 'personnalisee' AND etat = 'envoyee';

  PERFORM set_config('request.jwt.claim.sub', 'f1490000-0000-0000-0000-000000000998', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('app_metadata', jsonb_build_object(
      'role', 'guardian',
      'household_id', 'f1480000-0000-0000-0000-000000000003'
    ))::text, true);
  v_id := ('f1490000-0000-0000-0000-' || lpad((v_capacite + 3)::text, 12, '0'))::uuid;
  v_result := public.choisir_offre_horaire(v_id, v_offre, 'Europe/Paris');
  IF NOT EXISTS (
    SELECT 1 FROM public.demandes_horaires_famille
     WHERE eleve_id = v_id AND source = 'offre' AND offre_id = v_offre
       AND etat = 'envoyee'
  ) THEN
    RAISE EXCEPTION 'F1: choix d''une carte non transmis à l''administration';
  END IF;

  -- C-10 : le suivi déduit le foyer depuis la session, sans identifiant fourni
  -- par le client, et ne rend que les demandes de ce foyer.
  SELECT coalesce(jsonb_agg(to_jsonb(s)), '[]'::jsonb)
    INTO v_reponse
    FROM public.suivi_demandes_horaires_foyer() AS s;
  IF jsonb_array_length(v_reponse) = 0
     OR EXISTS (
       SELECT 1
       FROM jsonb_array_elements(v_reponse) AS ligne
       WHERE NOT coalesce(public.peut_decrire_apprenant(
         (ligne->>'eleve_id')::uuid
       ), false)
     ) THEN
    RAISE EXCEPTION 'C-10 : le suivi est vide ou contient un autre foyer: %', v_reponse;
  END IF;
  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(v_reponse) AS ligne
    WHERE coalesce(ligne->>'etape', '') <> 'enseignant_affecte'
      AND (ligne->>'enseignant') IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'C-10 : un enseignant est visible avant son affectation';
  END IF;
  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(v_reponse) AS ligne
    JOIN public.demandes_horaires_famille AS demande
      ON demande.id = (ligne->>'demande_id')::uuid
    WHERE jsonb_array_length(ligne->'occurrences') <> cardinality(demande.jours)
       OR EXISTS (
         SELECT 1
         FROM jsonb_array_elements(ligne->'occurrences') WITH ORDINALITY
           AS occurrence(valeur, position)
         WHERE (occurrence.valeur->>'jour_iso')::integer <>
                 demande.jours[occurrence.position::integer]
            OR (occurrence.valeur->>'heure')::integer <>
                 demande.heures_locales[occurrence.position::integer]
            OR (occurrence.valeur->>'minute')::integer <> 0
       )
  ) THEN
    RAISE EXCEPTION 'C-10 bis : jours et heures ne sont pas parallèles';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM jsonb_array_elements(v_reponse) AS ligne
    WHERE ligne->>'eleve_id' = 'f1490000-0000-0000-0000-000000000003'
      AND ligne->>'etape' = 'enseignant_affecte'
      AND ligne->>'enseignant' = 'Enseignant T.'
      AND ligne->>'titre_public' = 'sayid'
      AND (ligne->>'debut_cours') !~ '(Z|[+-][0-9]{2}:[0-9]{2})$'
      AND (ligne->>'debut_cours')::timestamp::time = time '18:00'
  ) THEN
    RAISE EXCEPTION 'C-10 : nom de l''enseignant ou heure murale du cours absent';
  END IF;

  -- 25/12/2026 : la famille lit le prénom et l'initiale, jamais le nom entier,
  -- par les trois lectures du suivi.
  SELECT jsonb_agg(x.enseignant) INTO v_reponse FROM (
    SELECT DISTINCT enseignant FROM public.suivi_demandes_horaires_foyer()
    UNION ALL SELECT DISTINCT enseignant FROM public.suivi_demandes_horaires_foyer_v2()
    UNION ALL SELECT DISTINCT enseignant FROM public.suivi_demandes_horaires_foyer_utc()
  ) AS x WHERE x.enseignant IS NOT NULL;
  IF v_reponse IS DISTINCT FROM
     '["Enseignant T.", "Enseignant T.", "Enseignant T."]'::jsonb THEN
    RAISE EXCEPTION 'nom de l''enseignant : la famille ne lit pas seulement le prénom et l''initiale : %', v_reponse;
  END IF;

  -- C-04 : le RPC rend le titre distinct du nom; le genre reste serveur.
  UPDATE public.profiles SET gender = 'female'
   WHERE id = 'f1490000-0000-0000-0000-000000000997';
  SELECT coalesce(jsonb_agg(to_jsonb(s)), '[]'::jsonb)
    INTO v_reponse
    FROM public.suivi_demandes_horaires_foyer() AS s;
  IF NOT EXISTS (
    SELECT 1
    FROM jsonb_array_elements(v_reponse) AS ligne
    WHERE ligne->>'eleve_id' = 'f1490000-0000-0000-0000-000000000003'
      AND ligne->>'enseignant' = 'Enseignant T.'
      AND ligne->>'titre_public' = 'sayyida'
  ) THEN
    RAISE EXCEPTION 'C-04 : titre_public ne suit pas le genre du profil enseignant';
  END IF;
  UPDATE public.profiles SET gender = 'male'
   WHERE id = 'f1490000-0000-0000-0000-000000000997';

  RAISE NOTICE 'F1/C-10: suivi, confidentialité, horaires muraux et titre C-04 vérifiés';
END
$quota$;

ROLLBACK;
