-- GE COMPTES (V1-S-COMPTES, 29/11/2026) : scenarios des corrections de comptes K1 a K5.
--   0. Droits : les huit fonctions publiques ne sont executables que par authenticated, les aides privees par personne.
--   1. Garde : un tuteur, un enseignant, un collaborateur sans la capacite sont refuses (42501) ; une cle nulle
--      leve 22023 ; un motif absent est un refus nomme ; un collaborateur qui a recu la capacite agit ; un
--      collaborateur dont elle est retiree est refuse.
--   2. K2 (retirer le profil d'eleve) sur une tutrice qui apparait aussi comme eleve : profil retire (date), classe
--      quittee, pause annulee, facture a venir annulee SANS suppression, facture du mois courant et facture deja
--      financee intactes, depart ecrit, ligne de la demande marquee, matricule et demande inchanges, enfants
--      intacts, plus aucune facture emise, fils de messagerie fermes, journal, audit, notification, avant/apres.
--      Rejeu (meme cle), meme cle et autres parametres, nouvelle cle (deja_fait), autre personne (deja_decide).
--   3. Refus de K2 : pas_eleve, pas_adulte, introuvable, role, seance_en_cours.
--   4. K1 (adulte inscrit comme eleve vers tuteur) : role, foyer, titulaire, jeton (l'ancien est rejete, le nouveau
--      porte le nouveau role), foyer cree, autre_titulaire, deja_fait / deja_decide.
--   5. retablir_profil_eleve : profil rouvert, depart de correction annule.
--   6. K3 (identite) : nom, genre, annee, lignes de la demande, compte d'identite de l'enfant, classe_incompatible,
--      rien_a_changer, parametres invalides, titulaire au prenom d'un enfant.
--   7. K4 a (ajouter un enfant) : profil, matricule, compte d'identite, notification aux tuteurs seulement ; refus.
--   8. K4 b (rattacher) : foyer, jeton de l'enfant, factures a venir annulees, notifications des deux foyers ; refus.
--   9. K5 (mineur ou adulte) : adulte vers mineur seulement (le sens inverse est refuse en vague 1 : majorite_vague_2),
--      refus tuteur/titulaire/classe, la direction est prevenue.
--  10. apercu_correction : meme verdict que le geste, rien d'ecrit.
--  11. Rien n'est supprime : les comptes de lignes des tables touchees ne baissent jamais.
-- Rejoue sur une base neuve, apres stub_auth.sql, toutes les migrations (socle compris) et le lot.
-- Tout est annule a la fin. Un echec leve 'GE-COMPTES ROUGE : ...'. Donnees de test seulement.
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'GE-COMPTES ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'GE-COMPTES OK : %', p_label;
END $$;

-- Se connecter : sub, role et version d'autorisation du jeton (ou celle du profil par defaut).
CREATE FUNCTION pg_temp.moi(p_uid uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_j text := jsonb_build_object('app_metadata', jsonb_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
  PERFORM set_config('test.uid', p_uid::text, true);
  PERFORM set_config('request.jwt.claims', v_j, true);
  PERFORM set_config('test.jwt', v_j, true);
END $$;

-- Une erreur SQLSTATE attendue.
CREATE FUNCTION pg_temp.refus_sql(p_sql text, p_etat text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'GE-COMPTES ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF SQLSTATE <> p_etat THEN
      RAISE EXCEPTION 'GE-COMPTES ROUGE : % (% au lieu de %)', p_label, SQLSTATE, p_etat;
    END IF;
  END;
  RAISE NOTICE 'GE-COMPTES OK : %', p_label;
END $$;

-- Le nombre de lignes journalisees (fait) pour un geste.
CREATE FUNCTION pg_temp.n_journal(p_geste text) RETURNS bigint
LANGUAGE sql AS $$ SELECT count(*) FROM private.ge_journal j WHERE j.geste = p_geste AND j.issue = 'fait' $$;

-- ---------------------------------------------------------------------------
-- Fixtures
-- ---------------------------------------------------------------------------
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS created_at timestamptz;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS updated_at timestamptz;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS instance_id uuid;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS aud varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS role varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS encrypted_password varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS raw_user_meta_data jsonb;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS confirmation_token varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS recovery_token varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change_token_new varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_sso_user boolean NOT NULL DEFAULT false;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_anonymous boolean NOT NULL DEFAULT false;
CREATE TABLE IF NOT EXISTS auth.identities (
  provider_id text NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id),
  identity_data jsonb NOT NULL,
  provider text NOT NULL,
  last_sign_in_at timestamptz,
  created_at timestamptz,
  updated_at timestamptz,
  email text GENERATED ALWAYS AS (lower(identity_data ->> 'email')) STORED,
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY
);

-- Identifiants : ce000000-0000-4000-8000-0000000000NN (profils), ce0000ff-... (foyers), ce0000c1-... (classes).
INSERT INTO auth.users (id, email, created_at) SELECT
  ('ce000000-0000-4000-8000-0000000000' || lpad(n::text, 2, '0'))::uuid, 'ge-comptes-' || n || '@example.test', now()
  FROM unnest(ARRAY[1, 2, 3, 4, 5, 6, 11, 12, 13, 21, 22, 31, 41, 42, 43, 51, 52, 61, 62]) AS n;
UPDATE auth.users SET raw_app_meta_data = jsonb_build_object('child_of', 'ce000000-0000-4000-8000-000000000011', 'gender', 'female')
 WHERE id = 'ce000000-0000-4000-8000-000000000012';
UPDATE auth.users SET raw_app_meta_data = jsonb_build_object('child_of', 'ce000000-0000-4000-8000-000000000011', 'gender', 'male')
 WHERE id = 'ce000000-0000-4000-8000-000000000013';
UPDATE auth.users SET raw_app_meta_data = jsonb_build_object('child_of', 'ce000000-0000-4000-8000-000000000031', 'gender', 'male')
 WHERE id = 'ce000000-0000-4000-8000-000000000051';
UPDATE auth.users SET raw_app_meta_data = jsonb_build_object('child_of', 'ce000000-0000-4000-8000-000000000021', 'gender', 'female')
 WHERE id = 'ce000000-0000-4000-8000-000000000052';

INSERT INTO public.households (id, timezone, usage_inscription) VALUES
  ('ce0000ff-0000-4000-8000-000000000001', 'Europe/Paris', 'famille'),   -- famille de GU1 (mere, enfants KA et KB)
  ('ce0000ff-0000-4000-8000-000000000002', 'Europe/Paris', 'famille'),   -- famille de GU2 (accueil)
  ('ce0000ff-0000-4000-8000-000000000003', 'Europe/Paris', 'famille'),   -- famille de GU3 (enfant KC mal place)
  ('ce0000ff-0000-4000-8000-000000000004', 'Europe/Paris', 'moi'),       -- foyer sans titulaire (SX)
  ('ce0000ff-0000-4000-8000-000000000005', 'Europe/Paris', 'famille'),   -- foyer de Rachid (tuteur seul)
  ('ce0000ff-0000-4000-8000-000000000006', 'Europe/Paris', 'moi');       -- foyer sans titulaire (SY)

INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  ('ce000000-0000-4000-8000-000000000001', 'GECA00000001', 'admin', NULL, 'Direction', 'Un', 'active', 'male'),
  ('ce000000-0000-4000-8000-000000000002', 'GECA00000002', 'admin', NULL, 'Direction', 'Deux', 'active', 'female'),
  ('ce000000-0000-4000-8000-000000000003', 'GECA00000003', 'associe', NULL, 'Collab', 'Sans', 'active', 'male'),
  ('ce000000-0000-4000-8000-000000000004', 'GECA00000004', 'associe', NULL, 'Collab', 'Avec', 'active', 'female'),
  ('ce000000-0000-4000-8000-000000000005', 'GECA00000005', 'teacher', NULL, 'Prof', 'Test', 'pending_kyc', 'male'),
  ('ce000000-0000-4000-8000-000000000006', 'GECA00000006', 'teacher', NULL, 'Prof', 'Deux', 'pending_kyc', 'female'),
  -- GU1 : la mere, qui s'est aussi declaree eleve adulte ; deux enfants
  ('ce000000-0000-4000-8000-000000000011', 'GECA00000011', 'guardian', 'ce0000ff-0000-4000-8000-000000000001', 'Mariama', 'Test', 'active', 'female'),
  ('ce000000-0000-4000-8000-000000000012', 'GECA00000012', 'student', 'ce0000ff-0000-4000-8000-000000000001', 'Amina', 'Test', 'active', 'female'),
  ('ce000000-0000-4000-8000-000000000013', 'GECA00000013', 'student', 'ce0000ff-0000-4000-8000-000000000001', 'Yusuf', 'Test', 'active', 'male'),
  -- GU2 : famille d'accueil ; GU3 : tuteur sans profil d'eleve
  ('ce000000-0000-4000-8000-000000000021', 'GECA00000021', 'guardian', 'ce0000ff-0000-4000-8000-000000000002', 'Fatou', 'Accueil', 'active', 'female'),
  ('ce000000-0000-4000-8000-000000000022', 'GECA00000022', 'guardian', 'ce0000ff-0000-4000-8000-000000000002', 'Omar', 'Accueil', 'active', 'male'),
  ('ce000000-0000-4000-8000-000000000031', 'GECA00000031', 'guardian', 'ce0000ff-0000-4000-8000-000000000003', 'Ibrahim', 'Seul', 'active', 'male'),
  -- SX : adulte de role eleve dans un foyer sans titulaire ; SY : sans foyer ; SZ : adulte dans le foyer de GU2
  ('ce000000-0000-4000-8000-000000000041', 'GECA00000041', 'student', 'ce0000ff-0000-4000-8000-000000000004', 'Sami', 'Adulte', 'active', 'male'),
  ('ce000000-0000-4000-8000-000000000042', 'GECA00000042', 'student', 'ce0000ff-0000-4000-8000-000000000006', 'Sana', 'Adulte', 'active', 'female'),
  ('ce000000-0000-4000-8000-000000000043', 'GECA00000043', 'student', 'ce0000ff-0000-4000-8000-000000000002', 'Salim', 'Adulte', 'active', 'male'),
  -- KC (51) : enfant de GU3 ; KD (52) : enfant de GU2 (futur frere de KC dans la meme classe)
  ('ce000000-0000-4000-8000-000000000051', 'GECA00000051', 'student', 'ce0000ff-0000-4000-8000-000000000003', 'Zed', 'Seul', 'active', 'male'),
  ('ce000000-0000-4000-8000-000000000052', 'GECA00000052', 'student', 'ce0000ff-0000-4000-8000-000000000002', 'Nour', 'Accueil', 'active', 'female'),
  -- un tuteur sans enfant ni eleve, et un adulte-eleve titulaire d'un foyer (est_titulaire)
  ('ce000000-0000-4000-8000-000000000061', 'GECA00000061', 'guardian', 'ce0000ff-0000-4000-8000-000000000005', 'Rachid', 'Titulaire', 'active', 'male'),
  ('ce000000-0000-4000-8000-000000000062', 'GECA00000062', 'student', 'ce0000ff-0000-4000-8000-000000000006', 'Tiers', 'Inconnu', 'active', 'male');

UPDATE public.households SET primary_guardian_id = 'ce000000-0000-4000-8000-000000000011' WHERE id = 'ce0000ff-0000-4000-8000-000000000001';
UPDATE public.households SET primary_guardian_id = 'ce000000-0000-4000-8000-000000000021' WHERE id = 'ce0000ff-0000-4000-8000-000000000002';
UPDATE public.households SET primary_guardian_id = 'ce000000-0000-4000-8000-000000000031' WHERE id = 'ce0000ff-0000-4000-8000-000000000003';
UPDATE public.households SET primary_guardian_id = 'ce000000-0000-4000-8000-000000000061' WHERE id = 'ce0000ff-0000-4000-8000-000000000005';

INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy, titulaire_profile_id) VALUES
  ('ce000000-0000-4000-8000-000000000011', 'autonomous', 'standard', 'allowed', 'ce000000-0000-4000-8000-000000000011'),
  ('ce000000-0000-4000-8000-000000000012', 'minor', 'child', 'forbidden', NULL),
  ('ce000000-0000-4000-8000-000000000013', 'minor', 'standard', 'allowed', NULL),
  ('ce000000-0000-4000-8000-000000000041', 'autonomous', 'standard', 'allowed', NULL),
  ('ce000000-0000-4000-8000-000000000042', 'autonomous', 'standard', 'allowed', NULL),
  ('ce000000-0000-4000-8000-000000000043', 'autonomous', 'standard', 'allowed', NULL),
  ('ce000000-0000-4000-8000-000000000051', 'minor', 'standard', 'allowed', NULL),
  ('ce000000-0000-4000-8000-000000000052', 'minor', 'standard', 'allowed', NULL),
  ('ce000000-0000-4000-8000-000000000062', 'autonomous', 'standard', 'allowed', NULL);

-- La demande de GU1 : une famille, ses deux enfants et la mere elle-meme comme apprenante.
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source)
VALUES ('ce0000d1-0000-4000-8000-000000000001', 'famille', 'ce000000-0000-4000-8000-000000000011', 'female',
        'Mariama Test', 'confirmee', NULL, 'en_cours', 'lien_public');
INSERT INTO public.candidature_apprenants (candidature_id, rang, est_titulaire, prenom, age, genre, profil_eleve_id) VALUES
  ('ce0000d1-0000-4000-8000-000000000001', 1, false, 'Amina', 9, 'female', 'ce000000-0000-4000-8000-000000000012'),
  ('ce0000d1-0000-4000-8000-000000000001', 2, false, 'Yusuf', 12, 'male', 'ce000000-0000-4000-8000-000000000013'),
  ('ce0000d1-0000-4000-8000-000000000001', 3, true, 'Mariama', NULL, 'female', 'ce000000-0000-4000-8000-000000000011');

-- Les classes : une classe d'enfants (Amina), une classe de femmes adultes (la mere), une classe d'hommes (Yusuf),
-- une classe d'adultes (Sami), une classe d'enfants avec Zed et Nour (deux familles).
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public) VALUES
  ('ce0000c1-0000-4000-8000-000000000001', 'ce000000-0000-4000-8000-000000000005', 'enfant', 5, 'GE classe enfants', 1, 17, 'Europe/Paris', 'indetermine'),
  ('ce0000c1-0000-4000-8000-000000000002', 'ce000000-0000-4000-8000-000000000006', 'adulte', 5, 'GE classe femmes', 2, 18, 'Europe/Paris', 'femmes'),
  ('ce0000c1-0000-4000-8000-000000000003', 'ce000000-0000-4000-8000-000000000005', 'enfant', 5, 'GE classe garcons', 3, 17, 'Europe/Paris', 'hommes'),
  ('ce0000c1-0000-4000-8000-000000000004', 'ce000000-0000-4000-8000-000000000006', 'adulte', 5, 'GE classe adultes', 4, 18, 'Europe/Paris', 'indetermine'),
  ('ce0000c1-0000-4000-8000-000000000005', 'ce000000-0000-4000-8000-000000000005', 'enfant', 5, 'GE classe freres', 5, 17, 'Europe/Paris', 'indetermine');
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES
  ('ce0000c1-0000-4000-8000-000000000001', 'ce000000-0000-4000-8000-000000000012'),
  ('ce0000c1-0000-4000-8000-000000000002', 'ce000000-0000-4000-8000-000000000011'),
  ('ce0000c1-0000-4000-8000-000000000003', 'ce000000-0000-4000-8000-000000000013'),
  ('ce0000c1-0000-4000-8000-000000000004', 'ce000000-0000-4000-8000-000000000041'),
  ('ce0000c1-0000-4000-8000-000000000005', 'ce000000-0000-4000-8000-000000000051');

