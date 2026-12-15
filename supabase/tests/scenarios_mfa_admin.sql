-- MFA-ADMIN (directeur, 15/12/2026), migration 20261215200000.
--   1. app_role() : NULL pour une session Supabase Auth de la direction hors
--      aal2 ; 'admin' en aal2 ; inchange pour tout autre role et pour un jeton
--      sans session_id (observation d'agent, scenarios existants) ;
--   2. la direction en aal1 : aucune RPC de direction, aucune ligne d'autrui,
--      ni ses propres notifications (app_account_valid() faux), mais sa
--      propre ligne de profiles (demarrage) ; en aal2 tout revient ;
--   3. tuteur et enseignant en aal1 : inchanges ;
--   4. agent_pre_request() : direction aal1 refusee partout sauf GET /profiles ;
--      direction aal2, tuteur, anon : rien ne change ;
--   5. droits et forme des fonctions.
-- A rejouer sur une base NEUVE : fixtures inserees puis annulees.
\o /dev/null
BEGIN;

-- p_session : faux = jeton sans session_id (agent, scenarios anciens).
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_aal text DEFAULT 'aal1',
                            p_session boolean DEFAULT true, p_foyer uuid DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt jsonb;
BEGIN
  v_jwt := pg_catalog.jsonb_build_object('sub', p_id, 'role', 'authenticated', 'aal', p_aal,
             'app_metadata', pg_catalog.jsonb_build_object('role', p_role, 'household_id', p_foyer));
  IF p_session THEN
    v_jwt := v_jwt || pg_catalog.jsonb_build_object('session_id', 'c0ffee00-0000-4000-8000-000000000001');
  END IF;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('test.uid', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt::text, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt::text, true);
END $$;

CREATE FUNCTION pg_temp.requete(p_methode text, p_chemin text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.method', p_methode, true);
  PERFORM pg_catalog.set_config('request.path', p_chemin, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'MFA-ADMIN ROUGE : %', p_label;
  END IF;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Refus attendu ; avec p_code, ce code-la exactement.
CREATE FUNCTION pg_temp.refus(p_sql text, p_label text, p_code text DEFAULT NULL) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'MFA-ADMIN ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF p_code IS NOT NULL AND SQLSTATE <> p_code THEN
      RAISE EXCEPTION 'MFA-ADMIN ROUGE : % (refus % au lieu de % : %)', p_label, SQLSTATE, p_code, SQLERRM;
    END IF;
  END;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Aucun refus attendu.
CREATE FUNCTION pg_temp.passe(p_sql text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'MFA-ADMIN ROUGE : % (refus % : %)', p_label, SQLSTATE, SQLERRM;
  END;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('a3000000-0000-4000-8000-0000000000' || p)::uuid $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text, boolean, uuid), pg_temp.requete(text, text),
  pg_temp.vrai(boolean, text), pg_temp.refus(text, text, text), pg_temp.passe(text, text),
  pg_temp.id(text) TO authenticated, anon;

-- ------------------------------------------------------------------
-- Fixtures : direction d1, tuteur e1 (foyer f1). L'enseignant, le controleur
-- et le comptable ne sont lus qu'au jeton (section 1) : pas de profil.
-- Donnees fictives.
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.id(x), 'mfa-' || x || '@test.invalid'
  FROM unnest(ARRAY['d1','e1']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.id('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.id(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NULL THEN NULL ELSE pg_temp.id(x.foyer) END,
       x.prenom, 'Essai', 'active'::public.account_status, x.genre::public.gender
  FROM (VALUES
   ('d1','MFA-DIR-0001','admin',NULL,'Direction','male'),
   ('e1','MFA-TUT-0001','guardian','f1','Tuteur','female')) AS x(id, mat, role, foyer, prenom, genre);
UPDATE public.households SET primary_guardian_id = pg_temp.id('e1') WHERE id = pg_temp.id('f1');
INSERT INTO public.notifications(destinataire, evenement, destination)
VALUES (pg_temp.id('d1'), 'classe_validee', '/admin');

-- ------------------------------------------------------------------
-- 1. app_role()
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.id('d1'), 'admin', 'aal1');
SELECT pg_temp.vrai(public.app_role() IS NULL, '1 : direction aal1 (session Auth) : aucun role');
SELECT pg_temp.qui(pg_temp.id('d1'), 'admin', NULL);
SELECT pg_temp.vrai(public.app_role() IS NULL, '1 : direction sans aal (session Auth) : aucun role');
SELECT pg_temp.qui(pg_temp.id('d1'), 'admin', 'aal2');
SELECT pg_temp.vrai(public.app_role() = 'admin', '1 : direction aal2 : admin');
SELECT pg_temp.qui(pg_temp.id('d1'), 'admin', 'aal1', false);
SELECT pg_temp.vrai(public.app_role() = 'admin', '1 : jeton sans session_id (agent, scenarios) : inchange');
SELECT pg_temp.qui(pg_temp.id('e1'), 'guardian', 'aal1', true, pg_temp.id('f1'));
SELECT pg_temp.vrai(public.app_role() = 'guardian', '1 : tuteur aal1 : inchange');
SELECT pg_temp.qui(pg_temp.id('c1'), 'teacher', 'aal1');
SELECT pg_temp.vrai(public.app_role() = 'teacher', '1 : enseignant aal1 : inchange');
SELECT pg_temp.qui(pg_temp.id('c1'), 'controller', 'aal1');
SELECT pg_temp.vrai(public.app_role() = 'controller', '1 : controleur aal1 : inchange (ses gardes propres, L1-10)');
SELECT pg_temp.qui(pg_temp.id('c1'), 'accountant', 'aal1');
SELECT pg_temp.vrai(public.app_role() = 'accountant', '1 : comptable aal1 : inchange');

-- ------------------------------------------------------------------
-- 2. et 3. Ce que voit et fait chacun, sous le role authenticated.
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;

SELECT pg_temp.qui(pg_temp.id('d1'), 'admin', 'aal1');
SELECT pg_temp.refus('SELECT * FROM public.indicateurs_admin()',
  '2 : direction aal1 : indicateurs de la direction refuses');
SELECT pg_temp.vrai((SELECT count(*) FROM public.comptes_admin()) = 0,
  '2 : direction aal1 : la liste des comptes est vide');
SELECT pg_temp.vrai((SELECT count(*) FROM public.profiles) = 1
  AND (SELECT id FROM public.profiles) = pg_temp.id('d1'),
  '2 : direction aal1 : lit sa seule ligne de profiles (demarrage)');
SELECT pg_temp.vrai((SELECT account_status::text FROM public.profiles WHERE id = pg_temp.id('d1')) = 'active',
  '2 : direction aal1 : le statut du compte se lit');
SELECT pg_temp.vrai(public.app_account_valid() IS FALSE,
  '2 : direction aal1 : app_account_valid() faux');
-- Ce que lirait une jointure embarquee dans GET /profiles
-- (`select=id,notifications!...(*)`) ou un abonnement Realtime : la RLS
-- de notifications, sans passer par le garde de PostgREST.
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications) = 0,
  '2 : direction aal1 : ses notifications ne se lisent pas (jointure, Realtime)');

SELECT pg_temp.qui(pg_temp.id('d1'), 'admin', 'aal2');
SELECT pg_temp.passe('SELECT * FROM public.indicateurs_admin()',
  '2 : direction aal2 : indicateurs de la direction ouverts');
SELECT pg_temp.vrai((SELECT count(*) FROM public.comptes_admin()) >= 2,
  '2 : direction aal2 : la liste des comptes revient');
SELECT pg_temp.vrai((SELECT count(*) FROM public.profiles) >= 2,
  '2 : direction aal2 : lit les profils');
SELECT pg_temp.vrai(public.app_account_valid() IS TRUE,
  '2 : direction aal2 : app_account_valid() vrai');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.id('d1')) = 1,
  '2 : direction aal2 : ses notifications reviennent');

