-- WHATSAPP-ENSEIGNANT (directeur, 14/12/2026) : « permettre a l'admin de contacter les enseignants via WhatsApp, vu que
-- leur numero WhatsApp est renseigne [...] Quand je rentre dans la fiche d'un enseignant, je ne peux pas le contacter ».
-- Ce n'est pas un contact enseignant vers famille (toujours interdit) : la direction ecrit a un enseignant.
--
-- LA CAUSE, relue en production (lecture seule, 14/12/2026) : le contact d'un dossier de candidature (`peutVoirContact`
-- de `capacites_candidatures`, et la garde « nommee » de `lire_contact_candidature`) se lit dans la colonne `contact`
-- de `private.cand_lecteur()`, vraie seulement pour un compte nomme dans `private.candidature_lecteurs_contact`
-- (decision C12, migration 20261021200000). Cette table est VIDE en production, et aucune migration ni aucun ecran n'y
-- ecrit : le contact etait masque pour toute la direction, et `lire_contact_candidature` refusait (42501).
--
-- LA REGLE (pilote, 14/12/2026) : le contact = nomme dans la table OU la direction active porteuse de la capacite
-- `inscriptions.contacter` (catalogue des capacites, 20261210115000). La nomination est gardee. `cand_lecteur` ne rend
-- deja une ligne qu'a la direction active (role admin, compte valide, non supprime) : la capacite n'ouvre donc rien a un
-- membre de l'equipe qui n'est pas la direction ; un porteur de mission continue de lire le contact par son seul geste
-- `voir_contact`, dossier par dossier (`mission_acteur`, `mission_droit_dossier`, inchanges). A noter : pour la
-- direction, `private.a_capacite` rend vrai pour toute capacite du catalogue (`ge_acteur` : super_admin = role admin).
--
-- PLUS PETIT ENDROIT : une seule fonction remplacee, `private.cand_lecteur()`, meme signature, meme forme de retour, meme
-- securite (INVOKER, STABLE, search_path vide) ; `CREATE OR REPLACE` garde son proprietaire et ses droits (aucun
-- EXECUTE pour les roles de l'API, reverifie au postflight). Ses lecteurs suivent sans retouche :
-- `capacites_candidatures` (peutVoirContact), `lire_contact_candidature` (sa garde, la lecture toujours journalisee :
-- evenement `lecture_contact` et `log_sensitive_access`, inchanges), `mission_acteur` (branche direction).
--
-- PREFLIGHT : md5(prosrc) du corps remplace, celui de 20261021200000, jamais retouche depuis :
--   avant : 399f8387ff4cd96ed1a0424bbf63f1c5   (md5(pg_get_functiondef) sur Postgres 16 : bc6ddba2bb65eca75bf23c84aa15a277)
--   apres : ce4811d5ed9aa0a5bfdeb5d4908cf725   (verifie au postflight)
-- La migration s'arrete si le corps installe differe, ou si la capacite ou `private.a_capacite` manquent.
--
-- MOTS D'EFFACEMENT : 0. Aucune donnee lue ni ecrite. Sans BEGIN ni COMMIT de premier niveau. ASCII seulement.

DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.cand_lecteur()') IS NULL
     OR pg_catalog.to_regprocedure('private.a_capacite(text)') IS NULL
     OR pg_catalog.to_regclass('private.candidature_lecteurs_contact') IS NULL THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT preflight : cand_lecteur, a_capacite ou la table de nomination manque';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.capacites_catalogue c WHERE c.code = 'inscriptions.contacter') THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT preflight : la capacite inscriptions.contacter manque au catalogue';
  END IF;
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = 'private.cand_lecteur()'::regprocedure;
  IF v_md5 = 'ce4811d5ed9aa0a5bfdeb5d4908cf725' THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT preflight : deja installee';
  END IF;
  IF v_md5 IS DISTINCT FROM '399f8387ff4cd96ed1a0424bbf63f1c5' THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT preflight : corps de private.cand_lecteur() inattendu (md5 prosrc %)', v_md5;
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.cand_lecteur()
RETURNS TABLE (profile_id uuid, genre public.gender, super_admin boolean, contact boolean)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT p.id, p.gender, coalesce(public.kyc_super_admin_exception_active(), false),
         EXISTS (SELECT 1 FROM private.candidature_lecteurs_contact n WHERE n.profile_id = p.id)
           OR coalesce(private.a_capacite('inscriptions.contacter'), false)
  FROM public.profiles p
  WHERE p.id = auth.uid()
    AND p.deleted_at IS NULL
    AND coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false);
$function$;

COMMENT ON FUNCTION private.cand_lecteur() IS
  'WHATSAPP-ENSEIGNANT (20261214900000): guard_type=PRIVATE_HELPER; la direction active seulement ; contact = nommee '
  '(private.candidature_lecteurs_contact, C12) OU capacite inscriptions.contacter ; owner=postgres; search_path=""; '
  'date=2026-12-14.';

DO $postflight$
DECLARE
  v_r text;
  v_p pg_catalog.pg_proc;
BEGIN
  SELECT p.* INTO v_p FROM pg_catalog.pg_proc p WHERE p.oid = 'private.cand_lecteur()'::regprocedure;
  IF pg_catalog.md5(v_p.prosrc) IS DISTINCT FROM 'ce4811d5ed9aa0a5bfdeb5d4908cf725' THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT postflight : corps inattendu (md5 prosrc %)', pg_catalog.md5(v_p.prosrc);
  END IF;
  IF v_p.prosecdef OR v_p.provolatile <> 's'
     OR pg_catalog.pg_get_userbyid(v_p.proowner) <> 'postgres'
     OR NOT coalesce(v_p.proconfig @> ARRAY['search_path=""'], false) THEN
    RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT postflight : securite, volatilite, proprietaire ou search_path perdu';
  END IF;
  FOREACH v_r IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF pg_catalog.has_function_privilege(v_r, 'private.cand_lecteur()', 'EXECUTE') THEN
      RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT postflight : cand_lecteur executable par %', v_r;
    END IF;
  END LOOP;
  -- Les portes publiques qui en dependent : anon n'execute rien, authenticated garde son droit.
  FOREACH v_r IN ARRAY ARRAY['public.lire_contact_candidature(uuid)', 'public.capacites_candidatures()'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_r, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', v_r, 'EXECUTE') THEN
      RAISE EXCEPTION 'WHATSAPP-ENSEIGNANT postflight : droits de % incorrects', v_r;
    END IF;
  END LOOP;
END
$postflight$;
