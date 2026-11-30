-- PERF-S (29/11/2026) : des donnees FICTIVES au volume d'ouverture fixe par le
-- pilote : 5 000 eleves en 3 000 familles, 600 classes, 700 enseignants,
-- 3 000 candidatures d'enseignants, 50 000 messages dans 5 000 fils. Sert a
-- mesurer les listes, les moteurs et la messagerie (`EXPLAIN (ANALYZE, BUFFERS)`)
-- et a comparer leurs reponses avant et apres les migrations PERF-S
-- (supabase/tests/perf/perf_s_avant_apres.sh).
--
-- Les valeurs derivent du numero de ligne ; quelques identifiants (messages,
-- pieces, reponses) viennent de leurs valeurs par defaut, tirees au hasard :
-- pour comparer avant et apres, on remplit UNE base puis on la copie
-- (`create database ... template ...`). Aucun nom de personne reelle : des noms
-- faits de syllabes.
--
-- A charger sur une base locale jetable (jamais en production), apres toutes
-- les migrations. Les declencheurs sont coupes pendant le remplissage
-- (`session_replication_role = replica`).
--
-- Plan des identifiants (prefixe-0000-4000-8000-<n sur 12 chiffres>) :
--   af000000 : direction (d1 super-administrateur, homme ; d2 administratrice)
--   a1000000 / a2000000 : 3 000 comptes d'enseignants et leurs candidatures
--                         (1..700 recrutes : etape confirmee, compte actif)
--   a3000000 / a4000000 : 3 000 foyers et leurs tuteurs
--   a5000000 : 5 000 eleves (1..3 000 en classe, 5 par classe)
--   a6000000 : 3 000 demandes d'inscription des familles
--   a7000000 : 600 classes
--   a8000000 : 5 000 fils (1..3 000 candidature, 3 001..4 500 dossier,
--              4 501..5 000 classe) ; a9000000 : cles d'idempotence
\set ON_ERROR_STOP on
SET session_replication_role = replica;

CREATE TEMP TABLE ps_base AS SELECT TIMESTAMPTZ '2026-11-29 12:00:00+00' AS t0;

CREATE FUNCTION pg_temp.ps_nom(n integer, sel integer) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT initcap((ARRAY['ba','di','ko','mu','sa','te','li','ra','no','fe','zu','ha'])[1 + (n * 7 + sel) % 12]
              || (ARRAY['ri','ma','lo','ne','ku','si','da','vo','te','ja','pi','go'])[1 + (n * 5 + sel * 3) % 12]
              || (ARRAY['n','l','m','r','s','','d','k'])[1 + (n / 7 + sel) % 8]);
$$;
CREATE FUNCTION pg_temp.ps_uuid(prefixe text, n integer) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$
  SELECT (prefixe || '-0000-4000-8000-' || pg_catalog.lpad(n::text, 12, '0'))::uuid;
$$;

-- Direction ----------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
 ('af000000-0000-4000-8000-0000000000d1', 'ps-direction-1@test.invalid'),
 ('af000000-0000-4000-8000-0000000000d2', 'ps-direction-2@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES
 ('af000000-0000-4000-8000-0000000000d1', 'PS-ADM-0001', 'admin', 'Direction', 'Une', 'active', 'male'),
 ('af000000-0000-4000-8000-0000000000d2', 'PS-ADM-0002', 'admin', 'Direction', 'Deux', 'active', 'female');
INSERT INTO private.super_admin_kyc (profile_id) VALUES ('af000000-0000-4000-8000-0000000000d1');
INSERT INTO private.candidature_lecteurs_contact (profile_id) VALUES
 ('af000000-0000-4000-8000-0000000000d1'), ('af000000-0000-4000-8000-0000000000d2');
INSERT INTO public.app_config (key, value) VALUES ('kyc_exception_super_admin', 'true'::jsonb)
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- Enseignants : 3 000 comptes et candidatures ; 1..700 recrutes ------------
INSERT INTO auth.users (id, email)
SELECT pg_temp.ps_uuid('a1000000', n), 'ps-ens-' || n || '@test.invalid' FROM generate_series(1, 3000) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, created_at, photo_storage_key)
SELECT pg_temp.ps_uuid('a1000000', n), 'PS-ENS-' || pg_catalog.lpad(n::text, 5, '0'), 'teacher',
       pg_temp.ps_nom(n, 1), pg_temp.ps_nom(n, 2),
       CASE WHEN n <= 700 OR n % 10 = 1 THEN 'active' ELSE 'pending_kyc' END::public.account_status,
       CASE WHEN n % 41 = 0 AND n > 700 THEN NULL WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       (SELECT t0 FROM ps_base) - make_interval(days => 90 - n % 90, mins => n),
       CASE WHEN n % 3 <> 0 THEN 'photos/ens/' || n || '.jpg' END
