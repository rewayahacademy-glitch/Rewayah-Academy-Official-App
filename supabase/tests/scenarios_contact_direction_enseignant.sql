-- WHATSAPP-ENSEIGNANT (14/12/2026, migration 20261214900000) : la direction lit le numero d'un enseignant pour lui
-- ecrire sur WhatsApp, sans etre nommee dans private.candidature_lecteurs_contact (table vide en production).
--  1 la direction active, non nommee : peutVoirContact vrai, lire_contact_candidature rend le numero, et la lecture
--    est journalisee (evenement lecture_contact, log_sensitive_access) ;
--  2 la portee par genre est inchangee : un dossier de l'autre cote reste hors_portee ;
--  3 un membre de l'equipe non nomme (associe), avec ou sans la capacite inscriptions.contacter : refuse (42501),
--    peutVoirContact faux ;
--  4 l'enseignant lui-meme (role teacher) : refuse (42501) ;
--  5 anon : aucun droit d'execution (42501) ;
--  6 la nomination reste valable (une direction nommee lit toujours).
-- Contre-epreuve : sans la migration, le point 1 echoue (peutVoirContact faux, puis 42501).
-- A rejouer sur une base NEUVE (stub_auth puis toutes les migrations). Annule tout a la fin. Aucun mot d'effacement.
-- Donnees fictives seulement.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := CASE WHEN p_id IS NULL THEN '{}'
                ELSE pg_catalog.json_build_object(
                       'sub', p_id, 'role', 'authenticated', 'aal', 'aal1',
                       'app_metadata', pg_catalog.json_build_object('role', p_role))::text END;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Un appel sous un role de l'API, au nom d'un compte.
CREATE FUNCTION pg_temp.en(p_id uuid, p_role text, p_sql text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.refus_en(p_id uuid, p_role text, p_sql text, p_code text, p_label text,
                                 p_db_role text DEFAULT 'authenticated') RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_passe boolean := false;
  v_code text;
  v_msg text;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  BEGIN
    EXECUTE pg_catalog.format('SET LOCAL ROLE %I', p_db_role);
    EXECUTE p_sql;
    v_passe := true;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE;
    v_msg := SQLERRM;
  END;
  EXECUTE 'RESET ROLE';
  IF v_passe THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT ROUGE : % (aucun refus)', p_label;
  END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT ROUGE : % (code % au lieu de % : %)', p_label, v_code, p_code, v_msg;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Les comptes : a1 direction (homme, non nommee), a2 direction (homme, nommee), h1 associe (homme, capacite par
-- defaut), h2 associe (homme, capacite inscriptions.contacter retiree), e1 enseignant (homme, son dossier E1),
-- e2 enseignante (femme, dossier F1).
INSERT INTO auth.users (id, email) VALUES
 ('7a140000-0000-4000-8000-000000000001', 'wa-a1@test.invalid'),
 ('7a140000-0000-4000-8000-000000000002', 'wa-a2@test.invalid'),
 ('7a140000-0000-4000-8000-000000000011', 'wa-h1@test.invalid'),
 ('7a140000-0000-4000-8000-000000000012', 'wa-h2@test.invalid'),
 ('7a140000-0000-4000-8000-000000000021', 'wa-e1@test.invalid'),
 ('7a140000-0000-4000-8000-000000000022', 'wa-e2@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender) VALUES
 ('7a140000-0000-4000-8000-000000000001', 'WA-ADM-0001', 'admin', 'Direction', 'Essai', 'active', 'male'),
 ('7a140000-0000-4000-8000-000000000002', 'WA-ADM-0002', 'admin', 'Direction', 'Nommee', 'active', 'male'),
 ('7a140000-0000-4000-8000-000000000011', 'WA-ASS-0001', 'associe', 'Associe', 'Un', 'active', 'male'),
 ('7a140000-0000-4000-8000-000000000012', 'WA-ASS-0002', 'associe', 'Associe', 'Deux', 'active', 'male'),
 ('7a140000-0000-4000-8000-000000000021', 'WA-ENS-0001', 'teacher', 'Enseignant', 'Essai', 'pending_kyc', 'male'),
 ('7a140000-0000-4000-8000-000000000022', 'WA-ENS-0002', 'teacher', 'Enseignante', 'Essai', 'pending_kyc', 'female');
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status) VALUES
 ('7a140000-0000-4000-8000-000000000021', 'FR', ARRAY[]::text[], 'pending'),
 ('7a140000-0000-4000-8000-000000000022', 'FR', ARRAY[]::text[], 'pending')
ON CONFLICT (profile_id) DO NOTHING;
INSERT INTO public.candidatures (id, profile_id, type_code, genre, nom_complet, etape, etat, issue, en_pause, source) VALUES
 ('7a14cccc-0000-4000-8000-000000000001', '7a140000-0000-4000-8000-000000000021', 'enseignant', 'male',
  'Fixture Enseignant Un', 'prequalification', 'en_examen', 'en_cours', false, 'lien_public'),
 ('7a14cccc-0000-4000-8000-000000000002', '7a140000-0000-4000-8000-000000000022', 'enseignant', 'female',
  'Fixture Enseignante Deux', 'prequalification', 'en_examen', 'en_cours', false, 'lien_public');
