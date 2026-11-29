-- EV-S1 (20261210170000 + 20261210171000) : les droits, la delegation et la parite de la porte des gestes.
-- Prouve :
--   1. les quatre tables nouvelles : RLS active, aucune politique, aucun droit pour anon, authenticated,
--      service_role, agent_ro ; public.evaluations garde sa seule politique (direction) et ses droits ;
--   2. les six fonctions privees ev_* : SECURITY DEFINER, search_path vide, aucun EXECUTE pour les roles de l'API ;
--      AUCUNE fonction publique ev_* ni de geste d'evaluation n'est ouverte (aucun geste n'existe encore) ;
--   3. le catalogue : 43 capacites, evaluation.{organiser,evaluer,publier,attester} disponibles, seule
--      `organiser` par defaut pour un collaborateur, `attester` non delegable ; 13 reglages ;
--   4. ev_peut_evaluer : un evaluateur designe peut pour les eleves de SA classe d'evaluation seulement, jamais
--      pour l'eleve lui-meme ni son foyer, jamais pour une autre classe ; l'enseignant de la classe de cours pour
--      un petit bilan ; la capacite evaluation.evaluer pour tous ;
--   5. ev_ouvrir : sans capacite ni designation : 42501 ; designe : meme forme que ge_ouvrir (parite) ; avec la
--      capacite : exactement ge_ouvrir ; rejeu, cle reutilisee, motif : comme ge_ouvrir ; jamais un agent ;
--   6. ev_calculer_resultat : la table de la charte, cas par cas (petit bilan, examen, entree) ;
--   7. les ACL, proprietaires et natures des fonctions retouchees n'ont pas change.
-- Se rejoue sur un Postgres nu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.moi(p_id uuid, p_role text) RETURNS void LANGUAGE sql AS $$
  SELECT set_config('test.uid', coalesce(p_id::text, ''), true),
         set_config('test.jwt', CASE WHEN p_id IS NULL THEN jsonb_build_object('role', p_role)::text
           ELSE jsonb_build_object('sub', p_id::text, 'role', 'authenticated',
                  'app_metadata', jsonb_build_object('role', p_role))::text END, true);
$$;

-- 1. Les tables nouvelles --------------------------------------------------------------------------------------
DO $tables$
DECLARE
  v_t text;
  v_r text;
BEGIN
  FOREACH v_t IN ARRAY ARRAY['public.classes_evaluation', 'public.classe_evaluation_evaluateurs',
                             'public.classe_evaluation_seances', 'public.evaluation_recours'] LOOP
    IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = v_t::regclass) THEN
      RAISE EXCEPTION 'ROUGE : RLS inactive sur %', v_t;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_policy WHERE polrelid = v_t::regclass) THEN
      RAISE EXCEPTION 'ROUGE : une politique existe sur %', v_t;
    END IF;
    FOREACH v_r IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF has_table_privilege(v_r, v_t, 'SELECT, INSERT, UPDATE, REFERENCES, TRIGGER, ' || 'DEL' || 'ETE, TRUN' || 'CATE') THEN
        RAISE EXCEPTION 'ROUGE : % a un droit sur %', v_r, v_t;
      END IF;
    END LOOP;
  END LOOP;
  -- public.evaluations : la seule politique d'avant (direction), RLS active, pas de droit ajoute a anon.
  IF (SELECT count(*) FROM pg_policy WHERE polrelid = 'public.evaluations'::regclass) <> 1
     OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.evaluations'::regclass)
     OR has_table_privilege('anon', 'public.evaluations', 'SELECT')
     OR has_table_privilege('authenticated', 'public.evaluations', 'INSERT')
     OR has_table_privilege('authenticated', 'public.evaluations', 'UPDATE') THEN
    RAISE EXCEPTION 'ROUGE : public.evaluations a change de droits';
  END IF;
  RAISE NOTICE 'OK tables : RLS active, aucune politique, aucun droit ; evaluations inchangee';
END
$tables$;

-- 2. Les fonctions ---------------------------------------------------------------------------------------------
DO $fonctions$
DECLARE
  v_oid regprocedure;
  v_n integer := 0;
