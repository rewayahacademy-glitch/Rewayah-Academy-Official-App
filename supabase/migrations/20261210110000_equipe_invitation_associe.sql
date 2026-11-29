-- V0-DIAG-EQUIPE (28/11/2026) : l'invitation d'un collaborateur de la direction (role `associe`) ne marchait pas.
--
-- CAUSE (prouvee en production le 28/11/2026, lecture seule) : `inviter_associe` (20261129780000) ne creait que la
-- ligne `invitations_associe` ; aucune des trois portes que traverse un invite sans compte ne la connaissait :
--   1. `invitation_compte_autoriser` (fonction Edge `invitation-compte`, inscriptions fermees) ne lisait que
--      `invitations_enseignant` et `invitations_comptable` : pour un associe, elle rendait `autorise = false`, le
--      compte n'etait jamais cree, le lien de connexion ne partait pas, l'invite ne pouvait pas entrer ;
--   2. `mon_invitation_accueil` ne la lisait pas non plus : meme une session deja ouverte ne voyait aucune invitation ;
--   3. aucun courriel n'etait mis en file : le code n'etait lisible que par la direction, qui devait le transmettre.
-- En production : 2 invitations d'associe, toutes deux revoquees sans jamais avoir ete utilisees.
--
-- CE QUE FAIT CE FICHIER (additif, retouches par ancre, aucun mot d'effacement : compte 0) :
--   a. `invitation_compte_autoriser` : le type `equipe` lit aussi `invitations_associe` ;
--   b. `invitation_compte_ancien_a_liberer` : idem (re-invitation d'une adresse dont le compte a ete retire) ;
--   c. `mon_invitation_accueil` : rend `role = 'associe'` et le code, apres comptable, avant candidat ;
--   d. `app_private.enfiler_invitation_associe` + appel dans `inviter_associe` : un courriel `invitation_associe`
--      (categorie `compte`, essentielle) est mis en file, une fois par invitation (cle d'idempotence) ;
--      la reponse de `inviter_associe` gagne `courriel_en_file` (vrai si une ligne de la file existe).
-- Chaque retouche garde proprietaire, droits, volatilite et search_path ; un rejeu ne change rien.
-- Le courriel (modeles_fr.ts `invitation_associe`) est une proposition, texte non valide par le directeur.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.invitations_associe') IS NULL THEN
    RAISE EXCEPTION 'V0-DIAG-EQUIPE : installer d''abord 20261129780000_be2a2_associe.sql';
  END IF;
  IF pg_catalog.to_regprocedure('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'V0-DIAG-EQUIPE : la file des courriels (courriel_enfiler) est absente';
  END IF;
END
$preflight$;

-- Retouche d'une fonction par ancre : l'ancre doit etre trouvee une fois exactement ; proprietaire, droits,
-- volatilite, configuration et securite sont gardes. Deja retouchee (marque presente) : rien ne change.
CREATE FUNCTION pg_temp.retoucher(p_f regprocedure, p_marque text, p_ancre text, p_apres text)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_n integer;
  v_avant record;
BEGIN
  IF pg_catalog.strpos(v_def, p_marque) > 0 THEN
    RAISE NOTICE 'V0-DIAG-EQUIPE : % deja retouchee, rien ne change', p_f;
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'V0-DIAG-EQUIPE : ancre trouvee % fois dans % (une attendue)', v_n, p_f;
  END IF;
  SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl, p.provolatile INTO v_avant
    FROM pg_catalog.pg_proc p WHERE p.oid = p_f;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_apres);
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = p_f AND p.prosecdef = v_avant.prosecdef AND p.proowner = v_avant.proowner
                    AND p.proconfig IS NOT DISTINCT FROM v_avant.proconfig
                    AND p.proacl IS NOT DISTINCT FROM v_avant.proacl
                    AND p.provolatile = v_avant.provolatile) THEN
    RAISE EXCEPTION 'V0-DIAG-EQUIPE : proprietaire, droits ou attributs modifies pour %', p_f;
  END IF;
END;
$f$;

-- a. La creation du compte d'un invite (fonction Edge) : le type `equipe` lit aussi les associes.
SELECT pg_temp.retoucher(
  'public.invitation_compte_autoriser(text,text,text)'::regprocedure,
  'public.invitations_associe',
  'IF coalesce(v_trouve, false) THEN',
  $a$IF NOT coalesce(v_trouve, false) AND p_type = 'equipe' THEN
    SELECT true INTO v_trouve FROM public.invitations_associe i
     WHERE i.code = app_private.code_invitation_normalise(p_code)
       AND i.email = v_email AND i.revoquee_le IS NULL AND i.utilisee_le IS NULL
       AND i.expire_le > pg_catalog.now();
  END IF;
  IF coalesce(v_trouve, false) THEN$a$);

-- b. Re-invitation d'une adresse dont le compte a ete retire.
SELECT pg_temp.retoucher(
  'public.invitation_compte_ancien_a_liberer(text,text,text)'::regprocedure,
  'public.invitations_associe',
  $a$  IF NOT coalesce(v_valide, false) THEN
    RETURN NULL;$a$,
  $a$  IF NOT coalesce(v_valide, false) THEN
    SELECT true INTO v_valide FROM public.invitations_associe i
     WHERE p_type = 'equipe'
       AND i.code = app_private.code_invitation_normalise(p_code)
       AND i.email = v_email AND i.revoquee_le IS NULL AND i.utilisee_le IS NULL
       AND i.expire_le > pg_catalog.now();
  END IF;
  IF NOT coalesce(v_valide, false) THEN
    RETURN NULL;$a$);

-- c. L'accueil des invites : le role `associe` et son code.
SELECT pg_temp.retoucher(
  'public.mon_invitation_accueil()'::regprocedure,
  'public.invitations_associe',
  'IF EXISTS (SELECT 1 FROM public.formulaires_reponses r',
  $a$IF EXISTS (SELECT 1 FROM public.invitations_associe i
              WHERE i.email = v_email AND i.revoquee_le IS NULL AND i.utilisee_le IS NULL
                AND i.expire_le > pg_catalog.now()) THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'invite', 'role', 'associe', 'code',
      (SELECT i2.code FROM public.invitations_associe i2
        WHERE i2.email = v_email AND i2.revoquee_le IS NULL AND i2.utilisee_le IS NULL
          AND i2.expire_le > pg_catalog.now() ORDER BY i2.cree_le DESC LIMIT 1));
  END IF;
  IF EXISTS (SELECT 1 FROM public.formulaires_reponses r$a$);

-- d. Le courriel de l'invitation (modele `invitation_associe`, supabase/functions/_shared/courriel/modeles_fr.ts).
CREATE OR REPLACE FUNCTION app_private.enfiler_invitation_associe(p_invitation uuid)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_ligne public.invitations_associe;
  v_cle text := 'invitation_associe:' || p_invitation::text;
BEGIN
  SELECT i.* INTO v_ligne FROM public.invitations_associe i WHERE i.id = p_invitation;
  IF v_ligne.id IS NULL OR v_ligne.revoquee_le IS NOT NULL OR v_ligne.utilisee_le IS NOT NULL
     OR v_ligne.expire_le <= pg_catalog.now() THEN
    RETURN false;
  END IF;
  PERFORM public.courriel_enfiler(
    'compte', 'invitation_associe', v_ligne.email, NULL,
    pg_catalog.jsonb_build_object('code', v_ligne.code, 'expire_le', v_ligne.expire_le),
    v_cle, 'manuel', auth.uid());
  RETURN EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.cle_idempotence = v_cle);
END;
$function$;
ALTER FUNCTION app_private.enfiler_invitation_associe(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION app_private.enfiler_invitation_associe(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION app_private.enfiler_invitation_associe(uuid) IS
  'V0-DIAG-EQUIPE: interne (inviter_associe, DEFINER, direction aal2). Enfile le courriel invitation_associe, une fois par invitation. date=2026-11-28.';

SELECT pg_temp.retoucher(
  'public.inviter_associe(text,text,uuid)'::regprocedure,
  'enfiler_invitation_associe',
  $a$  RETURN pg_catalog.jsonb_build_object('statut', 'creee',
    'invitation', app_private.invitation_associe_json(v_ligne));
END;$a$,
  $a$  RETURN pg_catalog.jsonb_build_object('statut', 'creee',
    'invitation', app_private.invitation_associe_json(v_ligne),
    'courriel_en_file', app_private.enfiler_invitation_associe(v_ligne.id));
END;$a$);

DO $postflight$
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.invitation_compte_autoriser(text,text,text)'::regprocedure),
                       'public.invitations_associe') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.mon_invitation_accueil()'::regprocedure),
                          'public.invitations_associe') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.inviter_associe(text,text,uuid)'::regprocedure),
                          'enfiler_invitation_associe') = 0 THEN
    RAISE EXCEPTION 'V0-DIAG-EQUIPE : retouche absente apres installation';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.invitation_compte_autoriser(text,text,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'public.invitation_compte_autoriser(text,text,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'app_private.enfiler_invitation_associe(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'app_private.enfiler_invitation_associe(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'V0-DIAG-EQUIPE : droit d''execution trop large';
  END IF;
END
$postflight$;
