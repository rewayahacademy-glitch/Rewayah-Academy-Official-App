-- APPAREIL-ELEVE (31/12/2026), migration 20261226401300 : on filme le QR, on entre le code.
--   1. la reference seule ne connecte rien ; elle dit que la demande attend, et pour quel prenom ;
--   2. cinq mauvais codes ferment la demande, meme pour le bon code, avec ou sans la reference ; le tuteur le voit ;
--   3. le bon code connecte une fois ; ensuite la demande a servi ;
--   4. expiree, remplacee, reference inventee : chacune sa reponse, sans prenom ;
--   5. le code d'un autre enfant ne passe pas avec cette reference ;
--   6. la saisie sans QR marche encore, et ses mauvais codes sont comptes ;
--   7. l'enfant voit dans la Bibliotheque ce que voit sa famille ;
--   8. droits. Tout est annule a la fin. Donnees de test seulement.
\set ON_ERROR_STOP 1
BEGIN;
SET LOCAL client_min_messages = warning;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('ac000000-0000-4000-8000-' || substr(md5(p), 1, 12))::uuid $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.jsonb_build_object('aal', 'aal1', 'sub', p_id, 'app_metadata',
  pg_catalog.jsonb_build_object('role', p_role, 'household_id', pg_temp.id('foyer')))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'APPAREIL ROUGE : %', p_label; END IF;
END $$;
CREATE FUNCTION pg_temp.refuse(p jsonb, p_refus text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p ->> 'refus' IS DISTINCT FROM p_refus OR p ? 'device_token' THEN
    RAISE EXCEPTION 'APPAREIL ROUGE : % (rendu %)', p_label, p - 'device_token';
  END IF;
END $$;

INSERT INTO auth.users (id, email) VALUES
  (pg_temp.id('tuteur'), 'appareil-tuteur@example.test'), (pg_temp.id('direction'), 'appareil-direction@example.test'),
  (pg_temp.id('amina'), 'appareil-amina@example.test'), (pg_temp.id('yusuf'), 'appareil-yusuf@example.test');
INSERT INTO public.households (id, timezone, usage_inscription) VALUES (pg_temp.id('foyer'), 'Europe/Paris', 'famille');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.id('direction'), 'APPC00000000', 'admin', NULL, 'Direction', 'Test', 'active', 'female'),
  (pg_temp.id('tuteur'), 'APPC00000001', 'guardian', pg_temp.id('foyer'), 'Mariama', 'Test', 'active', 'female'),
  (pg_temp.id('amina'), 'APPC00000003', 'student', pg_temp.id('foyer'), 'Amina', 'Test', 'active', 'female'),
  (pg_temp.id('yusuf'), 'APPC00000004', 'student', pg_temp.id('foyer'), 'Yusuf', 'Test', 'active', 'male');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy) VALUES
  (pg_temp.id('amina'), 'minor', 'child', 'forbidden'), (pg_temp.id('yusuf'), 'minor', 'child', 'forbidden');

-- Le geste du tuteur : un code, puis la reference lue dans sa vue, comme l'application.
CREATE TEMP TABLE demandes (nom text PRIMARY KEY, reference uuid, code text) ON COMMIT DROP;
CREATE FUNCTION pg_temp.demander(p_nom text, p_eleve text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_code text; v_ref uuid;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id('tuteur'), 'guardian');
  SET LOCAL ROLE authenticated;
  SELECT code INTO v_code FROM public.creer_code_appairage(pg_temp.id(p_eleve));
  SELECT v.id INTO v_ref FROM public.mes_codes_appairage_v v
   WHERE v.student_profile_id = pg_temp.id(p_eleve) AND v.consumed_at IS NULL AND v.bloque_le IS NULL;
  RESET ROLE;
  INSERT INTO demandes VALUES (p_nom, v_ref, v_code);
END $$;
CREATE FUNCTION pg_temp.essayer(p_ref uuid, p_code text, p_appareil text DEFAULT 'tablette') RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  SET LOCAL ROLE service_role;
  v := public.valider_code_appareil(p_ref, p_code, p_appareil, 'android');
  RESET ROLE;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.ref(p text) RETURNS uuid LANGUAGE sql AS $$ SELECT reference FROM demandes WHERE nom = p $$;
CREATE FUNCTION pg_temp.code(p text) RETURNS text LANGUAGE sql AS $$ SELECT code FROM demandes WHERE nom = p $$;
-- Un code du bon alphabet, jamais celui de la demande.
CREATE FUNCTION pg_temp.faux(p text) RETURNS text LANGUAGE sql AS
  $$ SELECT CASE WHEN pg_temp.code(p) = 'ZZZZZZ' THEN 'YYYYYY' ELSE 'ZZZZZZ' END $$;

-- 1 et 2.
SELECT pg_temp.demander('un', 'amina');
SELECT pg_temp.vrai(public.etat_code_appareil(pg_temp.ref('un')) = '{"etat":"attendu","prenom":"Amina"}', '1 etat attendu');
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.ref('un'), ''), 'code faux', '1 la reference seule ne connecte pas');
SELECT pg_temp.vrai(pg_temp.essayer(pg_temp.ref('un'), pg_temp.faux('un')) = '{"refus":"code faux","restants":3}', '2 essais restants');
SELECT pg_temp.essayer(pg_temp.ref('un'), pg_temp.faux('un')), pg_temp.essayer(pg_temp.ref('un'), pg_temp.faux('un')) \g /dev/null
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.ref('un'), pg_temp.faux('un')), 'code bloque', '2 cinquieme essai');
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.ref('un'), pg_temp.code('un')), 'code bloque', '2 le bon code apres cinq essais');
SELECT pg_temp.refuse(pg_temp.essayer(NULL, pg_temp.code('un')), 'code bloque', '2 le bon code sans la reference');
SELECT pg_temp.vrai(public.etat_code_appareil(pg_temp.ref('un')) = '{"etat":"bloque"}', '2 etat ferme, sans prenom');
SELECT pg_temp.qui(pg_temp.id('tuteur'), 'guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT bloque_le IS NOT NULL FROM public.mes_codes_appairage_v
                      WHERE student_profile_id = pg_temp.id('amina')), '2 le tuteur le voit');
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.devices WHERE profile_id = pg_temp.id('amina')), '2 aucun appareil');