-- Une seance a venir pour la mere (sera quittee), une seance en cours pour Salim (SZ).
-- Les declencheurs ont deja pose les seances des classes de cet enseignant (mardi et jeudi, 18 h a Paris) : lance un
-- samedi vers 17 h UTC (02/01/2027), « dans 3 jours » tombait sur l'une d'elles. Celle qui chevauche est retiree.
UPDATE public.sessions SET deleted_at = now()
 WHERE teacher_id = 'ce000000-0000-4000-8000-000000000006' AND deleted_at IS NULL
   AND (tstzrange(started_at, ended_at) && tstzrange(now() + interval '3 days', now() + interval '3 days 1 hour')
        OR tstzrange(started_at, ended_at) && tstzrange(now() - interval '10 minutes', now() + interval '50 minutes'));
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id)
VALUES ('ce0000e1-0000-4000-8000-000000000001', 'ce000000-0000-4000-8000-000000000006',
        now() + interval '3 days', now() + interval '3 days 1 hour', 'planned', 'standard',
        'ce0000c1-0000-4000-8000-000000000002'),
       ('ce0000e1-0000-4000-8000-000000000002', 'ce000000-0000-4000-8000-000000000006',
        now() - interval '10 minutes', now() + interval '50 minutes', 'in_progress', 'standard', NULL);
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
  ('ce0000e1-0000-4000-8000-000000000001', 'ce000000-0000-4000-8000-000000000011', 'student'),
  ('ce0000e1-0000-4000-8000-000000000002', 'ce000000-0000-4000-8000-000000000043', 'student');

-- Les factures de la mere : mois courant a financer, mois suivant a financer (a annuler), mois d'apres deja financee
-- (a laisser), et celle de Zed (sera rattache : a venir, annulee).
INSERT INTO public.factures_mensuelles (id, profile_id, household_id, mois, politique_version, devise, lignes, total_mineur, statut, financee_le)
VALUES
  ('ce0000f1-0000-4000-8000-000000000001', 'ce000000-0000-4000-8000-000000000011', 'ce0000ff-0000-4000-8000-000000000001',
   private.fac_mois_courant(), 'v2.2.0', 'USD', '[]'::jsonb, 6500, 'a_financer', NULL),
  ('ce0000f1-0000-4000-8000-000000000002', 'ce000000-0000-4000-8000-000000000011', 'ce0000ff-0000-4000-8000-000000000001',
   (private.fac_mois_courant() + interval '1 month')::date, 'v2.2.0', 'USD', '[]'::jsonb, 6500, 'a_financer', NULL),
  ('ce0000f1-0000-4000-8000-000000000003', 'ce000000-0000-4000-8000-000000000011', 'ce0000ff-0000-4000-8000-000000000001',
   (private.fac_mois_courant() + interval '2 months')::date, 'v2.2.0', 'USD', '[]'::jsonb, 0, 'financee', now()),
  ('ce0000f1-0000-4000-8000-000000000004', 'ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000003',
   private.fac_mois_courant(), 'v2.2.0', 'USD', '[]'::jsonb, 5500, 'a_financer', NULL),
  ('ce0000f1-0000-4000-8000-000000000005', 'ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000003',
   (private.fac_mois_courant() + interval '1 month')::date, 'v2.2.0', 'USD', '[]'::jsonb, 5500, 'a_financer', NULL);

-- Une pause d'exception acceptee, a venir, de la mere (un mois entier, apres les factures a venir).
INSERT INTO public.pauses_eleve (student_id, type, debut, fin, statut, acceptation, motif, decidee_par, decidee_par_nom)
VALUES ('ce000000-0000-4000-8000-000000000011', 'exception', (private.fac_mois_courant() + interval '4 months')::date,
        (private.fac_mois_courant() + interval '5 months - 1 day')::date,
        'acceptee', 'direction', 'Fixture pause', 'ce000000-0000-4000-8000-000000000001', 'Direction Un');

-- Une notification non lue de Zed, pour le rattachement.
INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
VALUES ('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000003', 'seance_annulee', '{}'::jsonb, '/eleve');

-- Les droits : le collaborateur « Avec » recoit la capacite, « Sans » ne l'a pas.
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
VALUES ('ce000000-0000-4000-8000-000000000004', 'comptes.corriger', 'accordee', 'ce000000-0000-4000-8000-000000000001',
        'Fixture', gen_random_uuid());

-- Compteurs avant (aucune suppression : 11).
CREATE TEMP TABLE avant_comptes AS
SELECT (SELECT count(*) FROM public.profiles) AS profils,
       (SELECT count(*) FROM public.student_profiles) AS eleves,
       (SELECT count(*) FROM public.groupe_membres) AS membres,
       (SELECT count(*) FROM public.factures_mensuelles) AS factures,
       (SELECT count(*) FROM public.candidatures) AS demandes,
       (SELECT count(*) FROM public.candidature_apprenants) AS apprenants,
       (SELECT count(*) FROM public.pauses_eleve) AS pauses,
       (SELECT count(*) FROM public.households) AS foyers;

