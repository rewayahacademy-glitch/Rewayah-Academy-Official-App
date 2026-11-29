-- Aides de scenarios de la vitrine (VT-S1) : des familles, des tuteurs, des offres FICTIFS (aucun nom reel).
-- Inclut les aides des moteurs (\ir _moteurs_fixtures.sql : eleves, classes, enseignants, reglages, resultats) et y ajoute
-- celles de la famille. Rien ne survit : chaque cas est une sous-transaction annulee.

\ir _moteurs_fixtures.sql

-- Un tuteur du foyer p_foyer (role guardian), compte actif.
CREATE FUNCTION pg_temp.mk_tuteur(p_foyer uuid) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(v);
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  VALUES (v, 'FXG' || pg_temp.alea(13), 'guardian', p_foyer, 'Tuteur', 'Fixture', 'active', 'female');
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- L'appelant devient un tuteur (JWT : sub, role, foyer).
CREATE FUNCTION pg_temp.etre_tuteur(p_tuteur uuid, p_foyer uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_tuteur::text, true);
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', p_tuteur, 'role', 'authenticated',
    'app_metadata', pg_catalog.jsonb_build_object('role', 'guardian', 'household_id', p_foyer))::text, true);
END $$;

-- L'appelant devient un eleve adulte autonome (role student, sa propre fiche).
CREATE FUNCTION pg_temp.etre_adulte(p_eleve uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_eleve::text, true);
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', p_eleve, 'role', 'authenticated',
    'app_metadata', pg_catalog.jsonb_build_object('role', 'student', 'household_id', pg_temp.foyer_de(p_eleve)))::text, true);
END $$;

-- Une offre publiee (creneau vitrine, sans enseignant). p_jours et p_heure dans p_fuseau.
CREATE FUNCTION pg_temp.mk_offre(p_admin uuid, p_public text, p_langue text, p_jours integer[], p_heure integer,
  p_fuseau text DEFAULT 'Europe/Paris', p_duree integer DEFAULT 60, p_etat text DEFAULT 'publiee') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.offres_horaires (id, type_public, langue_code, fuseau_iana, jours, heure_locale, duree_minutes, etat,
                                      publiee_at, publiee_par, created_by)
  VALUES (v, p_public, p_langue, p_fuseau, p_jours::smallint[], p_heure, p_duree, p_etat,
          CASE WHEN p_etat = 'publiee' THEN pg_catalog.clock_timestamp() END,
          CASE WHEN p_etat = 'publiee' THEN p_admin END, p_admin);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Photo de profil posee (la porte du placement lit profiles.photo_storage_key, le moteur student_profiles.avatar_storage_key).
CREATE FUNCTION pg_temp.photo(p_eleve uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET photo_storage_key = 'avatars/' || p_eleve::text || '/p.jpg' WHERE id = p_eleve;
  UPDATE public.student_profiles SET avatar_storage_key = 'avatars/' || p_eleve::text || '/p.jpg' WHERE profile_id = p_eleve;
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;

-- Un eleve (fille de 6 a 9 ans) avec photo, sans demande, dans un foyer neuf. Rend l'eleve ; le foyer se lit avec foyer_de.
CREATE FUNCTION pg_temp.fillette(p_foyer uuid DEFAULT NULL, p_genre text DEFAULT 'female', p_cohorte text DEFAULT 'enfant_6_9',
  p_langue text DEFAULT 'francais') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_eleve('Enfant', p_genre, 'minor', p_cohorte, p_langue, 'lecture_lente', p_foyer, true);
BEGIN
  PERFORM pg_temp.photo(v);
  RETURN v;
END $$;

-- Un adulte autonome (femme ou homme), compte actif, photo non exigee.
CREATE FUNCTION pg_temp.adulte(p_genre text DEFAULT 'female', p_langue text DEFAULT 'francais') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_eleve('Adulte', p_genre, 'autonomous', 'adulte_18_plus', p_langue, 'lecture_lente', NULL, false);
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.student_profiles SET titulaire_profile_id = v WHERE profile_id = v;
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Tous les chemins de cles d'un jsonb : « a.b », « a.liste[].c » ; les tableaux se traversent, les valeurs ne comptent pas.
CREATE FUNCTION pg_temp.chemins(p_j jsonb) RETURNS text[] LANGUAGE sql AS $$
  WITH RECURSIVE t(chemin, v) AS (
    SELECT ''::text, p_j
    UNION ALL
    SELECT f.chemin, f.v
      FROM t, LATERAL (
        SELECT t.chemin || CASE WHEN t.chemin = '' THEN '' ELSE '.' END || e.key AS chemin, e.value AS v
          FROM pg_catalog.jsonb_each(CASE WHEN pg_catalog.jsonb_typeof(t.v) = 'object' THEN t.v ELSE '{}'::jsonb END) e
        UNION ALL
        SELECT t.chemin || '[]', a.value
          FROM pg_catalog.jsonb_array_elements(CASE WHEN pg_catalog.jsonb_typeof(t.v) = 'array' THEN t.v ELSE '[]'::jsonb END) a
      ) f
  )
  SELECT coalesce(pg_catalog.array_agg(DISTINCT chemin ORDER BY chemin), '{}') FROM t WHERE chemin <> '' AND chemin NOT LIKE '%[]' $$;

-- Ouvre la vitrine d'un eleve comme sa famille (role authenticated, JWT du tuteur deja pose).
CREATE FUNCTION pg_temp.vitrine(p_eleve uuid, p_voeu jsonb DEFAULT NULL, p_fuseau text DEFAULT NULL, p_taille integer DEFAULT 12,
  p_curseur text DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.vitrine_pour_eleve(p_eleve, p_fuseau, p_voeu, p_curseur, p_taille);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;

-- Le code SQLSTATE d'un appel qui doit echouer.
CREATE FUNCTION pg_temp.vitrine_erreur(p_eleve uuid, p_taille integer DEFAULT 12, p_curseur text DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_code text;
BEGIN
  BEGIN
    PERFORM pg_temp.vitrine(p_eleve, NULL, NULL, p_taille, p_curseur);
    RETURN 'aucune erreur';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE;
    RETURN v_code;
  END;
END $$;

-- Choisit une carte comme sa famille.
CREATE FUNCTION pg_temp.choisir(p_eleve uuid, p_carte text, p_cle uuid DEFAULT gen_random_uuid(), p_voeu jsonb DEFAULT NULL,
  p_fuseau text DEFAULT 'Europe/Paris') RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.choisir_carte_vitrine(p_eleve, p_carte, p_fuseau, p_cle, p_voeu);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;

-- La premiere carte (jeton) d'une reponse de la vitrine ; ou celle dont l'etat est p_etat.
CREATE FUNCTION pg_temp.carte_de(p_res jsonb, p_etat text DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT c ->> 'carte' FROM pg_catalog.jsonb_array_elements(p_res -> 'cartes') c WHERE p_etat IS NULL OR c ->> 'etat' = p_etat LIMIT 1 $$;

-- Le code SQLSTATE d'une instruction qui doit echouer (« aucune erreur » sinon).
CREATE FUNCTION pg_temp.erreur_de(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_code text;
BEGIN
  BEGIN
    EXECUTE p_sql;
    RETURN 'aucune erreur';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE;
    RETURN v_code;
  END;
END $$;

CREATE FUNCTION pg_temp.a_prerequis(p_res jsonb, p_code text) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(p_res -> 'sujet' -> 'prerequis') c WHERE c ->> 'code' = p_code) $$;