INSERT INTO public.candidature_contacts (candidature_id, courriel, telephone) VALUES
 ('7a14cccc-0000-4000-8000-000000000001', 'enseignant.un@exemple.invalid', '+33612345678'),
 ('7a14cccc-0000-4000-8000-000000000002', 'enseignante.deux@exemple.invalid', '+33698765432');
INSERT INTO private.candidature_lecteurs_contact (profile_id) VALUES ('7a140000-0000-4000-8000-000000000002');
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle) VALUES
 ('7a140000-0000-4000-8000-000000000012', 'inscriptions.contacter', 'retiree', '7a140000-0000-4000-8000-000000000001',
  'scenario : sans contact', '7a14ffff-0000-4000-8000-000000000001');

\o
-- 1. La direction active, non nommee.
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.candidature_lecteurs_contact
                                 WHERE profile_id = '7a140000-0000-4000-8000-000000000001'),
  'la direction a1 n''est pas nommee dans la table');
SELECT pg_temp.vrai((pg_temp.en('7a140000-0000-4000-8000-000000000001', 'admin',
  $$SELECT public.capacites_candidatures()$$) ->> 'peutVoirContact')::boolean,
  'direction non nommee : peutVoirContact vrai (le bouton Voir et le bouton WhatsApp apparaissent)');
SELECT pg_temp.vrai(pg_temp.en('7a140000-0000-4000-8000-000000000001', 'admin',
  $$SELECT public.lire_contact_candidature('7a14cccc-0000-4000-8000-000000000001')$$) ->> 'telephone' = '+33612345678',
  'direction non nommee : lit le numero de l''enseignant');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.candidature_evenements
    WHERE candidature_id = '7a14cccc-0000-4000-8000-000000000001' AND type = 'lecture_contact'
      AND auteur_id = '7a140000-0000-4000-8000-000000000001') = 1
  AND (SELECT count(*) FROM public.audit_logs WHERE action = 'candidature_lecture_contact'
         AND row_id = '7a14cccc-0000-4000-8000-000000000001') = 1,
  'la lecture du numero est journalisee (evenement lecture_contact et audit)');

-- 2. La portee par genre ne change pas.
SELECT pg_temp.vrai(pg_temp.en('7a140000-0000-4000-8000-000000000001', 'admin',
  $$SELECT public.lire_contact_candidature('7a14cccc-0000-4000-8000-000000000002')$$) = '{"erreur": "hors_portee"}'::jsonb,
  'direction homme : le numero d''une enseignante reste hors portee');

-- 3. Un membre de l'equipe non nomme, avec ou sans la capacite.
SELECT pg_temp.vrai(NOT coalesce((pg_temp.en('7a140000-0000-4000-8000-000000000011', 'associe',
  $$SELECT public.capacites_candidatures()$$) ->> 'peutVoirContact')::boolean, false),
  'associe avec inscriptions.contacter par defaut : peutVoirContact faux');
SELECT pg_temp.refus_en('7a140000-0000-4000-8000-000000000011', 'associe',
  $$SELECT public.lire_contact_candidature('7a14cccc-0000-4000-8000-000000000001')$$, '42501',
  'associe avec inscriptions.contacter, sans mission : numero refuse');
SELECT pg_temp.refus_en('7a140000-0000-4000-8000-000000000012', 'associe',
  $$SELECT public.lire_contact_candidature('7a14cccc-0000-4000-8000-000000000001')$$, '42501',
  'associe non nomme et sans capacite : numero refuse');

-- 4. L'enseignant lui-meme.
SELECT pg_temp.refus_en('7a140000-0000-4000-8000-000000000021', 'teacher',
  $$SELECT public.lire_contact_candidature('7a14cccc-0000-4000-8000-000000000001')$$, '42501',
  'enseignant : aucun contact de dossier');

-- 5. anon.
SELECT pg_temp.refus_en(NULL, NULL,
  $$SELECT public.lire_contact_candidature('7a14cccc-0000-4000-8000-000000000001')$$, '42501',
  'anon : aucune execution', 'anon');
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.lire_contact_candidature(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.capacites_candidatures()', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.cand_lecteur()', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.cand_lecteur()', 'EXECUTE'),
  'droits : anon n''execute rien, cand_lecteur reste privee');

-- 6. La nomination reste valable.
SELECT pg_temp.vrai(pg_temp.en('7a140000-0000-4000-8000-000000000002', 'admin',
  $$SELECT public.lire_contact_candidature('7a14cccc-0000-4000-8000-000000000001')$$) ->> 'telephone' = '+33612345678',
  'direction nommee : lit toujours le numero');

-- Aucune ligne laissee : tout est annule.
ROLLBACK;