FROM generate_series(1, 3000) n;
INSERT INTO public.teacher_profiles (profile_id, country, pays_residence, languages, kyc_status, timezone_iana, weekly_hours_cap, photo_storage_key)
SELECT pg_temp.ps_uuid('a1000000', n), (ARRAY['MA','DZ','TN','SN','EG','FR'])[1 + n % 6],
       (ARRAY['MA','DZ','TN','SN','EG','FR'])[1 + n % 6],
       CASE WHEN n <= 700 THEN ARRAY['francais'] ELSE ARRAY[]::text[] END,
       CASE WHEN n <= 700 THEN 'approved' ELSE 'pending' END,
       'Europe/Paris', 40,
       CASE WHEN n <= 700 AND n % 9 <> 0 THEN 'photos/tp/' || n || '.jpg' END
FROM generate_series(1, 3000) n
WHERE n <= 700 OR n % 13 <> 0;
INSERT INTO public.weekly_availability (profile_id, weekday, hour_local, timezone_iana)
SELECT pg_temp.ps_uuid('a1000000', n), d, h, 'Europe/Paris'
FROM generate_series(1, 700) n, generate_series(1, 7) d, generate_series(14, 20) h
WHERE n % 11 <> 0 AND (d + h + n) % 3 <> 0;

INSERT INTO public.candidatures
  (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, en_pause, paiement, source,
   pays_residence, recue_le, derniere_activite, nom_latin, nom_latin_confirme_le, ouverte_par_equipe_le,
   ouverte_par_equipe_par, versement_debloque_le, versement_debloque_par, reference)
SELECT pg_temp.ps_uuid('a2000000', n), 'enseignant', pg_temp.ps_uuid('a1000000', n),
       CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       pg_temp.ps_nom(n, 1) || ' ' || pg_temp.ps_nom(n, 2),
       CASE WHEN n <= 700 THEN 'confirmee'
            WHEN n % 100 < 30 THEN 'prequalification'
            WHEN n % 100 < 55 THEN 'prequalification'
            WHEN n % 100 < 83 THEN 'verifications'
            WHEN n % 100 < 98 THEN 'prequalification'
            ELSE 'confirmee' END,
       CASE WHEN n <= 700 THEN NULL
            WHEN n % 100 < 30 THEN 'en_examen'
            WHEN n % 100 < 55 THEN 'a_completer'
            WHEN n % 100 < 70 THEN 'entretien_a_planifier'
            WHEN n % 100 < 83 THEN 'entretien_planifie'
            WHEN n % 100 < 98 THEN 'paiement_non_disponible'
            ELSE NULL END,
       CASE WHEN n <= 700 THEN 'en_cours' WHEN n % 37 = 0 THEN 'retiree' WHEN n % 53 = 0 THEN 'refusee' ELSE 'en_cours' END,
       n % 97 = 0,
       (ARRAY['inconnu','compatible','incompatible','a_verifier'])[1 + n % 4],
       'lien_public',
       (ARRAY['MA','DZ','TN','SN','EG','FR'])[1 + n % 6],
       (SELECT t0 FROM ps_base) - make_interval(days => 80 - n % 80, hours => n % 24),
       (SELECT t0 FROM ps_base) - make_interval(days => n % 20, mins => n * 3),
       CASE WHEN n % 3 = 0 THEN pg_temp.ps_nom(n, 1) || ' ' || pg_temp.ps_nom(n, 2) END,
       CASE WHEN n % 3 = 0 THEN (SELECT t0 FROM ps_base) - make_interval(days => 1) END,
       CASE WHEN n % 5 <> 0 THEN (SELECT t0 FROM ps_base) - make_interval(days => n % 10) END,
       CASE WHEN n % 5 <> 0 THEN 'af000000-0000-4000-8000-0000000000d1'::uuid END,
       CASE WHEN n % 3 = 0 THEN (SELECT t0 FROM ps_base) - make_interval(days => 2) END,
       CASE WHEN n % 3 = 0 THEN 'af000000-0000-4000-8000-0000000000d1'::uuid END,
       'CAND-' || (10000 + n)::text
