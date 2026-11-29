-- MESURE V1-S-PERSONNES : le temps des listes sur 2 000 personnes simulees (700 familles : 700 tuteurs et 1 300
-- enfants). Pas un scenario d'acceptation : il ecrit des NOTICE de temps, puis annule tout (ROLLBACK).
-- A rejouer apres stub_auth.sql, toutes les migrations. Donnees fictives, aucune personne reelle.
BEGIN;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS raw_app_meta_data jsonb NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now();

INSERT INTO auth.users (id, email)
SELECT ('b0000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid, 'sim' || i || '@example.test'
  FROM generate_series(1, 2001) i;
INSERT INTO auth.users (id, email) VALUES ('b0000000-0000-4000-8000-0000000000aa', 'simens@example.test');
-- 1 = direction ; 2..701 = tuteurs ; 702..2001 = enfants
INSERT INTO public.households (id, timezone)
SELECT ('b1000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid, 'Europe/Paris' FROM generate_series(1, 700) i;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key)
VALUES ('b0000000-0000-4000-8000-000000000001', 'SIMADMIN0000001', 'admin', NULL, 'Dir', 'Sim', 'active', 'female', NULL);
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key)
SELECT ('b0000000-0000-4000-8000-' || lpad((i + 1)::text, 12, '0'))::uuid, 'SIMTUT' || lpad(i::text, 8, '0'), 'guardian',
       ('b1000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid,
       'Tuteur' || i, 'Famille' || (i % 150), CASE WHEN i > 600 THEN 'pending_kyc' ELSE 'active' END::public.account_status, CASE WHEN i % 2 = 0 THEN 'female' ELSE 'male' END::public.gender, NULL
  FROM generate_series(1, 700) i;
UPDATE public.households h SET primary_guardian_id = ('b0000000-0000-4000-8000-' || lpad((split_part(h.id::text, '-', 5)::int + 1)::text, 12, '0'))::uuid
 WHERE h.id::text LIKE 'b1000000%';
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key)
SELECT ('b0000000-0000-4000-8000-' || lpad((i + 701)::text, 12, '0'))::uuid, 'SIMENF' || lpad(i::text, 8, '0'), 'student',
       ('b1000000-0000-4000-8000-' || lpad((1 + (i % 700))::text, 12, '0'))::uuid,
       'Enfant' || i, 'Famille' || ((i % 700 + 1) % 150), 'active', CASE WHEN i % 3 = 0 THEN 'male' ELSE 'female' END::public.gender,
       CASE WHEN i % 5 = 0 THEN NULL ELSE 'k/' || i END
  FROM generate_series(1, 1300) i;
INSERT INTO public.student_profiles (profile_id, student_type, onboarding_fait_le)
SELECT ('b0000000-0000-4000-8000-' || lpad((i + 701)::text, 12, '0'))::uuid, 'minor', CASE WHEN i % 7 = 0 THEN NULL ELSE now() END
  FROM generate_series(1, 1300) i;
-- Une demande par famille : 600 acceptees, 60 recues, 40 a completer
INSERT INTO public.candidatures (type_code, profile_id, genre, nom_complet, source, etape, issue, etat)
SELECT 'famille', ('b0000000-0000-4000-8000-' || lpad((i + 1)::text, 12, '0'))::uuid, 'female', 'Tuteur' || i,
       'lien_public', CASE WHEN i <= 600 THEN 'confirmee' WHEN i <= 660 THEN 'recue' ELSE 'prequalification' END, 'en_cours',
       CASE WHEN i > 660 THEN 'a_completer' END
  FROM generate_series(1, 700) i;
-- 150 classes de 5 : les 750 premiers enfants (familles acceptees) sont places
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES ('b0000000-0000-4000-8000-0000000000aa', 'SIMENSEIGN0001', 'teacher', 'Ens', 'Sim', 'pending_kyc', 'female');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, etat)
SELECT ('b3000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid, NULL, 'enfant', 5,
       'Classe ' || i, 1 + (i % 6), 8 + (i % 12), 'en_attente_enseignant' FROM generate_series(1, 150) i;
INSERT INTO public.groupe_membres (groupe_id, student_id)
SELECT ('b3000000-0000-4000-8000-' || lpad((1 + (i % 150))::text, 12, '0'))::uuid,
       ('b0000000-0000-4000-8000-' || lpad((i + 701)::text, 12, '0'))::uuid
  FROM generate_series(1, 750) i;
-- Des departs, des pauses, des dettes
INSERT INTO public.eleve_departs (eleve_id, nature, date_effet, motif, enregistre_par)
SELECT ('b0000000-0000-4000-8000-' || lpad((i + 701)::text, 12, '0'))::uuid, 'depart_famille', current_date - 3, 'depart de test',
       'b0000000-0000-4000-8000-000000000001' FROM generate_series(1, 40) i;
INSERT INTO public.pauses_eleve (student_id, type, debut, fin, statut, acceptation, motif, decidee_par, decidee_par_nom, decidee_le)
SELECT ('b0000000-0000-4000-8000-' || lpad((i + 701)::text, 12, '0'))::uuid, 'exception', current_date - 2, current_date + 2,
       'acceptee', 'direction', 'motif de test', 'b0000000-0000-4000-8000-000000000001', 'Dir S.', now()
  FROM generate_series(100, 130) i;
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif)
SELECT ('b1000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid, 5500, 'USD', 'frais_contestation_perdue'
  FROM generate_series(1, 25) i;

-- Des factures a financer (le cas lent de l'etat de paiement) : 200 eleves en classe
INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, lignes, total_mineur, emise_le)
SELECT p.id, p.household_id, date_trunc('month', current_date)::date, 'v2.1.0', 'USD', '[]'::jsonb, 5500, now() - interval '10 days'
  FROM public.profiles p WHERE p.id IN (SELECT student_id FROM public.groupe_membres LIMIT 200);
-- Un apprenant par demande acceptee, lie au premier enfant de la famille quand il existe
INSERT INTO public.candidature_apprenants (candidature_id, rang, est_titulaire, prenom, age, genre, profil_eleve_id)
SELECT c.id, 1, false, 'Apprenant', 8, 'female',
       (SELECT m.id FROM public.profiles m WHERE m.household_id = tp.household_id AND m.role = 'student' ORDER BY m.id LIMIT 1)
  FROM public.candidatures c JOIN public.profiles tp ON tp.id = c.profile_id WHERE c.etape = 'confirmee';
ANALYZE;

CREATE FUNCTION pg_temp.agis() RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('request.jwt.claims', '{"sub":"b0000000-0000-4000-8000-000000000001","app_metadata":{"role":"admin"}}', true);
  PERFORM set_config('request.jwt.claim.sub', 'b0000000-0000-4000-8000-000000000001', true);
  PERFORM set_config('test.uid', 'b0000000-0000-4000-8000-000000000001', true);
  PERFORM set_config('test.jwt', '{"app_metadata":{"role":"admin"}}', true);
END;
$f$;
SELECT pg_temp.agis();
SET LOCAL ROLE authenticated;

DO $mesure$
DECLARE
  t0 timestamptz; r jsonb; v_cur text; n integer; v_tot numeric;
BEGIN
  t0 := clock_timestamp(); r := public.compteurs_gestion_eleves();
  RAISE NOTICE 'MESURE compteurs_gestion_eleves : % ms  %', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r -> 'eleves';

  t0 := clock_timestamp(); r := public.lister_eleves('tous');
  RAISE NOTICE 'MESURE lister_eleves(tous, page 1 de 50) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lister_eleves('tous', NULL, '{}', 'famille');
  RAISE NOTICE 'MESURE lister_eleves(tous, tri famille) : % ms', round(extract(epoch FROM clock_timestamp() - t0) * 1000);
  t0 := clock_timestamp(); r := public.lister_eleves('tous', 'enfant12');
  RAISE NOTICE 'MESURE lister_eleves(recherche enfant12) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lister_eleves('tous', 'sim77@example');
  RAISE NOTICE 'MESURE lister_eleves(recherche courriel) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lister_eleves('tous', NULL, '{"signal":"photo_manquante"}');
  RAISE NOTICE 'MESURE lister_eleves(filtre signal) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lister_eleves('en_classe');
  RAISE NOTICE 'MESURE lister_eleves(en_classe) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';

  -- parcours complet de la liste a curseur, pages de 100
  t0 := clock_timestamp(); v_cur := NULL; n := 0;
  LOOP
    r := public.lister_eleves('tous', NULL, '{}', 'nom', v_cur, 100);
    n := n + 1; v_cur := r ->> 'suivant'; EXIT WHEN v_cur IS NULL;
  END LOOP;
  RAISE NOTICE 'MESURE lister_eleves : parcours complet en % pages : % ms (% ms par page)', n,
    round(extract(epoch FROM clock_timestamp() - t0) * 1000), round(extract(epoch FROM clock_timestamp() - t0) * 1000 / n);

  t0 := clock_timestamp(); r := public.lister_familles('actives');
  RAISE NOTICE 'MESURE lister_familles(actives) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lister_familles('toutes', 'famille12');
  RAISE NOTICE 'MESURE lister_familles(recherche) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lister_arrivees('a_decider');
  RAISE NOTICE 'MESURE lister_arrivees(a_decider) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lister_arrivees('toutes');
  RAISE NOTICE 'MESURE lister_arrivees(toutes) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lister_arrivees('acceptees');
  RAISE NOTICE 'MESURE lister_arrivees(acceptees) : % ms  total=%', round(extract(epoch FROM clock_timestamp() - t0) * 1000), r ->> 'total';
  t0 := clock_timestamp(); r := public.lire_famille('b1000000-0000-4000-8000-000000000005');
  RAISE NOTICE 'MESURE lire_famille : % ms', round(extract(epoch FROM clock_timestamp() - t0) * 1000);
  t0 := clock_timestamp(); r := public.dossier_eleve('b0000000-0000-4000-8000-000000000710');
  RAISE NOTICE 'MESURE dossier_eleve : % ms', round(extract(epoch FROM clock_timestamp() - t0) * 1000);
END
$mesure$;
ROLLBACK;
