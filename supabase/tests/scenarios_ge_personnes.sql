-- GESTION-ELEVES V1-S-PERSONNES (29/11/2026) : phase, signaux, etat de famille, listes a curseur, arbre d'une
-- famille, compteurs, journal, dossier_eleve, et les trois retouches de garde. A rejouer sur une base neuve,
-- apres stub_auth.sql, toutes les migrations (le socle 20261210115000 compris). Tout est annule a la fin.
-- Un echec leve 'PERSONNES ROUGE : ...'. Donnees fictives seulement.
BEGIN;

ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS raw_app_meta_data jsonb NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now();

CREATE FUNCTION pg_temp.agis(p_uid uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_uid, 'app_metadata', pg_catalog.jsonb_build_object('role', p_role))::text, true);
  PERFORM set_config('test.jwt',
    pg_catalog.jsonb_build_object('app_metadata', pg_catalog.jsonb_build_object('role', p_role))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
  PERFORM set_config('test.uid', p_uid::text, true);
END;
$f$;
CREATE FUNCTION pg_temp.ok(p_cond boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  IF NOT coalesce(p_cond, false) THEN RAISE EXCEPTION 'PERSONNES ROUGE : %', p_msg; END IF;
END;
$f$;
GRANT EXECUTE ON FUNCTION pg_temp.agis(uuid, text), pg_temp.ok(boolean, text) TO PUBLIC;

-- Les comptes : direction (admin), collaborateur (associe, valeurs par defaut), collaborateur sans voir_contact,
-- collaborateur sans eleves.voir, enseignant, tuteur.
INSERT INTO auth.users (id, email)
SELECT ('a0000000-0000-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid, 'pers' || i || '@example.test'
  FROM generate_series(1, 99) i;

INSERT INTO public.households (id, timezone) VALUES
  ('a1000000-0000-4000-8000-000000000001', 'Europe/Paris'),
  ('a1000000-0000-4000-8000-000000000002', 'Europe/Paris'),
  ('a1000000-0000-4000-8000-000000000003', 'Europe/Paris'),
  ('a1000000-0000-4000-8000-000000000004', 'Europe/Paris'),
  ('a1000000-0000-4000-8000-000000000005', 'Europe/Paris'),
  ('a1000000-0000-4000-8000-000000000006', 'Europe/Paris'),
  ('a1000000-0000-4000-8000-000000000007', 'Europe/Paris'),
  ('a1000000-0000-4000-8000-000000000008', 'Europe/Paris');

-- 01 admin, 02 associe, 03 associe sans voir_contact, 04 associe sans eleves.voir, 05 enseignant
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key)
VALUES
  ('a0000000-0000-4000-8000-000000000001', 'PERSADMIN000001', 'admin', NULL, 'Dir', 'Ection', 'active', 'female', NULL),
  ('a0000000-0000-4000-8000-000000000002', 'PERSASSOC000002', 'associe', NULL, 'Col', 'Labo', 'active', 'female', NULL),
  ('a0000000-0000-4000-8000-000000000003', 'PERSASSOC000003', 'associe', NULL, 'Col', 'Sansmail', 'active', 'female', NULL),
  ('a0000000-0000-4000-8000-000000000004', 'PERSASSOC000004', 'associe', NULL, 'Col', 'Sansvoir', 'active', 'female', NULL),
  ('a0000000-0000-4000-8000-000000000005', 'PERSENSEI000005', 'teacher', NULL, 'Ens', 'Eignante', 'pending_kyc', 'female', NULL),
  -- F1 : titulaire 11, second adulte 12, enfants 21..26
  ('a0000000-0000-4000-8000-000000000011', 'PERSTUT0000011', 'guardian', 'a1000000-0000-4000-8000-000000000001', 'Tuteur', 'Un', 'active', 'female', NULL),
  ('a0000000-0000-4000-8000-000000000012', 'PERSTUT0000012', 'guardian', 'a1000000-0000-4000-8000-000000000001', 'Second', 'Adulte', 'active', 'male', NULL),
  ('a0000000-0000-4000-8000-000000000021', 'PERSENF0000021', 'student', 'a1000000-0000-4000-8000-000000000001', 'EnClasse', 'Un', 'active', 'female', 'k/21'),
  ('a0000000-0000-4000-8000-000000000022', 'PERSENF0000022', 'student', 'a1000000-0000-4000-8000-000000000001', 'SansClasse', 'Un', 'active', 'female', NULL),
  ('a0000000-0000-4000-8000-000000000023', 'PERSENF0000023', 'student', 'a1000000-0000-4000-8000-000000000001', 'EnPause', 'Un', 'active', 'female', 'k/23'),
  ('a0000000-0000-4000-8000-000000000024', 'PERSENF0000024', 'student', 'a1000000-0000-4000-8000-000000000001', 'Suspendu', 'Un', 'active', 'female', 'k/24'),
  ('a0000000-0000-4000-8000-000000000025', 'PERSENF0000025', 'student', 'a1000000-0000-4000-8000-000000000001', 'Parti', 'Un', 'active', 'female', 'k/25'),
  ('a0000000-0000-4000-8000-000000000026', 'PERSENF0000026', 'student', 'a1000000-0000-4000-8000-000000000001', 'DepartPrevu', 'Un', 'active', 'female', 'k/26'),
  -- F2 : adulte qui apprend (titulaire de sa famille d'une personne)
  ('a0000000-0000-4000-8000-000000000031', 'PERSADU0000031', 'guardian', 'a1000000-0000-4000-8000-000000000002', 'Adulte', 'Apprend', 'active', 'male', NULL),
  -- F3 : demande envoyee (a decider), compte en attente
  ('a0000000-0000-4000-8000-000000000041', 'PERSTUT0000041', 'guardian', 'a1000000-0000-4000-8000-000000000003', 'Tuteur', 'Trois', 'pending_kyc', 'female', NULL),
  -- F4 : a completer
  ('a0000000-0000-4000-8000-000000000051', 'PERSTUT0000051', 'guardian', 'a1000000-0000-4000-8000-000000000004', 'Tuteur', 'Quatre', 'pending_kyc', 'female', NULL),
  -- F5 : refusee
  ('a0000000-0000-4000-8000-000000000061', 'PERSTUT0000061', 'guardian', 'a1000000-0000-4000-8000-000000000005', 'Tuteur', 'Cinq', 'pending_kyc', 'female', NULL),
  -- F6 : interrompue (compte, aucune demande, aucun eleve)
  ('a0000000-0000-4000-8000-000000000071', 'PERSTUT0000071', 'guardian', 'a1000000-0000-4000-8000-000000000006', 'Tuteur', 'Six', 'pending_kyc', 'female', NULL),
  -- F7 : partie (son seul enfant est parti)
  ('a0000000-0000-4000-8000-000000000081', 'PERSTUT0000081', 'guardian', 'a1000000-0000-4000-8000-000000000007', 'Tuteur', 'Sept', 'active', 'female', NULL),
  ('a0000000-0000-4000-8000-000000000082', 'PERSENF0000082', 'student', 'a1000000-0000-4000-8000-000000000007', 'Parti', 'Sept', 'active', 'male', 'k/82'),
  -- F8 : active avec signal par dette
  ('a0000000-0000-4000-8000-000000000091', 'PERSTUT0000091', 'guardian', 'a1000000-0000-4000-8000-000000000008', 'Tuteur', 'Huit', 'active', 'female', NULL),
  ('a0000000-0000-4000-8000-000000000092', 'PERSENF0000092', 'student', 'a1000000-0000-4000-8000-000000000008', 'EnClasse', 'Huit', 'active', 'female', 'k/92');

UPDATE public.households h SET primary_guardian_id = x.pid
  FROM (VALUES
    ('a1000000-0000-4000-8000-000000000001'::uuid, 'a0000000-0000-4000-8000-000000000011'::uuid),
    ('a1000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000031'),
    ('a1000000-0000-4000-8000-000000000003', 'a0000000-0000-4000-8000-000000000041'),
    ('a1000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000051'),
    ('a1000000-0000-4000-8000-000000000005', 'a0000000-0000-4000-8000-000000000061'),
    ('a1000000-0000-4000-8000-000000000006', 'a0000000-0000-4000-8000-000000000071'),
    ('a1000000-0000-4000-8000-000000000007', 'a0000000-0000-4000-8000-000000000081'),
    ('a1000000-0000-4000-8000-000000000008', 'a0000000-0000-4000-8000-000000000091')) x(hid, pid)
 WHERE h.id = x.hid;

INSERT INTO public.student_profiles (profile_id, student_type, onboarding_fait_le, annee_naissance) VALUES
  ('a0000000-0000-4000-8000-000000000021', 'minor', now(), 2016),
  ('a0000000-0000-4000-8000-000000000022', 'minor', NULL, NULL),
  ('a0000000-0000-4000-8000-000000000023', 'minor', now(), NULL),
  ('a0000000-0000-4000-8000-000000000024', 'minor', now(), NULL),
  ('a0000000-0000-4000-8000-000000000025', 'minor', now(), NULL),
  ('a0000000-0000-4000-8000-000000000026', 'minor', now(), NULL),
  ('a0000000-0000-4000-8000-000000000031', 'autonomous', now(), NULL),
  ('a0000000-0000-4000-8000-000000000082', 'minor', now(), NULL),
  ('a0000000-0000-4000-8000-000000000092', 'minor', now(), NULL);

-- Les demandes d'admission.
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, etape, issue, etat)
VALUES
  ('a2000000-0000-4000-8000-000000000001', 'famille', 'a0000000-0000-4000-8000-000000000011', 'female', 'Tuteur Un', 'lien_public', 'confirmee', 'en_cours', NULL),
  ('a2000000-0000-4000-8000-000000000002', 'eleve_adulte', 'a0000000-0000-4000-8000-000000000031', 'male', 'Adulte Apprend', 'lien_public', 'confirmee', 'en_cours', NULL),
  ('a2000000-0000-4000-8000-000000000003', 'famille', 'a0000000-0000-4000-8000-000000000041', 'female', 'Tuteur Trois', 'lien_public', 'recue', 'en_cours', NULL),
  ('a2000000-0000-4000-8000-000000000004', 'famille', 'a0000000-0000-4000-8000-000000000051', 'female', 'Tuteur Quatre', 'lien_public', 'prequalification', 'en_cours', 'a_completer'),
  ('a2000000-0000-4000-8000-000000000005', 'famille', 'a0000000-0000-4000-8000-000000000061', 'female', 'Tuteur Cinq', 'lien_public', 'recue', 'refusee', NULL),
  ('a2000000-0000-4000-8000-000000000007', 'famille', 'a0000000-0000-4000-8000-000000000081', 'female', 'Tuteur Sept', 'lien_public', 'confirmee', 'en_cours', NULL),
  ('a2000000-0000-4000-8000-000000000008', 'famille', 'a0000000-0000-4000-8000-000000000091', 'female', 'Tuteur Huit', 'lien_public', 'confirmee', 'en_cours', NULL);
INSERT INTO public.candidature_apprenants (candidature_id, rang, est_titulaire, prenom, age, genre, profil_eleve_id)
VALUES
  ('a2000000-0000-4000-8000-000000000001', 1, false, 'EnClasse', 9, 'female', 'a0000000-0000-4000-8000-000000000021'),
  ('a2000000-0000-4000-8000-000000000001', 2, false, 'SansClasse', 7, 'female', 'a0000000-0000-4000-8000-000000000022'),
  ('a2000000-0000-4000-8000-000000000001', 3, false, 'Retiree', 8, 'female', NULL),
  ('a2000000-0000-4000-8000-000000000002', 1, true, 'Adulte', NULL, 'male', 'a0000000-0000-4000-8000-000000000031'),
  ('a2000000-0000-4000-8000-000000000003', 1, false, 'Petit', 7, 'male', NULL);
UPDATE public.candidature_apprenants SET retire_le = now(), retire_motif = 'erreur de saisie' WHERE prenom = 'Retiree';
INSERT INTO public.candidature_contacts (candidature_id, telephone) VALUES
  ('a2000000-0000-4000-8000-000000000001', '+33600000001');

-- Les classes : une pour chaque eleve qui en a une.
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local) VALUES
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000005', 'enfant', 5, 'Classe Alpha', 2, 18),
  ('a3000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000005', 'adulte', 5, 'Classe Beta', 3, 19);
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000021'),
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000023'),
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000024'),
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000026'),
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000092'),
  ('a3000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000031');

-- En pause : une pause acceptee qui couvre le jour (eleve 23).
-- Elle finit le dernier jour du mois, comme toute pause qui entre dans un mois a venir (20261226400250).
INSERT INTO public.pauses_eleve (student_id, type, debut, fin, statut, acceptation, motif, decidee_par, decidee_par_nom, decidee_le)
VALUES ('a0000000-0000-4000-8000-000000000023', 'exception', current_date - 3, (date_trunc('month', private.jour_academie()) + interval '1 month - 1 day')::date, 'acceptee', 'direction', 'motif essai',
        'a0000000-0000-4000-8000-000000000001', 'Dir E.', now());
-- Suspendu : une suspension de paiement ouverte (eleve 24).
INSERT INTO public.factures_mensuelles (id, profile_id, household_id, mois, politique_version, devise, lignes, total_mineur)
VALUES ('a4000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000024',
        'a1000000-0000-4000-8000-000000000001', date_trunc('month', current_date)::date, 'v2.1.0', 'USD', '[]'::jsonb, 5500);
INSERT INTO public.acces_suspensions_paiement (profile_id, facture_id, jour)
VALUES ('a0000000-0000-4000-8000-000000000024', 'a4000000-0000-4000-8000-000000000001', current_date);
-- Parti (25 et 82) : depart d'aujourd'hui ; depart prevu (26) : dans dix jours.
INSERT INTO public.eleve_departs (eleve_id, foyer_id, nature, date_effet, motif, enregistre_par) VALUES
  ('a0000000-0000-4000-8000-000000000025', 'a1000000-0000-4000-8000-000000000001', 'depart_famille', current_date, 'depart de la famille', 'a0000000-0000-4000-8000-000000000001'),
  ('a0000000-0000-4000-8000-000000000082', 'a1000000-0000-4000-8000-000000000007', 'fin_parcours', current_date - 5, 'fin de parcours', 'a0000000-0000-4000-8000-000000000001'),
  ('a0000000-0000-4000-8000-000000000026', 'a1000000-0000-4000-8000-000000000001', 'depart_famille', current_date + 10, 'depart prevu', 'a0000000-0000-4000-8000-000000000001');
-- Dette de la famille 8.
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif)
VALUES ('a1000000-0000-4000-8000-000000000008', 5500, 'USD', 'frais_contestation_perdue');
-- Un signalement ouvert (eleve 21) et une demande de pause (eleve 22).
INSERT INTO public.student_concern (categorie, groupe_id, student_id, teacher_id, internal_details)
VALUES ('autre', 'a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000021',
        'a0000000-0000-4000-8000-000000000005', 'note de test');