FROM generate_series(1, 3000) n;

INSERT INTO public.candidature_contacts (candidature_id, courriel, telephone, telephone_brut)
SELECT pg_temp.ps_uuid('a2000000', n),
       CASE WHEN n % 9 <> 0 THEN 'ps-ens-' || n || '@test.invalid' END,
       CASE WHEN n % 2 = 0 THEN '+2126' || pg_catalog.lpad(n::text, 8, '0') END,
       CASE WHEN n % 2 = 1 AND n % 11 = 0 THEN '06' || pg_catalog.lpad(n::text, 8, '0') END
FROM generate_series(1, 3000) n;

INSERT INTO public.candidature_evenements
  (candidature_id, type, etape_avant, etape_apres, etat_avant, etat_apres, details, cree_le)
SELECT c.id, 'transition', 'prequalification', c.etape, NULL,
       CASE WHEN k = 6 THEN c.etat ELSE 'en_examen' END,
       CASE WHEN k = 4 AND n % 7 = 0 THEN '{"aCompleter": ["piece_identite", "photo"]}'::jsonb
            WHEN k = 5 AND n % 14 = 0 THEN '{"transition": "6"}'::jsonb
            ELSE pg_catalog.jsonb_build_object('transition', k::text) END,
       c.recue_le + make_interval(hours => k * 5)
FROM generate_series(1, 3000) n
JOIN public.candidatures c ON c.id = pg_temp.ps_uuid('a2000000', n)
CROSS JOIN generate_series(1, 6) k;

INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le, envoye_le, brouillon)
SELECT pg_temp.ps_uuid('a2000000', n), 'v3',
       pg_catalog.jsonb_build_object('languesExplication', '["ar","fr"]'::jsonb, 'niveau', 'avance',
         'publics', '["enfants"]'::jsonb, 'fuseau', 'Africa/Casablanca',
         'disponibilites', '[{"jour": 1, "debut": "18:00", "fin": "20:00"}]'::jsonb),
       'candidat', (SELECT t0 FROM ps_base) - make_interval(days => n % 30 + k),
       CASE WHEN k = 1 THEN (SELECT t0 FROM ps_base) - make_interval(days => n % 30 + k) END,
       k = 2
FROM generate_series(1, 3000) n
CROSS JOIN generate_series(1, 2) k
WHERE k = 1 OR n % 3 = 0;

INSERT INTO public.kyc_documents (profile_id, doc_type, gender, object_key, status, created_at)
SELECT pg_temp.ps_uuid('a1000000', n), 'passport',
       CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       'kyc/ps/' || n || '/' || k || '.jpg',
       CASE WHEN n <= 700 THEN 'approved'
            ELSE (ARRAY['pending','approved','rejected'])[1 + (n + k) % 3] END::public.kyc_doc_status,
       (SELECT t0 FROM ps_base) - make_interval(days => n % 40, hours => k)
FROM generate_series(1, 2400) n
CROSS JOIN generate_series(1, 2) k
WHERE k = 1 OR n % 14 = 0;

INSERT INTO public.contract_acceptances (profile_id, contract_kind, version, signed_sha256, accepted_at)
SELECT pg_temp.ps_uuid('a1000000', n), x.kind, 'v1', pg_catalog.md5(n::text || x.kind),
       (SELECT t0 FROM ps_base) - make_interval(days => n % 40)
FROM generate_series(1, 3000) n
CROSS JOIN (VALUES ('teacher_nda'), ('recording_and_control_notice'), ('teacher_conduct_code'),
                   ('teacher_religious_framework')) AS x(kind)
WHERE n <= 700 OR n % 4 <> 0;