-- 3. Un mauvais code n'empeche pas le bon ; minuscules et espaces acceptes.
SELECT pg_temp.demander('deux', 'amina');
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.ref('deux'), pg_temp.faux('deux')), 'code faux', '3 un mauvais code');
CREATE TEMP TABLE rendu ON COMMIT DROP AS
  SELECT pg_temp.essayer(pg_temp.ref('deux'), ' ' || lower(pg_temp.code('deux')) || ' ') AS r;
SELECT pg_temp.vrai((SELECT (r ->> 'profile_id')::uuid = pg_temp.id('amina') AND length(r ->> 'device_token') = 64 FROM rendu),
                    '3 le bon code connecte');
SELECT pg_temp.vrai((SELECT public.profil_du_jeton_appareil(r ->> 'device_token') = pg_temp.id('amina') FROM rendu),
                    '3 le jeton ouvre le profil');
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.ref('deux'), pg_temp.code('deux'), 'autre'), 'code deja utilise', '3 usage unique');
SELECT pg_temp.refuse(pg_temp.essayer(NULL, pg_temp.code('deux'), 'autre'), 'code deja utilise', '3 usage unique, a la main');
SELECT pg_temp.vrai(public.etat_code_appareil(pg_temp.ref('deux')) = '{"etat":"utilise"}', '3 etat utilise, sans prenom');

-- 4 et 5.
SELECT pg_temp.demander('trois', 'yusuf');
SELECT pg_temp.demander('quatre', 'yusuf');
SELECT pg_temp.vrai(public.etat_code_appareil(pg_temp.ref('trois')) = '{"etat":"remplace"}', '4 etat remplace');
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.ref('trois'), pg_temp.code('trois')), 'code remplace', '4 remplace');
SELECT pg_temp.demander('soeur', 'amina');
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.ref('quatre'), pg_temp.code('soeur')), 'code faux', '5 le code de la soeur');
UPDATE public.device_pairing_codes SET expires_at = now() - interval '1 minute' WHERE id = pg_temp.ref('quatre');
SELECT pg_temp.vrai(public.etat_code_appareil(pg_temp.ref('quatre')) = '{"etat":"expire"}', '4 etat expire');
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.ref('quatre'), pg_temp.code('quatre')), 'code expire', '4 expire');
SELECT pg_temp.vrai(public.etat_code_appareil(pg_temp.id('inventee')) = '{"etat":"inconnu"}', '4 etat inconnu');
SELECT pg_temp.refuse(pg_temp.essayer(pg_temp.id('inventee'), pg_temp.code('soeur')), 'code inconnu', '4 reference inventee');

-- 6. A la main.
SELECT pg_temp.vrai((SELECT essais = 0 FROM private.appairage_saisies), '6 compteur a zero');
SELECT pg_temp.refuse(pg_temp.essayer(NULL, pg_temp.faux('soeur')), 'code inconnu', '6 inconnu');
SELECT pg_temp.vrai((SELECT essais = 1 FROM private.appairage_saisies), '6 compte');
UPDATE private.appairage_saisies SET essais = 300;
SELECT pg_temp.refuse(pg_temp.essayer(NULL, pg_temp.code('soeur')), 'trop d''essais', '6 limite');
UPDATE private.appairage_saisies SET debut = now() - interval '11 minutes';
SELECT pg_temp.vrai(pg_temp.essayer(NULL, pg_temp.code('soeur'), 'telephone') ? 'device_token', '6 dix minutes plus tard');

-- 7. La meme Bibliotheque.
SELECT app_private.library_semer_livres_classe() \g /dev/null
UPDATE public.library_resource SET access_policy = 'inscrits' WHERE id::text LIKE 'c1a55e00-%';
CREATE FUNCTION pg_temp.voit(p_nom text, p_role text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id(p_nom), p_role);
  SET LOCAL ROLE authenticated;
  SELECT string_agg(e ->> 'id', ' ' ORDER BY e ->> 'id') INTO v
    FROM pg_catalog.jsonb_array_elements(public.bibliotheque_catalogue_lecteur()) e;
  RESET ROLE;
  RETURN v;
END $$;
SELECT pg_temp.vrai(pg_temp.voit('tuteur', 'guardian') LIKE '%c1a55e00-0000-4000-8000-000000000005%', '7 la famille voit les livres');
SELECT pg_temp.vrai(pg_temp.voit('amina', 'student') = pg_temp.voit('tuteur', 'guardian')
                AND pg_temp.voit('yusuf', 'student') = pg_temp.voit('tuteur', 'guardian'), '7 l''enfant voit les memes');

-- 8. Droits.
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.etat_code_appareil(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.etat_code_appareil(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.valider_code_appareil(uuid,text,text,text)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.valider_code_appareil(uuid,text,text,text)', 'EXECUTE')
  AND NOT has_table_privilege('service_role', 'private.appairage_saisies', 'SELECT'), '8 droits');
ROLLBACK;
\echo 'APPAREIL-ELEVE : tout vert'