-- ---------------------------------------------------------------------------
-- 0. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
  v_r text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.changer_eleve_en_tuteur(uuid,text,uuid)', 'public.retirer_profil_eleve(uuid,text,uuid)',
    'public.retablir_profil_eleve(uuid,text,uuid)', 'public.corriger_identite(uuid,text,text,text,integer,text,uuid)',
    'public.ajouter_enfant_famille(uuid,text,text,text,integer,text,text,uuid)',
    'public.rattacher_enfant_famille(uuid,uuid,text,uuid)', 'public.changer_type_eleve(uuid,text,integer,text,text,uuid)',
    'public.apercu_correction(text,uuid,jsonb)'] LOOP
    PERFORM pg_temp.vrai(has_function_privilege('authenticated', v_f, 'EXECUTE')
      AND NOT has_function_privilege('anon', v_f, 'EXECUTE') AND NOT has_function_privilege('service_role', v_f, 'EXECUTE')
      AND NOT has_function_privilege('agent_ro', v_f, 'EXECUTE'), 'droits de ' || v_f);
  END LOOP;
  FOR v_f IN SELECT p.oid::regprocedure::text FROM pg_proc p
              WHERE p.pronamespace = 'private'::regnamespace AND p.proname LIKE 'ge\_comptes\_%' LOOP
    FOREACH v_r IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      PERFORM pg_temp.vrai(NOT has_function_privilege(v_r, v_f, 'EXECUTE'), v_r || ' ne peut pas executer ' || v_f);
    END LOOP;
  END LOOP;
  PERFORM pg_temp.vrai((SELECT relrowsecurity FROM pg_class WHERE oid = 'private.corrections_comptes'::regclass),
    'RLS sur la table des corrections');
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.gestes_catalogue WHERE lot = 'V1-S-COMPTES') = 8,
    'le catalogue des gestes a ses huit lignes');
END
$droits$;

-- ---------------------------------------------------------------------------
-- 1. La garde
-- ---------------------------------------------------------------------------
DO $garde$
DECLARE
  v_r jsonb;
  v_k uuid := gen_random_uuid();
BEGIN
  -- Un tuteur : refus 42501.
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000021', 'guardian');
  PERFORM pg_temp.refus_sql(format('SELECT public.retirer_profil_eleve(%L, %L, %L)',
    'ce000000-0000-4000-8000-000000000011', 'motif valide', gen_random_uuid()), '42501', 'un tuteur est refuse');
  -- Un enseignant sans capacite.
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000005', 'teacher');
  PERFORM pg_temp.refus_sql(format('SELECT public.retirer_profil_eleve(%L, %L, %L)',
    'ce000000-0000-4000-8000-000000000011', 'motif valide', gen_random_uuid()), '42501', 'un enseignant est refuse');
  -- Un collaborateur sans la capacite.
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000003', 'associe');
  PERFORM pg_temp.refus_sql(format('SELECT public.corriger_identite(%L, %L, NULL, NULL, NULL, %L, %L)',
    'ce000000-0000-4000-8000-000000000011', 'Autre', 'motif valide', gen_random_uuid()), '42501',
    'un collaborateur sans la capacite est refuse');
  PERFORM pg_temp.refus_sql(format('SELECT public.apercu_correction(%L, %L)',
    'retirer_profil_eleve', 'ce000000-0000-4000-8000-000000000011'), '42501', 'l''apercu aussi est garde');
  -- Sans identite du tout.
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('test.uid', '', true);
  PERFORM set_config('request.jwt.claims', '{}', true); PERFORM set_config('test.jwt', '{}', true);
  PERFORM pg_temp.refus_sql(format('SELECT public.retirer_profil_eleve(%L, %L, %L)',
    'ce000000-0000-4000-8000-000000000011', 'motif valide', gen_random_uuid()), '42501', 'un anonyme est refuse');
  -- La direction : cle nulle = 22023 ; motif absent ou court = refus nomme.
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  PERFORM pg_temp.refus_sql(format('SELECT public.retirer_profil_eleve(%L, %L, NULL)',
    'ce000000-0000-4000-8000-000000000011', 'motif valide'), '22023', 'une cle d''idempotence nulle leve 22023');
  v_r := public.retirer_profil_eleve('ce000000-0000-4000-8000-000000000011', 'ab', v_k);
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'motif_requis' AND (v_r ->> 'ok')::boolean = false, 'un motif de 2 signes est refuse');
  v_r := public.retirer_profil_eleve('ce000000-0000-4000-8000-000000000011', NULL, v_k);
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'motif_requis', 'un motif absent est refuse');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NULL FROM public.student_profiles WHERE profile_id = 'ce000000-0000-4000-8000-000000000011'),
    'un refus n''ecrit rien');
  -- Le collaborateur « Avec » agit (K3 sans effet de bord).
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000004', 'associe');
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000031', 'Brahim', NULL, NULL, NULL, 'Faute de frappe', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait', 'un collaborateur qui a la capacite agit');
  -- La capacite lui est retiree : refus.
  UPDATE private.capacites_accordees SET close_le = now()
   WHERE profile_id = 'ce000000-0000-4000-8000-000000000004' AND close_le IS NULL;
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
  VALUES ('ce000000-0000-4000-8000-000000000004', 'comptes.corriger', 'retiree', 'ce000000-0000-4000-8000-000000000001',
          'Fixture retrait', gen_random_uuid());
  PERFORM pg_temp.refus_sql(format('SELECT public.corriger_identite(%L, %L, NULL, NULL, NULL, %L, %L)',
    'ce000000-0000-4000-8000-000000000031', 'Ibrahim', 'motif valide', gen_random_uuid()), '42501',
    'un collaborateur dont la capacite est retiree est refuse');
END
$garde$;