-- Familles : 3 000 foyers, 3 000 tuteurs, 5 000 eleves --------------------
INSERT INTO public.households (id, timezone)
SELECT pg_temp.ps_uuid('a3000000', h), (ARRAY['Europe/Paris','Africa/Casablanca','America/Toronto'])[1 + h % 3]
FROM generate_series(1, 3000) h;
INSERT INTO auth.users (id, email)
SELECT pg_temp.ps_uuid('a4000000', h), 'ps-tut-' || h || '@test.invalid' FROM generate_series(1, 3000) h;
INSERT INTO auth.users (id, email)
SELECT pg_temp.ps_uuid('a5000000', s), 'ps-el-' || s || '@test.invalid' FROM generate_series(1, 5000) s;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at)
SELECT pg_temp.ps_uuid('a4000000', h), 'PS-TUT-' || pg_catalog.lpad(h::text, 5, '0'), 'guardian',
       pg_temp.ps_uuid('a3000000', h), pg_temp.ps_nom(h + 5000, 1), pg_temp.ps_nom(h + 5000, 2),
       CASE WHEN h > 2700 THEN 'pending_kyc' ELSE 'active' END::public.account_status,
       CASE WHEN h % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       (SELECT t0 FROM ps_base) - make_interval(days => 120 - h % 120, mins => h)
FROM generate_series(1, 3000) h;
UPDATE public.households x SET primary_guardian_id = pg_temp.ps_uuid('a4000000', g.h)
FROM generate_series(1, 3000) g(h) WHERE x.id = pg_temp.ps_uuid('a3000000', g.h);
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at, photo_storage_key)
SELECT pg_temp.ps_uuid('a5000000', s), 'PS-ELE-' || pg_catalog.lpad(s::text, 5, '0'), 'student',
       pg_temp.ps_uuid('a3000000', 1 + (s - 1) % 3000), pg_temp.ps_nom(s + 9000, 1), pg_temp.ps_nom(1 + (s - 1) % 3000 + 5000, 2),
       'active', CASE WHEN s % 3 = 0 THEN 'male' ELSE 'female' END::public.gender,
       (SELECT t0 FROM ps_base) - make_interval(days => 100 - s % 100, mins => s),
       CASE WHEN s % 5 = 0 THEN NULL ELSE 'photos/el/' || s || '.jpg' END
FROM generate_series(1, 5000) s;
INSERT INTO public.student_profiles (profile_id, student_type, cohorte, langue_cours, niveau_declare, onboarding_fait_le, avatar_storage_key)
SELECT pg_temp.ps_uuid('a5000000', s), CASE WHEN s % 10 = 0 THEN 'autonomous' ELSE 'minor' END::public.student_type,
       CASE WHEN s % 10 = 0 THEN NULL ELSE 'enfant_6_9' END, 'francais',
       (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (s % 5)],
       CASE WHEN s % 7 = 0 THEN NULL ELSE (SELECT t0 FROM ps_base) - make_interval(days => s % 60) END,
       CASE WHEN s % 4 = 0 THEN 'avatars/' || s || '.jpg' END
FROM generate_series(1, 5000) s;
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, etape, issue, etat, pays_residence, recue_le, derniere_activite, reference)
SELECT pg_temp.ps_uuid('a6000000', h), 'famille', pg_temp.ps_uuid('a4000000', h),
       CASE WHEN h % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       pg_temp.ps_nom(h + 5000, 1) || ' ' || pg_temp.ps_nom(h + 5000, 2), 'lien_public',
       CASE WHEN h <= 2500 THEN 'confirmee' WHEN h <= 2800 THEN 'recue' ELSE 'prequalification' END,
       CASE WHEN h % 61 = 0 AND h > 2500 THEN 'refusee' ELSE 'en_cours' END,
       CASE WHEN h > 2800 THEN 'a_completer' END,
       'FR',
       (SELECT t0 FROM ps_base) - make_interval(days => 100 - h % 100),
       (SELECT t0 FROM ps_base) - make_interval(days => h % 30, mins => h),
       'CAND-' || (20000 + h)::text
FROM generate_series(1, 3000) h;
INSERT INTO public.candidature_apprenants (candidature_id, rang, est_titulaire, prenom, age, genre, profil_eleve_id)
SELECT pg_temp.ps_uuid('a6000000', 1 + (s - 1) % 3000), 1 + (s - 1) / 3000, false, pg_temp.ps_nom(s + 9000, 1), 8,
       CASE WHEN s % 3 = 0 THEN 'male' ELSE 'female' END::public.gender,
       CASE WHEN 1 + (s - 1) % 3000 <= 2500 THEN pg_temp.ps_uuid('a5000000', s) END
