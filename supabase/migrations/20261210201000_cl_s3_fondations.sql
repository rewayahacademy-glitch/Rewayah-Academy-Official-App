-- GESTION-CLASSES CL-S3 GESTES (1/4) : les fondations des gestes de classe (30/11/2026).
-- Source : docs/current/GESTION-CLASSES/ETUDE-DOMAINE.md (constat 6, §3, §6 ligne CL-S3, AR6, AR12) et
-- docs/current/GESTION-ELEVES/CONTRAT-V1.md (§1). Rien d'inventé : les gestes qui suivent ENVELOPPENT les fonctions de production.
--
-- Ce que ce fichier pose :
--   1. la capacite `seances.gerer` (AR12), donnee par defaut aux collaborateurs ;
--   2. la colonne `groupes.nature_fermeture` (AR6), nulle pour toutes les classes existantes (aucune valeur ecrite) ;
--   3. deux aides privees : le traducteur d'un refus d'une ancienne fonction en code stable, et la liste des niveaux debutants ;
--   4. la retouche PAR ANCRAGE de la garde des anciennes fonctions que les gestes appellent : `app_role() = 'admin'` devient
--      la capacite (`classes.gerer` ou `seances.gerer`), comme le lot placement l'a fait pour `ajouter_eleve_groupe`
--      (20261210140200). Sans cela un collaborateur muni de la capacite serait refuse par la fonction qu'il appelle.
--      Le super administrateur (role admin) garde exactement le droit qu'il avait (`private.a_capacite` lui rend vrai) ;
--      aucune regle metier de ces fonctions ne change, aucune ligne de donnee non plus.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Les corps retouches ont ete lus en production le 30/11/2026 ; chaque ancre est trouvee exactement une fois, sinon la
--     migration s'arrete (une seule transaction). Rien n'est prouve en production : aucune installation n'a ete faite.
--   * Ajouter `seances.gerer` fait passer le catalogue de 42 a 43 capacites et les capacites par defaut des collaborateurs de
--     14 a 15 : les scenarios du socle qui comptaient 42 et 14 sont mis a jour dans ce lot.
-- FICHIER SANS EFFACEMENT. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.cl_phase(uuid,date)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_pl_classe_json(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.cloturer_groupe(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.fixer_nouvelle_date_seance(uuid,timestamptz)') IS NULL
     OR pg_catalog.to_regprocedure('public.designer_remplacant_admin(uuid,uuid,uuid,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.classe_creneau_garde(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'CL-S3 : le socle, CL-S2 ou une ancienne fonction de classe manque';
  END IF;
  IF EXISTS (SELECT 1 FROM private.capacites_catalogue WHERE code = 'seances.gerer') THEN
    RAISE EXCEPTION 'CL-S3 : deja installe';
  END IF;
END
$preflight$;

-- 1. La capacite (AR12). Rubrique `classes` (la liste fermee du socle n'a pas de rubrique `seances`).
INSERT INTO private.capacites_catalogue (code, rubrique, ordre, defaut_collaborateur, delegable, copie_super_admin, disponible)
VALUES ('seances.gerer', 'classes', 5, true, true, false, true)
ON CONFLICT (code) DO NOTHING;

-- 2. La nature de la fermeture d'une classe (AR6). Nulle pour les 23 classes existantes.
ALTER TABLE public.groupes ADD COLUMN IF NOT EXISTS nature_fermeture text
  CHECK (nature_fermeture IS NULL OR nature_fermeture IN ('fusionnee', 'faute_eleves', 'scindee', 'fin', 'erreur'));

-- 3. Aides privees.
-- Le code stable d'un refus d'une ancienne fonction (leurs messages sont des mots-cles ou des phrases courtes).
CREATE FUNCTION private.cl_code_refus(p_message text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN p_message IS NULL THEN 'regle_refusee'
    WHEN p_message IN ('ClasseIndisponible', 'classe indisponible', 'deja_affecte ou classe indisponible')
      OR p_message LIKE 'groupe introuvable%' THEN 'classe_indisponible'
    WHEN p_message = 'ClasseClose' THEN 'classe_fermee'
    WHEN p_message IN ('EnseignantOccupe', 'RemplacantOccupe') OR p_message LIKE 'chevauchement%' THEN 'chevauchement'
    WHEN p_message IN ('EnseignantIncompatible', 'enseignant indisponible') THEN 'enseignant_incompatible'
    WHEN p_message LIKE 'enseignant non disponible%' THEN 'enseignant_indisponible'
    WHEN p_message = 'RemplacantIncompatible' THEN 'remplacant_incompatible'
    WHEN p_message = 'RemplacementDejaPris' THEN 'remplacement_deja_pris'
    WHEN p_message = 'SeanceIndisponible' THEN 'seance_indisponible'
    WHEN p_message = 'SeanceReporteeIntrouvable' THEN 'introuvable'
    WHEN p_message = 'NouvelleDateDejaFixee' THEN 'date_deja_fixee'
    WHEN p_message = 'NouvelleDateFermee' THEN 'date_fermee'
    WHEN p_message = 'NouvelleDateInvalide' THEN 'date_invalide'
    WHEN p_message = 'CreneauExistant' THEN 'creneau_existant'
    WHEN p_message = 'CreneauIntrouvable' THEN 'creneau_introuvable'
    WHEN p_message = 'DernierCreneau' THEN 'dernier_creneau'
    WHEN p_message IN ('CreneauxInvalides', 'CreneauParametresInvalides', 'CreneauxEnDouble') THEN 'creneaux_invalides'
    WHEN p_message = 'GenreInvalide' THEN 'genre_invalide'
    WHEN p_message LIKE 'ce groupe compte deja%' THEN 'capacite_sous_effectif'
    WHEN p_message LIKE '%nom_classe_deja_pris%' THEN 'nom_deja_pris'
    WHEN p_message IN ('regroupement_introuvable', 'regroupement_incoherent') THEN p_message
    WHEN p_message LIKE 'cet enseignant n%existe pas%' THEN 'enseignant_incompatible'
    WHEN p_message LIKE 'placement refuse : %' THEN 'placement_impossible'
    WHEN p_message LIKE 'offre introuvable%' THEN 'offre_introuvable'
    WHEN p_message LIKE 'un groupe se lance a partir de%' OR p_message LIKE 'la capacite de ce public%' THEN 'effectif_offre_invalide'
    WHEN p_message LIKE 'cet eleve n%a pas de preference vivante%' THEN 'eleve_sans_preference'
    ELSE 'regle_refusee'
  END;
$function$;

-- Les niveaux declares d'un debutant (echelle 1 et 2 du moteur, MOTEURS.md) : leur classe a la capacite
-- `groupe.capacite_debutant` (decision D8 de l'etude, recommandee, a confirmer par le directeur). Un seul endroit a changer.
CREATE FUNCTION private.cl_niveaux_debutants()
RETURNS text[]
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT ARRAY['debut_lettres', 'lettres_avec_aide']::text[];
$function$;

REVOKE ALL ON FUNCTION private.cl_code_refus(text) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
REVOKE ALL ON FUNCTION private.cl_niveaux_debutants() FROM PUBLIC, anon, authenticated, service_role, agent_ro;
ALTER FUNCTION private.cl_code_refus(text) OWNER TO postgres;
ALTER FUNCTION private.cl_niveaux_debutants() OWNER TO postgres;
COMMENT ON FUNCTION private.cl_code_refus(text) IS 'CL-S3: guard_type=PRIVATE_HELPER; traduit le message d''une ancienne fonction en code stable; date=2026-11-30.';
COMMENT ON FUNCTION private.cl_niveaux_debutants() IS 'CL-S3: guard_type=PRIVATE_HELPER; niveaux declares des classes de debutants; date=2026-11-30.';

-- 4. Retouche par ancrage des gardes des anciennes fonctions.
CREATE FUNCTION pg_temp.garde(p_f pg_catalog.regprocedure, p_cap text)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_motif text := 'public\.app_account_valid\(\)\s+AND\s+public\.app_role\(\)\s*=\s*''admin''|public\.app_role\(\)\s*=\s*''admin''\s+AND\s+public\.app_account_valid\(\)';
  v_n integer;
  v_com text;
BEGIN
  IF v_def LIKE '%a\_capacite%' THEN
    RAISE EXCEPTION 'CL-S3 : % deja retouchee', p_f;
  END IF;
  SELECT pg_catalog.count(*) INTO v_n FROM pg_catalog.regexp_matches(v_def, v_motif, 'gi');
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'CL-S3 : ancre de garde trouvee % fois dans % (une attendue)', v_n, p_f;
  END IF;
  v_def := pg_catalog.regexp_replace(v_def, v_motif, pg_catalog.format('private.a_capacite(%L)', p_cap), 'gi');
  EXECUTE v_def;
  -- Le commentaire de la CI (empreinte et type de garde) suit la nouvelle definition.
  v_com := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    v_com := pg_catalog.regexp_replace(v_com, 'guard_type=[A-Za-z0-9_:.]+', 'guard_type=CAPACITE:' || p_cap);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

DO $retouches$
BEGIN
  -- classes.gerer : creer, changer l'enseignant, regler, changer les creneaux, fermer (ETUDE-DOMAINE AR12).
  PERFORM pg_temp.garde('public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('public.creer_classe_depuis_regroupement(uuid,uuid,text)'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('public.publier_groupe_depuis_offre(uuid,uuid,text,uuid[])'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('public.creer_groupe(uuid,text,text,smallint,smallint,smallint,text,smallint)'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('public.affecter_enseignant_classe_c11bis(uuid,uuid)'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('public.reaffecter_enseignant_classe(uuid,uuid,text)'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('public.modifier_groupe(uuid,text,smallint,smallint,smallint,text,smallint)'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('public.ajouter_creneau_classe_admin(uuid,integer,integer,integer)'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('private.classe_creneau_garde(uuid,text)'::pg_catalog.regprocedure, 'classes.gerer');
  PERFORM pg_temp.garde('public.cloturer_groupe(uuid,text)'::pg_catalog.regprocedure, 'classes.gerer');
  -- seances.gerer : fixer une nouvelle date, designer un remplacant.
  PERFORM pg_temp.garde('public.fixer_nouvelle_date_seance(uuid,timestamptz)'::pg_catalog.regprocedure, 'seances.gerer');
  PERFORM pg_temp.garde('public.designer_remplacant_admin(uuid,uuid,uuid,boolean)'::pg_catalog.regprocedure, 'seances.gerer');
  PERFORM pg_temp.garde('public.designer_remplacant_admin(uuid,uuid,uuid)'::pg_catalog.regprocedure, 'seances.gerer');
END
$retouches$;

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.capacites_catalogue WHERE code = 'seances.gerer' AND defaut_collaborateur AND delegable) THEN
    RAISE EXCEPTION 'CL-S3 : capacite seances.gerer absente';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
    'public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)'::pg_catalog.regprocedure,
    'public.cloturer_groupe(uuid,text)'::pg_catalog.regprocedure,
    'public.fixer_nouvelle_date_seance(uuid,timestamptz)'::pg_catalog.regprocedure,
    'public.designer_remplacant_admin(uuid,uuid,uuid,boolean)'::pg_catalog.regprocedure,
    'public.reaffecter_enseignant_classe(uuid,uuid,text)'::pg_catalog.regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.prosecdef AND p.proconfig @> ARRAY['search_path=""'])
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f), 'a_capacite') = 0 THEN
      RAISE EXCEPTION 'CL-S3 : garde, droits ou attributs alteres pour %', v_f;
    END IF;
  END LOOP;
END
$postflight$;
