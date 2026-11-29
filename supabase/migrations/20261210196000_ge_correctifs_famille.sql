-- GE CORRECTIFS-FAMILLE (29/11/2026, pilote) : deux corrections de production, sans aucune donnee touchee.
--
-- 1. public.lire_famille(uuid) devient VOLATILE.
--    CONSTAT EN PRODUCTION (journaux de l'API, 29/11 de 10 h 26 a 10 h 29 UTC) : chaque appel rend HTTP 405, la page d'une
--    famille ne s'est donc jamais ouverte. Cause : la fonction etait declaree STABLE mais appelle
--    public.log_sensitive_access(...), qui ecrit le journal des acces sensibles. PostgREST execute une fonction STABLE dans
--    une transaction en lecture seule : l'ecriture leve 25006 (read_only_sql_transaction), que PostgREST rend en 405.
--    Les scenarios ne l'ont pas vu parce qu'ils appellent la fonction dans une transaction ordinaire. Releve du pilote :
--    c'est la seule fonction de `public` STABLE ou IMMUTABLE qui appelle log_sensitive_access ou ecrit une table.
--    Le corps ne change pas ; la garde (private.exiger_capacite) reste. Une garde statique est ajoutee au scenario de la
--    liste blanche des volatiles (rejoue par la CI) pour que le cas ne revienne pas.
--
-- 2. private.nom_mots(text) remise mot pour mot a la definition de 20261210180000.
--    CONSTAT : a l'installation de 20261210180000, la recopie manuelle a inverse la classe de caracteres arabes de son
--    regexp_replace (production : U+064B-U+0670, U+065F, U+0640 ; fichier : U+064B-U+065F, U+0670, U+0640). md5(prosrc)
--    en production 9a1eb43bfacbc610481a40ee9ab36d23, fichier 330ac76a183c6645641b756be05a7ed5. Effet : la production
--    retirait en plus U+0660 a U+066F (chiffres arabo-indiens) avant de comparer des noms. Fonction pure, sans droit client.
--    Correction par ancre sur la definition installee, ecrite en ASCII seul (chr()) pour qu'aucune recopie ne puisse plus
--    inverser l'arabe ; sur une base rejouee depuis zero, la definition est deja la bonne et ce bloc ne fait rien.
--
-- FICHIER SANS MOT D'EFFACEMENT (compte : 0) ; sans BEGIN ni COMMIT de premier niveau ; aucune table, aucune donnee.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.lire_famille(uuid)') IS NULL THEN
    RAISE EXCEPTION 'GE-CORRECTIFS-FAMILLE : public.lire_famille(uuid) absente';
  END IF;
  IF pg_catalog.to_regprocedure('private.nom_mots(text)') IS NULL THEN
    RAISE EXCEPTION 'GE-CORRECTIFS-FAMILLE : private.nom_mots(text) absente (20261210180000 non installee)';
  END IF;
END
$preflight$;

-- 1. La lecture d'une famille ecrit le journal des acces sensibles : elle ne peut pas etre STABLE.
ALTER FUNCTION public.lire_famille(uuid) VOLATILE;

-- 2. La classe de caracteres de private.nom_mots, remise a celle du fichier.
DO $nom_mots$
DECLARE
  v_f constant regprocedure := 'private.nom_mots(text)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  -- Classe fautive (production) et classe du fichier, construites sans caractere non ASCII.
  v_faux constant text := '[' || pg_catalog.chr(1611) || '-' || pg_catalog.chr(1648) || pg_catalog.chr(1631)
                          || pg_catalog.chr(1600) || ']';
  v_bon constant text := '[' || pg_catalog.chr(1611) || '-' || pg_catalog.chr(1631) || pg_catalog.chr(1648)
                         || pg_catalog.chr(1600) || ']';
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, v_bon) > 0 AND pg_catalog.strpos(v_def, v_faux) = 0 THEN
    RAISE NOTICE 'GE-CORRECTIFS-FAMILLE : private.nom_mots porte deja la classe du fichier, rien a faire';
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_faux, ''))) / pg_catalog.length(v_faux);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'GE-CORRECTIFS-FAMILLE : classe fautive de private.nom_mots trouvee % fois (1 attendue), arret sans rien toucher', v_n;
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_faux, v_bon);
END
$nom_mots$;

DO $postflight$
DECLARE
  v_p record;
BEGIN
  SELECT p.provolatile, p.prosecdef, p.proconfig INTO v_p
    FROM pg_catalog.pg_proc p WHERE p.oid = 'public.lire_famille(uuid)'::regprocedure;
  IF v_p.provolatile <> 'v' OR NOT v_p.prosecdef OR NOT coalesce(v_p.proconfig @> ARRAY['search_path=""'], false) THEN
    RAISE EXCEPTION 'GE-CORRECTIFS-FAMILLE : lire_famille doit etre VOLATILE, SECURITY DEFINER, search_path vide';
  END IF;
  IF has_function_privilege('anon', 'public.lire_famille(uuid)'::regprocedure, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', 'public.lire_famille(uuid)'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'GE-CORRECTIFS-FAMILLE : droits de lire_famille modifies';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = 'private.nom_mots(text)'::regprocedure)
     <> '330ac76a183c6645641b756be05a7ed5' THEN
    RAISE EXCEPTION 'GE-CORRECTIFS-FAMILLE : private.nom_mots differe de la definition de 20261210180000';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.pronamespace = 'public'::regnamespace AND p.provolatile IN ('s', 'i')
                AND p.prosrc ~* 'log_sensitive_access') THEN
    RAISE EXCEPTION 'GE-CORRECTIFS-FAMILLE : une fonction STABLE ou IMMUTABLE de public ecrit encore le journal des acces';
  END IF;
END
$postflight$;
