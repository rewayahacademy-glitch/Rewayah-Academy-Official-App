-- H12 PROFILS ET REGLAGES (18/12/2026) : la migration 20261218400000_h12_trace_compte laisse une trace serveur
-- (public.audit_logs, en ajout seulement) quand une nouvelle adresse electronique est demandee, quand l'adresse du compte
-- change, et quand le prenom ou le nom change. Contre-preuves : une connexion (last_sign_in_at), une demande effacee et
-- un nom reecrit a l'identique ne tracent rien ; aucune adresse ni aucun nom n'entre dans la trace ; une trace qui ne
-- s'ecrit pas ne bloque jamais le service d'authentification, mais annule un changement de nom.
-- A rejouer sur une base NEUVE apres stub_auth.sql et toutes les migrations ; tout se passe dans une transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.u(n int) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT ('e1200000-0000-4000-8000-' || pg_catalog.lpad(n::text, 12, '0'))::uuid $$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims',
    CASE WHEN p_id IS NULL THEN '' ELSE
    pg_catalog.json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal1',
      'app_metadata', pg_catalog.json_build_object('role', p_role))::text END, true);
END $$;

CREATE FUNCTION pg_temp.traces(p_action text, p_ligne uuid) RETURNS bigint
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*) FROM public.audit_logs a WHERE a.action = p_action AND a.row_id = p_ligne::text
$$;

-- La base nue de la CI n'a pas la colonne du service d'authentification ; la production l'a.
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change text DEFAULT '';

INSERT INTO auth.users (id, email) VALUES
  (pg_temp.u(1), 'h12-ens@test.invalid'),
  (pg_temp.u(2), 'h12-dir@test.invalid');
-- Fixture posee sans les declencheurs d'activation (signatures d'un enseignant), comme scenarios_h9bis_enseignants,
-- puis declencheurs retablis avant tout cas : ce qui suit passe par les vrais declencheurs.
SET LOCAL session_replication_role = replica;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u(1), 'H12-T1', 'teacher', 'Yasmine', 'Avant', 'active', 'female'),
  (pg_temp.u(2), 'H12-A1', 'admin', 'Dir', 'Ection', 'active', 'male');
SET LOCAL session_replication_role = origin;

CREATE TEMP TABLE r(cas text, attendu text, obtenu text);
GRANT ALL ON r TO authenticated;

-- 1. La personne change son prenom elle-meme (politique profiles_self_update, garde des colonnes).
SELECT pg_temp.qui(pg_temp.u(1), 'teacher');
SET LOCAL ROLE authenticated;
UPDATE public.profiles SET first_name = 'Yasmina' WHERE id = pg_temp.u(1);
RESET ROLE;
SELECT pg_temp.qui(NULL, NULL);
INSERT INTO r SELECT 'nom par soi : une trace', '1', pg_temp.traces('identite_modifiee', pg_temp.u(1))::text;
INSERT INTO r SELECT 'nom par soi : acteur, champs, par',
  pg_temp.u(1)::text || ' ["prenom"] soi',
  (SELECT a.actor::text || ' ' || (a.payload -> 'champs')::text || ' ' || (a.payload ->> 'par')
     FROM public.audit_logs a WHERE a.action = 'identite_modifiee' AND a.row_id = pg_temp.u(1)::text);

-- 2. Contre-preuve : le meme nom reecrit ne trace rien.
SELECT pg_temp.qui(pg_temp.u(1), 'teacher');
SET LOCAL ROLE authenticated;
UPDATE public.profiles SET first_name = 'Yasmina', last_name = 'Avant' WHERE id = pg_temp.u(1);
RESET ROLE;
SELECT pg_temp.qui(NULL, NULL);
INSERT INTO r SELECT 'meme nom : aucune trace de plus', '1', pg_temp.traces('identite_modifiee', pg_temp.u(1))::text;