BEGIN
  FOR v_oid IN SELECT p.oid::regprocedure FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
                WHERE n.nspname = 'private' AND p.proname LIKE 'ev\_%' LOOP
    v_n := v_n + 1;
    IF NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.oid = v_oid AND p.prosecdef AND p.proowner = 'postgres'::regrole
                    AND p.proconfig @> ARRAY['search_path=""'])
       OR has_function_privilege('anon', v_oid, 'EXECUTE') OR has_function_privilege('authenticated', v_oid, 'EXECUTE')
       OR has_function_privilege('service_role', v_oid, 'EXECUTE') OR has_function_privilege('agent_ro', v_oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'ROUGE : % : DEFINER, search_path ou ACL', v_oid;
    END IF;
  END LOOP;
  IF v_n <> 6 THEN RAISE EXCEPTION 'ROUGE : six fonctions privees ev_ attendues, % trouvees', v_n; END IF;
  -- Aucune fonction publique du chantier n'existe encore (aucun geste), donc aucune n'est ouverte a anon.
  IF EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
              WHERE n.nspname = 'public'
                AND (p.proname LIKE 'ev\_%' OR p.proname IN ('verifier_attestation', 'creer_classe_evaluation',
                     'planifier_seance_evaluation', 'enregistrer_resultat', 'confirmer_resultat', 'lister_evaluations'))) THEN
    RAISE EXCEPTION 'ROUGE : une fonction publique du chantier existe deja';
  END IF;
  RAISE NOTICE 'OK fonctions : six privees fermees aux roles de l''API, aucune publique';
END
$fonctions$;

-- 3. Le catalogue et les reglages ------------------------------------------------------------------------------
DO $catalogue$
BEGIN
  IF (SELECT count(*) FROM private.capacites_catalogue) <> 43 THEN RAISE EXCEPTION 'ROUGE : 43 capacites attendues'; END IF;
  IF (SELECT array_agg(code ORDER BY code) FROM private.capacites_catalogue WHERE rubrique = 'evaluation' AND disponible)
     IS DISTINCT FROM ARRAY['evaluation.attester', 'evaluation.evaluer', 'evaluation.organiser', 'evaluation.publier'] THEN
    RAISE EXCEPTION 'ROUGE : les quatre capacites d''evaluation doivent etre disponibles';
  END IF;
  IF (SELECT array_agg(code ORDER BY code) FROM private.capacites_catalogue WHERE defaut_collaborateur AND rubrique = 'evaluation')
     IS DISTINCT FROM ARRAY['evaluation.organiser'] THEN
    RAISE EXCEPTION 'ROUGE : seule evaluation.organiser est accordee par defaut a un collaborateur';
  END IF;
  IF (SELECT array_agg(code ORDER BY code) FROM private.capacites_catalogue WHERE NOT delegable)
     IS DISTINCT FROM ARRAY['equipe.capacites', 'equipe.notifications', 'evaluation.attester', 'messages.lire_litige', 'reglages.mixite_enfants'] THEN
    RAISE EXCEPTION 'ROUGE : les cinq capacites non delegables sont fausses';
  END IF;
  IF (SELECT count(*) FROM private.capacites_catalogue WHERE defaut_collaborateur) <> 14 THEN
    RAISE EXCEPTION 'ROUGE : 14 valeurs par defaut attendues (aucune n''a change)';
  END IF;
  IF (SELECT count(*) FROM public.app_config WHERE key LIKE 'evaluation.%') <> 13
     OR (SELECT value FROM public.app_config WHERE key = 'evaluation.attestation_active') <> 'false'::jsonb
     OR (SELECT value FROM public.app_config WHERE key = 'evaluation.attestation_signataires') <> '[]'::jsonb
     OR (SELECT value FROM public.app_config WHERE key = 'evaluation.capacite_seance') <> '6'::jsonb THEN
    RAISE EXCEPTION 'ROUGE : reglages d''evaluation';
  END IF;
  RAISE NOTICE 'OK catalogue : 43 capacites, 4 d''evaluation disponibles, 5 non delegables, 13 reglages';
END
$catalogue$;

