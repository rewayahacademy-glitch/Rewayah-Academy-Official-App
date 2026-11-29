-- GESTION-ELEVES V1-S-PLACEMENT, PL-0 (29/11/2026), contrat CONTRAT-V1 §3.3 : ouvrir les DECISIONS D'ADMISSION
-- (demandes de type `famille` et `eleve_adulte`) a un collaborateur qui en a la capacite, SANS rien ouvrir des
-- candidatures des enseignants. C'est le point le plus risque de la vague : relecture Fable obligatoire.
--
-- ECARTS AU CONTRAT, constates en relisant les corps INSTALLES en production le 28-29/11 (la production fait foi) :
--   1. `private.mission_droit` n'est appelee par AUCUNE fonction ni politique ni vue. Ce qui decide reellement un
--      geste d'admission, c'est `private.candidature_geste_ouvrir`, qui lit `private.mission_est_direction()` et
--      `private.mission_droit_dossier(...)` DIRECTEMENT (deux fois : controle « hors_mission » et journal de mission),
--      jamais `mission_droit`. Retoucher `mission_droit` seule (point 2 du contrat) ne ferait donc rien : on la retouche
--      quand meme (meme branche, pour que la fonction dise la verite si un lot futur l'appelle), ET on retouche
--      `candidature_geste_ouvrir` par ancrage (une seule ancre, trouvee une seule fois) : c'est le vrai point de PL-0.
--      `candidature_geste_ouvrir` n'est pas dans la liste du §6.1 : ce lot est le seul a la retoucher.
--   2. Les cinq lectures nommees au contrat (`lire_candidature`, `lire_contact_candidature`, `lister_candidatures`,
--      `selection_resultats_file`, `voisins_candidature`) ont DEUX barrieres : (a) une garde d'entree
--      `(app_role() = 'admin' OR private.mission_porteuse()) AND app_account_valid()`, que ni cette migration ni
--      `mission_acteur` ne touchent (un associe sans mission y est refuse en 42501, avant meme de lire
--      `mission_acteur`) ; (b) un filtre ligne a ligne `mission_est_direction() OR mission_droit_dossier(...)`, jamais
--      alimente par `mission_acteur` ni par la capacite. La troisieme branche de `mission_acteur` ne peut donc donner
--      aucune lecture a un collaborateur ; les scenarios prouvent, lecture par lecture, qu'il ne lit aucune candidature
--      d'enseignant.
--
-- La capacite ouvre un NOMBRE FERME de gestes (liste blanche dans `private.ge_admission_droit`) et seulement pour les
-- demandes de famille ou d'adulte : jamais `lire`, `voir_contact`, ni aucun geste de recrutement.
--
-- FICHIER SANS EFFACEMENT. Additif : une fonction neuve, une surcharge neuve, des retouches par ancrage (une ancre
-- trouvee exactement une fois par fonction, sinon la migration s'arrete). Sans BEGIN/COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.a_capacite(text)') IS NULL THEN
    RAISE EXCEPTION 'PL-0 preflight : le socle (private.a_capacite) manque';
  END IF;
  IF pg_catalog.to_regprocedure('private.admission_garde(uuid,text)') IS NOT NULL THEN
    RAISE EXCEPTION 'PL-0 preflight : deja installee';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'PL-0 : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- L'empreinte F86 du commentaire d'une fonction suit sa definition ; la mention de garde est mise a jour.
CREATE OR REPLACE FUNCTION pg_temp.empreinte(p_f regprocedure, p_garde text)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    IF p_garde IS NOT NULL THEN
      v_com := pg_catalog.regexp_replace(v_com, 'guard_type=[A-Za-z0-9_:.]+', 'guard_type=' || p_garde);
    END IF;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- 1. Le droit par capacite, pour UN dossier de famille ou d'adulte et UN geste de la liste blanche.
--    Exigence positive : NULL vaut faux. Aucun EXECUTE pour les roles de l'API.
CREATE FUNCTION private.ge_admission_droit(p_candidature uuid, p_geste text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    CASE
      WHEN p_geste = ANY (ARRAY['accepter_admission', 'annuler_admission', 'rouvrir_admission', 'refuser'])
        THEN private.a_capacite('inscriptions.decider')
      WHEN p_geste = 'preciser_admission'
        THEN private.a_capacite('inscriptions.contacter')
    END
    AND EXISTS (SELECT 1 FROM public.candidatures c
                 WHERE c.id = p_candidature AND c.type_code IN ('famille', 'eleve_adulte')),
    false);
$function$;
REVOKE ALL ON FUNCTION private.ge_admission_droit(uuid, text) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION private.ge_admission_droit(uuid, text) IS
  'V1-S-PLACEMENT PL-0: guard_type=PRIVATE_HELPER; capacite inscriptions.decider ou inscriptions.contacter pour une demande famille ou eleve_adulte, liste blanche de gestes ; date=2026-11-29.';

-- 2. La garde des gestes d'admission : une capacite au lieu du role.
CREATE FUNCTION private.admission_garde(p_id uuid, p_capacite text)
RETURNS public.candidatures
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.candidatures;
BEGIN
  IF NOT coalesce(private.a_capacite(p_capacite), false) THEN
    RAISE EXCEPTION 'gestes des admissions reserves a la direction active' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_c FROM public.candidatures c WHERE c.id = p_id;
  IF NOT FOUND OR v_c.type_code NOT IN ('famille', 'eleve_adulte') THEN
    RAISE EXCEPTION 'demande d''admission introuvable' USING ERRCODE = 'P0002';
  END IF;
  RETURN v_c;
END;
$function$;
REVOKE ALL ON FUNCTION private.admission_garde(uuid, text) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION private.admission_garde(uuid, text) IS
  'V1-S-PLACEMENT PL-0: guard_type=CAPACITE:<p_capacite> (le nom de la capacite est le parametre de la fonction) ; date=2026-11-29.';

-- L'ancienne signature reste (accepter, refuser, annuler, annuler un refus l'appellent) : elle decide par capacite.
DO $remplacer_garde_une_arg$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.admission_garde(uuid)'::regprocedure);
  v_nouveau text;