-- ---------------------------------------------------------------------------
-- 2. K2 sur la mere (tutrice qui apparait aussi comme eleve)
-- ---------------------------------------------------------------------------
CREATE TEMP TABLE ctx AS SELECT 'ce000000-0000-4000-8000-000000000011'::uuid AS mere,
  gen_random_uuid() AS cle_k2,
  (SELECT to_jsonb(p) - 'updated_at' FROM public.profiles p WHERE p.id = 'ce000000-0000-4000-8000-000000000011') AS profil_avant,
  (SELECT to_jsonb(r) FROM private.person_registrations r WHERE r.profile_id = 'ce000000-0000-4000-8000-000000000011') AS matricule_avant,
  (SELECT to_jsonb(c) FROM public.candidatures c WHERE c.id = 'ce0000d1-0000-4000-8000-000000000001') AS demande_avant,
  (SELECT to_jsonb(s) FROM public.student_profiles s WHERE s.profile_id = 'ce000000-0000-4000-8000-000000000012') AS amina_avant,
  (SELECT authorization_version FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000011') AS version_avant;

DO $k2$
DECLARE
  v_c ctx;
  v_r jsonb;
  v_r2 jsonb;
  v_n_journal bigint;
  v_n_notifs bigint;
  v_n_audit bigint;
BEGIN
  SELECT * INTO v_c FROM ctx;
  -- L'apercu dit d'avance ce qui sera fait.
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  v_r := public.apercu_correction('retirer_profil_eleve', v_c.mere);
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean
    AND (v_r #>> '{effets,classesQuittees}')::int = 1 AND (v_r #>> '{effets,facturesAnnulees}')::int = 1
    AND (v_r #>> '{effets,pausesAnnulees}')::int = 1 AND (v_r #>> '{effets,seancesAVenirQuittees}')::int >= 1
    AND (v_r #>> '{effets,factureMoisCourant,statut}') = 'a_financer', 'apercu K2 : classe, facture a venir, pause, seance');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NULL FROM public.student_profiles WHERE profile_id = v_c.mere)
    AND pg_temp.n_journal('retirer_profil_eleve') = 0, 'l''apercu n''a rien ecrit');

  v_r := public.retirer_profil_eleve(v_c.mere, 'Tutrice inscrite aussi comme eleve : retrait du profil', v_c.cle_k2);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND v_r ->> 'message' = 'ge.codes.fait'
    AND NOT (v_r ->> 'rejoue')::boolean, 'K2 : reponse uniforme, fait');
  PERFORM pg_temp.vrai((v_r #>> '{donnees,classesQuittees}')::int = 1 AND (v_r #>> '{donnees,facturesAnnulees}')::int = 1
    AND (v_r #>> '{donnees,factureMoisCourant,statut}') = 'a_financer'
    AND (v_r #>> '{donnees,factureMoisCourant,totalMineur}')::int = 6500
    AND (v_r #>> '{donnees,facturesFuturesFinancees}')::int = 1, 'K2 : les comptes rendus a la direction');

  -- Le profil d'eleve est retire, date, jamais efface.
  PERFORM pg_temp.vrai((SELECT deleted_at IS NOT NULL FROM public.student_profiles WHERE profile_id = v_c.mere),
    'K2 : profil d''eleve retire (deleted_at), ligne conservee');
  -- La classe est quittee, la seance a venir aussi.
  PERFORM pg_temp.vrai((SELECT left_at IS NOT NULL AND left_reason = 'correction_compte' AND left_by = 'ce000000-0000-4000-8000-000000000001'
                          FROM public.groupe_membres WHERE student_id = v_c.mere AND groupe_id = 'ce0000c1-0000-4000-8000-000000000002'),
    'K2 : sortie de classe datee et motivee');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NOT NULL FROM public.session_participants
                         WHERE profile_id = v_c.mere AND session_id = 'ce0000e1-0000-4000-8000-000000000001'),
    'K2 : seance a venir quittee');
  -- Les factures : a venir annulee sans suppression, courante intacte, financee intacte.
  PERFORM pg_temp.vrai((SELECT statut = 'annulee' AND annulee_par = 'ce000000-0000-4000-8000-000000000001'
                          AND motif_annulation = 'correction_compte' AND annulee_le IS NOT NULL
                          FROM public.factures_mensuelles WHERE id = 'ce0000f1-0000-4000-8000-000000000002'),
    'K2 : facture a venir annulee (statut), ligne conservee');
  PERFORM pg_temp.vrai((SELECT statut = 'a_financer' FROM public.factures_mensuelles WHERE id = 'ce0000f1-0000-4000-8000-000000000001')
    AND (SELECT statut = 'financee' FROM public.factures_mensuelles WHERE id = 'ce0000f1-0000-4000-8000-000000000003'),
    'K2 : facture du mois courant et facture financee intactes');
  -- Plus rien ne sera emis.
  PERFORM pg_temp.vrai(NOT private.fac_emettre_facture(v_c.mere, (private.fac_mois_courant() + interval '3 months')::date,
                                                      'ce000000-0000-4000-8000-000000000001'),
    'K2 : plus de facture emise pour la personne');
  -- La pause est annulee.
  PERFORM pg_temp.vrai((SELECT statut = 'annulee' FROM public.pauses_eleve WHERE student_id = v_c.mere), 'K2 : pause annulee');
  -- Le depart.
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.eleve_departs d WHERE d.eleve_id = v_c.mere AND d.nature = 'correction_compte'
                                  AND d.annule_le IS NULL AND d.enregistre_par = 'ce000000-0000-4000-8000-000000000001'),
    'K2 : depart de correction ecrit');
  -- La ligne de la demande est marquee ; la demande elle-meme n'a pas bouge.
  PERFORM pg_temp.vrai((SELECT retire_le IS NOT NULL AND retire_motif IS NOT NULL FROM public.candidature_apprenants
                         WHERE profil_eleve_id = v_c.mere)
    AND (SELECT count(*) FROM public.candidature_apprenants WHERE candidature_id = 'ce0000d1-0000-4000-8000-000000000001'
                                                              AND retire_le IS NULL) = 2, 'K2 : la ligne de la mere est marquee, pas celles des enfants');
  PERFORM pg_temp.vrai((SELECT to_jsonb(c) FROM public.candidatures c WHERE c.id = 'ce0000d1-0000-4000-8000-000000000001') = v_c.demande_avant,
    'K2 : la demande (reference, etape, version) est intacte');
  -- Le matricule et le compte.
  PERFORM pg_temp.vrai((SELECT to_jsonb(p) - 'updated_at' FROM public.profiles p WHERE p.id = v_c.mere) = v_c.profil_avant
    AND (SELECT to_jsonb(r) FROM private.person_registrations r WHERE r.profile_id = v_c.mere) IS NOT DISTINCT FROM v_c.matricule_avant,
    'K2 : matricule, role, foyer, version d''autorisation inchanges');
  -- Les enfants ne bougent pas.
  PERFORM pg_temp.vrai((SELECT to_jsonb(s) FROM public.student_profiles s WHERE s.profile_id = 'ce000000-0000-4000-8000-000000000012') = v_c.amina_avant
    AND EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id = 'ce000000-0000-4000-8000-000000000012' AND left_at IS NULL),
    'K2 : les enfants et leurs classes sont intacts');
  -- Le fil de messagerie de l'adulte n'a plus de paire.
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.com_paires('eleve', v_c.mere)), 'K2 : plus aucune paire de messagerie pour l''eleve retire');
  -- Journal, audit, notification, avant/apres.
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'retirer_profil_eleve' AND j.issue = 'fait'
                                  AND j.cible_id = v_c.mere AND j.acteur_id = 'ce000000-0000-4000-8000-000000000001'
                                  AND j.motif LIKE 'Tutrice inscrite%'), 'K2 : ligne du journal des gestes');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.audit_logs l WHERE l.action = 'retirer_profil_eleve' AND l.row_id = v_c.mere::text),
    'K2 : ligne de audit_logs');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = v_c.mere AND n.evenement = 'compte_corrige'
                                  AND n.params ->> 'nature' = 'profil_eleve_retire' AND n.destination = '/tuteur' AND n.lu_le IS NULL),
    'K2 : la personne est prevenue dans l''application');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'compte_corrige'
                                      AND n.destinataire IN ('ce000000-0000-4000-8000-000000000012', 'ce000000-0000-4000-8000-000000000013')),
    'K2 : aucun mineur n''est notifie');
  PERFORM pg_temp.vrai((SELECT (avant #>> '{profil_eleve,retire_le}') IS NULL AND (apres #>> '{profil_eleve,retire_le}') IS NOT NULL
                               AND journal_id IS NOT NULL FROM private.corrections_comptes WHERE cle = v_c.cle_k2),
    'K2 : l''avant et l''apres sont gardes, reliés au journal');

  -- De quoi tout defaire a la main : appartenances, statut des pauses, factures annulees, depart, lignes de la demande.
  PERFORM pg_temp.vrai((SELECT jsonb_array_length(avant #> '{annule,appartenances}') = 1
                               AND avant #>> '{annule,pauses,0,statut}' = 'acceptee'
                               AND avant #>> '{annule,factures,0}' = 'ce0000f1-0000-4000-8000-000000000002'
                               AND (avant #>> '{annule,depart}') IS NOT NULL
                               AND jsonb_array_length(avant -> 'annule' -> 'apprenants') = 1
                               AND avant ->> 'usage_inscription' = 'famille'
                          FROM private.corrections_comptes WHERE cle = v_c.cle_k2),
    'K2 : l''avant garde appartenances, statut des pauses, factures annulees, depart, lignes de la demande, usage');

  -- Idempotence : meme cle, memes parametres = meme reponse, rien de refait.
  SELECT count(*) INTO v_n_journal FROM private.ge_journal;
  SELECT count(*) INTO v_n_notifs FROM public.notifications;
  SELECT count(*) INTO v_n_audit FROM public.audit_logs;
  v_r2 := public.retirer_profil_eleve(v_c.mere, 'Tutrice inscrite aussi comme eleve : retrait du profil', v_c.cle_k2);
  PERFORM pg_temp.vrai((v_r2 ->> 'rejoue')::boolean AND (v_r2 - 'rejoue') = (v_r - 'rejoue')
    AND (SELECT count(*) FROM private.ge_journal) = v_n_journal AND (SELECT count(*) FROM public.notifications) = v_n_notifs
    AND (SELECT count(*) FROM public.audit_logs) = v_n_audit, 'K2 : meme cle, meme reponse (rejoue), rien de refait');
  -- Meme cle, autres parametres.
  v_r2 := public.retirer_profil_eleve('ce000000-0000-4000-8000-000000000042', 'Autre cible', v_c.cle_k2);
  PERFORM pg_temp.vrai(v_r2 ->> 'code' = 'cle_deja_utilisee' AND NOT (v_r2 ->> 'ok')::boolean, 'K2 : la meme cle pour autre chose est refusee');
  -- Nouvelle cle, meme personne : deja_fait, rien d'ecrit.
  v_r2 := public.retirer_profil_eleve(v_c.mere, 'Deuxieme essai', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r2 ->> 'ok')::boolean AND v_r2 ->> 'code' = 'deja_fait'
    AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'retirer_profil_eleve' AND issue = 'fait' AND cible_id = v_c.mere) = 1,
    'K2 : une nouvelle cle, meme direction : deja_fait, rien d''ecrit');
  -- Double decision : une autre personne de la direction.
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000002', 'admin');
  v_r2 := public.retirer_profil_eleve(v_c.mere, 'Je ne savais pas', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r2 ->> 'ok')::boolean AND v_r2 ->> 'code' = 'deja_decide'
    AND v_r2 #>> '{params,par}' LIKE 'Direction%' AND (v_r2 #>> '{params,le}') IS NOT NULL
    AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'retirer_profil_eleve' AND issue = 'fait' AND cible_id = v_c.mere) = 1,
    'K2 : une autre personne a deja decide : deja_decide (par, le)');
  -- K1 sur une personne dont le profil est deja retire et qui est deja titulaire : deja_decide pour l'autre aussi.
  v_r2 := public.changer_eleve_en_tuteur(v_c.mere, 'Meme correction par K1', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r2 ->> 'code' = 'deja_decide', 'K1 apres K2 par une autre personne : deja_decide');
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  v_r2 := public.changer_eleve_en_tuteur(v_c.mere, 'Meme correction par K1', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r2 ->> 'ok')::boolean AND v_r2 ->> 'code' = 'deja_fait', 'K1 apres K2 par la meme personne : deja_fait');
END
$k2$;

-- ---------------------------------------------------------------------------
-- 3. Refus de K2
-- ---------------------------------------------------------------------------
DO $refus_k2$
DECLARE
  v_r jsonb;
BEGIN
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  v_r := public.retirer_profil_eleve('ce000000-0000-4000-8000-000000000031', 'Un tuteur sans profil', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'pas_eleve' AND NOT (v_r ->> 'ok')::boolean, 'refus pas_eleve');
  v_r := public.retirer_profil_eleve('ce000000-0000-4000-8000-000000000012', 'Un enfant', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'pas_adulte', 'refus pas_adulte (un enfant passe par K5)');
  v_r := public.retirer_profil_eleve(gen_random_uuid(), 'Personne', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'introuvable' AND v_r #>> '{params,cible}' = 'profil', 'refus introuvable');
  v_r := public.retirer_profil_eleve('ce000000-0000-4000-8000-000000000005', 'Un enseignant', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'etat_incompatible' AND v_r #>> '{params,etat}' = 'role', 'refus : un enseignant n''est pas concerne');
  v_r := public.retirer_profil_eleve('ce000000-0000-4000-8000-000000000043', 'Seance ouverte', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'seance_en_cours', 'refus seance_en_cours');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NULL FROM public.student_profiles WHERE profile_id = 'ce000000-0000-4000-8000-000000000043'),
    'un refus n''ecrit rien (Salim garde son profil)');
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.ge_journal WHERE geste = 'retirer_profil_eleve' AND issue = 'refuse') >= 5,
    'les refus sont journalises');
END
$refus_k2$;