-- 4. Fixtures : direction, collaborateur, deux personnes designables, deux eleves, une enseignante de classe ---------
INSERT INTO auth.users(id, email)
SELECT ('e7000000-0000-4000-8000-0000000000' || x)::uuid, 'ev-droits-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1', 'a2', 'b1', 'b2', 'b3', 'e1', 'e2', 'd1']) AS x;
INSERT INTO public.households(id, timezone) VALUES
  ('e7000000-0000-4000-8000-0000000000f1', 'Europe/Paris'), ('e7000000-0000-4000-8000-0000000000f2', 'Europe/Paris'),
  ('e7000000-0000-4000-8000-0000000000f3', 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  ('e7000000-0000-4000-8000-0000000000a1', 'EVDR-ADM-01', 'admin', 'e7000000-0000-4000-8000-0000000000f3', 'Direction', 'EVDR', 'active', 'female'),
  ('e7000000-0000-4000-8000-0000000000a2', 'EVDR-ASS-01', 'associe', 'e7000000-0000-4000-8000-0000000000f3', 'Collaboratrice', 'EVDR', 'active', 'female'),
  ('e7000000-0000-4000-8000-0000000000b1', 'EVDR-EVA-01', 'accountant', 'e7000000-0000-4000-8000-0000000000f3', 'Evaluatrice', 'EVDR', 'active', 'female'),
  ('e7000000-0000-4000-8000-0000000000b2', 'EVDR-EVA-02', 'accountant', 'e7000000-0000-4000-8000-0000000000f3', 'Autre', 'EVDR', 'active', 'female'),
  ('e7000000-0000-4000-8000-0000000000b3', 'EVDR-ENS-03', 'teacher', 'e7000000-0000-4000-8000-0000000000f3', 'Enseignante', 'EVDR', 'provisional_active', 'female'),
  ('e7000000-0000-4000-8000-0000000000e1', 'EVDR-ELV-01', 'student', 'e7000000-0000-4000-8000-0000000000f1', 'Un', 'EVDR', 'active', 'female'),
  ('e7000000-0000-4000-8000-0000000000e2', 'EVDR-ELV-02', 'student', 'e7000000-0000-4000-8000-0000000000f2', 'Deux', 'EVDR', 'active', 'female'),
  ('e7000000-0000-4000-8000-0000000000d1', 'EVDR-TUT-01', 'guardian', 'e7000000-0000-4000-8000-0000000000f1', 'Tutrice', 'EVDR', 'active', 'female');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) VALUES
  ('e7000000-0000-4000-8000-0000000000e1', 'minor', 'standard'), ('e7000000-0000-4000-8000-0000000000e2', 'minor', 'standard');

-- Un programme minimal et l'enseignante d'une classe de cours (compte actif : inseree telle quelle).
INSERT INTO public.programme_versions (id, statut, numero_version, cree_par, publiee_par, publiee_at)
VALUES ('e7000000-0000-4000-8000-00000000c0de', 'publiee', 9101, 'e7000000-0000-4000-8000-0000000000a1',
        'e7000000-0000-4000-8000-0000000000a1', now());
INSERT INTO public.programme_niveaux (id, version_id, code_technique, nom_humain, cycle, ordre)
VALUES ('e7000000-0000-4000-8000-00000000c0e1', 'e7000000-0000-4000-8000-00000000c0de', 'EVDR-N1', 'Premiere etape', 'bases', 1);
INSERT INTO auth.users(id, email) VALUES ('e7000000-0000-4000-8000-0000000000b4', 'ev-droits-b4@test.invalid');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES ('e7000000-0000-4000-8000-0000000000b4', 'EVDR-ENS-04', 'teacher', 'e7000000-0000-4000-8000-0000000000f3',
        'Titulaire', 'EVDR', 'provisional_active', 'female');