BEGIN
  v_nouveau := pg_temp.remplacer(v_def,
$a$  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'gestes des admissions reserves a la direction active' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_c FROM public.candidatures c WHERE c.id = p_id;
  IF NOT FOUND OR v_c.type_code NOT IN ('famille', 'eleve_adulte') THEN
    RAISE EXCEPTION 'demande d''admission introuvable' USING ERRCODE = 'P0002';
  END IF;
  RETURN v_c;$a$,
$b$  RETURN private.admission_garde(p_id, 'inscriptions.decider');$b$,
    1, 'admission_garde(uuid)');
  EXECUTE v_nouveau;
END
$remplacer_garde_une_arg$;
COMMENT ON FUNCTION private.admission_garde(uuid) IS
  'V1-S-PLACEMENT PL-0: guard_type=CAPACITE:inscriptions.decider; date=2026-11-29.';

-- 3. contacter_admission et demander_precisions_admission : la capacite « contacter ».
DO $remplacer_contacts$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('public.contacter_admission(uuid,text,text,text)'::regprocedure);
  EXECUTE pg_temp.remplacer(v_def, 'v_c public.candidatures := private.admission_garde(p_id);',
    'v_c public.candidatures := private.admission_garde(p_id, ''inscriptions.contacter'');', 1, 'contacter_admission');
  PERFORM pg_temp.empreinte('public.contacter_admission(uuid,text,text,text)'::regprocedure, 'CAPACITE:inscriptions.contacter');

  v_def := pg_catalog.pg_get_functiondef('public.demander_precisions_admission(uuid,text,integer,text)'::regprocedure);
  EXECUTE pg_temp.remplacer(v_def, 'v_c public.candidatures := private.admission_garde(p_id);',
    'v_c public.candidatures := private.admission_garde(p_id, ''inscriptions.contacter'');', 1, 'demander_precisions_admission');
  PERFORM pg_temp.empreinte('public.demander_precisions_admission(uuid,text,integer,text)'::regprocedure,
    'CAPACITE:inscriptions.contacter');
END
$remplacer_contacts$;

-- 4. mission_acteur : une troisieme branche, pour qui n'est NI la direction NI porteur de mission, et a une des deux
--    capacites. Meme forme de retour. Le contact reste `false` : il se juge par dossier.
DO $remplacer_acteur$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.mission_acteur()'::regprocedure);
BEGIN
  EXECUTE pg_temp.remplacer(v_def,
$a$     AND NOT private.mission_est_direction() AND private.mission_porteuse();$a$,
$b$     AND NOT private.mission_est_direction() AND private.mission_porteuse()
  UNION ALL
  SELECT p.id, p.gender, false, false
    FROM public.profiles p
   WHERE p.id = auth.uid() AND p.deleted_at IS NULL
     AND NOT private.mission_est_direction() AND NOT private.mission_porteuse()
     AND (coalesce(private.a_capacite('inscriptions.decider'), false)
          OR coalesce(private.a_capacite('inscriptions.contacter'), false));$b$,
    1, 'mission_acteur');
END
$remplacer_acteur$;

-- 5. mission_droit : meme branche, restreinte aux demandes de famille et d'adulte.
DO $remplacer_droit$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.mission_droit(uuid,text)'::regprocedure);
BEGIN
  EXECUTE pg_temp.remplacer(v_def,
$a$         ELSE private.mission_droit_dossier(p_candidature, p_geste) END, false);$a$,
$b$         ELSE (private.mission_droit_dossier(p_candidature, p_geste)
               OR private.ge_admission_droit(p_candidature, p_geste)) END, false);$b$,
    1, 'mission_droit');
END
$remplacer_droit$;

-- 6. candidature_geste_ouvrir : le controle « hors_mission » admet la capacite (liste blanche, famille ou adulte).
DO $remplacer_ouvrir$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(
    'private.candidature_geste_ouvrir(uuid,text,text,uuid,integer,text,text,text)'::regprocedure);
BEGIN
  EXECUTE pg_temp.remplacer(v_def,
$a$     AND NOT private.mission_droit_dossier(v_c.id, p_geste) THEN$a$,
$b$     AND NOT private.mission_droit_dossier(v_c.id, p_geste)
     AND NOT private.ge_admission_droit(v_c.id, p_geste) THEN$b$,
    1, 'candidature_geste_ouvrir');
END
$remplacer_ouvrir$;

DO $postflight$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.ge_admission_droit(uuid,text)'::regprocedure,
                             'private.admission_garde(uuid,text)'::regprocedure] LOOP
    IF pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'PL-0 postflight : % executable par un role de l''API', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY['private.mission_acteur()'::regprocedure, 'private.mission_droit(uuid,text)'::regprocedure,
        'private.admission_garde(uuid)'::regprocedure,
        'private.candidature_geste_ouvrir(uuid,text,text,uuid,integer,text,text,text)'::regprocedure,
        'public.contacter_admission(uuid,text,text,text)'::regprocedure,
        'public.demander_precisions_admission(uuid,text,integer,text)'::regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres'
                      AND p.proconfig IS NOT NULL AND 'search_path=""' = ANY (p.proconfig)) THEN
      RAISE EXCEPTION 'PL-0 postflight : % : proprietaire ou search_path perdu', v_f;
    END IF;
  END LOOP;
END
$postflight$;