-- ---------------------------------------------------------------------------
-- 4. K1 : l'adulte inscrit comme eleve devient tuteur
-- ---------------------------------------------------------------------------
CREATE TEMP TABLE ctx1 AS SELECT
  (SELECT authorization_version FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000041') AS v_sx,
  (SELECT to_jsonb(r) FROM private.person_registrations r WHERE r.profile_id = 'ce000000-0000-4000-8000-000000000041') AS mat_sx,
  (SELECT immutable_id FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000041') AS immut_sx;

DO $k1$
DECLARE
  v_c ctx1;
  v_r jsonb;
  v_jeton_ancien jsonb;
  v_jeton jsonb;
BEGIN
  SELECT * INTO v_c FROM ctx1;
  v_jeton_ancien := public.custom_access_token_hook(jsonb_build_object('user_id', 'ce000000-0000-4000-8000-000000000041',
    'claims', jsonb_build_object('sub', 'ce000000-0000-4000-8000-000000000041'))) -> 'claims';
  PERFORM pg_temp.vrai(v_jeton_ancien #>> '{app_metadata,role}' = 'student', 'avant K1, le jeton de Sami dit eleve');

  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  v_r := public.changer_eleve_en_tuteur('ce000000-0000-4000-8000-000000000041', 'Adulte inscrit comme eleve : c''est le tuteur', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND (v_r #>> '{donnees,classesQuittees}')::int = 1,
    'K1 : fait, classe quittee');
  PERFORM pg_temp.vrai((SELECT role = 'guardian' AND household_id = 'ce0000ff-0000-4000-8000-000000000004'
                              AND immutable_id = v_c.immut_sx FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000041'),
    'K1 : role tuteur, meme foyer, meme matricule');
  PERFORM pg_temp.vrai((SELECT primary_guardian_id = 'ce000000-0000-4000-8000-000000000041' AND usage_inscription = 'famille'
                          FROM public.households WHERE id = 'ce0000ff-0000-4000-8000-000000000004'),
    'K1 : titulaire du foyer, usage famille');
  PERFORM pg_temp.vrai((SELECT to_jsonb(r) FROM private.person_registrations r WHERE r.profile_id = 'ce000000-0000-4000-8000-000000000041')
                       IS NOT DISTINCT FROM v_c.mat_sx, 'K1 : le registre des matricules est intact');
  PERFORM pg_temp.vrai((SELECT avant ->> 'usage_inscription' = 'moi' AND avant ->> 'role' = 'student'
                               AND avant ->> 'titulaire_du_foyer' IS NULL AND apres ->> 'usage_inscription' = 'famille'
                          FROM private.corrections_comptes WHERE profile_id = 'ce000000-0000-4000-8000-000000000041'),
    'K1 : l''avant garde l''ancien usage, l''ancien role et l''absence de titulaire');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NOT NULL FROM public.student_profiles WHERE profile_id = 'ce000000-0000-4000-8000-000000000041')
    AND EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id = 'ce000000-0000-4000-8000-000000000041' AND left_at IS NOT NULL),
    'K1 : profil retire, classe quittee');
  -- Le jeton : l'ancien est rejete, le nouveau porte le nouveau role.
  PERFORM pg_temp.vrai((SELECT authorization_version FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000041') = v_c.v_sx + 1,
    'K1 : authorization_version a augmente');
  PERFORM set_config('request.jwt.claim.sub', 'ce000000-0000-4000-8000-000000000041', true);
  PERFORM set_config('test.uid', 'ce000000-0000-4000-8000-000000000041', true);
  PERFORM set_config('request.jwt.claims', v_jeton_ancien::text, true);
  PERFORM set_config('test.jwt', v_jeton_ancien::text, true);
  PERFORM pg_temp.vrai(NOT public.rech_session_autorisee(), 'K1 : l''ancien jeton est rejete');
  v_jeton := public.custom_access_token_hook(jsonb_build_object('user_id', 'ce000000-0000-4000-8000-000000000041',
    'claims', jsonb_build_object('sub', 'ce000000-0000-4000-8000-000000000041'))) -> 'claims';
  PERFORM set_config('request.jwt.claims', v_jeton::text, true);
  PERFORM set_config('test.jwt', v_jeton::text, true);
  PERFORM pg_temp.vrai(public.rech_session_autorisee() AND v_jeton #>> '{app_metadata,role}' = 'guardian'
    AND v_jeton ->> 'tranche_age' = 'inconnu', 'K1 : le nouveau jeton est accepte et porte le role tuteur');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = 'ce000000-0000-4000-8000-000000000041'
                                 AND n.evenement = 'compte_corrige' AND n.params ->> 'nature' = 'eleve_en_tuteur'),
    'K1 : la personne est prevenue');

  -- Un foyer sans titulaire : la personne le devient (SY est dans le foyer 6, avec Tiers qui n'est pas tuteur).
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  v_r := public.changer_eleve_en_tuteur('ce000000-0000-4000-8000-000000000042', 'Foyer sans titulaire', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r #>> '{donnees,foyer}' = 'ce0000ff-0000-4000-8000-000000000006'
    AND (SELECT primary_guardian_id = 'ce000000-0000-4000-8000-000000000042' FROM public.households
          WHERE id = 'ce0000ff-0000-4000-8000-000000000006'), 'K1 : titulaire d''un foyer qui n''en avait pas');
  -- Un autre titulaire : refus.
  v_r := public.changer_eleve_en_tuteur('ce000000-0000-4000-8000-000000000043', 'Dans la famille d''une autre', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' IN ('autre_titulaire', 'seance_en_cours'), 'K1 : refus (autre titulaire ou seance ouverte)');
  UPDATE public.sessions SET status = 'ended' WHERE id = 'ce0000e1-0000-4000-8000-000000000002';
  v_r := public.changer_eleve_en_tuteur('ce000000-0000-4000-8000-000000000043', 'Dans la famille d''une autre', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'autre_titulaire', 'K1 : refus autre_titulaire (changement de titulaire hors de ce lot)');
  PERFORM pg_temp.vrai((SELECT role = 'student' FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000043'),
    'K1 : un refus ne change pas le role');
  -- Un enfant : pas_adulte.
  v_r := public.changer_eleve_en_tuteur('ce000000-0000-4000-8000-000000000013', 'Un enfant', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'pas_adulte', 'K1 : refus pas_adulte');
END
$k1$;

-- ---------------------------------------------------------------------------
-- 5. retablir_profil_eleve
-- ---------------------------------------------------------------------------
DO $retablir$
DECLARE
  v_r jsonb;
BEGIN
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  -- Une ligne retiree par un autre geste (celle d'Amina) ne doit pas etre rouverte par retablir.
  UPDATE public.candidature_apprenants SET retire_le = now(), retire_motif = 'autre geste'
   WHERE profil_eleve_id = 'ce000000-0000-4000-8000-000000000012';
  v_r := public.retablir_profil_eleve('ce000000-0000-4000-8000-000000000011', 'Retire par erreur', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait', 'retablir : fait');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NULL FROM public.student_profiles WHERE profile_id = 'ce000000-0000-4000-8000-000000000011')
    AND (SELECT annule_le IS NOT NULL FROM public.eleve_departs WHERE eleve_id = 'ce000000-0000-4000-8000-000000000011')
    AND (SELECT retire_le IS NULL FROM public.candidature_apprenants WHERE profil_eleve_id = 'ce000000-0000-4000-8000-000000000011'),
    'retablir : profil rouvert, depart de correction annule, ligne de la demande rouverte');
  PERFORM pg_temp.vrai((SELECT retire_le IS NOT NULL AND retire_motif = 'autre geste' FROM public.candidature_apprenants
                         WHERE profil_eleve_id = 'ce000000-0000-4000-8000-000000000012')
    AND (SELECT retire_motif LIKE 'Tutrice inscrite%' FROM public.candidature_apprenants
          WHERE profil_eleve_id = 'ce000000-0000-4000-8000-000000000011'),
    'retablir : seules les lignes retirees par la correction sont rouvertes, et leur motif reste');
  PERFORM pg_temp.vrai((SELECT statut = 'annulee' FROM public.factures_mensuelles WHERE id = 'ce0000f1-0000-4000-8000-000000000002'),
    'retablir ne ressuscite pas les factures annulees (geste ordinaire de la direction)');
  v_r := public.retablir_profil_eleve('ce000000-0000-4000-8000-000000000011', 'Encore', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'deja_fait', 'retablir : deja_fait');
  v_r := public.retablir_profil_eleve('ce000000-0000-4000-8000-000000000031', 'Jamais eleve', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'pas_eleve', 'retablir : refus pas_eleve');
  -- On retire de nouveau (la correction suivante repart d'un etat connu).
  v_r := public.retirer_profil_eleve('ce000000-0000-4000-8000-000000000011', 'Retrait confirme', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait', 'retirer de nouveau apres retablir : fait');
END
$retablir$;

-- ---------------------------------------------------------------------------
-- 6. K3 : l'identite
-- ---------------------------------------------------------------------------
DO $k3$
DECLARE
  v_r jsonb;
  v_mat text;
BEGIN
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  SELECT immutable_id INTO v_mat FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000011';
  -- La mere au prenom d'une de ses enfants (cas des candidats) : on corrige le titulaire.
  UPDATE public.profiles SET first_name = 'Amina' WHERE id = 'ce000000-0000-4000-8000-000000000011';
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000011', 'Mariama', NULL, NULL, NULL, 'Compte de tuteur au nom de l''enfant', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r #> '{donnees,champsChanges}' = '["prenom"]'::jsonb,
    'K3 : le prenom du tuteur est corrige, champsChanges = [prenom]');
  PERFORM pg_temp.vrai((SELECT first_name = 'Mariama' AND immutable_id = v_mat FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000011')
    AND (SELECT first_name = 'Amina' FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000012')
    AND (SELECT nom_complet = 'Mariama Test' FROM public.candidatures WHERE id = 'ce0000d1-0000-4000-8000-000000000001')
    AND (SELECT prenom = 'Mariama' FROM public.candidature_apprenants WHERE profil_eleve_id = 'ce000000-0000-4000-8000-000000000011'),
    'K3 : le matricule et l''enfant ne bougent pas, les noms de la demande suivent');
  -- Nom et genre d'un enfant sans classe : le compte d'identite suit, la demande aussi.
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000052', 'Nour', 'Accueil-Bis', 'male', 2016, 'Genre mal saisi', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r #> '{donnees,champsChanges}') @> '["nom", "genre", "annee_naissance"]'::jsonb,
    'K3 : nom, genre et annee d''un enfant sans classe');
  PERFORM pg_temp.vrai((SELECT raw_app_meta_data ->> 'gender' = 'male' AND raw_app_meta_data ->> 'child_of' IS NOT NULL
                          FROM auth.users WHERE id = 'ce000000-0000-4000-8000-000000000052')
    AND (SELECT annee_naissance = 2016 FROM public.student_profiles WHERE profile_id = 'ce000000-0000-4000-8000-000000000052')
    AND (SELECT gender = 'male' AND last_name = 'Accueil-Bis' FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000052'),
    'K3 : profil, annee et compte d''identite de l''enfant mis a jour');
  -- Le genre contredit la classe (garcons) : refus.
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000013', NULL, NULL, 'female', NULL, 'Genre', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'classe_incompatible' AND (v_r #>> '{params,classe}') = 'ce0000c1-0000-4000-8000-000000000003',
    'K3 : refus classe_incompatible (classe d''hommes)');
  PERFORM pg_temp.vrai((SELECT gender = 'male' FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000013'), 'K3 : un refus n''ecrit rien');
  -- Rien a changer, parametres invalides, annee sans profil d'eleve.
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000031', NULL, NULL, NULL, NULL, 'Rien', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'rien_a_changer', 'K3 : tout vide = rien_a_changer');
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000031', 'Brahim', NULL, NULL, NULL, 'Meme valeur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'rien_a_changer', 'K3 : meme valeur = rien_a_changer');
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000031', NULL, NULL, 'autre', NULL, 'Genre', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'genre', 'K3 : genre invalide');
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000031', '  ', NULL, NULL, NULL, 'Prenom vide', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'prenom', 'K3 : prenom blanc invalide');
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000031', NULL, NULL, NULL, 1980, 'Annee sans fiche', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'annee_naissance',
    'K3 : une annee sans profil d''eleve est refusee (aucune valeur devinee)');
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000052', NULL, NULL, NULL, 1990, 'Annee d''adulte pour un enfant', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'annee_naissance',
    'K3 : une annee d''adulte est refusee pour un mineur');
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000043', NULL, NULL, NULL, date_part('year', now())::int - 9, 'Annee d''enfant pour un adulte', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'annee_naissance',
    'K3 : une annee d''enfant est refusee pour un adulte');
  v_r := public.corriger_identite('ce000000-0000-4000-8000-000000000005', 'Prof', NULL, NULL, NULL, 'Un enseignant', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'etat_incompatible', 'K3 : un enseignant n''est pas concerne');
  -- Notification a l'adulte lui-meme ; aux tuteurs pour un enfant.
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = 'ce000000-0000-4000-8000-000000000011'
                                 AND n.evenement = 'compte_corrige' AND n.params ->> 'nature' = 'identite')
    AND EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire IN ('ce000000-0000-4000-8000-000000000021', 'ce000000-0000-4000-8000-000000000022')
                  AND n.evenement = 'compte_corrige' AND n.params ->> 'nature' = 'identite'
                  AND n.params ->> 'prenom' = 'Nour')
    AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = 'ce000000-0000-4000-8000-000000000052' AND n.evenement = 'compte_corrige'),
    'K3 : l''adulte est prevenu, les tuteurs pour un enfant, jamais l''enfant');
END
$k3$;

-- ---------------------------------------------------------------------------
-- 7. K4 a : ajouter un enfant
-- ---------------------------------------------------------------------------
DO $k4a$
DECLARE
  v_r jsonb;
  v_r2 jsonb;
  v_k uuid := gen_random_uuid();
  v_enfant uuid;
  v_annee integer := date_part('year', now())::integer;
BEGIN
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Aicha', 'Test', 'female', v_annee - 8, 'debut_lettres',
                                       'Famille oubliee a l''inscription', v_k);
  v_enfant := (v_r #>> '{donnees,eleve}')::uuid;
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND v_enfant IS NOT NULL
    AND (v_r #>> '{donnees,matricule}') IS NOT NULL AND v_r #>> '{donnees,foyer}' = 'ce0000ff-0000-4000-8000-000000000001', 'K4a : enfant ajoute, matricule rendu');
  PERFORM pg_temp.vrai((SELECT role = 'student' AND household_id = 'ce0000ff-0000-4000-8000-000000000001' AND first_name = 'Aicha'
                              AND last_name = 'Test' AND gender = 'female' AND immutable_id = v_r #>> '{donnees,matricule}'
                          FROM public.profiles WHERE id = v_enfant)
    AND (SELECT student_type = 'minor' AND annee_naissance = v_annee - 8 AND niveau_declare = 'debut_lettres' AND deleted_at IS NULL
           FROM public.student_profiles WHERE profile_id = v_enfant)
    AND (SELECT raw_app_meta_data ->> 'child_of' = 'ce000000-0000-4000-8000-000000000011' AND raw_app_meta_data ->> 'gender' = 'female'
           FROM auth.users WHERE id = v_enfant), 'K4a : profil, fiche, annee, niveau et compte d''identite de l''enfant');
  PERFORM pg_temp.vrai((SELECT immutable_id FROM public.profiles WHERE id = v_enfant) IS NOT NULL
    AND EXISTS (SELECT 1 FROM private.person_registrations r WHERE r.profile_id = v_enfant), 'K4a : matricule attribue et enregistre');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = 'ce000000-0000-4000-8000-000000000011'
                                 AND n.evenement = 'enfant_ajoute' AND n.destination = '/tuteur')
    AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = v_enfant AND n.evenement = 'enfant_ajoute'),
    'K4a : les tuteurs sont prevenus, jamais l''enfant');
  -- Les claims de l'appelant sont rendus (la fonction endosse le titulaire le temps de l'appel).
  PERFORM pg_temp.vrai(auth.uid() = 'ce000000-0000-4000-8000-000000000001' AND public.app_role() = 'admin',
    'K4a : les claims de la direction sont rendus');
  -- Rejeu.
  v_r2 := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Aicha', 'Test', 'female', v_annee - 8, 'debut_lettres',
                                        'Famille oubliee a l''inscription', v_k);
  PERFORM pg_temp.vrai((v_r2 ->> 'rejoue')::boolean AND v_r2 #>> '{donnees,eleve}' = v_enfant::text
    AND (SELECT count(*) FROM public.profiles WHERE household_id = 'ce0000ff-0000-4000-8000-000000000001' AND first_name = 'Aicha') = 1,
    'K4a : meme cle, meme enfant, aucun doublon');
  -- Refus.
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'aicha', 'Test', 'female', v_annee - 8, NULL, 'Doublon', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'doublon_probable' AND v_r #>> '{params,eleve}' = v_enfant::text, 'K4a : refus doublon_probable (nouvelle cle)');
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Zaid', 'Test', 'male', v_annee - 3, NULL, 'Trop jeune', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'age_hors_bornes', 'K4a : refus age_hors_bornes (3 ans)');
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Zaid', 'Test', 'male', v_annee - 20, NULL, 'Adulte', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'age_hors_bornes', 'K4a : refus age_hors_bornes (20 ans)');
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Mariama', 'Test', 'female', v_annee - 8, NULL, 'Prenom du titulaire', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'prenom_du_titulaire', 'K4a : refus prenom_du_titulaire');
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000005', 'Hana', 'Test', 'female', v_annee - 8, NULL, 'Foyer sans enfant', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean, 'K4a : un foyer sans enfant accepte son premier enfant');
  UPDATE public.households SET primary_guardian_id = NULL WHERE id = 'ce0000ff-0000-4000-8000-000000000005';
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000005', 'Hana', 'Test', 'female', v_annee - 8, NULL, 'Sans titulaire', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'foyer_sans_titulaire', 'K4a : refus foyer_sans_titulaire');
  UPDATE public.households SET primary_guardian_id = 'ce000000-0000-4000-8000-000000000061' WHERE id = 'ce0000ff-0000-4000-8000-000000000005';
  v_r := public.ajouter_enfant_famille(gen_random_uuid(), 'Hana', 'Test', 'female', v_annee - 8, NULL, 'Foyer inconnu', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'introuvable' AND v_r #>> '{params,cible}' = 'foyer', 'K4a : refus introuvable (foyer)');
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Omar', 'Test', 'x', v_annee - 8, NULL, 'Genre', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'genre', 'K4a : genre invalide');
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Omar', 'Test', 'male', v_annee - 8, 'inconnu', 'Niveau', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'niveau', 'K4a : niveau invalide');
  -- Dette de la famille : refus.
  INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif)
  VALUES ('ce0000ff-0000-4000-8000-000000000001', 1000, 'USD', 'frais_contestation_perdue');
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Omar', 'Test', 'male', v_annee - 8, NULL, 'Dette', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'dette_famille', 'K4a : refus dette_famille');
  PERFORM pg_temp.vrai((SELECT count(*) FROM auth.users WHERE email LIKE 'eleve-%@%') = 2,
    'K4a : aucun compte d''identite orphelin apres les refus (Aicha et Hana seulement)');
  UPDATE public.dettes_famille SET reglee_le = now(), regle_motif = 'Fixture' WHERE household_id = 'ce0000ff-0000-4000-8000-000000000001';
  -- Une erreur imprevue de la fonction existante : code nomme a l'ecran, message au journal, aucun compte orphelin.
  CREATE FUNCTION pg_temp.explose() RETURNS trigger LANGUAGE plpgsql AS $f$ BEGIN RAISE EXCEPTION 'explosion de test'; END $f$;
  CREATE TRIGGER zz_explose BEFORE INSERT ON public.student_profiles FOR EACH ROW EXECUTE FUNCTION pg_temp.explose();
  v_r := public.ajouter_enfant_famille('ce0000ff-0000-4000-8000-000000000001', 'Omar', 'Test', 'male', v_annee - 8, NULL, 'Erreur imprevue', gen_random_uuid());
  DROP TRIGGER zz_explose ON public.student_profiles;
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'etat_incompatible' AND v_r #>> '{params,etat}' = 'creation_refusee'
    AND NOT (v_r ->> 'ok')::boolean AND v_r::text NOT LIKE '%explosion%'
    AND EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'ajouter_enfant_famille' AND j.issue = 'refuse'
                  AND j.details ->> 'erreur' LIKE '%explosion de test%')
    AND (SELECT count(*) FROM auth.users WHERE email LIKE 'eleve-%@%') = 2,
    'K4a : le message de l''erreur va au journal, pas a l''ecran, et aucun compte d''identite n''est laisse');