-- 3. Un traitement du serveur (aucun jeton) change le nom : la trace dit « serveur », sans acteur.
UPDATE public.profiles SET last_name = 'Apres', first_name = 'Yas' WHERE id = pg_temp.u(1);
INSERT INTO r SELECT 'nom par le serveur : par, acteur, champs', 'serveur sans-acteur ["prenom", "nom"]',
  (SELECT (a.payload ->> 'par') || ' ' || coalesce(a.actor::text, 'sans-acteur') || ' ' || (a.payload -> 'champs')::text
     FROM public.audit_logs a WHERE a.action = 'identite_modifiee' AND a.row_id = pg_temp.u(1)::text
      AND a.payload ->> 'par' = 'serveur');

-- 4. La direction change le nom d'un autre compte : « autre », acteur = la direction.
SELECT pg_temp.qui(pg_temp.u(2), 'admin');
UPDATE public.profiles SET last_name = 'Corrige' WHERE id = pg_temp.u(1);
SELECT pg_temp.qui(NULL, NULL);
INSERT INTO r SELECT 'nom par la direction : par, acteur', 'autre ' || pg_temp.u(2)::text,
  (SELECT (a.payload ->> 'par') || ' ' || a.actor::text
     FROM public.audit_logs a WHERE a.action = 'identite_modifiee' AND a.row_id = pg_temp.u(1)::text
      AND a.payload ->> 'par' = 'autre');

-- 5. Le service d'authentification : une connexion ne trace rien (contre-preuve).
UPDATE auth.users SET last_sign_in_at = now() WHERE id = pg_temp.u(1);
INSERT INTO r SELECT 'connexion : aucune trace', '0',
  (SELECT pg_catalog.count(*)::text FROM public.audit_logs a WHERE a.table_name = 'auth.users');

-- 6. Une nouvelle adresse demandee : une trace « demande », par le service.
UPDATE auth.users SET email_change = 'h12-nouvelle@test.invalid' WHERE id = pg_temp.u(1);
INSERT INTO r SELECT 'demande : une trace', '1', pg_temp.traces('courriel_compte_changement_demande', pg_temp.u(1))::text;
INSERT INTO r SELECT 'demande : par, champ, acteur', 'service_auth courriel sans-acteur',
  (SELECT (a.payload ->> 'par') || ' ' || (a.payload ->> 'champ') || ' ' || coalesce(a.actor::text, 'sans-acteur')
     FROM public.audit_logs a WHERE a.action = 'courriel_compte_changement_demande' AND a.row_id = pg_temp.u(1)::text);

-- 7. La meme demande renvoyee (meme adresse) ne trace rien de plus ; la confirmation trace le changement ; la demande
--    effacee par la confirmation ne trace rien de plus.
UPDATE auth.users SET email_change = 'h12-nouvelle@test.invalid', last_sign_in_at = now() WHERE id = pg_temp.u(1);
UPDATE auth.users SET email = 'h12-nouvelle@test.invalid', email_change = '' WHERE id = pg_temp.u(1);
INSERT INTO r SELECT 'renvoi : toujours une demande', '1',
  pg_temp.traces('courriel_compte_changement_demande', pg_temp.u(1))::text;
INSERT INTO r SELECT 'confirmation : une trace du changement', '1',
  pg_temp.traces('courriel_compte_change', pg_temp.u(1))::text;
UPDATE auth.users SET email_change = '' WHERE id = pg_temp.u(1);
INSERT INTO r SELECT 'demande effacee : rien de plus', '2',
  (SELECT pg_catalog.count(*)::text FROM public.audit_logs a WHERE a.table_name = 'auth.users');

-- 8. Aucune adresse ni aucun nom dans les traces.
INSERT INTO r SELECT 'aucune donnee personnelle dans la trace', '0',
  (SELECT pg_catalog.count(*)::text FROM public.audit_logs a
    WHERE a.row_id IN (pg_temp.u(1)::text, pg_temp.u(2)::text)
      AND (a.payload::text LIKE '%@%' OR a.payload::text ~* '(yasmin|avant|apres|corrige)'));

-- 9. Une trace qui ne s'ecrit pas : le service d'authentification passe (avertissement), un nom ne change pas.
ALTER FUNCTION public.log_sensitive_access(text, text, text, jsonb) RENAME TO log_sensitive_access_h12_absente;
SET LOCAL client_min_messages = error;
UPDATE auth.users SET email = 'h12-encore@test.invalid' WHERE id = pg_temp.u(1);
RESET client_min_messages;
INSERT INTO r SELECT 'trace en echec : l''adresse change quand meme', 'h12-encore@test.invalid',
  (SELECT u.email FROM auth.users u WHERE u.id = pg_temp.u(1));
