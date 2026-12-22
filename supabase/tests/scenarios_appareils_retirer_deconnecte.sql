-- LOT APPAREILS (22/12/2026), migration 20261222043000 : « Retirer » un appareil d'enfant le deconnecte.
--   1. l'appareil dit sa session (jeton juste) ; un jeton faux, un autre eleve, un tuteur, un visiteur : rien ou refus ;
--   2. retirer cet appareil ferme SA session, pas celle de l'autre appareil de l'eleve, ni celle de son frere, ni
--      celle du tuteur ; son jeton n'ouvre plus rien ;
--   3. session inconnue : toutes les sessions de l'eleve se ferment (jamais aucune) ;
--   4. un second appui ne ferme rien de plus ; un tuteur d'un autre foyer est refuse et ne ferme rien ;
--   5. un appareil reconnecte porte sa date et sa plateforme du jour, et ne garde pas l'ancienne session ;
--   6. droits. Tout est annule a la fin. Donnees de test seulement.
\set ON_ERROR_STOP 1
BEGIN;
SET LOCAL client_min_messages = warning;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('ab000000-0000-4000-8000-' || substr(md5(p), 1, 12))::uuid $$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_foyer uuid, p_session uuid DEFAULT NULL) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_jwt text := pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object('aal', 'aal1', 'session_id', p_session,
    'app_metadata', pg_catalog.jsonb_build_object('role', p_role, 'household_id', p_foyer)))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'APPAREILS ROUGE : %', p_label;
  END IF;
END $$;

-- Un appel d'un compte connecte, sous le role authenticated.
CREATE FUNCTION pg_temp.client(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
EXCEPTION WHEN OTHERS THEN
  EXECUTE 'RESET ROLE';
  RAISE;
END $$;

CREATE FUNCTION pg_temp.refus(p_sql text, p_debut text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    PERFORM pg_temp.client(p_sql);
    RAISE EXCEPTION 'APPAREILS ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF position(p_debut in SQLERRM) = 0 THEN
      RAISE EXCEPTION 'APPAREILS ROUGE : % (%)', p_label, SQLERRM;
    END IF;
  END;
END $$;

-- auth.sessions fait partie de Supabase Auth, absente du stub : ce que la fonction lit et ecrit, rien de plus.
CREATE TABLE IF NOT EXISTS auth.sessions (id uuid PRIMARY KEY, user_id uuid NOT NULL);
ALTER TABLE auth.sessions ADD COLUMN IF NOT EXISTS not_after timestamptz;

INSERT INTO auth.users (id, email) VALUES
  (pg_temp.id('tuteur'), 'appareils-tuteur@example.test'), (pg_temp.id('voisin'), 'appareils-voisin@example.test'),
  (pg_temp.id('amina'), 'appareils-amina@example.test'), (pg_temp.id('yusuf'), 'appareils-yusuf@example.test');
INSERT INTO public.households (id, timezone, usage_inscription) VALUES
  (pg_temp.id('foyer'), 'Europe/Paris', 'famille'), (pg_temp.id('foyer2'), 'Europe/Paris', 'famille');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.id('tuteur'), 'APPA00000001', 'guardian', pg_temp.id('foyer'), 'Mariama', 'Test', 'active', 'female'),
  (pg_temp.id('voisin'), 'APPA00000002', 'guardian', pg_temp.id('foyer2'), 'Omar', 'Test', 'active', 'male'),
  (pg_temp.id('amina'), 'APPA00000003', 'student', pg_temp.id('foyer'), 'Amina', 'Test', 'active', 'female'),
  (pg_temp.id('yusuf'), 'APPA00000004', 'student', pg_temp.id('foyer'), 'Yusuf', 'Test', 'active', 'male');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy) VALUES
  (pg_temp.id('amina'), 'minor', 'child', 'forbidden'), (pg_temp.id('yusuf'), 'minor', 'child', 'forbidden');
