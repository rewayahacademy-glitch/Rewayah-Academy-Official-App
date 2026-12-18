-- H12 PROFILS ET REGLAGES (18/12/2026) : la trace serveur des changements sensibles d'un compte.
--
-- Directeur, 18/12/2026 : « Il faut permettre aux gens de modifier leurs infos en toute securite. » Releve en production
-- (lecture seule, 18/12/2026) :
--   * aucun declencheur sur auth.users ;
--   * auth.audit_log_entries est vide depuis 60 jours (le service d'authentification ecrit ses evenements dans ses
--     journaux, pas en base) : un changement d'adresse electronique ne laisse donc AUCUNE trace dans la base ;
--   * le changement du prenom et du nom par la personne elle-meme (`profiles_self_update`, EDIT-INFOS-PERSO) n'ecrit rien
--     dans public.audit_logs.
--
-- Ce fichier ajoute deux traces, en ajout seulement, par la fonction d'ecriture existante public.log_sensitive_access
-- (appelee, jamais recopiee ; md5 de prosrc lu en production le 18/12/2026 : 6aac2a9bbdde8750450b29f6448d2a3c) :
--
--   1. auth.users : quand une nouvelle adresse est demandee (colonne email_change remplie) et quand l'adresse du compte
--      change (colonne email). Le service d'authentification fait ces ecritures sans jeton de l'appelant : auth.uid() y
--      vaut NULL, l'acteur reste donc vide et la ligne le dit (`par` = « service_auth »). Une erreur d'ecriture de la
--      trace ne bloque JAMAIS le service d'authentification (connexion, confirmation) : elle devient un avertissement.
--      Le declencheur n'a pas de liste de colonnes (le service peut ecrire email_change sans ecrire email) : la clause
--      WHEN compare les deux valeurs et ne laisse passer que ces deux changements (une connexion, qui ecrit
--      last_sign_in_at, ne passe pas). email_change est lu par to_jsonb, pour que le fichier s'installe aussi sur la
--      base nue de la CI, dont auth.users n'a pas cette colonne.
--   2. public.profiles : quand le prenom ou le nom change. L'acteur est celui du jeton (la personne, la direction, ou
--      vide pour un traitement du serveur). Ici, une erreur d'ecriture de la trace annule le changement : un nom ne
--      change pas sans sa trace.
--
-- Aucune adresse ni aucun nom n'est ecrit dans la trace : public.audit_logs est en ajout seulement, et une donnee
-- personnelle n'y serait jamais effacee (suppression de compte, anonymisation). La trace dit quoi, sur quel compte,
-- quand et par qui ; la valeur reste sur l'objet.
--
-- Aucune instruction d'effacement ; pas de transaction de premier niveau. Scenario : supabase/tests/scenarios_h12_trace_compte.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight : ce qu'on appelle existe, et rien ne porte deja ces noms
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'H12 : public.log_sensitive_access(text,text,text,jsonb) absente';
  END IF;
  IF to_regclass('auth.users') IS NULL OR to_regclass('public.profiles') IS NULL THEN
    RAISE EXCEPTION 'H12 : auth.users ou public.profiles absente';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_trigger
              WHERE tgname IN ('h12_trace_courriel', 'profiles_h12_trace_noms') AND NOT tgisinternal) THEN
    RAISE EXCEPTION 'H12 : un declencheur porte deja ce nom';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. L'adresse electronique du compte (auth.users)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.h12_trace_courriel()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_attente_avant text := coalesce(pg_catalog.to_jsonb(old) ->> 'email_change', '');
  v_attente_apres text := coalesce(pg_catalog.to_jsonb(new) ->> 'email_change', '');
  v_action text;
BEGIN
  IF new.email IS DISTINCT FROM old.email THEN
    v_action := 'courriel_compte_change';
  ELSIF v_attente_apres <> '' AND v_attente_apres IS DISTINCT FROM v_attente_avant THEN
    v_action := 'courriel_compte_changement_demande';
  ELSE
    -- Une demande effacee (confirmee, expiree, annulee) : rien a tracer de plus.
    RETURN NULL;
  END IF;
  BEGIN
    PERFORM public.log_sensitive_access(
      v_action, 'auth.users', new.id::text,
      pg_catalog.jsonb_build_object(
        'champ', 'courriel',
        'par', CASE WHEN auth.uid() IS NULL THEN 'service_auth' ELSE 'jeton' END));
  EXCEPTION WHEN OTHERS THEN
    -- Le service d'authentification ne s'arrete jamais pour une trace.
    RAISE WARNING 'H12 : trace du courriel non ecrite (%)', SQLSTATE;
  END;
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.h12_trace_courriel() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h12_trace_courriel() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER h12_trace_courriel
  AFTER UPDATE ON auth.users
  FOR EACH ROW
  WHEN (old.email IS DISTINCT FROM new.email
        OR (pg_catalog.to_jsonb(old) ->> 'email_change') IS DISTINCT FROM (pg_catalog.to_jsonb(new) ->> 'email_change'))
  EXECUTE FUNCTION private.h12_trace_courriel();

-- ---------------------------------------------------------------------------
-- 2. Le prenom et le nom (public.profiles)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.h12_trace_noms()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_champs jsonb := '[]'::jsonb;
BEGIN
  IF new.first_name IS DISTINCT FROM old.first_name THEN
    v_champs := v_champs || pg_catalog.to_jsonb('prenom'::text);
  END IF;
  IF new.last_name IS DISTINCT FROM old.last_name THEN
    v_champs := v_champs || pg_catalog.to_jsonb('nom'::text);
  END IF;
  PERFORM public.log_sensitive_access(
    'identite_modifiee', 'profiles', new.id::text,
    pg_catalog.jsonb_build_object(
      'champs', v_champs,
      'par', CASE
               WHEN auth.uid() IS NULL THEN 'serveur'
               WHEN auth.uid() = new.id THEN 'soi'
               ELSE 'autre'
             END));
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.h12_trace_noms() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h12_trace_noms() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER profiles_h12_trace_noms
  AFTER UPDATE OF first_name, last_name ON public.profiles
  FOR EACH ROW
  WHEN (old.first_name IS DISTINCT FROM new.first_name OR old.last_name IS DISTINCT FROM new.last_name)
  EXECUTE FUNCTION private.h12_trace_noms();

-- ---------------------------------------------------------------------------
-- 3. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  f text;
BEGIN
  FOREACH f IN ARRAY ARRAY['private.h12_trace_courriel()', 'private.h12_trace_noms()'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = f::regprocedure AND p.prosecdef
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'H12 : % sans SECURITY DEFINER ou sans search_path vide', f;
    END IF;
    IF pg_catalog.has_function_privilege('anon', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H12 : % executable par anon ou authenticated', f;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_trigger
       WHERE tgname IN ('h12_trace_courriel', 'profiles_h12_trace_noms') AND NOT tgisinternal) <> 2 THEN
    RAISE EXCEPTION 'H12 : declencheurs absents';
  END IF;
END;
$postflight$;