END
$k4a$;

-- ---------------------------------------------------------------------------
-- 8. K4 b : rattacher un enfant a la bonne famille
-- ---------------------------------------------------------------------------
CREATE TEMP TABLE ctx4 AS SELECT
  (SELECT authorization_version FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000051') AS v_kc,
  (SELECT immutable_id FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000051') AS mat_kc;

DO $k4b$
DECLARE
  v_c ctx4;
  v_r jsonb;
  v_a jsonb;
  v_jeton_ancien jsonb;
  v_jeton jsonb;
BEGIN
  SELECT * INTO v_c FROM ctx4;
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  -- Refus d'abord.
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000041', 'ce0000ff-0000-4000-8000-000000000002', 'Un adulte', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'pas_enfant', 'K4b : refus pas_enfant');
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000003', 'Deja la', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_fait', 'K4b : meme foyer = deja_fait');
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', gen_random_uuid(), 'Foyer inconnu', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'introuvable' AND v_r #>> '{params,cible}' = 'foyer', 'K4b : refus introuvable (foyer)');
  UPDATE public.households SET primary_guardian_id = NULL WHERE id = 'ce0000ff-0000-4000-8000-000000000005';
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000005', 'Sans titulaire', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'foyer_sans_titulaire', 'K4b : refus foyer_sans_titulaire');
  UPDATE public.households SET primary_guardian_id = 'ce000000-0000-4000-8000-000000000061' WHERE id = 'ce0000ff-0000-4000-8000-000000000005';
  -- Une seance en cours de l'enfant : refus.
  -- SCENARIOS-ROUGES (11/12/2026) : le declencheur de 0055 a materialise les seances de sa classe (vendredi 17 h,
  -- Paris) ; rejoue un vendredi a cette heure, l'une d'elles chevauchait la seance posee ici (« chevauchement de
  -- sessions pour le meme profil »). Celle qui chevauche est retiree (deleted_at), annule a la fin. Un mardi vers
  -- 17 h UTC (22/12/2026), c'etait la seance d'une autre classe du meme enseignant : elle aussi est retiree.
  UPDATE public.sessions SET deleted_at = now()
   WHERE (groupe_id = 'ce0000c1-0000-4000-8000-000000000005' OR teacher_id = 'ce000000-0000-4000-8000-000000000006')
     AND deleted_at IS NULL
     AND tstzrange(started_at, ended_at) && tstzrange(now() - interval '5 minutes', now() + interval '55 minutes');
  INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type)
  VALUES ('ce0000e1-0000-4000-8000-000000000009', 'ce000000-0000-4000-8000-000000000006',
          now() - interval '5 minutes', now() + interval '55 minutes', 'in_progress', 'standard');
  INSERT INTO public.session_participants (session_id, profile_id, role)
  VALUES ('ce0000e1-0000-4000-8000-000000000009', 'ce000000-0000-4000-8000-000000000051', 'student');
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000002', 'Pendant la seance', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'seance_en_cours', 'K4b : refus seance_en_cours');
  UPDATE public.sessions SET status = 'ended' WHERE id = 'ce0000e1-0000-4000-8000-000000000009';
  -- Frere et soeur dans la meme classe : refus.
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES ('ce0000c1-0000-4000-8000-000000000005', 'ce000000-0000-4000-8000-000000000052');
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000002', 'Meme classe', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'fratrie_meme_classe', 'K4b : refus fratrie_meme_classe');
  UPDATE public.groupe_membres SET left_at = now(), left_by = 'ce000000-0000-4000-8000-000000000001', left_reason = 'Fixture'
   WHERE student_id = 'ce000000-0000-4000-8000-000000000052';
  -- Dette de la famille d'accueil : refus.
  INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif)
  VALUES ('ce0000ff-0000-4000-8000-000000000002', 500, 'USD', 'frais_contestation_perdue');
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000002', 'Dette', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'dette_famille', 'K4b : refus dette_famille');
  UPDATE public.dettes_famille SET reglee_le = now(), regle_motif = 'Fixture' WHERE household_id = 'ce0000ff-0000-4000-8000-000000000002';
  PERFORM pg_temp.vrai((SELECT household_id = 'ce0000ff-0000-4000-8000-000000000003' FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000051'),
    'K4b : les refus n''ont rien ecrit');

  -- Le geste. La tablette de l'ancienne famille est appairee a l'enfant.
  INSERT INTO public.devices (profile_id, device_fingerprint, platform, token_hash)
  VALUES ('ce000000-0000-4000-8000-000000000051', 'ge-comptes-tablette', 'web', 'hash-de-test');
  v_a := public.apercu_correction('rattacher_enfant_famille', 'ce000000-0000-4000-8000-000000000051',
    jsonb_build_object('foyer', 'ce0000ff-0000-4000-8000-000000000002'));
  PERFORM pg_temp.vrai((v_a ->> 'possible')::boolean AND (v_a #>> '{effets,facturesAnnulees}')::int = 1
    AND v_a #>> '{effets,factureMoisCourant,statut}' = 'a_financer'
    AND (v_a #>> '{effets,facturesFuturesFinancees}')::int = 0, 'K4b : l''apercu rend la facture du mois et les factures financees restees a l''ancien foyer');
  v_jeton_ancien := public.custom_access_token_hook(jsonb_build_object('user_id', 'ce000000-0000-4000-8000-000000000051',
    'claims', jsonb_build_object('sub', 'ce000000-0000-4000-8000-000000000051'))) -> 'claims';
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000002',
                                         'Enfant inscrit dans la famille d''un autre', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND v_r #>> '{donnees,ancienFoyer}' = 'ce0000ff-0000-4000-8000-000000000003'
    AND v_r #>> '{donnees,foyer}' = 'ce0000ff-0000-4000-8000-000000000002' AND (v_r #>> '{donnees,facturesAnnulees}')::int = 1,
    'K4b : fait, ancien et nouveau foyer rendus');
  PERFORM pg_temp.vrai((SELECT household_id = 'ce0000ff-0000-4000-8000-000000000002' AND immutable_id = v_c.mat_kc
                          FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000051')
    AND (SELECT raw_app_meta_data ->> 'child_of' = 'ce000000-0000-4000-8000-000000000021' FROM auth.users WHERE id = 'ce000000-0000-4000-8000-000000000051'),
    'K4b : foyer, compte d''identite (child_of) et matricule');
  -- Le jeton.
  PERFORM pg_temp.vrai((SELECT authorization_version FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000051') = v_c.v_kc + 1,
    'K4b : authorization_version de l''enfant a augmente');
  PERFORM set_config('request.jwt.claim.sub', 'ce000000-0000-4000-8000-000000000051', true);
  PERFORM set_config('test.uid', 'ce000000-0000-4000-8000-000000000051', true);
  PERFORM set_config('request.jwt.claims', v_jeton_ancien::text, true);
  PERFORM set_config('test.jwt', v_jeton_ancien::text, true);
  PERFORM pg_temp.vrai(NOT public.rech_session_autorisee(), 'K4b : l''ancien jeton de l''enfant est rejete');
  v_jeton := public.custom_access_token_hook(jsonb_build_object('user_id', 'ce000000-0000-4000-8000-000000000051',
    'claims', jsonb_build_object('sub', 'ce000000-0000-4000-8000-000000000051'))) -> 'claims';
  PERFORM pg_temp.vrai(v_jeton #>> '{app_metadata,household_id}' = 'ce0000ff-0000-4000-8000-000000000002', 'K4b : le nouveau jeton porte le nouveau foyer');
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  -- Les factures.
  PERFORM pg_temp.vrai((SELECT statut = 'annulee' FROM public.factures_mensuelles WHERE id = 'ce0000f1-0000-4000-8000-000000000005')
    AND (SELECT statut = 'a_financer' AND household_id = 'ce0000ff-0000-4000-8000-000000000003'
           FROM public.factures_mensuelles WHERE id = 'ce0000f1-0000-4000-8000-000000000004'),
    'K4b : facture a venir annulee (sera emise de nouveau au bon foyer), facture du mois courant intacte');
  -- Les appareils appaires de l'ancienne famille sont revoques (mise a jour : la ligne reste).
  PERFORM pg_temp.vrai((SELECT revoked_at IS NOT NULL AND token_hash IS NULL FROM public.devices WHERE device_fingerprint = 'ge-comptes-tablette')
    AND (v_r #>> '{donnees,appareilsRevoques}')::int = 1, 'K4b : la tablette de l''ancienne famille est revoquee, la ligne reste');
  PERFORM pg_temp.vrai(v_r #>> '{donnees,factureMoisCourant,statut}' = 'a_financer'
    AND (v_r #>> '{donnees,facturesFuturesFinancees}')::int = 0, 'K4b : la reponse rend la facture du mois restee a l''ancien foyer');
  PERFORM pg_temp.vrai((SELECT avant #>> '{annule,factures,0}' = 'ce0000f1-0000-4000-8000-000000000005'
                               AND (avant #>> '{annule,appareils_revoques}')::int = 1
                               AND avant #>> '{annule,ancien_foyer}' = 'ce0000ff-0000-4000-8000-000000000003'
                          FROM private.corrections_comptes WHERE profile_id = 'ce000000-0000-4000-8000-000000000051'
                            AND geste = 'rattacher_enfant_famille'), 'K4b : l''avant garde les factures annulees, les appareils et l''ancien foyer');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'compte_corrige' AND params ->> 'nature' = 'famille'
                                 AND destinataire = 'ce000000-0000-4000-8000-000000000001'
                                 AND destination = '/admin/eleves/ce000000-0000-4000-8000-000000000051'),
    'K4b : la direction est prevenue qu''un enfant a ete deplace');
  -- Notifications.
  PERFORM pg_temp.vrai((SELECT foyer_id = 'ce0000ff-0000-4000-8000-000000000002' FROM public.notifications
                         WHERE destinataire = 'ce000000-0000-4000-8000-000000000051' AND evenement = 'seance_annulee'),
    'K4b : les notifications non lues de l''enfant suivent sa famille');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'compte_corrige' AND params ->> 'nature' = 'famille'
                                 AND destinataire = 'ce000000-0000-4000-8000-000000000021')
    AND EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'compte_corrige' AND params ->> 'nature' = 'famille'
                  AND destinataire = 'ce000000-0000-4000-8000-000000000031')
    AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'compte_corrige' AND destinataire = 'ce000000-0000-4000-8000-000000000051'),
    'K4b : les tuteurs des deux foyers sont prevenus, jamais l''enfant');
  -- Rejeu : deja_fait.
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000002', 'Encore', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_fait', 'K4b : nouvelle cle, meme direction : deja_fait');
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000002', 'admin');
  v_r := public.rattacher_enfant_famille('ce000000-0000-4000-8000-000000000051', 'ce0000ff-0000-4000-8000-000000000002', 'Encore', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'deja_decide', 'K4b : une autre personne : deja_decide');
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
END
$k4b$;

-- ---------------------------------------------------------------------------
-- 9. K5 : mineur ou adulte
-- ---------------------------------------------------------------------------
DO $k5$
DECLARE
  v_r jsonb;
  v_annee integer := date_part('year', now())::integer;
  v_mat text;
  v_k uuid := gen_random_uuid();
BEGIN
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  -- Vague 1 : un mineur ne devient pas adulte (la vraie bascule est un lot de la vague 2).
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000013', 'autonomous', v_annee - 20, 'Piece vue', 'Majeur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'majorite_vague_2' AND NOT (v_r ->> 'ok')::boolean, 'K5 : mineur vers adulte refuse en vague 1 (majorite_vague_2)');
  PERFORM pg_temp.vrai((SELECT student_type = 'minor' AND annee_naissance IS NULL FROM public.student_profiles WHERE profile_id = 'ce000000-0000-4000-8000-000000000013'),
    'K5 : le refus n''ecrit rien');
  PERFORM pg_temp.vrai((public.apercu_correction('changer_type_eleve', 'ce000000-0000-4000-8000-000000000013',
    jsonb_build_object('type', 'autonomous', 'annee_naissance', v_annee - 20)) #>> '{blocage,code}') = 'majorite_vague_2', 'K5 : l''apercu dit la meme chose');
  -- Parametres.
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000013', 'autonomous', v_annee - 12, 'Piece vue', 'Majeur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'annee_naissance', 'K5 : une annee d''enfant ne fait pas un adulte');
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000043', 'minor', v_annee - 12, 'x', 'Mineur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'preuve', 'K5 : la preuve est obligatoire');
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000043', 'autre', v_annee - 20, 'Piece vue', 'Majeur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'type', 'K5 : type invalide');
  -- Adulte vers mineur : refus.
  UPDATE public.households SET primary_guardian_id = NULL WHERE id = 'ce0000ff-0000-4000-8000-000000000006';
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000062', 'minor', v_annee - 10, 'Piece vue', 'Mineur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'tuteur_requis', 'K5 : refus tuteur_requis (aucun tuteur dans son foyer)');
  INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
  VALUES ('ce000000-0000-4000-8000-000000000061', 'autonomous', 'standard', 'allowed'),
         ('ce000000-0000-4000-8000-000000000022', 'autonomous', 'standard', 'allowed');
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000061', 'minor', NULL, 'Piece vue', 'Mineur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'est_titulaire', 'K5 : refus est_titulaire (un titulaire ne devient pas mineur)');
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000022', 'minor', NULL, 'Piece vue', 'Mineur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'est_tuteur', 'K5 : refus est_tuteur (un compte tuteur ne devient pas mineur)');
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES ('ce0000c1-0000-4000-8000-000000000004', 'ce000000-0000-4000-8000-000000000043');
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000043', 'minor', v_annee - 12, 'Piece vue', 'Mineur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'classe_incompatible', 'K5 : refus classe_incompatible (classe d''adultes)');
  PERFORM pg_temp.vrai((SELECT student_type = 'autonomous' FROM public.student_profiles WHERE profile_id = 'ce000000-0000-4000-8000-000000000043'),
    'K5 : un refus n''ecrit rien');
  UPDATE public.groupe_membres SET left_at = now(), left_by = 'ce000000-0000-4000-8000-000000000001', left_reason = 'Fixture'
   WHERE student_id = 'ce000000-0000-4000-8000-000000000043' AND left_at IS NULL;
  -- Le geste : un adulte inscrit comme eleve est en fait un enfant, avec un tuteur dans son foyer.
  SELECT immutable_id INTO v_mat FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000043';
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000043', 'minor', v_annee - 12, 'Piece d''identite vue par la direction', 'Saisi adulte par erreur', v_k);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND v_r #>> '{donnees,effetPrix}' = 'prochaine_facture', 'K5 : fait, effet sur le prix a la prochaine facture');
  PERFORM pg_temp.vrai((SELECT student_type = 'minor' AND annee_naissance = v_annee - 12 FROM public.student_profiles
                         WHERE profile_id = 'ce000000-0000-4000-8000-000000000043')
    AND (SELECT immutable_id = v_mat FROM public.profiles WHERE id = 'ce000000-0000-4000-8000-000000000043')
    AND (SELECT preuve = 'Piece d''identite vue par la direction' FROM private.corrections_comptes WHERE cle = v_k)
    AND private.com_est_mineur('ce000000-0000-4000-8000-000000000043'), 'K5 : type, annee, preuve gardee, matricule inchange, messagerie des mineurs');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'compte_corrige' AND params ->> 'nature' = 'type'
                                 AND destinataire = 'ce000000-0000-4000-8000-000000000021'), 'K5 : les tuteurs sont prevenus');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'compte_corrige' AND params ->> 'nature' = 'type'
                                 AND destinataire = 'ce000000-0000-4000-8000-000000000001'
                                 AND destination = '/admin/eleves/ce000000-0000-4000-8000-000000000043'),
    'K5 : la direction est prevenue qu''un eleve a ete reclasse');
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000043', 'minor', v_annee - 12, 'Encore', 'Majeur', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_fait', 'K5 : deja_fait');
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000002', 'admin');
  v_r := public.changer_type_eleve('ce000000-0000-4000-8000-000000000043', 'minor', v_annee - 12, 'Encore', 'Majeur', gen_random_uuid());
  PERFORM pg_temp.vrai(v_r ->> 'code' = 'deja_decide', 'K5 : une autre personne : deja_decide');
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
END
$k5$;

