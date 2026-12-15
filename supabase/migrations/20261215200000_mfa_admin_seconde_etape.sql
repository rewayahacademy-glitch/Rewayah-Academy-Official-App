-- MFA-ADMIN (directeur, 15/12/2026 : « je veux activé le 2FA pour l'admin pour
-- toute connexion […] seulement pour les admins et non pour tous les users »).
--
-- Un compte de la direction (role `admin`) connecte avec le seul mot de passe
-- (jeton `aal1`) n'a plus AUCUN droit de direction cote serveur. Il ne lui
-- reste que la seconde etape (Supabase Auth, `/auth/v1/factors`, hors de
-- PostgREST) et la lecture de son propre profil au demarrage. Une fois le code
-- verifie, Supabase Auth emet un jeton `aal2` et tout redevient comme avant.
--
-- Deux verrous, parce qu'il y a deux chemins vers les donnees :
--
-- 1. `public.app_role()` : c'est par elle que passent les 138 politiques RLS et
--    les fonctions qui disent « direction » (`ge_acteur`, `com_appelant`,
--    `a_capacite` passent aussi par elle). Pour admin + `aal1`, elle rend NULL,
--    comme pour un compte sans role : aucune politique ni aucun garde positif
--    (`app_role() = 'admin'`) ne s'ouvre. Couvre aussi Realtime et Storage, qui
--    appliquent la RLS sans passer par PostgREST. Releve du 15/12/2026 sur une
--    base rejouee : les seules portes negatives encore vivantes sur
--    `app_role()` (`previsualiser_import_inscriptions`,
--    `confirmer_import_inscriptions`) sont ecrites `IS DISTINCT FROM`, donc
--    fermees a NULL.
--
-- 2. `public.agent_pre_request()`, le garde que PostgREST appelle avant CHAQUE
--    requete (0014) : pour admin + `aal1`, tout est refuse (42501) sauf la
--    lecture de `profiles` (la RLS n'y laisse que sa propre ligne : role NULL).
--
-- 3. `public.app_account_valid()` : faux pour admin + `aal1`. Ferme les lignes
--    « a soi » (notifications, seances, comptes rendus...) que leurs politiques
--    ouvrent par `app_account_valid() AND x = auth.uid()` sans `app_role()`,
--    sur TOUS les chemins : une jointure embarquee dans `GET /profiles`
--    (que le garde 2 laisse passer) comme Realtime (`notifications` est publiee).
--    `profiles_self_select` ne l'utilise pas : la lecture du profil au
--    demarrage reste possible. Releve du relecteur (15/12/2026).
--
-- Ce qui ne change pas :
--   * tout autre role, et la direction en `aal2` ;
--   * un jeton qui n'est pas une session de Supabase Auth. Le verrou ne vise
--     que les jetons portant `session_id` : Supabase Auth pose TOUJOURS
--     `session_id` et `aal` dans un jeton de session, et ils ne peuvent pas en
--     etre retires (documentation Supabase, « JWT Claims Reference »,
--     required claims). N'en ont pas : la session d'observation d'un agent
--     (`agent-session`, role `agent_ro`, signee par le projet), les cles anon
--     et service_role, et les jetons des scenarios SQL (`request.jwt.claims`
--     pose a la main). Un jeton sans `session_id` ne se fabrique qu'avec le
--     secret du projet : personne ne s'en sert pour contourner ce verrou.
--     Consequence pour les tests : les scenarios existants qui jouent la
--     direction en `aal1` gardent leur comportement ; seul
--     `scenarios_mfa_admin.sql` joue un vrai jeton de session ;
--   * `service_role`, cron et fonctions Edge en service : pas de role
--     `app_metadata` dans leur jeton ;
--   * la connexion, l'enrolement et la verification du facteur : Supabase Auth,
--     jamais PostgREST ; le hook de jeton n'appelle pas `app_role()`.
--
-- Telephone perdu : le directeur supprime le facteur TOTP de son compte dans le
-- tableau de bord Supabase (Authentication > Users > le compte > MFA factors),
-- puis se reconnecte : la page lui propose un nouvel enrolement.
--
-- Aucune suppression (ni de ligne, ni d'objet, ni de table). Trois CREATE OR REPLACE, signatures, proprietaire
-- et droits inchanges (CREATE OR REPLACE les conserve), une fonction nouvelle.
BEGIN;

-- Vrai seulement pour une session de Supabase Auth (`session_id`) de la
-- direction dont le jeton n'est pas en `aal2`.
CREATE OR REPLACE FUNCTION private.direction_sans_seconde_etape()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce(
    (c.j -> 'app_metadata' ->> 'role') = 'admin'
      AND (c.j ->> 'session_id') IS NOT NULL
      AND (c.j ->> 'aal') IS DISTINCT FROM 'aal2',
    false
  )
  FROM (SELECT auth.jwt() AS j) c;
$$;
ALTER FUNCTION private.direction_sans_seconde_etape() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.direction_sans_seconde_etape() FROM PUBLIC;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'anon') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.direction_sans_seconde_etape() FROM anon, authenticated';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'service_role') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.direction_sans_seconde_etape() FROM service_role';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.direction_sans_seconde_etape() FROM agent_ro';
  END IF;
END;
$$;
COMMENT ON FUNCTION private.direction_sans_seconde_etape() IS
  'MFA-ADMIN (15/12/2026) : vrai pour une session Supabase Auth de la direction '
  'qui n est pas en aal2 (mot de passe seul). Lue par agent_pre_request() et app_account_valid().';

-- 1. Le role : NULL pour la direction tant que la seconde etape n'est pas faite.
CREATE OR REPLACE FUNCTION public.app_role()
RETURNS public.app_role
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT CASE
    WHEN c.j -> 'app_metadata' ->> 'role' = 'admin'
     AND c.j ->> 'session_id' IS NOT NULL
     AND c.j ->> 'aal' IS DISTINCT FROM 'aal2'
      THEN NULL
    ELSE nullif(c.j -> 'app_metadata' ->> 'role', '')::public.app_role
  END
  FROM (SELECT auth.jwt() AS j) c;
$$;
COMMENT ON FUNCTION public.app_role() IS
  'Role de l appelant, lu dans le jeton (app_metadata.role). MFA-ADMIN '
  '(15/12/2026) : NULL pour une session de la direction hors aal2, aucun droit avant la seconde etape.';

-- 2. Le garde de chaque requete PostgREST. Corps de 0057 (avec la retouche
-- HYGIENE-GARDES de 20261121800000, `access_until`) repris mot pour mot ;
-- seul le bloc de la session humaine (v_id NULL) est ajoute.
CREATE OR REPLACE FUNCTION public.agent_pre_request()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_id uuid;
  v_profil_observe uuid;
BEGIN
  v_id := public.agent_jeton_id();
  IF v_id IS NULL THEN
    -- MFA-ADMIN : la direction en aal1 ne lit que son profil (demarrage).
    IF private.direction_sans_seconde_etape()
       AND NOT (
         coalesce(pg_catalog.current_setting('request.method', true), '')
           IN ('GET', 'HEAD')
         AND coalesce(pg_catalog.current_setting('request.path', true), '')
           ~ '(^|/)profiles/?$'
       ) THEN
      RAISE EXCEPTION 'seconde étape de connexion requise'
        USING ERRCODE = '42501';
    END IF;
    RETURN;
  END IF;

  IF auth.jwt() ->> 'sub' IS DISTINCT FROM v_id::text THEN
    RAISE EXCEPTION 'jeton agent refuse'
      USING ERRCODE = '42501';
  END IF;

  SELECT p.id
    INTO v_profil_observe
    FROM public.jetons_agent t
    JOIN public.profiles p ON p.id = t.profil_observe
   WHERE t.id = v_id
     AND t.revoque_le IS NULL
     AND t.expire_le > pg_catalog.now()
     AND p.deleted_at IS NULL
     AND p.account_status IN ('active', 'provisional_active')
     -- HYGIENE-GARDES (08/11/2026) : un acces expire ferme aussi le jeton.
     AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
     AND p.role = t.parcours;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'jeton agent refuse'
      USING ERRCODE = '42501';
  END IF;

  -- Transaction-local compatibility for existing auth.uid()-bounded policies.
  -- auth.jwt() still exposes the signed token's opaque subject and claims.
  PERFORM pg_catalog.set_config(
    'request.jwt.claim.sub',
    v_profil_observe::text,
    true
  );
END;
$function$;

-- 3. Le compte valide : corps de 0001 repris mot pour mot, plus le verrou.
CREATE OR REPLACE FUNCTION public.app_account_valid()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.deleted_at is null
      and p.account_status in ('active', 'provisional_active')
      and (p.access_until is null or p.access_until > now())
  )
  and not private.direction_sans_seconde_etape();
$$;
COMMENT ON FUNCTION public.app_account_valid() IS
  'Compte de l appelant actif et non expire. MFA-ADMIN (15/12/2026) : faux pour une '
  'session de la direction hors aal2, ce qui ferme les lignes a soi sur tous les chemins.';

COMMIT;