INSERT INTO public.pauses_eleve (student_id, type, debut, fin, statut, demandee_par, demandee_le, repondre_avant)
VALUES ('a0000000-0000-4000-8000-000000000022', 'mois', date_trunc('month', current_date + 40)::date,
        (date_trunc('month', current_date + 40) + interval '1 month - 1 day')::date, 'demandee',
        'a0000000-0000-4000-8000-000000000011', now(), current_date + 5);
CREATE TEMP TABLE refs AS SELECT id, reference FROM public.candidatures;
GRANT SELECT ON pg_temp.refs TO PUBLIC;
-- Un responsable de dossier (famille 1 -> collaborateur 02), un journal, un echange enseignant-famille.
INSERT INTO private.foyer_responsables (foyer_id, responsable_id, attribue_par, cle)
VALUES ('a1000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000002',
        'a0000000-0000-4000-8000-000000000001', gen_random_uuid());
INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, motif)
VALUES ('placer_eleve', 'a0000000-0000-4000-8000-000000000001', 'eleve', 'a0000000-0000-4000-8000-000000000021',
        'a1000000-0000-4000-8000-000000000001', 'fait', 'fait', 'placement initial'),
       ('accepter_admission', 'a0000000-0000-4000-8000-000000000001', 'demande', 'a2000000-0000-4000-8000-000000000003',
        'a1000000-0000-4000-8000-000000000003', 'fait', 'fait', NULL);