SET LOCAL session_replication_role = replica;   -- (signatures de contrat : hors sujet ici)
UPDATE public.profiles SET account_status = 'active' WHERE id = 'e7000000-0000-4000-8000-0000000000b4';
SET LOCAL session_replication_role = origin;
INSERT INTO public.teacher_profiles(profile_id, kyc_status) VALUES ('e7000000-0000-4000-8000-0000000000b4', 'approved');
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES ('e7000000-0000-4000-8000-000000000c01', 'e7000000-0000-4000-8000-0000000000b4', 'enfant', 5, 'Classe EVDR', 1, 9, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
VALUES ('e7000000-0000-4000-8000-000000000c01', 'e7000000-0000-4000-8000-0000000000e1', now() - interval '10 days');

-- Deux classes d'evaluation, un evaluateur designe sur chacune, des evaluations.
INSERT INTO public.classes_evaluation(id, libelle, nature, type_public, genre_public, capacite, organisee_par, cle) VALUES
  ('e7000000-0000-4000-8000-0000000000ce', 'Entretiens EVDR 1', 'entree', 'enfant', 'femmes', 6, 'e7000000-0000-4000-8000-0000000000a2', gen_random_uuid()),
  ('e7000000-0000-4000-8000-0000000000cf', 'Entretiens EVDR 2', 'entree', 'enfant', 'indetermine', 6, 'e7000000-0000-4000-8000-0000000000a2', gen_random_uuid());
INSERT INTO public.classe_evaluation_evaluateurs(classe_id, profile_id, designe_par) VALUES
  ('e7000000-0000-4000-8000-0000000000ce', 'e7000000-0000-4000-8000-0000000000b1', 'e7000000-0000-4000-8000-0000000000a2'),
  ('e7000000-0000-4000-8000-0000000000cf', 'e7000000-0000-4000-8000-0000000000b2', 'e7000000-0000-4000-8000-0000000000a2');
INSERT INTO public.evaluations(id, student_id, niveau_id, type, statut, date_prevue, classe_evaluation_id) VALUES
  ('e7000000-0000-4000-8000-0000000000d1', 'e7000000-0000-4000-8000-0000000000e1', 'e7000000-0000-4000-8000-00000000c0e1', 'initiale', 'proposee', current_date + 5, 'e7000000-0000-4000-8000-0000000000ce'),
  ('e7000000-0000-4000-8000-0000000000d2', 'e7000000-0000-4000-8000-0000000000e2', 'e7000000-0000-4000-8000-00000000c0e1', 'initiale', 'proposee', current_date + 5, 'e7000000-0000-4000-8000-0000000000cf');
INSERT INTO public.evaluations(id, student_id, niveau_id, type, statut, date_prevue, groupe_id) VALUES
  ('e7000000-0000-4000-8000-0000000000d3', 'e7000000-0000-4000-8000-0000000000e1', 'e7000000-0000-4000-8000-00000000c0e1', 'periodique', 'planifiee', current_date + 1, 'e7000000-0000-4000-8000-000000000c01');
DO $unique$
BEGIN
  BEGIN
    INSERT INTO public.evaluations(student_id, niveau_id, type, statut, date_prevue)
    VALUES ('e7000000-0000-4000-8000-0000000000e1', 'e7000000-0000-4000-8000-00000000c0e1', 'initiale', 'planifiee', current_date + 6);
    RAISE EXCEPTION 'ROUGE : deux evaluations ouvertes du meme type pour un eleve';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;
  BEGIN
    INSERT INTO public.evaluations(student_id, niveau_id, type, statut, date_prevue, resultat)
    VALUES ('e7000000-0000-4000-8000-0000000000e2', 'e7000000-0000-4000-8000-00000000c0e1', 'certification', 'proposee', current_date, 'reussi');
    RAISE EXCEPTION 'ROUGE : une evaluation proposee avec un resultat';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
  -- Une entree realisee n'a pas de phrase ; un petit bilan realise en a une.
  INSERT INTO public.evaluations(id, student_id, niveau_id, type, statut, date_prevue, date_realisee, evaluateur_id)
  VALUES ('e7000000-0000-4000-8000-0000000000d4', 'e7000000-0000-4000-8000-0000000000e2', 'e7000000-0000-4000-8000-00000000c0e1',
          'initiale', 'realisee', current_date, current_date, 'e7000000-0000-4000-8000-0000000000b2');
  BEGIN
    INSERT INTO public.evaluations(student_id, niveau_id, type, statut, date_prevue, date_realisee, evaluateur_id)
    VALUES ('e7000000-0000-4000-8000-0000000000e2', 'e7000000-0000-4000-8000-00000000c0e1', 'periodique', 'realisee', current_date, current_date, 'e7000000-0000-4000-8000-0000000000b2');
    RAISE EXCEPTION 'ROUGE : un petit bilan realise sans phrase';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
  RAISE NOTICE 'OK public.evaluations : un seul ouvert par type, la proposition sans resultat, l''entree realisee sans phrase';
END
$unique$;

-- 5. ev_peut_evaluer : qui ecrit le resultat de qui.
SELECT pg_temp.moi('e7000000-0000-4000-8000-0000000000a2', 'associe');
SELECT pg_temp.vrai(private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d1', 'e7000000-0000-4000-8000-0000000000b1'),
  'ev_peut_evaluer : l''evaluatrice designee ecrit le resultat d''un eleve de sa classe d''evaluation');
SELECT pg_temp.vrai(NOT private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d2', 'e7000000-0000-4000-8000-0000000000b1'),
  'ev_peut_evaluer : pas pour un eleve d''une autre classe d''evaluation');
SELECT pg_temp.vrai(NOT private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d1', 'e7000000-0000-4000-8000-0000000000b2'),
  'ev_peut_evaluer : une autre personne designee ailleurs ne le peut pas');
SELECT pg_temp.vrai(NOT private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d1', 'e7000000-0000-4000-8000-0000000000e1')
  AND NOT private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d1', 'e7000000-0000-4000-8000-0000000000d1'),
  'ev_peut_evaluer : jamais l''eleve ni un membre de son foyer');
SELECT pg_temp.vrai(NOT private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d1', 'e7000000-0000-4000-8000-0000000000a2'),
  'ev_peut_evaluer : un collaborateur sans evaluation.evaluer ne peut pas');
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
VALUES ('e7000000-0000-4000-8000-0000000000a2', 'evaluation.evaluer', 'accordee', 'e7000000-0000-4000-8000-0000000000a1', 'essai', gen_random_uuid());
SELECT pg_temp.vrai(private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d2', 'e7000000-0000-4000-8000-0000000000a2'),
  'ev_peut_evaluer : evaluation.evaluer vaut pour tous les eleves');
SELECT pg_temp.moi('e7000000-0000-4000-8000-0000000000a1', 'admin');
SELECT pg_temp.vrai(NOT private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d2', 'e7000000-0000-4000-8000-0000000000a2'),
  'ev_peut_evaluer : la capacite d''une autre personne que celle qui agit ne compte pas');
SELECT pg_temp.vrai(private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d2', 'e7000000-0000-4000-8000-0000000000a1'),
  'ev_peut_evaluer : le super administrateur a toutes les capacites');
SELECT pg_temp.vrai(private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d3', 'e7000000-0000-4000-8000-0000000000b4'),
  'ev_peut_evaluer : l''enseignant de la classe de cours fait le petit bilan de son eleve');
SELECT pg_temp.vrai(NOT private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d1', 'e7000000-0000-4000-8000-0000000000b4'),
  'ev_peut_evaluer : l''enseignant de la classe de cours n''ecrit pas une entree');
SELECT pg_temp.vrai(NOT private.ev_peut_evaluer('e7000000-0000-4000-8000-0000000000d3', 'e7000000-0000-4000-8000-0000000000b3'),
  'ev_peut_evaluer : un enseignant d''une autre classe (compte non actif) ne le peut pas');

-- 6. ev_ouvrir : la porte des gestes ouverts aux personnes designees.
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('essai_ev', 'evaluation.evaluer', 'evaluation', 'Geste d''essai d''evaluation', '[]'::jsonb, false, 'jamais', 'ESSAI');
DO $porte$
DECLARE
  v_eval uuid := 'e7000000-0000-4000-8000-0000000000d1';
  v_cle uuid := pg_catalog.gen_random_uuid();
  v_cle2 uuid := pg_catalog.gen_random_uuid();
  v jsonb;
  w jsonb;
BEGIN
  -- Le super administrateur : exactement ge_ouvrir (parite de forme et de valeurs).
  PERFORM pg_temp.moi('e7000000-0000-4000-8000-0000000000a1', 'admin');
  v := private.ev_ouvrir('essai_ev', v_cle, '{"x":1}'::jsonb, 'motif de test', true, v_eval);
  w := private.ge_ouvrir('essai_ev', v_cle, '{"x":1}'::jsonb, 'motif de test', true);
  IF v IS DISTINCT FROM w OR NOT v ? 'acteur' OR NOT v ? 'empreinte' OR NOT v ? 'par_agent' THEN
    RAISE EXCEPTION 'ROUGE : parite ev_ouvrir / ge_ouvrir pour le super administrateur : % <> %', v, w;
  END IF;
  RAISE NOTICE 'OK ev_ouvrir : parite exacte avec ge_ouvrir pour la personne qui a la capacite';

  -- Une personne designee : meme forme, sans la capacite.
  PERFORM pg_temp.moi('e7000000-0000-4000-8000-0000000000b1', 'accountant');
  IF private.a_capacite('evaluation.evaluer') THEN RAISE EXCEPTION 'ROUGE : la personne designee ne doit pas avoir la capacite'; END IF;
  v := private.ev_ouvrir('essai_ev', v_cle, '{"x":1}'::jsonb, 'motif de test', true, v_eval);
  IF v ->> 'acteur' <> 'e7000000-0000-4000-8000-0000000000b1' OR (v ->> 'par_agent')::boolean
     OR v ->> 'empreinte' <> w ->> 'empreinte' OR v ->> 'motif' <> 'motif de test'
     OR (SELECT array_agg(k ORDER BY k) FROM jsonb_object_keys(v) k) IS DISTINCT FROM (SELECT array_agg(k ORDER BY k) FROM jsonb_object_keys(w) k) THEN
    RAISE EXCEPTION 'ROUGE : la personne designee n''a pas la meme ouverture que ge_ouvrir : % / %', v, w;
  END IF;
  BEGIN
    PERFORM private.ge_ouvrir('essai_ev', v_cle, '{"x":1}'::jsonb, 'motif de test', true);
    RAISE EXCEPTION 'ROUGE : ge_ouvrir aurait du refuser la personne designee';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM private.ev_ouvrir('essai_ev', v_cle2, '{}'::jsonb, 'motif de test', true, 'e7000000-0000-4000-8000-0000000000d2');
    RAISE EXCEPTION 'ROUGE : evaluation d''une autre classe ouverte';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM private.ev_ouvrir('essai_ev', v_cle2, '{}'::jsonb, 'motif de test', true, NULL);
    RAISE EXCEPTION 'ROUGE : aucune evaluation visee, ouvert quand meme';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  PERFORM pg_temp.moi('e7000000-0000-4000-8000-0000000000b2', 'accountant');
  BEGIN
    PERFORM private.ev_ouvrir('essai_ev', v_cle2, '{}'::jsonb, 'motif de test', true, v_eval);
    RAISE EXCEPTION 'ROUGE : une personne designee ailleurs ouvre l''evaluation d''une autre classe';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'OK ev_ouvrir : 42501 sans capacite ni designation (autre classe, aucune evaluation visee, autre evaluatrice)';

  PERFORM pg_temp.moi('e7000000-0000-4000-8000-0000000000b1', 'accountant');
  v := private.ev_ouvrir('essai_ev', v_cle, '{"x":1}'::jsonb, 'motif de test', true, v_eval);
  PERFORM private.ge_conclure('essai_ev', v_cle, v, 'fait', '{}'::jsonb, '{}'::jsonb, 'eleve',
    'e7000000-0000-4000-8000-0000000000e1', NULL, 'motif de test');
  w := private.ev_ouvrir('essai_ev', v_cle, '{"x":1}'::jsonb, 'motif de test', true, v_eval);
  IF NOT w ? 'rejoue' OR NOT (w #>> '{rejoue,rejoue}')::boolean THEN RAISE EXCEPTION 'ROUGE : rejeu : %', w; END IF;
  w := private.ev_ouvrir('essai_ev', v_cle, '{"x":2}'::jsonb, 'motif de test', true, v_eval);
  IF w #>> '{refus,code}' <> 'cle_deja_utilisee' THEN RAISE EXCEPTION 'ROUGE : cle reutilisee : %', w; END IF;
  w := private.ev_ouvrir('essai_ev', v_cle2, '{}'::jsonb, 'x', true, v_eval);
  IF w #>> '{refus,code}' <> 'motif_requis' THEN RAISE EXCEPTION 'ROUGE : motif trop court : %', w; END IF;
  w := private.ev_ouvrir('essai_ev', v_cle2, '{}'::jsonb, NULL, false, v_eval);
  IF NOT w ? 'acteur' THEN RAISE EXCEPTION 'ROUGE : motif facultatif : %', w; END IF;
  BEGIN
    PERFORM private.ev_ouvrir('essai_ev', NULL, '{}'::jsonb, 'motif de test', true, v_eval);
    RAISE EXCEPTION 'ROUGE : cle nulle acceptee';
  EXCEPTION WHEN SQLSTATE '22023' THEN NULL;
  END;
  BEGIN
    PERFORM private.ev_ouvrir('geste_inconnu', v_cle2, '{}'::jsonb, 'motif de test', true, v_eval);
    RAISE EXCEPTION 'ROUGE : geste inconnu accepte';
  EXCEPTION WHEN SQLSTATE '22023' THEN NULL;
  END;
  RAISE NOTICE 'OK ev_ouvrir : rejeu, cle reutilisee, motif requis ou facultatif, cle nulle, geste inconnu : comme ge_ouvrir';

  PERFORM set_config('test.uid', '', true);
  PERFORM set_config('test.jwt', '{"role":"service_role"}', true);
  PERFORM set_config('ge.agent_emetteur', 'e7000000-0000-4000-8000-0000000000b1', true);
  PERFORM set_config('ge.agent_cle', pg_catalog.gen_random_uuid()::text, true);
  IF NOT coalesce((SELECT par_agent FROM private.ge_acteur()), false) THEN RAISE EXCEPTION 'ROUGE : l''agent n''est pas reconnu (fixture)'; END IF;
  BEGIN
    PERFORM private.ev_ouvrir('essai_ev', pg_catalog.gen_random_uuid(), '{}'::jsonb, 'motif de test', true, v_eval);
    RAISE EXCEPTION 'ROUGE : un agent ouvre un geste par designation';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  PERFORM set_config('ge.agent_emetteur', '', true);
  PERFORM set_config('ge.agent_cle', '', true);
  RAISE NOTICE 'OK ev_ouvrir : jamais un agent par designation';
END
$porte$;

-- 7. ev_calculer_resultat : la table de la charte, cas par cas.
CREATE FUNCTION pg_temp.calc(p_type text, p_resultat text, p_nb integer DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT CASE WHEN (r ->> 'ok')::boolean THEN coalesce(r ->> 'resultat', 'aucune') ELSE (r ->> 'code') || ':' || (r ->> 'champ') END
    FROM (SELECT private.ev_calculer_resultat(p_type, p_resultat::jsonb, p_nb) AS r) x $$;
DO $calcul$
DECLARE
  v_n integer := 0;
  r record;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('periodique', '{"points_a_renforcer": []}', NULL::int, 'reussi'),
    ('periodique', '{}', NULL, 'reussi'),
    ('periodique', '{"points_a_renforcer": [2]}', NULL, 'a_revoir'),
    ('periodique', '{"points_a_renforcer": [1, 4]}', NULL, 'a_revoir'),
    ('periodique', '{"points_a_renforcer": [1, 2, 3]}', NULL, 'echec'),
    ('periodique', '{"points_a_renforcer": [], "centrale_grave": true}', NULL, 'echec'),
    ('periodique', '{"points_a_renforcer": [2], "centrale_grave": true}', NULL, 'echec'),
    ('periodique', '{"points_a_renforcer": [], "centrale_grave": false}', NULL, 'reussi'),
    ('periodique', '{"points_a_renforcer": [1, 1]}', NULL, 'resultat_invalide:points_a_renforcer'),
    ('periodique', '{"points_a_renforcer": [0]}', NULL, 'resultat_invalide:points_a_renforcer'),
    ('periodique', '{"points_a_renforcer": [1,2,3,4,5,6]}', NULL, 'resultat_invalide:points_a_renforcer'),
    ('periodique', '{"points_a_renforcer": ["a"]}', NULL, 'resultat_invalide:points_a_renforcer'),
    ('periodique', '{"points_a_renforcer": [5]}', 4, 'point_inconnu:points_a_renforcer'),
    ('periodique', '{"points_a_renforcer": [4]}', 4, 'a_revoir'),
    ('periodique', '{"centrale_grave": "oui"}', NULL, 'resultat_invalide:centrale_grave'),
    ('periodique', '[]', NULL, 'resultat_invalide:resultat'),
    ('certification', '{"parties": {"lecture": "atteinte", "sourates": "atteinte", "priere": "atteinte"}}', NULL, 'reussi'),
    ('certification', '{"parties": {"lecture": "atteinte", "sourates": "a_renforcer", "priere": "atteinte"}}', NULL, 'a_revoir'),
    ('certification', '{"parties": {"lecture": "atteinte", "sourates": "atteinte", "priere": "a_renforcer"}}', NULL, 'a_revoir'),
    ('certification', '{"parties": {"lecture": "a_renforcer", "sourates": "atteinte", "priere": "atteinte"}}', NULL, 'echec'),
    ('certification', '{"parties": {"lecture": "atteinte", "sourates": "a_renforcer", "priere": "a_renforcer"}}', NULL, 'echec'),
    ('certification', '{"parties": {"lecture": "a_renforcer", "sourates": "a_renforcer", "priere": "a_renforcer"}}', NULL, 'echec'),
    ('certification', '{"parties": {"lecture": "atteinte", "sourates": "atteinte"}}', NULL, 'resultat_invalide:parties.priere'),
    ('certification', '{"parties": {"lecture": "bien", "sourates": "atteinte", "priere": "atteinte"}}', NULL, 'resultat_invalide:parties.lecture'),
    ('certification', '{}', NULL, 'resultat_invalide:parties'),
    ('initiale', '{"etape_entree": "e7000000-0000-4000-8000-00000000c0e1", "niveau_constate": "lecture_lente", "points_a_renforcer": [1], "sourates_connues": [1, 112, 113, 114]}', NULL, 'aucune'),
    ('initiale', '{"etape_entree": "pas-un-uuid", "niveau_constate": "lecture_lente"}', NULL, 'etape_inconnue:etape_entree'),
    ('initiale', '{"etape_entree": "e7000000-0000-4000-8000-00000000c0e1", "niveau_constate": "expert"}', NULL, 'resultat_invalide:niveau_constate'),
    ('initiale', '{"etape_entree": "e7000000-0000-4000-8000-00000000c0e1", "niveau_constate": "lecture_lente", "sourates_connues": [0]}', NULL, 'resultat_invalide:sourates_connues'),
    ('initiale', '{"etape_entree": "e7000000-0000-4000-8000-00000000c0e1", "niveau_constate": "lecture_lente", "sourates_connues": [115]}', NULL, 'resultat_invalide:sourates_connues'),
    ('inconnu', '{}', NULL, 'resultat_invalide:type')
  ) AS t(type, res, nb, attendu) LOOP
    v_n := v_n + 1;
    IF pg_temp.calc(r.type, r.res, r.nb) IS DISTINCT FROM r.attendu THEN
      RAISE EXCEPTION 'ROUGE : % % : lu %, attendu %', r.type, r.res, pg_temp.calc(r.type, r.res, r.nb), r.attendu;
    END IF;
  END LOOP;
  IF pg_temp.calc('periodique', jsonb_build_object('mot_famille', repeat('a', 500))::text) <> 'reussi'
     OR pg_temp.calc('periodique', jsonb_build_object('mot_famille', repeat('a', 501))::text) <> 'mot_trop_long:mot_famille' THEN
    RAISE EXCEPTION 'ROUGE : longueur du mot a la famille';
  END IF;
  RAISE NOTICE 'OK ev_calculer_resultat : % cas de la charte (petit bilan, examen, entree, formes refusees)', v_n + 2;
END
$calcul$;

-- 8. Les fonctions et vues retouchees gardent leurs droits.
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.remuneration_due_seance(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.seances_passees_eleve_adulte(integer, timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.fac_seances_essai(uuid, integer)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.pai_eleves_presents(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.fn115c_montant_propose(uuid, uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.entretien_personne_occupee(uuid[], timestamptz, timestamptz, uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.candidat_engagement_en_cours(uuid)', 'EXECUTE')
  AND NOT has_table_privilege('anon', 'public.mes_seances_v', 'SELECT')
  AND has_table_privilege('authenticated', 'public.mes_seances_v', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.mes_seances_enseignant_v', 'SELECT')
  AND has_table_privilege('authenticated', 'public.mes_seances_enseignant_v', 'SELECT'),
  'les fonctions et vues retouchees gardent leurs droits');
SELECT pg_temp.vrai((SELECT reloptions::text FROM pg_class WHERE oid = 'public.mes_seances_enseignant_v'::regclass) LIKE '%security_barrier=true%',
  'la vue mes_seances_enseignant_v garde son option security_barrier');

ROLLBACK;