FROM generate_series(1, 5000) s;

-- Classes : 600 classes de 5, deux creneaux chacune -------------------------
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, created_at, langue_code, etat, genre_public, niveau)
SELECT pg_temp.ps_uuid('a7000000', c), pg_temp.ps_uuid('a1000000', 1 + (c - 1) % 700), 'enfant', 6, 'Classe ' || pg_temp.ps_nom(c, 3) || ' ' || c,
       1 + (c % 7), 14 + (c % 7), 'Europe/Paris', (SELECT t0 FROM ps_base) - make_interval(days => c % 60, mins => c), 'francais', 'active',
       CASE WHEN c % 2 = 0 THEN 'femmes' ELSE 'hommes' END,
       (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (c % 5)]
FROM generate_series(1, 600) c;
INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local)
SELECT pg_temp.ps_uuid('a7000000', c), 1 + ((c + 2) % 7), 14 + (c % 7) FROM generate_series(1, 600) c;
INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local)
SELECT pg_temp.ps_uuid('a7000000', c), 1 + ((c + 4) % 7), 14 + (c % 7) FROM generate_series(1, 600) c;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.ps_uuid('a7000000', 1 + (s - 1) % 600), pg_temp.ps_uuid('a5000000', s),
       (SELECT t0 FROM ps_base) - make_interval(days => 30 + s % 30)
FROM generate_series(1, 3000) s;
INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, etat, niveau_declare, created_at)
SELECT pg_temp.ps_uuid('a5000000', s), 'enfant', 'francais', 'Europe/Paris',
       ARRAY[1 + (s % 7), 1 + ((s + 2) % 7)]::smallint[], ARRAY[14 + (s % 7), 14 + (s % 7)]::smallint[],
       'personnalisee', 'envoyee', (ARRAY['debut_lettres','lettres_avec_aide','lecture_lente','lecture_courante','memorisation_partielle'])[1 + (s % 5)],
       (SELECT t0 FROM ps_base) - make_interval(mins => s)
FROM generate_series(3001, 5000) s;

-- Messagerie : 5 000 fils, 50 000 messages ----------------------------------
INSERT INTO public.com_fils (id, type_objet, objet_id, partie_a_nature, partie_a_id, partie_b_nature, partie_b_id, cree_le, dernier_message_le)
SELECT pg_temp.ps_uuid('a8000000', n), 'candidature', pg_temp.ps_uuid('a2000000', n), 'profil',
       pg_temp.ps_uuid('a1000000', n), 'equipe', NULL,
       (SELECT t0 FROM ps_base) - make_interval(days => n % 30, hours => 3),
       (SELECT t0 FROM ps_base) - make_interval(days => n % 30, mins => n % 50)
FROM generate_series(1, 3000) n;
INSERT INTO public.com_fils (id, type_objet, objet_id, partie_a_nature, partie_a_id, partie_b_nature, partie_b_id, cree_le, dernier_message_le)
SELECT pg_temp.ps_uuid('a8000000', 3000 + h), 'dossier', pg_temp.ps_uuid('a4000000', h), 'foyer',
       pg_temp.ps_uuid('a3000000', h), 'equipe', NULL,
       (SELECT t0 FROM ps_base) - make_interval(days => h % 20, hours => 3),
       (SELECT t0 FROM ps_base) - make_interval(days => h % 20, mins => h % 50)
FROM generate_series(1, 1500) h;
-- Fils de classe : le foyer du premier eleve de la classe c et l'enseignant.
INSERT INTO public.com_fils (id, type_objet, objet_id, partie_a_nature, partie_a_id, partie_b_nature, partie_b_id, cree_le, dernier_message_le)
SELECT pg_temp.ps_uuid('a8000000', 4500 + c), 'classe', pg_temp.ps_uuid('a7000000', c), 'foyer',
       pg_temp.ps_uuid('a3000000', 1 + (c - 1) % 3000), 'profil', pg_temp.ps_uuid('a1000000', 1 + (c - 1) % 700),
       (SELECT t0 FROM ps_base) - make_interval(days => c % 25, hours => 3),
       (SELECT t0 FROM ps_base) - make_interval(days => c % 25, mins => c % 50)