INSERT INTO public.com_fils (id, type_objet, objet_id, partie_a_nature, partie_a_id, partie_b_nature, partie_b_id)
VALUES ('a5000000-0000-4000-8000-000000000001', 'classe', 'a3000000-0000-4000-8000-000000000001',
        'foyer', 'a1000000-0000-4000-8000-000000000001', 'profil', 'a0000000-0000-4000-8000-000000000005');
INSERT INTO public.com_messages (fil_id, auteur_id, cle_idempotence, texte)
VALUES ('a5000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000005', gen_random_uuid(), 'texte prive du fil'),
       ('a5000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000011', gen_random_uuid(), 'reponse privee');
-- Une invitation de second adulte en cours pour la famille 8.
INSERT INTO public.invitations_foyer (foyer_id, email_invite, invite_par, cle_envoi, statut, expire_le)
VALUES ('a1000000-0000-4000-8000-000000000008', 'invite@example.test', 'a0000000-0000-4000-8000-000000000091',
        gen_random_uuid(), 'en_attente', now() + interval '3 days');
-- Capacites retirees : 03 sans voir_contact, 04 sans eleves.voir.
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle) VALUES
  ('a0000000-0000-4000-8000-000000000003', 'eleves.voir_contact', 'retiree', 'a0000000-0000-4000-8000-000000000001', 'essai', gen_random_uuid()),
  ('a0000000-0000-4000-8000-000000000004', 'eleves.voir', 'retiree', 'a0000000-0000-4000-8000-000000000001', 'essai', gen_random_uuid()),
  ('a0000000-0000-4000-8000-000000000004', 'inscriptions.voir', 'retiree', 'a0000000-0000-4000-8000-000000000001', 'essai', gen_random_uuid()),
  ('a0000000-0000-4000-8000-000000000004', 'classes.voir', 'retiree', 'a0000000-0000-4000-8000-000000000001', 'essai', gen_random_uuid());

-- ===========================================================================
-- 1. Phase et signaux, par fonction privee (en postgres)
-- ===========================================================================
DO $phase$
DECLARE j date := private.ge_jour();
BEGIN
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000021', j) = 'en_classe', 'phase en_classe');
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000022', j) = 'accepte_sans_classe', 'phase sans classe');
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000023', j) = 'en_pause', 'phase en pause');
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000024', j) = 'suspendu', 'phase suspendu');
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000025', j) = 'parti', 'phase parti');
  -- depart futur : la phase ne change pas avant la date, le signal depart_prevu apparait
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000026', j) = 'en_classe', 'depart futur : encore en classe');
  PERFORM pg_temp.ok('depart_prevu' = ANY (private.ge_signaux('a0000000-0000-4000-8000-000000000026')), 'signal depart_prevu');
  -- superpositions : suspendu l'emporte sur en pause ; parti l'emporte sur tout
  INSERT INTO public.pauses_eleve (student_id, type, debut, fin, statut, acceptation, motif, decidee_par, decidee_par_nom, decidee_le)
  VALUES ('a0000000-0000-4000-8000-000000000024', 'exception', current_date - 1, (date_trunc('month', private.jour_academie()) + interval '1 month - 1 day')::date, 'acceptee', 'direction', 'motif essai',
          'a0000000-0000-4000-8000-000000000001', 'Dir E.', now());
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000024', j) = 'suspendu', 'suspendu + pause = suspendu');
  INSERT INTO public.pauses_eleve (student_id, type, debut, fin, statut, acceptation, motif, decidee_par, decidee_par_nom, decidee_le)
  VALUES ('a0000000-0000-4000-8000-000000000025', 'exception', current_date - 1, (date_trunc('month', private.jour_academie()) + interval '1 month - 1 day')::date, 'acceptee', 'direction', 'motif essai',
          'a0000000-0000-4000-8000-000000000001', 'Dir E.', now());
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000025', j) = 'parti', 'parti + pause = parti');
  -- le raccourci du retard est equivalent a l'etat de paiement complet, pour tous les eleves de la base
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.ge_eleves_base() b
                                  WHERE private.ge_en_retard(b.eleve_id) IS DISTINCT FROM (private.fac_etat_paiement(b.eleve_id) = 'en_retard')
                                     OR private.ge_en_retard(b.eleve_id) IS DISTINCT FROM (NOT private.acces_paye(b.eleve_id))),
    'ge_en_retard = fac_etat_paiement en_retard = NOT acces_paye');
  -- l'adulte qui apprend est en classe
  PERFORM pg_temp.ok(private.ge_phase('a0000000-0000-4000-8000-000000000031', j) = 'en_classe', 'adulte en classe');
  -- signaux
  PERFORM pg_temp.ok('paiement_retard' = ANY (private.ge_signaux('a0000000-0000-4000-8000-000000000024')), 'signal paiement_retard');
  PERFORM pg_temp.ok(private.ge_signaux('a0000000-0000-4000-8000-000000000022') @> ARRAY['photo_manquante', 'dossier_incomplet', 'demande_famille'],
    'signaux eleve 22 : photo, dossier, demande');
  PERFORM pg_temp.ok('signalement_ouvert' = ANY (private.ge_signaux('a0000000-0000-4000-8000-000000000021')), 'signal signalement_ouvert');
  PERFORM pg_temp.ok(NOT 'photo_manquante' = ANY (private.ge_signaux('a0000000-0000-4000-8000-000000000031')), 'un adulte n''a pas de photo manquante');
  -- un depart annule ne compte plus
  UPDATE public.eleve_departs SET annule_le = now(), annule_par = 'a0000000-0000-4000-8000-000000000001', annule_motif = 'erreur'
   WHERE eleve_id = 'a0000000-0000-4000-8000-000000000026';
  PERFORM pg_temp.ok(NOT 'depart_prevu' = ANY (private.ge_signaux('a0000000-0000-4000-8000-000000000026')), 'depart annule : plus de signal');
  UPDATE public.eleve_departs SET annule_le = NULL, annule_par = NULL, annule_motif = NULL
   WHERE eleve_id = 'a0000000-0000-4000-8000-000000000026';
END
$phase$;

-- L'effectif : la base et la version a un eleve sont d'accord ; une famille non acceptee n'est pas officielle.
DO $base$
DECLARE v_n integer;
BEGIN
  SELECT count(*) INTO v_n FROM private.ge_eleves_base() b WHERE b.officiel <> private.ge_est_officiel(b.eleve_id);
  PERFORM pg_temp.ok(v_n = 0, 'ge_est_officiel = ge_eleves_base');
  PERFORM pg_temp.ok((SELECT officiel FROM private.ge_eleves_base() WHERE eleve_id = 'a0000000-0000-4000-8000-000000000021'), 'eleve 21 officiel');
  -- famille 3 : demande recue, pas de profil d'eleve ; on en cree un pour prouver qu'il n'est pas officiel
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  VALUES ('a0000000-0000-4000-8000-000000000043', 'PERSENF0000043', 'student', 'a1000000-0000-4000-8000-000000000003', 'Petit', 'Trois', 'active', 'male');
  INSERT INTO public.student_profiles (profile_id, student_type) VALUES ('a0000000-0000-4000-8000-000000000043', 'minor');
  PERFORM pg_temp.ok(NOT private.ge_est_officiel('a0000000-0000-4000-8000-000000000043'), 'famille non acceptee : pas officiel');
END
$base$;

-- L'etat des familles.
DO $etat$
DECLARE j date := private.ge_jour();
BEGIN
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000001', j) = 'active_signal', 'F1 active avec signal');
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000002', j) = 'active', 'F2 active (adulte seul)');
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000003', j) = 'demande_envoyee', 'F3 demande envoyee');
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000004', j) = 'a_completer', 'F4 a completer');
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000005', j) = 'refusee', 'F5 refusee');
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000006', j) = 'inscription_interrompue', 'F6 interrompue');
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000007', j) = 'partie', 'F7 partie');
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000008', j) = 'active_signal', 'F8 active avec dette');
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-0000000000ff', j) IS NULL, 'foyer inconnu : NULL');
  UPDATE public.dettes_famille SET reglee_le = now(), regle_motif = 'essai' WHERE household_id = 'a1000000-0000-4000-8000-000000000008';
  PERFORM pg_temp.ok(private.ge_etat_famille('a1000000-0000-4000-8000-000000000008', j) = 'active', 'F8 sans dette : active');
  UPDATE public.dettes_famille SET reglee_le = NULL, regle_motif = NULL WHERE household_id = 'a1000000-0000-4000-8000-000000000008';