DO $nom_bloque$
BEGIN
  BEGIN
    UPDATE public.profiles SET first_name = 'SansTrace' WHERE id = pg_temp.u(1);
    INSERT INTO r VALUES ('trace en echec : le nom ne change pas', 'refuse', 'accepte');
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO r VALUES ('trace en echec : le nom ne change pas', 'refuse', 'refuse');
  END;
END $nom_bloque$;
ALTER FUNCTION public.log_sensitive_access_h12_absente(text, text, text, jsonb) RENAME TO log_sensitive_access;
INSERT INTO r SELECT 'trace en echec : le nom est reste', 'Yas',
  (SELECT p.first_name FROM public.profiles p WHERE p.id = pg_temp.u(1));

-- 10. Les droits : deux fonctions internes, fermees a tous les comptes, SECURITY DEFINER a search_path vide.
INSERT INTO r SELECT 'droits des fonctions', 'f f t t f f t t',
  (SELECT pg_catalog.string_agg(x, ' ' ORDER BY o) FROM (
     SELECT 1 AS o, pg_catalog.has_function_privilege('anon', 'private.h12_trace_courriel()', 'EXECUTE')::text::char(1) AS x
     UNION ALL SELECT 2, pg_catalog.has_function_privilege('authenticated', 'private.h12_trace_courriel()', 'EXECUTE')::text::char(1)
     UNION ALL SELECT 3, p.prosecdef::text::char(1) FROM pg_catalog.pg_proc p WHERE p.oid = 'private.h12_trace_courriel()'::regprocedure
     UNION ALL SELECT 4, (p.proconfig @> ARRAY['search_path=""'])::text::char(1) FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'private.h12_trace_courriel()'::regprocedure
     UNION ALL SELECT 5, pg_catalog.has_function_privilege('anon', 'private.h12_trace_noms()', 'EXECUTE')::text::char(1)
     UNION ALL SELECT 6, pg_catalog.has_function_privilege('authenticated', 'private.h12_trace_noms()', 'EXECUTE')::text::char(1)
     UNION ALL SELECT 7, p.prosecdef::text::char(1) FROM pg_catalog.pg_proc p WHERE p.oid = 'private.h12_trace_noms()'::regprocedure
     UNION ALL SELECT 8, (p.proconfig @> ARRAY['search_path=""'])::text::char(1) FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'private.h12_trace_noms()'::regprocedure) d);

-- 11. Le journal reste en ajout seulement : un compte connecte ne modifie ni n'efface une trace.
SELECT pg_temp.qui(pg_temp.u(1), 'teacher');
SET LOCAL ROLE authenticated;
DO $ajout_seul$
DECLARE n int;
BEGIN
  BEGIN
    UPDATE public.audit_logs SET action = 'x' WHERE row_id = 'e1200000-0000-4000-8000-000000000001';
    GET DIAGNOSTICS n = ROW_COUNT;
    INSERT INTO r VALUES ('journal : aucune modification par un compte', '0', n::text);
  EXCEPTION WHEN insufficient_privilege THEN
    INSERT INTO r VALUES ('journal : aucune modification par un compte', '0', '0');
  END;
END $ajout_seul$;
RESET ROLE;
SELECT pg_temp.qui(NULL, NULL);

\o
DO $verdict$
DECLARE v record; n int := 0;
BEGIN
  FOR v IN SELECT * FROM r LOOP
    n := n + 1;
    IF v.attendu IS DISTINCT FROM v.obtenu THEN
      RAISE EXCEPTION 'H12 ROUGE : % : attendu %, obtenu %', v.cas, v.attendu, v.obtenu;
    END IF;
  END LOOP;
  IF n < 17 THEN
    RAISE EXCEPTION 'H12 ROUGE : % cas seulement', n;
  END IF;
  RAISE NOTICE 'H12 OK : % cas verts', n;
END $verdict$;
ROLLBACK;
