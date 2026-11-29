-- Aides de scenarios des moteurs (V1-S-MOTEURS) : des personnes, des classes et des enseignants FICTIFS
-- (aucun nom reel). Incluses par scenarios_moteurs_reference.sql et scenarios_moteurs_parite.sql (\ir).
-- Les aides s'executent en superutilisateur et coupent les declencheurs le temps d'une insertion
-- (session_replication_role = replica) : les moteurs lisent des donnees, ils ne les ecrivent pas.
-- Rien ne survit a la fin : chaque cas est une sous-transaction annulee.

CREATE TEMP TABLE IF NOT EXISTS resultats (cas text, ok boolean, detail text);

CREATE FUNCTION pg_temp.alea(p_n integer) RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.upper(pg_catalog.substr(pg_catalog.md5(pg_catalog.random()::text || pg_catalog.clock_timestamp()::text), 1, p_n)) $$;

CREATE FUNCTION pg_temp.mk_user(p_id uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO auth.users (id, email) VALUES (p_id, p_id::text || '@example.test');
END $$;

CREATE FUNCTION pg_temp.admin() RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(v);
  INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
  VALUES (v, 'FXA' || pg_temp.alea(13), 'admin', 'Fixture', 'Direction', 'active', 'female');
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', v, 'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', v::text, true);
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.mk_foyer() RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.households (id) VALUES (v);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Un eleve : p_genre 'male'|'female', p_type 'minor'|'autonomous', p_cohorte code de cohortes_age.
CREATE FUNCTION pg_temp.mk_eleve(p_prenom text, p_genre text, p_type text, p_cohorte text, p_langue text,
  p_niveau text, p_foyer uuid DEFAULT NULL, p_photo boolean DEFAULT true) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid(); v_f uuid := coalesce(p_foyer, pg_temp.mk_foyer());
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(v);
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at)
  VALUES (v, 'FXE' || pg_temp.alea(13), 'student', v_f, p_prenom, 'Fixture', 'active', p_genre::public.gender,
          pg_catalog.clock_timestamp());
  INSERT INTO public.student_profiles (profile_id, student_type, cohorte, langue_cours, niveau_declare, avatar_storage_key)
  VALUES (v, p_type::public.student_type, p_cohorte, p_langue, p_niveau, CASE WHEN p_photo THEN 'avatars/' || v::text || '/p.jpg' END);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Demande d'horaire de la famille : p_jours et p_heures de meme longueur, dans p_fuseau.