-- ---------------------------------------------------------------------------
-- 10. apercu_correction : meme verdict que le geste
-- ---------------------------------------------------------------------------
DO $apercu$
DECLARE
  v_a jsonb;
  v_n bigint;
  v_annee integer := date_part('year', now())::integer;
BEGIN
  PERFORM pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
  SELECT count(*) INTO v_n FROM private.ge_journal;
  v_a := public.apercu_correction('changer_eleve_en_tuteur', 'ce000000-0000-4000-8000-000000000013');
  PERFORM pg_temp.vrai(NOT (v_a ->> 'possible')::boolean AND v_a #>> '{blocage,code}' = 'pas_adulte', 'apercu : meme blocage que le geste (pas_adulte)');
  v_a := public.apercu_correction('corriger_identite', 'ce000000-0000-4000-8000-000000000013', '{"genre": "female"}'::jsonb);
  PERFORM pg_temp.vrai(NOT (v_a ->> 'possible')::boolean AND v_a #>> '{blocage,code}' = 'classe_incompatible', 'apercu : identite, meme blocage que le geste (classe de garcons)');
  v_a := public.apercu_correction('ajouter_enfant_famille', 'ce0000ff-0000-4000-8000-000000000001',
    jsonb_build_object('prenom', 'Yusuf', 'genre', 'male', 'annee_naissance', v_annee - 9));
  PERFORM pg_temp.vrai(NOT (v_a ->> 'possible')::boolean AND v_a #>> '{blocage,code}' = 'doublon_probable', 'apercu : ajout d''un doublon');
  v_a := public.apercu_correction('rattacher_enfant_famille', 'ce000000-0000-4000-8000-000000000012',
    jsonb_build_object('foyer', 'ce0000ff-0000-4000-8000-000000000002'));
  PERFORM pg_temp.vrai(v_a ->> 'geste' = 'rattacher_enfant_famille', 'apercu : rattachement');
  v_a := public.apercu_correction('geste_inconnu', 'ce000000-0000-4000-8000-000000000013');
  PERFORM pg_temp.vrai(NOT (v_a ->> 'possible')::boolean AND v_a #>> '{blocage,code}' = 'parametre_invalide', 'apercu : geste inconnu');
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.ge_journal) = v_n, 'apercu : rien n''est ecrit');
END
$apercu$;

-- ---------------------------------------------------------------------------
-- 11. Un appel reel par le role authenticated, puis rien n'est supprime
-- ---------------------------------------------------------------------------
SELECT pg_temp.moi('ce000000-0000-4000-8000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
DO $role$
DECLARE
  v_r jsonb;
BEGIN
  v_r := public.apercu_correction('retablir_profil_eleve', 'ce000000-0000-4000-8000-000000000011');
  PERFORM pg_temp.vrai(v_r ->> 'geste' = 'retablir_profil_eleve', 'appel par le role authenticated');
END
$role$;
RESET ROLE;

DO $rien_supprime$
DECLARE
  v_a avant_comptes;
BEGIN
  SELECT * INTO v_a FROM avant_comptes;
  PERFORM pg_temp.vrai((SELECT count(*) FROM public.profiles) >= v_a.profils + 2
    AND (SELECT count(*) FROM public.student_profiles) >= v_a.eleves
    AND (SELECT count(*) FROM public.groupe_membres) >= v_a.membres
    AND (SELECT count(*) FROM public.factures_mensuelles) >= v_a.factures
    AND (SELECT count(*) FROM public.candidatures) = v_a.demandes
    AND (SELECT count(*) FROM public.candidature_apprenants) = v_a.apprenants
    AND (SELECT count(*) FROM public.pauses_eleve) >= v_a.pauses
    AND (SELECT count(*) FROM public.households) >= v_a.foyers,
    'rien n''est supprime : aucune table touchee n''a perdu une ligne');
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.corrections_comptes) = (SELECT count(*) FROM private.ge_journal WHERE issue = 'fait' AND geste IN
    ('changer_eleve_en_tuteur', 'retirer_profil_eleve', 'retablir_profil_eleve', 'corriger_identite', 'ajouter_enfant_famille',
     'rattacher_enfant_famille', 'changer_type_eleve')), 'une ligne avant/apres par geste abouti');
END
$rien_supprime$;

ROLLBACK;
SELECT 'GE-COMPTES : tous les scenarios sont verts' AS resultat;