INSERT INTO auth.sessions (id, user_id) VALUES
  (pg_temp.id('s-tablette'), pg_temp.id('amina')), (pg_temp.id('s-telephone'), pg_temp.id('amina')),
  (pg_temp.id('s-yusuf'), pg_temp.id('yusuf')), (pg_temp.id('s-tuteur'), pg_temp.id('tuteur'));

-- Le tuteur cree un code, l'appareil le consomme ; les jetons restent dans une table du test.
CREATE TEMP TABLE jetons (nom text PRIMARY KEY, appareil uuid, jeton text) ON COMMIT DROP;
CREATE FUNCTION pg_temp.appairer(p_nom text, p_eleve text, p_plateforme text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_code text; r record;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id('tuteur'), 'guardian', pg_temp.id('foyer'));
  v_code := pg_temp.client(format('SELECT code FROM public.creer_code_appairage(%L)', pg_temp.id(p_eleve)));
  SELECT * INTO r FROM public.consommer_code_appairage(v_code, 'empreinte-' || p_nom, p_plateforme);
  INSERT INTO jetons VALUES (p_nom, r.device_id, r.device_token)
    ON CONFLICT (nom) DO UPDATE SET appareil = excluded.appareil, jeton = excluded.jeton;
END $$;
CREATE FUNCTION pg_temp.dire_session(p_nom text, p_eleve text, p_session text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(pg_temp.id(p_eleve), 'student', pg_temp.id('foyer'), pg_temp.id(p_session));
  RETURN pg_temp.client(format('SELECT public.rattacher_session_appareil(%L)::text',
    (SELECT j.jeton FROM jetons j WHERE j.nom = p_nom)));
END $$;
CREATE FUNCTION pg_temp.retirer(p_nom text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(pg_temp.id('tuteur'), 'guardian', pg_temp.id('foyer'));
  PERFORM pg_temp.client(format('SELECT public.revoquer_appareil(%L)::text',
    (SELECT j.appareil FROM jetons j WHERE j.nom = p_nom)));
END $$;
CREATE FUNCTION pg_temp.ouverte(p_session text) RETURNS boolean LANGUAGE sql AS
  $$ SELECT s.not_after IS NULL FROM auth.sessions s WHERE s.id = pg_temp.id(p_session) $$;

SELECT pg_temp.appairer('tablette', 'amina', 'ios');
SELECT pg_temp.appairer('telephone', 'amina', 'android');
SELECT pg_temp.appairer('yusuf', 'yusuf', 'windows');

-- 1. L'appareil dit sa session.
SELECT pg_temp.vrai(pg_temp.dire_session('tablette', 'amina', 's-tablette') = 'true', '1a la tablette dit sa session');
SELECT pg_temp.vrai(pg_temp.dire_session('telephone', 'amina', 's-telephone') = 'true', '1b le telephone dit la sienne');
SELECT pg_temp.vrai(pg_temp.dire_session('tablette', 'yusuf', 's-yusuf') = 'false', '1c le jeton d un autre eleve ne rattache rien');
SELECT pg_temp.vrai((SELECT d.auth_session_id = pg_temp.id('s-tablette') FROM public.devices d
  JOIN jetons j ON j.appareil = d.id WHERE j.nom = 'tablette'), '1d la session de la tablette est la sienne');
SELECT pg_temp.qui(pg_temp.id('amina'), 'student', pg_temp.id('foyer'), pg_temp.id('s-tablette'));
SELECT pg_temp.vrai(pg_temp.client('SELECT public.rattacher_session_appareil(''jeton-invente'')::text') = 'false', '1e un jeton invente');
SELECT pg_temp.qui(pg_temp.id('amina'), 'student', pg_temp.id('foyer'));
SELECT pg_temp.vrai(pg_temp.client(format('SELECT public.rattacher_session_appareil(%L)::text',
  (SELECT jeton FROM jetons WHERE nom = 'tablette'))) = 'false', '1f sans session dans le jeton d acces, rien n est ecrit');
SELECT pg_temp.qui(pg_temp.id('tuteur'), 'guardian', pg_temp.id('foyer'), pg_temp.id('s-tuteur'));
SELECT pg_temp.refus('SELECT public.rattacher_session_appareil(''x'')', 'reserve a l''appareil d''un eleve', '1g un tuteur est refuse');

-- 4a. Un tuteur d'un autre foyer ne retire rien et ne ferme rien.
SELECT pg_temp.qui(pg_temp.id('voisin'), 'guardian', pg_temp.id('foyer2'));
SELECT pg_temp.refus(format('SELECT public.revoquer_appareil(%L)::text', (SELECT appareil FROM jetons WHERE nom = 'tablette')),
  'n''appartient pas a votre foyer', '4a un autre foyer est refuse');
SELECT pg_temp.vrai(pg_temp.ouverte('s-tablette'), '4a rien n est ferme');

-- 2. Retirer la tablette ferme sa session, et elle seule.
SELECT pg_temp.retirer('tablette');
SELECT pg_temp.vrai(NOT pg_temp.ouverte('s-tablette'), '2a la session de la tablette prend fin');
SELECT pg_temp.vrai(pg_temp.ouverte('s-telephone'), '2b le telephone de l eleve reste connecte');
SELECT pg_temp.vrai(pg_temp.ouverte('s-yusuf') AND pg_temp.ouverte('s-tuteur'), '2c le frere et le tuteur aussi');
DO $$
BEGIN
  PERFORM public.profil_du_jeton_appareil((SELECT jeton FROM jetons WHERE nom = 'tablette'));
  RAISE EXCEPTION 'APPAREILS ROUGE : 2d le jeton d un appareil retire ouvre encore' USING ERRCODE = 'XX999';
EXCEPTION WHEN sqlstate 'P0001' THEN
  IF position('revoque' in SQLERRM) = 0 THEN RAISE; END IF;
END $$;

-- 5. Reconnectee, la tablette porte sa date et sa plateforme du jour, sans l'ancienne session.
UPDATE public.devices SET paired_at = now() - interval '40 days', platform = 'web'
 WHERE id = (SELECT appareil FROM jetons WHERE nom = 'tablette');
SELECT pg_temp.appairer('tablette', 'amina', 'ios');
SELECT pg_temp.vrai((SELECT d.paired_at > now() - interval '1 minute' AND d.platform = 'ios' AND d.auth_session_id IS NULL
    AND d.revoked_at IS NULL FROM public.devices d WHERE d.id = (SELECT appareil FROM jetons WHERE nom = 'tablette')),
  '5a l appareil reconnecte dit vrai');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.devices d WHERE d.profile_id = pg_temp.id('amina') AND d.revoked_at IS NULL),
  '5b reconnecter le meme appareil n en ajoute pas un');