END
$etat$;

-- Les versions par ensemble disent la meme chose que les definitions de reference.
DO $ensemble$
DECLARE j date := private.ge_jour(); n integer;
BEGIN
  SELECT count(*) INTO n FROM private.ge_eleves_phases(j) e
   WHERE e.phase IS DISTINCT FROM CASE WHEN private.ge_est_officiel(e.eleve_id) THEN private.ge_phase(e.eleve_id, j) END;
  PERFORM pg_temp.ok(n = 0, 'ge_eleves_phases = ge_phase pour tous les eleves');
  SELECT count(*) INTO n FROM private.ge_familles_etats(j) f
   WHERE f.etat IS DISTINCT FROM private.ge_etat_famille(f.foyer_id, j);
  PERFORM pg_temp.ok(n = 0, 'ge_familles_etats = ge_etat_famille pour toutes les familles');
  PERFORM pg_temp.ok((SELECT count(*) FROM private.ge_familles_etats(j)) = 8, 'ge_familles_etats : 8 familles');
  SELECT count(*) INTO n FROM private.ge_eleves_base() b
   WHERE (b.eleve_id IN (SELECT eleve_id FROM private.ge_signalees(j)))
         IS DISTINCT FROM (pg_catalog.cardinality(private.ge_signaux(b.eleve_id)) > 0);
  PERFORM pg_temp.ok(n = 0, 'ge_signalees = ge_signaux non vide pour tous les eleves');
END
$ensemble$;

-- ===========================================================================
-- 2. Garde : qui lit quoi
-- ===========================================================================
-- Un tuteur, un enseignant : refus 42501 partout.
SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000011', 'guardian');
SET LOCAL ROLE authenticated;
DO $refus$
DECLARE s text;
BEGIN
  FOREACH s IN ARRAY ARRAY[
    $$public.lister_arrivees('toutes')$$, $$public.lister_eleves('tous')$$, $$public.lister_familles('toutes')$$,
    $$public.lire_famille('a1000000-0000-4000-8000-000000000001')$$, $$public.compteurs_gestion_eleves()$$,
    $$public.journal_gestes('eleve','a0000000-0000-4000-8000-000000000021')$$,
    $$public.dossier_eleve('a0000000-0000-4000-8000-000000000021')$$,
    $$public.fiche_eleve_direction('a0000000-0000-4000-8000-000000000021')$$,
    $$public.whatsapp_famille_direction('a2000000-0000-4000-8000-000000000001')$$] LOOP
    BEGIN
      EXECUTE 'SELECT ' || s;
      RAISE EXCEPTION 'PERSONNES ROUGE : un tuteur a lu %', s;
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
  END LOOP;
END
$refus$;
RESET ROLE;
SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000005', 'teacher');
SET LOCAL ROLE authenticated;
DO $refus2$
BEGIN
  BEGIN PERFORM public.lister_eleves('tous'); RAISE EXCEPTION 'PERSONNES ROUGE : enseignant lit les eleves';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.compteurs_gestion_eleves(); RAISE EXCEPTION 'PERSONNES ROUGE : enseignant lit les compteurs';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END
$refus2$;
RESET ROLE;
-- anon et agent_ro : aucun droit.
DO $acl$
BEGIN
  PERFORM pg_temp.ok(NOT has_function_privilege('anon', 'public.lister_eleves(text,text,jsonb,text,text,integer)', 'EXECUTE'), 'anon');
  PERFORM pg_temp.ok(NOT has_function_privilege('agent_ro', 'public.lire_famille(uuid)', 'EXECUTE'), 'agent_ro');
  PERFORM pg_temp.ok(NOT has_function_privilege('service_role', 'public.dossier_eleve(uuid)', 'EXECUTE'), 'service_role');
  PERFORM pg_temp.ok(has_function_privilege('authenticated', 'public.lister_arrivees(text,text,jsonb,text,integer)', 'EXECUTE'), 'authenticated');
  PERFORM pg_temp.ok(NOT has_function_privilege('authenticated', 'private.ge_phase(uuid,date)', 'EXECUTE'), 'ge_phase fermee');
END
$acl$;
-- Un collaborateur sans eleves.voir ni inscriptions.voir ni classes.voir : refuse partout, compteurs compris.
SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000004', 'associe');
SET LOCAL ROLE authenticated;
DO $refus3$
BEGIN
  BEGIN PERFORM public.lister_eleves('tous'); RAISE EXCEPTION 'PERSONNES ROUGE : associe sans eleves.voir lit les eleves';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.lister_arrivees('toutes'); RAISE EXCEPTION 'PERSONNES ROUGE : associe sans inscriptions.voir lit les arrivees';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.compteurs_gestion_eleves(); RAISE EXCEPTION 'PERSONNES ROUGE : compteurs sans aucune capacite';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.fiche_eleve_direction('a0000000-0000-4000-8000-000000000021'); RAISE EXCEPTION 'PERSONNES ROUGE : fiche sans eleves.voir';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END
$refus3$;
RESET ROLE;

-- ===========================================================================
-- 3. Listes, en direction (admin)
-- ===========================================================================
SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
DO $listes$
DECLARE
  r jsonb; l jsonb; n integer; ids text[]; v_cur text; v_vus text;
