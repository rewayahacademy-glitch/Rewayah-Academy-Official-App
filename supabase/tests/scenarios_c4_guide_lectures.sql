-- C4 CANDIDATS (migration 20261210213000) : les lectures du guide de l'enseignant, l'accuse de reception d'une candidature,
-- la lecture sans compte preparee et eteinte.
--
-- Ce que le scenario prouve (il ECHOUE sans la migration, il PASSE avec) :
--   1. anonyme : aucun droit sur marquer_guide_lu ni guide_lecture_etat (42501) ; lire_guide_public lui repond « ferme » ;
--   2. un candidat sans accords ne peut pas se dire lecteur : refus « acces », aucune ligne ; son etat reste « pas lu » ;
--   3. un candidat aux trois accords : « lu », premiere lecture posee ; une seconde ouverture compte 2 et garde la premiere ;
--      son etat dit « lu » ; il ne voit jamais l'etat d'un autre ;
--   4. la direction (role admin) : refus « acces » (le guide lui est ferme par lire_lettre_candidats) ;
--   5. l'envoi d'une candidature d'enseignant (transition 6) met en file UN courriel candidature_recue, categorie recrutement,
--      vers l'adresse du compte ; un second envoi n'en ajoute pas ; une autre transition n'en met aucun ;
--   6. candidature_recue est servi hors plafond ; lien_inscription ne l'est toujours pas ;
--   7. lire_guide_public : fermee par defaut ; ouverte seulement par app_config 'guide.lecture_publique' = true (14 parties) ;
--      la valeur texte "true" ne l'ouvre pas ;
--   8. lecture directe de private.guide_lectures refusee a authenticated.
--
-- Base PostgreSQL jetable apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'C4 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT pg_catalog.md5('c4-guide-' || p)::uuid $$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', CASE WHEN p_id IS NULL THEN '' ELSE pg_catalog.json_build_object(
    'sub', p_id, 'aal', 'aal1', 'app_metadata', pg_catalog.json_build_object('role', p_role))::text END, true);
END $$;

-- Fixtures ------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT pg_temp.id(x), 'c4-guide-' || x || '@test.invalid' FROM unnest(ARRAY['adm', 'c0', 'c3']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, access_until)
VALUES (pg_temp.id('adm'), 'C4G-ADM-0001', 'admin', NULL, 'Direction', 'Fictive', 'active', 'male', NULL),
       (pg_temp.id('c0'), 'C4G-ENS-0001', 'teacher', NULL, 'Candidat', 'Zero', 'pending_kyc', 'female', NULL),
       (pg_temp.id('c3'), 'C4G-ENS-0002', 'teacher', NULL, 'Candidat', 'Trois', 'pending_kyc', 'female', NULL);
INSERT INTO public.teacher_profiles (profile_id)
SELECT pg_temp.id(x) FROM unnest(ARRAY['c0', 'c3']) AS x
ON CONFLICT (profile_id) DO NOTHING;
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, en_pause, source)
VALUES (pg_temp.id('k0'), 'enseignant', pg_temp.id('c0'), 'female', 'Candidat Zero', 'prequalification', 'a_completer', 'en_cours', false, 'lien_public'),
       (pg_temp.id('k3'), 'enseignant', pg_temp.id('c3'), 'female', 'Candidat Trois', 'prequalification', 'a_completer', 'en_cours', false, 'lien_public');

-- c3 accepte les trois accords (le contrat se signe sous son propre jeton : garde de signature).
SELECT pg_temp.qui(pg_temp.id('c3'), 'teacher');
SET LOCAL ROLE authenticated;
INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
SELECT pg_temp.id('c3'), 'teacher_nda', t.version
  FROM public.contract_texts t WHERE t.contract_kind = 'teacher_nda' AND t.locale = 'fr' AND t.is_current;
RESET ROLE;
INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
VALUES (pg_temp.id('c3'), 'teacher_religious_framework', public.cadre_religieux_version_requise()),
       (pg_temp.id('c3'), 'teacher_conduct_code', public.code_conduite_version_requise());

-- 1. Anonyme --------------------------------------------------------------------------------------------------------------
SELECT pg_temp.qui(NULL, NULL);
SET LOCAL ROLE anon;
DO $anon$
BEGIN
  BEGIN
    PERFORM public.marquer_guide_lu();
    RAISE EXCEPTION 'C4 ROUGE : anon a pu appeler marquer_guide_lu';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM public.guide_lecture_etat();
    RAISE EXCEPTION 'C4 ROUGE : anon a pu appeler guide_lecture_etat';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END
$anon$;
SELECT pg_temp.vrai(public.lire_guide_public('fr') = '{"acces": false, "raison": "ferme"}'::jsonb,
  '1. anon : lecture sans compte fermee par defaut, sans texte');
RESET ROLE;