-- 3. Session inconnue (la tablette ne l'a pas dite) : toutes les sessions de l'eleve se ferment, pas les autres.
SELECT pg_temp.retirer('tablette');
SELECT pg_temp.vrai(NOT pg_temp.ouverte('s-telephone'), '3a session inconnue : toutes celles de l eleve');
SELECT pg_temp.vrai(pg_temp.ouverte('s-yusuf') AND pg_temp.ouverte('s-tuteur'), '3b jamais celles des autres');
SELECT pg_temp.vrai((SELECT public.profil_du_jeton_appareil(jeton) FROM jetons WHERE nom = 'telephone') = pg_temp.id('amina'),
  '3c le telephone, toujours autorise, peut rouvrir');

-- 4b. Un second appui sur un appareil deja retire ne ferme pas la session rouverte depuis.
INSERT INTO auth.sessions (id, user_id) VALUES (pg_temp.id('s-nouvelle'), pg_temp.id('amina'));
SELECT pg_temp.retirer('tablette');
SELECT pg_temp.vrai(pg_temp.ouverte('s-nouvelle'), '4b un second appui ne ferme rien de plus');

-- 6. Droits.
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.rattacher_session_appareil(text)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.rattacher_session_appareil(text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.revoquer_appareil(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.consommer_code_appairage(text,text,text)', 'EXECUTE'), '6 droits');

ROLLBACK;