FROM generate_series(1, 500) c;

INSERT INTO public.com_messages (fil_id, auteur_id, cle_idempotence, texte, envoye_le)
SELECT f.id,
       CASE WHEN k % 2 = 1 THEN
              CASE WHEN f.partie_a_nature = 'profil' THEN f.partie_a_id
                   ELSE (SELECT p.id FROM public.profiles p WHERE p.household_id = f.partie_a_id AND p.role = 'guardian' LIMIT 1) END
            WHEN f.partie_b_nature = 'profil' THEN f.partie_b_id
            WHEN k % 4 = 0 THEN 'af000000-0000-4000-8000-0000000000d2'::uuid
            ELSE 'af000000-0000-4000-8000-0000000000d1'::uuid END,
       pg_temp.ps_uuid('a9000000', n * 100 + k),
       'Message fictif ' || k || ' du fil ' || n,
       f.dernier_message_le - make_interval(mins => (10 - k) * 7)
FROM generate_series(1, 5000) n
JOIN public.com_fils f ON f.id = pg_temp.ps_uuid('a8000000', n)
CROSS JOIN generate_series(1, 10) k;

-- Quelques images (1 message sur 100) et coeurs (1 sur 50).
INSERT INTO public.com_message_images (message_id, fil_id, auteur, cle_r2, cle_miniature, mime, mime_miniature, largeur, hauteur, octets, octets_miniature, etat, confirmee_le, cree_le, expire_le)
SELECT m.id, m.fil_id, m.auteur_id, 'fils/' || m.fil_id || '/i.jpg', 'fils/' || m.fil_id || '/m.jpg', 'image/jpeg', 'image/jpeg',
       800, 600, 1000, 100, 'confirmee', m.envoye_le, m.envoye_le, m.envoye_le + interval '90 days'
FROM public.com_messages m WHERE pg_catalog.right(m.cle_idempotence::text, 2) = '07' AND (pg_catalog.right(m.cle_idempotence::text, 5)::int / 100) % 10 = 0;
INSERT INTO public.com_message_coeurs (message_id, auteur, cree_le)
SELECT m.id, 'af000000-0000-4000-8000-0000000000d1', m.envoye_le
FROM public.com_messages m
WHERE pg_catalog.right(m.cle_idempotence::text, 2) = '03' AND (pg_catalog.right(m.cle_idempotence::text, 5)::int / 100) % 5 = 0
  AND m.auteur_id <> 'af000000-0000-4000-8000-0000000000d1';

-- Lectures : la partie A a lu jusqu'au 5e message ; d1 un fil sur deux ; d2 un sur trois.
INSERT INTO public.com_lectures (fil_id, profile_id, lu_jusqu_au)
SELECT f.id, f.partie_a_id, f.dernier_message_le - interval '40 minutes'
FROM public.com_fils f WHERE f.partie_a_nature = 'profil';
INSERT INTO public.com_lectures (fil_id, profile_id, lu_jusqu_au)
SELECT f.id, p.id, f.dernier_message_le - interval '40 minutes'
FROM public.com_fils f JOIN public.profiles p ON p.household_id = f.partie_a_id AND p.role = 'guardian'
WHERE f.partie_a_nature = 'foyer';
INSERT INTO public.com_lectures (fil_id, profile_id, lu_jusqu_au)
SELECT f.id, 'af000000-0000-4000-8000-0000000000d1', f.dernier_message_le - interval '20 minutes'
FROM public.com_fils f WHERE pg_catalog.right(f.id::text, 1) IN ('0','2','4','6','8') AND f.partie_b_nature = 'equipe';
INSERT INTO public.com_lectures (fil_id, profile_id, lu_jusqu_au)
SELECT f.id, 'af000000-0000-4000-8000-0000000000d2', f.dernier_message_le
FROM public.com_fils f WHERE pg_catalog.right(f.id::text, 1) IN ('0','3','6','9') AND f.partie_b_nature = 'equipe';
INSERT INTO public.com_lectures (fil_id, profile_id, lu_jusqu_au)
SELECT f.id, f.partie_b_id, f.dernier_message_le - interval '30 minutes'
FROM public.com_fils f WHERE f.partie_b_nature = 'profil';

SET session_replication_role = origin;
ANALYZE;