SELECT pg_temp.qui(pg_temp.id('e1'), 'guardian', 'aal1', true, pg_temp.id('f1'));
SELECT pg_temp.vrai(public.mon_role_foyer() ->> 'role' = 'titulaire',
  '3 : tuteur aal1 : son role de foyer se lit comme avant');
SELECT pg_temp.vrai((SELECT count(*) FROM public.profiles WHERE id = pg_temp.id('e1')) = 1,
  '3 : tuteur aal1 : lit son profil');
SELECT pg_temp.vrai(public.app_account_valid() IS TRUE,
  '3 : tuteur aal1 : app_account_valid() inchange');
SELECT pg_temp.refus('SELECT * FROM public.indicateurs_admin()',
  '3 : tuteur aal1 : toujours aucun droit de direction');

-- ------------------------------------------------------------------
-- 4. Le garde de chaque requete PostgREST.
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.id('d1'), 'admin', 'aal1');
SELECT pg_temp.requete('GET', '/profiles');
SELECT pg_temp.passe('SELECT public.agent_pre_request()', '4 : direction aal1 : GET /profiles passe');
SELECT pg_temp.requete('HEAD', '/profiles');
SELECT pg_temp.passe('SELECT public.agent_pre_request()', '4 : direction aal1 : HEAD /profiles passe');
SELECT pg_temp.requete('PATCH', '/profiles');
SELECT pg_temp.refus('SELECT public.agent_pre_request()', '4 : direction aal1 : PATCH /profiles refuse', '42501');
SELECT pg_temp.requete('GET', '/notifications');
SELECT pg_temp.refus('SELECT public.agent_pre_request()', '4 : direction aal1 : GET /notifications refuse', '42501');
SELECT pg_temp.requete('POST', '/rpc/indicateurs_admin');
SELECT pg_temp.refus('SELECT public.agent_pre_request()', '4 : direction aal1 : POST /rpc refuse', '42501');
SELECT pg_temp.requete('GET', '/profiles_admin');
SELECT pg_temp.refus('SELECT public.agent_pre_request()', '4 : direction aal1 : un autre chemin en profiles refuse', '42501');