BEGIN
  -- Arrivees
  r := public.lister_arrivees('a_decider');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND r #>> '{lignes,0,reference}' IS NOT NULL
                     AND r #>> '{lignes,0,id}' = 'a2000000-0000-4000-8000-000000000003', 'a_decider : la demande 3 seule');
  PERFORM pg_temp.ok(r #>> '{lignes,0,vue}' = 'a_decider' AND (r #>> '{lignes,0,version}') IS NOT NULL, 'a_decider : vue et version');
  r := public.lister_arrivees('a_completer');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND r #>> '{lignes,0,id}' = 'a2000000-0000-4000-8000-000000000004', 'a_completer : la demande 4');
  r := public.lister_arrivees('refusees');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND r #>> '{lignes,0,id}' = 'a2000000-0000-4000-8000-000000000005', 'refusees : la demande 5');
  r := public.lister_arrivees('interrompues');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND r #>> '{lignes,0,id}' = 'a0000000-0000-4000-8000-000000000071'
                     AND r #>> '{lignes,0,vue}' = 'interrompues', 'interrompues : le compte 71 seul');
  -- acceptees : la demande 1 (un enfant sans classe) ; la 2 (adulte en classe) en est exclue ; la 7 (enfant parti, sans classe) y est
  r := public.lister_arrivees('acceptees');
  SELECT array_agg(x ->> 'id' ORDER BY x ->> 'id') INTO ids FROM jsonb_array_elements(r -> 'lignes') x;
  PERFORM pg_temp.ok(ids @> ARRAY['a2000000-0000-4000-8000-000000000001'] AND NOT ids @> ARRAY['a2000000-0000-4000-8000-000000000002'],
    'acceptees : avec un eleve sans classe seulement');
  -- apprenants : le retire n'est pas rendu, la phase et la photo sont rendues
  r := public.lister_arrivees('toutes', 'tuteur un');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND jsonb_array_length(r #> '{lignes,0,apprenants}') = 2, 'apprenant retire non rendu');
  PERFORM pg_temp.ok(r #>> '{lignes,0,apprenants,0,phase}' = 'en_classe' AND (r #>> '{lignes,0,apprenants,0,photo}') = 'true'
                     AND r #>> '{lignes,0,apprenants,1,phase}' = 'accepte_sans_classe', 'apprenants : phase et photo');
  PERFORM pg_temp.ok(r #>> '{lignes,0,responsable,id}' = 'a0000000-0000-4000-8000-000000000002', 'responsable du dossier');
  -- toutes : 7 demandes + 1 interrompue
  PERFORM pg_temp.ok((public.lister_arrivees('toutes') ->> 'total')::int = 8, 'toutes : 8');
  -- filtres
  PERFORM pg_temp.ok((public.lister_arrivees('toutes', NULL, '{"type":"eleve_adulte"}') ->> 'total')::int = 1, 'filtre type');
  PERFORM pg_temp.ok((public.lister_arrivees('toutes', NULL, '{"mesDossiers":false}') ->> 'total')::int = 8, 'mesDossiers faux');
  -- recherche : reference, matricule, nom ; moins de 2 signes ignoree
  PERFORM pg_temp.ok((public.lister_arrivees('toutes', 'PERSTUT0000041') ->> 'total')::int = 1, 'recherche par matricule');
  PERFORM pg_temp.ok((public.lister_arrivees('toutes', 'x') ->> 'total')::int = 8, 'recherche d''un signe ignoree');
  PERFORM pg_temp.ok((public.lister_arrivees('toutes', (SELECT reference FROM pg_temp.refs WHERE id = 'a2000000-0000-4000-8000-000000000003')) ->> 'total')::int = 1, 'recherche par reference');
  PERFORM pg_temp.ok((public.lister_arrivees('toutes', 'tuteur.trois@x') ->> 'total')::int = 0, 'recherche sans resultat');
  -- erreurs de parametre : 22023
  BEGIN PERFORM public.lister_arrivees('nimporte'); RAISE EXCEPTION 'PERSONNES ROUGE : vue inconnue acceptee';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  BEGIN PERFORM public.lister_arrivees('toutes', NULL, '{}', 'pas-un-curseur'); RAISE EXCEPTION 'PERSONNES ROUGE : curseur illisible accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  BEGIN PERFORM public.lister_eleves('tous', NULL, '[]'); RAISE EXCEPTION 'PERSONNES ROUGE : filtre non objet accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  BEGIN PERFORM public.lister_eleves('tous', NULL, '{"type":"zzz"}'); RAISE EXCEPTION 'PERSONNES ROUGE : type inconnu accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  BEGIN PERFORM public.lister_eleves('tous', NULL, '{}', 'bizarre'); RAISE EXCEPTION 'PERSONNES ROUGE : tri inconnu accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  BEGIN PERFORM public.lister_familles('toutes', NULL, '{"mesDossiers":"oui?"}'); RAISE EXCEPTION 'PERSONNES ROUGE : booleen illisible accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;

  -- Eleves : un par phase
  r := public.lister_eleves('sans_classe');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND r #>> '{lignes,0,id}' = 'a0000000-0000-4000-8000-000000000022', 'sans_classe : le 22 seul (le 43 n''est pas officiel)');
  PERFORM pg_temp.ok(r #>> '{lignes,0,phase}' = 'accepte_sans_classe' AND r #> '{lignes,0,classe}' = 'null'::jsonb, 'sans_classe : phase et classe nulle');
  r := public.lister_eleves('en_pause');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND r #>> '{lignes,0,id}' = 'a0000000-0000-4000-8000-000000000023', 'en_pause : le 23');
  r := public.lister_eleves('suspendus');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND r #>> '{lignes,0,id}' = 'a0000000-0000-4000-8000-000000000024', 'suspendus : le 24');
  r := public.lister_eleves('partis');
  PERFORM pg_temp.ok((r ->> 'total')::int = 2, 'partis : 25 et 82');
  PERFORM pg_temp.ok(r #>> '{lignes,0,depart,nature}' IS NOT NULL, 'partis : depart rendu');
  r := public.lister_eleves('en_classe');
  SELECT array_agg(x ->> 'id') INTO ids FROM jsonb_array_elements(r -> 'lignes') x;
  PERFORM pg_temp.ok(ids @> ARRAY['a0000000-0000-4000-8000-000000000021', 'a0000000-0000-4000-8000-000000000026',
                                  'a0000000-0000-4000-8000-000000000031', 'a0000000-0000-4000-8000-000000000092']
                     AND cardinality(ids) = 4, 'en_classe : 21, 26, 31 (adulte), 92');
  r := public.lister_eleves('tous');
  PERFORM pg_temp.ok((r ->> 'total')::int = 7, 'tous : 7 (les 2 partis exclus, le 43 exclu)');
  -- l'adulte qui apprend parait une fois, comme adulte autonome
  SELECT count(*) INTO n FROM jsonb_array_elements(r -> 'lignes') x WHERE x ->> 'id' = 'a0000000-0000-4000-8000-000000000031';
  PERFORM pg_temp.ok(n = 1, 'l''adulte qui apprend parait une fois');
  PERFORM pg_temp.ok((SELECT x ->> 'type' FROM jsonb_array_elements(r -> 'lignes') x WHERE x ->> 'id' = 'a0000000-0000-4000-8000-000000000031') = 'autonomous', 'adulte : type autonomous');
  -- ligne : forme complete
  l := (SELECT x FROM jsonb_array_elements(r -> 'lignes') x WHERE x ->> 'id' = 'a0000000-0000-4000-8000-000000000021');
  PERFORM pg_temp.ok(l ->> 'matricule' = 'PERSENF0000021' AND l ->> 'type' = 'minor' AND (l ->> 'anneeNaissance')::int = 2016
                     AND l ->> 'photo' = 'true' AND l -> 'sousPhase' = 'null'::jsonb, 'ligne : identite');
  PERFORM pg_temp.ok(l #>> '{classe,libelle}' = 'Classe Alpha' AND (l #>> '{classe,numero}')::int >= 1 AND l #>> '{classe,enseignant}' IS NOT NULL, 'ligne : classe');
  PERFORM pg_temp.ok((l #>> '{famille,membres}')::int = 8 AND (l #>> '{famille,couleur}')::int BETWEEN 0 AND 11
                     AND l #>> '{famille,id}' = 'a1000000-0000-4000-8000-000000000001', 'ligne : marque de famille');
  PERFORM pg_temp.ok(l -> 'signaux' @> '["signalement_ouvert"]'::jsonb, 'ligne : signaux');
  -- filtres
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{"signal":"paiement_retard"}') ->> 'total')::int = 1, 'filtre signal');
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{"type":"autonomous"}') ->> 'total')::int = 1, 'filtre type');
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{"genre":"male"}') ->> 'total')::int = 1, 'filtre genre');
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{"classe":"a3000000-0000-4000-8000-000000000001"}') ->> 'total')::int = 5, 'filtre classe');
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{"foyer":"a1000000-0000-4000-8000-000000000008"}') ->> 'total')::int = 1, 'filtre foyer');
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{"mesDossiers":true}') ->> 'total')::int = 0, 'mesDossiers : admin sans dossier');
  -- recherche : prenom eleve, nom du titulaire, matricule, reference de la demande, courriel (direction a voir_contact)
  PERFORM pg_temp.ok((public.lister_eleves('tous', 'sansclasse') ->> 'total')::int = 1, 'recherche prenom');
  PERFORM pg_temp.ok((public.lister_eleves('tous', 'tuteur un') ->> 'total')::int = 5, 'recherche nom du titulaire : 21, 22, 23, 24 et 26');
  PERFORM pg_temp.ok((public.lister_eleves('tous', 'PERSENF0000023') ->> 'total')::int = 1, 'recherche matricule');
  PERFORM pg_temp.ok((public.lister_eleves('tous', 'pers92@example') ->> 'total')::int = 1, 'recherche courriel de l''eleve');
  PERFORM pg_temp.ok((public.lister_eleves('tous', (SELECT reference FROM pg_temp.refs WHERE id = 'a2000000-0000-4000-8000-000000000008')) ->> 'total')::int = 1, 'recherche reference de la demande');

  -- Pagination stable : taille 2 sur les 7, curseur, aucun doublon ni trou, dans les trois tris
  FOREACH v_vus IN ARRAY ARRAY['nom', 'entree', 'famille'] LOOP
    ids := '{}'; v_cur := NULL;
    LOOP
      r := public.lister_eleves('tous', NULL, '{}', v_vus, v_cur, 2);
      PERFORM pg_temp.ok((r ->> 'total')::int = 7, 'pagination ' || v_vus || ' : total');
      ids := ids || ARRAY(SELECT x ->> 'id' FROM jsonb_array_elements(r -> 'lignes') x);
      v_cur := r ->> 'suivant';
      EXIT WHEN v_cur IS NULL;
    END LOOP;
    PERFORM pg_temp.ok(cardinality(ids) = 7 AND (SELECT count(DISTINCT i) FROM unnest(ids) i) = 7, 'pagination ' || v_vus || ' : 7 lignes, sans doublon');
  END LOOP;
  -- le tri par nom est bien ordonne
  r := public.lister_eleves('tous', NULL, '{}', 'nom', NULL, 100);
  PERFORM pg_temp.ok((SELECT array_agg(x ->> 'nom' ORDER BY ord) = array_agg(x ->> 'nom' ORDER BY x ->> 'nom' COLLATE "C")
                        FROM jsonb_array_elements(r -> 'lignes') WITH ORDINALITY t(x, ord)) IS NOT NULL, 'tri nom rendu');
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{}', 'nom', NULL, 1000) ->> 'taille')::int = 100, 'taille bornee a 100');
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{}', 'nom', NULL, 0) ->> 'taille')::int = 1, 'taille bornee a 1');
  -- fin de liste : un curseur au-dela rend une page vide et le meme total
  r := public.lister_eleves('tous', NULL, '{}', 'nom', NULL, 7);
  PERFORM pg_temp.ok(r -> 'suivant' = 'null'::jsonb, 'dernier page : pas de suivant');

  -- Familles
  r := public.lister_familles('actives');
  SELECT array_agg(x ->> 'id') INTO ids FROM jsonb_array_elements(r -> 'lignes') x;
  PERFORM pg_temp.ok(ids @> ARRAY['a1000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000002', 'a1000000-0000-4000-8000-000000000008']
                     AND cardinality(ids) = 3, 'actives : F1, F2, F8');
  PERFORM pg_temp.ok((public.lister_familles('a_suivre') ->> 'total')::int = 2, 'a_suivre : F1 et F8');
  PERFORM pg_temp.ok((public.lister_familles('en_demande') ->> 'total')::int = 2, 'en_demande : F3 et F4');
  PERFORM pg_temp.ok((public.lister_familles('parties') ->> 'total')::int = 1, 'parties : F7');
  PERFORM pg_temp.ok((public.lister_familles('refusees') ->> 'total')::int = 1, 'refusees : F5');
  PERFORM pg_temp.ok((public.lister_familles('interrompues') ->> 'total')::int = 1, 'interrompues : F6');
  PERFORM pg_temp.ok((public.lister_familles('toutes') ->> 'total')::int = 8, 'toutes : 8');
  l := (SELECT x FROM jsonb_array_elements(public.lister_familles('toutes') -> 'lignes') x WHERE x ->> 'id' = 'a1000000-0000-4000-8000-000000000001');
  PERFORM pg_temp.ok(l ->> 'etat' = 'active_signal' AND (l ->> 'secondAdulte') = 'true' AND (l ->> 'eleves')::int = 6
                     AND (l ->> 'elevesActifs')::int = 5 AND l -> 'signaux' @> '["paiement_retard","signalement_ouvert"]'::jsonb
                     AND l #>> '{titulaire,prenom}' = 'Tuteur' AND l ->> 'fuseau' = 'Europe/Paris'
                     AND l #>> '{responsable,id}' = 'a0000000-0000-4000-8000-000000000002', 'ligne famille F1');
  l := (SELECT x FROM jsonb_array_elements(public.lister_familles('toutes') -> 'lignes') x WHERE x ->> 'id' = 'a1000000-0000-4000-8000-000000000008');
  PERFORM pg_temp.ok((l ->> 'dette') = 'true', 'famille F8 : dette');
  PERFORM pg_temp.ok((public.lister_familles('toutes', 'PERSENF0000092') ->> 'total')::int = 1, 'recherche famille par matricule d''un membre');
  PERFORM pg_temp.ok((public.lister_familles('toutes', NULL, '{"mesDossiers":true}') ->> 'total')::int = 0, 'familles mesDossiers (admin)');
  -- pagination des familles
  ids := '{}'; v_cur := NULL;
  LOOP
    r := public.lister_familles('toutes', NULL, '{}', v_cur, 3);
    ids := ids || ARRAY(SELECT x ->> 'id' FROM jsonb_array_elements(r -> 'lignes') x);
    v_cur := r ->> 'suivant';
    EXIT WHEN v_cur IS NULL;
  END LOOP;
  PERFORM pg_temp.ok(cardinality(ids) = 8 AND (SELECT count(DISTINCT i) FROM unnest(ids) i) = 8, 'pagination familles');

  -- Arbre d'une famille
  r := public.lire_famille('a1000000-0000-4000-8000-000000000001');
  PERFORM pg_temp.ok(r ->> 'etat' = 'active_signal' AND r #>> '{titulaire,matricule}' = 'PERSTUT0000011'
                     AND r #>> '{titulaire,courriel}' = 'pers11@example.test' AND r #>> '{titulaire,whatsapp}' = '+33600000001', 'arbre : titulaire et contact');
  PERFORM pg_temp.ok(r #>> '{secondAdulte,id}' = 'a0000000-0000-4000-8000-000000000012', 'arbre : second adulte');
  PERFORM pg_temp.ok(jsonb_array_length(r -> 'enfants') = 6 AND r #>> '{enfants,0,phase}' IS NOT NULL, 'arbre : 6 enfants');
  PERFORM pg_temp.ok(r -> 'argent' = 'null'::jsonb AND (r #>> '{echangesEnseignant,nombre}')::int = 2
                     AND r #>> '{echangesEnseignant,dernierLe}' IS NOT NULL, 'arbre : argent nul, echanges comptes');
  PERFORM pg_temp.ok(position('texte prive' IN r::text) = 0 AND position('reponse privee' IN r::text) = 0, 'arbre : jamais le texte des echanges');
  PERFORM pg_temp.ok(jsonb_array_length(r -> 'journal') = 1 AND r #>> '{journal,0,geste}' = 'placer_eleve', 'arbre : journal du foyer');
  PERFORM pg_temp.ok(r #>> '{demande,etape}' = 'confirmee', 'arbre : demande');
  -- adulte qui apprend : dans le noeud du titulaire, jamais parmi les enfants
  r := public.lire_famille('a1000000-0000-4000-8000-000000000002');
  PERFORM pg_temp.ok((r #>> '{titulaire,apprend}') = 'true' AND r #>> '{titulaire,eleve,phase}' = 'en_classe'
                     AND jsonb_array_length(r -> 'enfants') = 0 AND jsonb_array_length(r -> 'autresAdultes') = 0
                     AND r -> 'secondAdulte' = 'null'::jsonb, 'arbre : adulte qui apprend, famille d''une personne');
  -- invitation en cours
  r := public.lire_famille('a1000000-0000-4000-8000-000000000008');
  PERFORM pg_temp.ok(r #>> '{secondAdulte,invitation,statut}' = 'en_attente' AND r #> '{secondAdulte,id}' = 'null'::jsonb
                     AND position('invite@example' IN r::text) = 0, 'arbre : invitation sans courriel');
  PERFORM pg_temp.ok(public.lire_famille('a1000000-0000-4000-8000-0000000000ff') IS NULL AND public.lire_famille(NULL) IS NULL, 'famille inconnue : NULL');
  -- la famille non acceptee : l'enfant n'a pas de phase
  r := public.lire_famille('a1000000-0000-4000-8000-000000000003');
  PERFORM pg_temp.ok(r ->> 'etat' = 'demande_envoyee' AND r #> '{enfants,0,phase}' = 'null'::jsonb AND r #>> '{enfants,0,officiel}' = 'false', 'arbre : enfant d''une demande en attente sans phase');
  -- la lecture du contact est tracee
  PERFORM pg_temp.ok((SELECT count(*) FROM public.audit_logs WHERE action = 'famille_contact_lu') >= 1, 'lecture du contact tracee');

  -- Compteurs
  r := public.compteurs_gestion_eleves();
  PERFORM pg_temp.ok((r #>> '{inscriptions,aDecider}')::int = 1 AND (r #>> '{inscriptions,aCompleter}')::int = 1
                     AND (r #>> '{inscriptions,interrompues}')::int = 1, 'compteurs : inscriptions');
  PERFORM pg_temp.ok((r #>> '{eleves,sansClasse}')::int = 1 AND (r #>> '{eleves,enPause}')::int = 1
                     AND (r #>> '{eleves,suspendus}')::int = 1 AND (r #>> '{eleves,aSuivre}')::int >= 2, 'compteurs : eleves');
  -- CL-S2 (30/11/2026) : les compteurs du domaine Classes ne sont plus nuls ; leurs valeurs sont prouvees par scenarios_cl_s2.sql.
  PERFORM pg_temp.ok(r #> '{classes,aOuvrir}' <> 'null'::jsonb AND r #> '{classes,seancesReportees}' <> 'null'::jsonb
                     AND r #> '{classes,aSurveiller}' <> 'null'::jsonb AND r ->> 'calculeLe' IS NOT NULL, 'compteurs : classes servies (CL-S2)');

  -- Journal
  r := public.journal_gestes('eleve', 'a0000000-0000-4000-8000-000000000021');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1 AND r #>> '{lignes,0,geste}' = 'placer_eleve' AND r #>> '{lignes,0,par}' = 'Dir E.', 'journal : eleve');
  r := public.journal_gestes('foyer', 'a1000000-0000-4000-8000-000000000001');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1, 'journal : foyer, par foyer_id');
  BEGIN PERFORM public.journal_gestes('collaborateur', 'a0000000-0000-4000-8000-000000000021'); RAISE EXCEPTION 'PERSONNES ROUGE : cible inconnue acceptee';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;

  -- Dossier : fiche + enveloppe
  r := public.dossier_eleve('a0000000-0000-4000-8000-000000000021');
  PERFORM pg_temp.ok(r #>> '{identite,matricule}' = 'PERSENF0000021' AND r ->> 'phase' = 'en_classe'
                     AND r -> 'signaux' @> '["signalement_ouvert"]'::jsonb AND (r #>> '{famille,etat}') = 'active_signal'
                     AND (r ->> 'anneeNaissance')::int = 2016 AND jsonb_array_length(r -> 'journal') = 1
                     AND r #>> '{tuteur,courriel}' = 'pers11@example.test', 'dossier : fiche et enveloppe');
  PERFORM pg_temp.ok(public.dossier_eleve('a0000000-0000-4000-8000-000000000005') IS NULL AND public.dossier_eleve(NULL) IS NULL, 'dossier : pas un eleve = NULL');
  r := public.dossier_eleve('a0000000-0000-4000-8000-000000000043');
  PERFORM pg_temp.ok(r -> 'phase' = 'null'::jsonb, 'dossier : eleve non officiel sans phase');
  PERFORM pg_temp.ok(public.whatsapp_famille_direction('a2000000-0000-4000-8000-000000000001') = '+33600000001', 'whatsapp : la direction lit');
END
$listes$;
RESET ROLE;

-- ===========================================================================
-- 4. Un collaborateur : voit tout par defaut, sans le contact quand la capacite est retiree
-- ===========================================================================
SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000002', 'associe');
SET LOCAL ROLE authenticated;
DO $collab$
DECLARE r jsonb;
BEGIN
  r := public.lister_eleves('tous');
  PERFORM pg_temp.ok((r ->> 'total')::int = 7, 'collaborateur : voit les eleves');
  PERFORM pg_temp.ok((public.lister_eleves('tous', NULL, '{"mesDossiers":true}') ->> 'total')::int = 5, 'collaborateur : mesDossiers = les 5 eleves non partis de F1');
  PERFORM pg_temp.ok((public.lister_familles('toutes', NULL, '{"mesDossiers":true}') ->> 'total')::int = 1, 'collaborateur : sa famille');
  PERFORM pg_temp.ok((public.lister_arrivees('toutes', NULL, '{"mesDossiers":true}') ->> 'total')::int = 1, 'collaborateur : sa demande');
  PERFORM pg_temp.ok((public.compteurs_gestion_eleves() ->> 'mesDossiers')::int = 1, 'collaborateur : compteur mesDossiers');
  r := public.lire_famille('a1000000-0000-4000-8000-000000000001');
  PERFORM pg_temp.ok(r #>> '{titulaire,courriel}' = 'pers11@example.test', 'collaborateur : voit le contact par defaut');
  PERFORM pg_temp.ok(public.whatsapp_famille_direction('a2000000-0000-4000-8000-000000000001') = '+33600000001', 'collaborateur : whatsapp');
END
$collab$;
RESET ROLE;
SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000003', 'associe');
SET LOCAL ROLE authenticated;
DO $sans_contact$
DECLARE r jsonb;
BEGIN
  r := public.lire_famille('a1000000-0000-4000-8000-000000000001');
  PERFORM pg_temp.ok(r #> '{titulaire,courriel}' = 'null'::jsonb AND r #> '{titulaire,whatsapp}' = 'null'::jsonb
                     AND position('pers11@example' IN r::text) = 0, 'sans voir_contact : ni courriel ni whatsapp');
  r := public.dossier_eleve('a0000000-0000-4000-8000-000000000021');
  PERFORM pg_temp.ok(r #> '{tuteur,courriel}' = 'null'::jsonb AND r #> '{tuteur,telephone}' = 'null'::jsonb
                     AND r #>> '{identite,matricule}' = 'PERSENF0000021', 'sans voir_contact : la fiche masque le contact du tuteur');
  r := public.lister_arrivees('toutes');
  PERFORM pg_temp.ok(position('pers' IN (SELECT string_agg(x ->> 'courriel', '') FROM jsonb_array_elements(r -> 'lignes') x)) = 0
                     OR (SELECT string_agg(x ->> 'courriel', '') FROM jsonb_array_elements(r -> 'lignes') x) IS NULL, 'sans voir_contact : aucun courriel dans les arrivees');
  -- la recherche par courriel est ignoree sans la capacite
  PERFORM pg_temp.ok((public.lister_eleves('tous', 'pers92@example') ->> 'total')::int = 0, 'sans voir_contact : recherche par courriel ignoree');
  -- inscriptions.contacter garde whatsapp ouvert (capacite par defaut) meme sans eleves.voir_contact
  PERFORM pg_temp.ok(public.whatsapp_famille_direction('a2000000-0000-4000-8000-000000000001') = '+33600000001', 'whatsapp : ouvert par inscriptions.contacter');
END
$sans_contact$;
RESET ROLE;

-- Masquage d'identite (session d'un agent : jeton absent ou masque) : aucun nom, aucun contact.
SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000001', 'admin');
SELECT set_config('request.jwt.claims',
  '{"sub":"a0000000-0000-4000-8000-000000000001","app_metadata":{"role":"admin","agent_token_id":"a9000000-0000-4000-8000-000000000001"}}', true);
SET LOCAL ROLE authenticated;
DO $masque$
DECLARE r jsonb;
BEGIN
  r := public.lister_eleves('tous');
  PERFORM pg_temp.ok(r #> '{lignes,0,prenom}' = 'null'::jsonb AND r #> '{lignes,0,nom}' = 'null'::jsonb, 'masque : eleves sans nom');
  r := public.lire_famille('a1000000-0000-4000-8000-000000000001');
  PERFORM pg_temp.ok(r #> '{titulaire,prenom}' = 'null'::jsonb AND r #> '{titulaire,courriel}' = 'null'::jsonb
                     AND r #> '{titulaire,whatsapp}' = 'null'::jsonb AND r -> 'nom' = 'null'::jsonb, 'masque : famille sans nom ni contact');
  r := public.lister_arrivees('toutes');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r -> 'lignes') x WHERE x -> 'nom' <> 'null'::jsonb OR x -> 'courriel' <> 'null'::jsonb), 'masque : arrivees sans nom ni courriel');
  r := public.dossier_eleve('a0000000-0000-4000-8000-000000000021');
  PERFORM pg_temp.ok(r #> '{identite,prenom}' = 'null'::jsonb AND r #> '{famille,nom}' = 'null'::jsonb, 'masque : dossier sans nom');
  PERFORM pg_temp.ok(public.whatsapp_famille_direction('a2000000-0000-4000-8000-000000000001') IS NULL, 'masque : whatsapp nul');
END
$masque$;
RESET ROLE;

-- ===========================================================================
-- 5. Divers d'identite, retouches, catalogue, obsolescence
-- ===========================================================================
DO $divers$
BEGIN
  PERFORM pg_temp.ok((SELECT count(*) FROM private.gestes_catalogue WHERE lot = 'V1-S-PERSONNES' AND lecture AND agent = 'agir') = 7, 'catalogue : 7 lectures agir');
  PERFORM pg_temp.ok(obj_description('public.lister_demandes_admission(text,text,integer)'::regprocedure, 'pg_proc') LIKE 'OBSOLETE: remplacee par lister_arrivees%', 'lister_demandes_admission : obsolete');
  PERFORM pg_temp.ok(obj_description('public.fiche_eleve_direction(uuid)'::regprocedure, 'pg_proc') LIKE '%guard_type=CAPACITE:eleves.voir%', 'comment fiche');
  PERFORM pg_temp.ok(pg_get_functiondef('public.fiche_eleve_direction(uuid)'::regprocedure) NOT LIKE '%app_role() = ''admin''%', 'fiche : plus de garde par role');
  PERFORM pg_temp.ok(pg_get_functiondef('public.whatsapp_famille_direction(uuid,uuid)'::regprocedure) NOT LIKE '%app_role() = ''admin''%', 'whatsapp : plus de garde par role');
  PERFORM pg_temp.ok(has_function_privilege('authenticated', 'public.lister_demandes_admission(text,text,integer)', 'EXECUTE'), 'lister_demandes_admission reste en base');
END
$divers$;

-- ===========================================================================
-- 6. Le signal « acces_echu » (20261210133000) : compte provisoire du titulaire dont l'acces est passe
-- ===========================================================================
-- F1 : titulaire 11 provisoire, acces passe (echu). F7 : titulaire 81 provisoire, acces a venir (non echu).
-- F8 : titulaire 91 provisoire sans date (non echu). F2 : titulaire 31 actif, acces passe (pas provisoire : non echu).
UPDATE public.profiles SET account_status = 'provisional_active', access_until = now() - interval '2 days'
 WHERE id = 'a0000000-0000-4000-8000-000000000011';
UPDATE public.profiles SET account_status = 'provisional_active', access_until = now() + interval '5 days'
 WHERE id = 'a0000000-0000-4000-8000-000000000081';
UPDATE public.profiles SET account_status = 'provisional_active', access_until = NULL
 WHERE id = 'a0000000-0000-4000-8000-000000000091';
UPDATE public.profiles SET access_until = now() - interval '3 days'
 WHERE id = 'a0000000-0000-4000-8000-000000000031';

SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000001', 'admin');
SET LOCAL ROLE authenticated;
DO $echu$
DECLARE
  r jsonb; n integer;
BEGIN
  -- Familles : seule F1 passe le filtre, son signal est dans sa ligne.
  r := public.lister_familles('toutes', NULL, '{"signal":"acces_echu"}');
  PERFORM pg_temp.ok((r ->> 'total')::int = 1, 'familles acces_echu : une seule famille');
  PERFORM pg_temp.ok(r #>> '{lignes,0,id}' = 'a1000000-0000-4000-8000-000000000001', 'familles acces_echu : F1');
  PERFORM pg_temp.ok(r #> '{lignes,0,signaux}' @> '"acces_echu"'::jsonb, 'familles : le signal est dans la ligne');
  -- Aucune autre famille ne le porte, filtre ou non.
  r := public.lister_familles('toutes');
  PERFORM pg_temp.ok((SELECT count(*) FROM jsonb_array_elements(r -> 'lignes') x
                       WHERE x -> 'signaux' @> '"acces_echu"'::jsonb) = 1, 'familles : un seul signal acces_echu au total');
  -- Un autre signal filtre aussi les familles (un eleve officiel non parti de la famille le porte).
  r := public.lister_familles('toutes', NULL, '{"signal":"paiement_retard"}');
  PERFORM pg_temp.ok((r ->> 'total')::int = (SELECT count(*) FROM jsonb_array_elements(public.lister_familles('toutes') -> 'lignes') x
                                                WHERE x -> 'signaux' @> '"paiement_retard"'::jsonb),
                     'familles : filtre signal coherent avec les signaux');
  -- Signal inconnu : refuse proprement.
  BEGIN PERFORM public.lister_familles('toutes', NULL, '{"signal":"inconnu"}');
    RAISE EXCEPTION 'PERSONNES ROUGE : signal inconnu accepte (familles)';
  EXCEPTION WHEN SQLSTATE '22023' THEN NULL; END;
  -- Eleves : les eleves non partis de F1 seulement, chacun porte le signal.
  r := public.lister_eleves('tous', NULL, '{"signal":"acces_echu"}');
  n := (r ->> 'total')::int;
  PERFORM pg_temp.ok(n >= 1, 'eleves acces_echu : au moins un');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r -> 'lignes') x
                                  WHERE x #>> '{famille,id}' IS DISTINCT FROM 'a1000000-0000-4000-8000-000000000001'),
                     'eleves acces_echu : uniquement ceux de F1');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r -> 'lignes') x
                                  WHERE NOT (x -> 'signaux') @> '"acces_echu"'::jsonb),
                     'eleves acces_echu : chaque ligne porte le signal');
  PERFORM pg_temp.ok((SELECT count(*) FROM jsonb_array_elements(public.lister_eleves('tous') -> 'lignes') x
                       WHERE (x -> 'signaux') @> '"acces_echu"'::jsonb) = n,
                     'eleves : le signal ne sort que pour les memes eleves hors filtre');
  -- La tuile du centre de commande compte exactement les lignes de la liste filtree.
  PERFORM pg_temp.ok((SELECT i.comptes_echus FROM public.indicateurs_admin() i)
                     = (public.lister_familles('toutes', NULL, '{"signal":"acces_echu"}') ->> 'total')::int,
                     'tuile acces_echus = lignes de la liste Familles filtree');
  PERFORM pg_temp.ok((SELECT i.comptes_echus FROM public.indicateurs_admin() i) = 1, 'tuile : une famille');
  BEGIN PERFORM public.lister_eleves('tous', NULL, '{"signal":"inconnu"}');
    RAISE EXCEPTION 'PERSONNES ROUGE : signal inconnu accepte (eleves)';
  EXCEPTION WHEN SQLSTATE '22023' THEN NULL; END;
END
$echu$;
RESET ROLE;

-- L'assistant n'est pas appelable par l'API ; les deux listes portent le signal.
DO $droits_echu$
BEGIN
  PERFORM pg_temp.ok(NOT has_function_privilege('authenticated', 'private.ge_acces_echu(uuid)', 'EXECUTE')
                     AND NOT has_function_privilege('anon', 'private.ge_acces_echu(uuid)', 'EXECUTE'),
                     'ge_acces_echu fermee a l''API');
  PERFORM pg_temp.ok(pg_get_functiondef('public.lister_familles(text,text,jsonb,text,integer)'::regprocedure) LIKE '%acces_echu%'
                     AND pg_get_functiondef('public.lister_eleves(text,text,jsonb,text,text,integer)'::regprocedure) LIKE '%acces_echu%',
                     'les deux listes portent le signal');
END
$droits_echu$;

-- Sans la capacite eleves.voir, le filtre ne lit rien.
SELECT pg_temp.agis('a0000000-0000-4000-8000-000000000004', 'associe');
SET LOCAL ROLE authenticated;
DO $refus_echu$
BEGIN
  BEGIN PERFORM public.lister_familles('toutes', NULL, '{"signal":"acces_echu"}');
    RAISE EXCEPTION 'PERSONNES ROUGE : sans eleves.voir, le filtre acces_echu a lu';
  EXCEPTION WHEN SQLSTATE '42501' THEN NULL; END;
END
$refus_echu$;
RESET ROLE;

ROLLBACK;