-- 2. Candidat sans accords ---------------------------------------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.id('c0'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.marquer_guide_lu() = '{"lu": false, "raison": "acces"}'::jsonb, '2. sans accords : refus « acces »');
SELECT pg_temp.vrai((public.guide_lecture_etat() ->> 'lu') = 'false', '2. sans accords : pas lu');
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.guide_lectures WHERE profil_id = pg_temp.id('c0')), '2. aucune ligne');

-- 3. Candidat aux trois accords ------------------------------------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.id('c3'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((public.lire_lettre_candidats('fr') ->> 'acces') = 'true', '3. fixture : c3 lit le guide');
SELECT pg_temp.vrai((public.marquer_guide_lu() ->> 'lu') = 'true', '3. premiere ouverture : lu');
SELECT pg_temp.vrai((public.marquer_guide_lu() ->> 'lu') = 'true', '3. seconde ouverture : lu');
SELECT pg_temp.vrai((public.guide_lecture_etat() ->> 'lu') = 'true'
                    AND (public.guide_lecture_etat() ->> 'premiere_lecture') IS NOT NULL, '3. etat : lu, premiere lecture posee');
DO $direct$
BEGIN
  PERFORM 1 FROM private.guide_lectures;
  RAISE EXCEPTION 'C4 ROUGE : authenticated lit private.guide_lectures';
EXCEPTION WHEN insufficient_privilege THEN NULL;
END
$direct$;
RESET ROLE;
SELECT pg_temp.vrai((SELECT ouvertures FROM private.guide_lectures WHERE profil_id = pg_temp.id('c3')) = 2
                    AND (SELECT premiere_lecture <= derniere_lecture FROM private.guide_lectures WHERE profil_id = pg_temp.id('c3')),
  '3. deux ouvertures comptees, la premiere gardee');
-- c0 ne voit pas l'etat de c3.
SELECT pg_temp.qui(pg_temp.id('c0'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((public.guide_lecture_etat() ->> 'lu') = 'false', '3. chacun ne lit que son etat');
RESET ROLE;

-- 4. La direction --------------------------------------------------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.id('adm'), 'admin');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.marquer_guide_lu() = '{"lu": false, "raison": "acces"}'::jsonb, '4. direction : refus « acces »');
RESET ROLE;

-- 5. L'accuse de reception ------------------------------------------------------------------------------------------------------
SELECT pg_temp.qui(NULL, NULL);
INSERT INTO public.candidature_evenements (candidature_id, type, etape_avant, etape_apres, details)
VALUES (pg_temp.id('k3'), 'transition', 'prequalification', 'prequalification', '{"transition": 6, "geste": "envoyer"}'::jsonb);
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.courriels_sortants s
    WHERE s.modele = 'candidature_recue' AND s.destinataire_profil = pg_temp.id('c3')
      AND s.categorie = 'recrutement' AND s.destinataire_adresse = 'c4-guide-c3@test.invalid'
      AND s.cle_idempotence = 'candidature_recue:' || pg_temp.id('k3')::text) = 1,
  '5. envoi : un accuse de reception en file');
INSERT INTO public.candidature_evenements (candidature_id, type, etape_avant, etape_apres, details)
VALUES (pg_temp.id('k3'), 'transition', 'prequalification', 'prequalification', '{"transition": "6"}'::jsonb),
       (pg_temp.id('k0'), 'transition', 'prequalification', 'prequalification', '{"transition": 7}'::jsonb);
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants s WHERE s.modele = 'candidature_recue') = 1,
  '5. second envoi : rien de plus ; autre transition : rien');

-- 6. Hors plafond -----------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(private.courriel_hors_plafond(false, 'candidature_recue')
                    AND NOT private.courriel_hors_plafond(false, 'lien_inscription'), '6. hors plafond');

-- 7. Lecture sans compte -------------------------------------------------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES ('guide.lecture_publique', '"true"'::jsonb)
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
SET LOCAL ROLE anon;
SELECT pg_temp.vrai((public.lire_guide_public('fr') ->> 'acces') = 'false', '7. la valeur texte "true" n ouvre pas');
RESET ROLE;
UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'guide.lecture_publique';
SET LOCAL ROLE anon;
SELECT pg_temp.vrai((public.lire_guide_public('ar') ->> 'acces') = 'true'
                    AND (public.lire_guide_public('ar') ->> 'langue') = 'ar'
                    AND jsonb_array_length(public.lire_guide_public('ar') -> 'parties') = 14
                    AND (public.lire_guide_public('xx') ->> 'langue') = 'fr',
  '7. ouverte par le reglage : 14 parties, langue rendue, repli francais');
RESET ROLE;

-- 8. Droits ------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(NOT has_table_privilege('authenticated', 'private.guide_lectures', 'SELECT')
                    AND NOT has_function_privilege('authenticated', 'private.c4_candidature_recue_enfiler()', 'EXECUTE')
                    AND has_function_privilege('anon', 'public.lire_guide_public(text)', 'EXECUTE'),
  '8. droits');

ROLLBACK;
