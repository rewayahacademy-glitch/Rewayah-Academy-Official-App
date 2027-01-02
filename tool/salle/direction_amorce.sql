-- COURS EN DIRECT (01/01/2027) : l'ecole d'essai de tool/salle/direction_en_direct.mjs, base LOCALE seulement.
-- Deux directions, quatre enseignants, quatre eleves, deux classes. Donnees fictives, idempotent.
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$ SELECT ('cd0d0000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
CREATE TEMP TABLE gens (q text, courriel text, role text, prenom text, genre text, foyer text);
INSERT INTO gens VALUES
 ('d1','e2e-cd-d1@example.com','admin','Salif','male',NULL), ('d2','e2e-cd-d2@example.com','admin','Omar','male',NULL),
 ('a1','e2e-cd-a@example.com','teacher','Alpha','male',NULL), ('a2','e2e-cd-f@example.com','teacher','Fatou','female',NULL),
 ('a3','e2e-cd-b@example.com','teacher','Bara','male',NULL), ('a4','e2e-cd-c@example.com','teacher','Habib','male',NULL),
 ('b1','e2e-cd-p1@example.com','guardian','Parent1','female','b1'), ('b2','e2e-cd-p2@example.com','guardian','Parent2','female','b2'),
 ('b3','e2e-cd-p3@example.com','guardian','Parent3','female','b3'), ('b4','e2e-cd-p4@example.com','guardian','Parent4','female','b4'),
 ('e1','e2e-cd-e1@example.com','student','Yusuf','male','b1'), ('e2','e2e-cd-e2@example.com','student','Idris','male','b2'),
 ('e3','e2e-cd-e3@example.com','student','Amine','male','b3'), ('e4','e2e-cd-e4@example.com','student','Maryam','female','b4');
INSERT INTO auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data,
  raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
SELECT '00000000-0000-0000-0000-000000000000', pg_temp.u(q), 'authenticated', 'authenticated', courriel,
  extensions.crypt(:'mdp', extensions.gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''
  FROM gens ON CONFLICT DO NOTHING;
INSERT INTO auth.identities (id, user_id, provider_id, identity_data, provider, created_at, updated_at, last_sign_in_at)
SELECT gen_random_uuid(), pg_temp.u(q), pg_temp.u(q)::text, jsonb_build_object('sub', pg_temp.u(q)::text, 'email', courriel, 'email_verified', true),
  'email', now(), now(), now() FROM gens g WHERE NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = pg_temp.u(g.q));
INSERT INTO public.households (id, timezone) SELECT pg_temp.u(q), 'Europe/Paris' FROM gens WHERE role = 'guardian' ON CONFLICT DO NOTHING;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(q), 'E2E-CD-' || q, role::public.app_role, CASE WHEN foyer IS NOT NULL THEN pg_temp.u(foyer) END, prenom, 'Essai',
  (CASE WHEN role = 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status, genre::public.gender FROM gens
 ORDER BY role = 'student' ON CONFLICT DO NOTHING;
UPDATE public.households h SET primary_guardian_id = h.id WHERE h.id IN (SELECT pg_temp.u(q) FROM gens WHERE role = 'guardian') AND h.primary_guardian_id IS NULL;
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
SELECT pg_temp.u(q), 'minor', 'standard', 'allowed' FROM gens WHERE role = 'student' ON CONFLICT (profile_id) DO UPDATE SET camera_policy = 'allowed';
INSERT INTO public.teacher_profiles (profile_id, country, kyc_status, languages, titre)
SELECT pg_temp.u(q), 'FR', 'approved', '{fr}', CASE WHEN genre = 'male' THEN 'sayyid' ELSE 'sayyida' END FROM gens WHERE role = 'teacher' ON CONFLICT DO NOTHING;
DO $c$
DECLARE v record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v IN SELECT id FROM public.profiles WHERE immutable_id LIKE 'E2E-CD-a%' AND account_status <> 'active' LOOP
    PERFORM set_config('request.jwt.claim.sub', v.id::text, true);
    PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"},"sub":"' || v.id || '"}', true);
    PERFORM public.signer_contrat(v_nda, 'Essai cours en direct');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version) VALUES (v.id, 'recording_and_control_notice', v_notice),
      (v.id, 'teacher_conduct_code', public.code_conduite_version_requise()) ON CONFLICT DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v.id;
  END LOOP;
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
END $c$;
INSERT INTO public.lieux (profil_id, saisi_par, ville_id, ville, pays_code, fuseau_iana, latitude, longitude)
SELECT pg_temp.u(q), pg_temp.u(q), 2988507, 'Paris', 'FR', 'Europe/Paris', 48.853, 2.349 FROM gens g
 WHERE role = 'teacher' AND NOT EXISTS (SELECT 1 FROM public.lieux l WHERE l.profil_id = pg_temp.u(g.q));
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u(x.g), pg_temp.u(x.t), 'enfant', 5, x.nom, extract(isodow FROM now() + interval '3 days')::int, x.h, 'Europe/Paris', x.genre, now() - interval '2 days'
  FROM (VALUES ('c1','a1','E2E Al-Fath',10,'hommes'), ('c2','a2','E2E An-Nur',12,'femmes')) x(g, t, nom, h, genre) ON CONFLICT DO NOTHING;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u(x.g), pg_temp.u(x.e), now() - interval '1 day' FROM (VALUES ('c1','e1'),('c1','e2'),('c1','e3'),('c2','e4')) x(g, e)
 WHERE NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = pg_temp.u(x.e));
-- La double verification de la direction (cle d'essai, base locale).
INSERT INTO auth.mfa_factors (id, user_id, friendly_name, factor_type, status, secret, created_at, updated_at)
SELECT gen_random_uuid(), pg_temp.u(q), 'E2E', 'totp', 'verified', :'cle', now(), now() FROM gens g
 WHERE role = 'admin' AND NOT EXISTS (SELECT 1 FROM auth.mfa_factors f WHERE f.user_id = pg_temp.u(g.q));
SELECT string_agg(first_name || ':' || account_status, ' ' ORDER BY immutable_id) FROM public.profiles WHERE immutable_id LIKE 'E2E-CD-%';