CREATE FUNCTION pg_temp.mk_demande(p_eleve uuid, p_jours integer[], p_heures integer[], p_fuseau text,
  p_public text, p_langue text, p_niveau text, p_age interval DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.demandes_horaires_famille (id, eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales,
                                                source, etat, niveau_declare, created_at)
  VALUES (v, p_eleve, p_public, p_langue, p_fuseau, p_jours::smallint[], p_heures::smallint[], 'personnalisee', 'envoyee',
          p_niveau, pg_catalog.clock_timestamp() - coalesce(p_age, interval '0'));
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.mk_ens(p_genre text, p_langues text[], p_prenom text DEFAULT 'Enseignant',
  p_fuseau text DEFAULT 'Europe/Paris', p_age interval DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(v);
  INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, created_at)
  VALUES (v, 'FXT' || pg_temp.alea(13), 'teacher', p_prenom, 'Fixture', 'active', p_genre::public.gender,
          pg_catalog.clock_timestamp() - coalesce(p_age, interval '0'));
  INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status, timezone_iana, weekly_hours_cap, created_at)
  VALUES (v, 'FR', p_langues, 'approved', p_fuseau, 40, pg_catalog.clock_timestamp() - coalesce(p_age, interval '0'));
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Une classe : creneaux (jours[i], heures[i]) dans p_fuseau ; p_rang fixe l'anciennete (created_at croissant).
CREATE FUNCTION pg_temp.mk_classe(p_libelle text, p_public text, p_genre text, p_langue text, p_niveau text,
  p_jours integer[], p_heures integer[], p_fuseau text, p_seuil integer, p_ens uuid, p_mixte boolean DEFAULT false,
  p_rang integer DEFAULT 0) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid(); i integer;
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana,
                              created_at, langue_code, etat, genre_public, niveau, mixte)
  VALUES (v, p_ens, p_public, p_seuil, p_libelle || ' ' || pg_temp.alea(4), p_jours[1], p_heures[1], p_fuseau,
          pg_catalog.clock_timestamp() - make_interval(mins => 1000 - p_rang), p_langue,
          CASE WHEN p_ens IS NULL THEN 'en_attente_enseignant' ELSE 'active' END, p_genre, p_niveau, p_mixte);
  FOR i IN 2 .. coalesce(pg_catalog.cardinality(p_jours), 0) LOOP
    INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local) VALUES (v, p_jours[i], p_heures[i]);
  END LOOP;
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.membre(p_classe uuid, p_eleve uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (p_classe, p_eleve);
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;

-- Remplit une classe de p_n enfants de p_cohorte (chacun dans son propre foyer).
CREATE FUNCTION pg_temp.remplir(p_classe uuid, p_n integer, p_genre text DEFAULT 'female',
  p_cohorte text DEFAULT 'enfant_6_9', p_type text DEFAULT 'minor') RETURNS void LANGUAGE plpgsql AS $$
DECLARE i integer;
BEGIN
  FOR i IN 1 .. p_n LOOP
    PERFORM pg_temp.membre(p_classe, pg_temp.mk_eleve('Membre' || i, p_genre, p_type, p_cohorte, 'francais', 'lecture_lente'));
  END LOOP;
END $$;

-- Reglage : ecrit app_config (declencheurs actifs, pour prouver aussi la validation).
CREATE FUNCTION pg_temp.regler(p_cle text, p_valeur jsonb) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.app_config (key, value) VALUES (p_cle, p_valeur)
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
END $$;

-- Lectures des reponses.
CREATE FUNCTION pg_temp.ligne(p_res jsonb, p_classe uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') x WHERE x ->> 'classe_id' = p_classe::text $$;
CREATE FUNCTION pg_temp.rang1(p_res jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT p_res -> 'lignes' -> 0 ->> 'classe_id' $$;
CREATE FUNCTION pg_temp.codes(p_ligne jsonb, p_cle text) RETURNS text[] LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.array_agg(x ->> 'code' ORDER BY x ->> 'code'), '{}') FROM pg_catalog.jsonb_array_elements(p_ligne -> p_cle) x $$;
CREATE FUNCTION pg_temp.a_raison(p_ligne jsonb, p_code text) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(p_ligne -> 'raisons') x WHERE x ->> 'code' = p_code) $$;
CREATE FUNCTION pg_temp.raison(p_ligne jsonb, p_code text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_ligne -> 'raisons') x WHERE x ->> 'code' = p_code LIMIT 1 $$;

CREATE FUNCTION pg_temp.verifier(p_cond boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF NOT coalesce(p_cond, false) THEN RAISE EXCEPTION '%', p_msg; END IF;
END $$;

-- Le decor commun : l'eleve « E » (fille de 6 a 9 ans, francais, lecture lente, photo, voeu lundi-mercredi-vendredi 18 h Paris).
CREATE FUNCTION pg_temp.eleve_e(p_foyer uuid DEFAULT NULL, p_photo boolean DEFAULT true, p_voeu boolean DEFAULT true) RETURNS uuid
LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_eleve('Eleve', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', p_foyer, p_photo);
BEGIN
  IF p_voeu THEN
    PERFORM pg_temp.mk_demande(v, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  END IF;
  RETURN v;
END $$;

-- Une classe « C » : enfants, filles, francais, lecture lente, lundi-mercredi-vendredi a p_h h Paris, 3 membres sur 5.
CREATE FUNCTION pg_temp.classe_c(p_h integer DEFAULT 18, p_membres integer DEFAULT 3, p_ens uuid DEFAULT NULL,
  p_cohorte text DEFAULT 'enfant_6_9', p_rang integer DEFAULT 0, p_langue text DEFAULT 'francais',
  p_niveau text DEFAULT 'lecture_lente', p_seuil integer DEFAULT 5, p_attente boolean DEFAULT false) RETURNS uuid
LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  v := pg_temp.mk_classe('Classe C', 'enfant', 'femmes', p_langue, p_niveau, ARRAY[1, 3, 5], ARRAY[p_h, p_h, p_h],
         'Europe/Paris', p_seuil, CASE WHEN p_attente THEN NULL ELSE coalesce(p_ens, pg_temp.mk_ens('female', ARRAY['francais'])) END,
         false, p_rang);
  PERFORM pg_temp.remplir(v, p_membres, 'female', p_cohorte);
  RETURN v;
END $$;

-- Un apprenant d'une demande pas encore acceptee (candidature famille en cours).
CREATE FUNCTION pg_temp.mk_apprenant(p_prenom text, p_age integer, p_genre text, p_niveau text, p_langue text,
  p_moments text[], p_fuseau text, p_titulaire boolean DEFAULT false, p_foyer uuid DEFAULT NULL, p_age_demande interval DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v_tut uuid := gen_random_uuid(); v_c uuid := gen_random_uuid(); v_a uuid := gen_random_uuid();
  v_f uuid := coalesce(p_foyer, pg_temp.mk_foyer());
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(v_tut);
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  VALUES (v_tut, 'FXG' || pg_temp.alea(13), 'guardian', v_f, 'Tuteur', 'Fixture', 'active', 'female');
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, fuseau_iana, recue_le)
  VALUES (v_c, 'famille', v_tut, 'female', 'Tuteur Fixture', 'lien_public', p_fuseau,
          pg_catalog.clock_timestamp() - coalesce(p_age_demande, interval '0'));
  INSERT INTO public.candidature_apprenants (id, candidature_id, rang, est_titulaire, prenom, age, genre, niveau_declare, moments, langue_code)
  VALUES (v_a, v_c, 1, p_titulaire, p_prenom, CASE WHEN p_titulaire THEN NULL ELSE p_age END, p_genre::public.gender,
          p_niveau, p_moments, p_langue);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v_a;
END $$;

CREATE FUNCTION pg_temp.mk_dette(p_foyer uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif) VALUES (p_foyer, 1500, 'USD', 'frais_contestation_perdue');
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;

CREATE FUNCTION pg_temp.foyer_de(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT household_id FROM public.profiles WHERE id = p_eleve $$;

-- Heures declarees d'un enseignant (une ligne par jour et heure).
CREATE FUNCTION pg_temp.mk_dispo(p_ens uuid, p_jours integer[], p_heures integer[], p_fuseau text DEFAULT 'Europe/Paris') RETURNS void
LANGUAGE plpgsql AS $$
DECLARE i integer;
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  FOR i IN 1 .. pg_catalog.cardinality(p_jours) LOOP
    INSERT INTO public.weekly_availability (profile_id, weekday, hour_local, timezone_iana)
    VALUES (p_ens, p_jours[i], p_heures[i], p_fuseau) ON CONFLICT DO NOTHING;
  END LOOP;
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;

-- Un enseignant francophone disponible sur lundi-mercredi-vendredi 18 h Paris.
CREATE FUNCTION pg_temp.ens_dispo(p_genre text, p_langues text[] DEFAULT ARRAY['francais'], p_age interval DEFAULT NULL) RETURNS uuid
LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, p_langues, 'Enseignant', 'Europe/Paris', p_age);
BEGIN
  PERFORM pg_temp.mk_dispo(v, ARRAY[1, 3, 5], ARRAY[18, 18, 18]);
  RETURN v;
END $$;

-- Donne p_n classes actives a un enseignant, a des heures qui ne chevauchent pas lundi-mercredi-vendredi 18 h.
CREATE FUNCTION pg_temp.charger(p_ens uuid, p_n integer) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i integer; v uuid;
BEGIN
  FOR i IN 1 .. p_n LOOP
    v := pg_temp.mk_classe('Classe chargee', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[8 + i], 'Europe/Paris', 5, p_ens);
  END LOOP;
END $$;

CREATE FUNCTION pg_temp.mk_session(p_classe uuid, p_ens uuid, p_debut timestamptz, p_minutes integer DEFAULT 60,
  p_statut text DEFAULT 'planned') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, groupe_id)
  VALUES (v, p_ens, p_debut, p_debut + make_interval(mins => p_minutes), p_statut::public.session_status, p_classe);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.mk_remplacement(p_session uuid, p_titulaire uuid, p_remplacant uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence)
  VALUES (p_session, 'remplacement_pris', p_titulaire, p_remplacant, p_remplacant, gen_random_uuid());
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;

CREATE FUNCTION pg_temp.ligne_ens(p_res jsonb, p_ens uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') x WHERE x ->> 'enseignant_id' = p_ens::text $$;
CREATE FUNCTION pg_temp.rang1_ens(p_res jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT p_res -> 'lignes' -> 0 ->> 'enseignant_id' $$;

-- Une fille « semblable » : meme voeu (lundi 18 h Paris) ; p_age la rend plus ancienne dans l'attente.
CREATE FUNCTION pg_temp.fille(p_prenom text, p_foyer uuid DEFAULT NULL, p_cohorte text DEFAULT 'enfant_6_9',
  p_niveau text DEFAULT 'lecture_lente', p_age interval DEFAULT NULL, p_jours integer[] DEFAULT ARRAY[1], p_heures integer[] DEFAULT ARRAY[18],
  p_fuseau text DEFAULT 'Europe/Paris', p_genre text DEFAULT 'female') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_eleve(p_prenom, p_genre, 'minor', p_cohorte, 'francais', p_niveau, p_foyer);
BEGIN
  PERFORM pg_temp.mk_demande(v, p_jours, p_heures, p_fuseau, 'enfant', 'francais', p_niveau, p_age);
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.groupe_de(p_res jsonb, p_eleve uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT g FROM pg_catalog.jsonb_array_elements(p_res -> 'groupes') g
   WHERE EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(g -> 'propositions') p, pg_catalog.jsonb_array_elements(p -> 'membres') m WHERE m ->> 'id' = p_eleve::text)
      OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(g -> 'membres_apercu') m WHERE m ->> 'id' = p_eleve::text) LIMIT 1 $$;