SELECT pg_temp.qui(pg_temp.id('d1'), 'admin', 'aal2');
SELECT pg_temp.requete('POST', '/rpc/indicateurs_admin');
SELECT pg_temp.passe('SELECT public.agent_pre_request()', '4 : direction aal2 : POST /rpc passe');

SELECT pg_temp.qui(pg_temp.id('e1'), 'guardian', 'aal1', true, pg_temp.id('f1'));
SELECT pg_temp.requete('POST', '/rpc/mon_role_foyer');
SELECT pg_temp.passe('SELECT public.agent_pre_request()', '4 : tuteur aal1 : POST /rpc passe');

RESET ROLE;
SET LOCAL ROLE anon;
SELECT set_config('request.jwt.claims', '{"role":"anon"}', true);
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT pg_temp.requete('GET', '/offres_publiques');
SELECT pg_temp.passe('SELECT public.agent_pre_request()', '4 : anon : rien ne change');
RESET ROLE;

-- ------------------------------------------------------------------
-- 5. Droits et forme.
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'private.direction_sans_seconde_etape()', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.direction_sans_seconde_etape()', 'EXECUTE'),
  '5 : le predicat prive n''est pas executable par anon ni authenticated');
SELECT pg_temp.vrai(has_function_privilege('authenticated', 'public.app_role()', 'EXECUTE')
  AND has_function_privilege('anon', 'public.app_role()', 'EXECUTE'),
  '5 : app_role() reste executable comme avant');
SELECT pg_temp.vrai(has_function_privilege('anon', 'public.agent_pre_request()', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.agent_pre_request()', 'EXECUTE')
  AND has_function_privilege('agent_ro', 'public.agent_pre_request()', 'EXECUTE'),
  '5 : le garde de requete reste executable par chaque role de requete');
SELECT pg_temp.vrai(
  (SELECT bool_and(p.prosecdef AND 'search_path=""' = ANY (p.proconfig)) AND count(*) = 4
     FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE (n.nspname, p.proname) IN (('public','app_role'), ('public','agent_pre_request'),
                                     ('public','app_account_valid'),
                                     ('private','direction_sans_seconde_etape'))),
  '5 : SECURITY DEFINER et search_path vide');

\o
SELECT 'MFA-ADMIN : ' || current_setting('test.n') || ' controles verts' AS bilan;
ROLLBACK;
