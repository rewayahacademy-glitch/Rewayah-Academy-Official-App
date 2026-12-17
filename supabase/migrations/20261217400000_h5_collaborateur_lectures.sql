-- H5-H6 CONTEXTES (17/12/2026) : un collaborateur qui porte une mission lit ce que sa mission lui fait traiter.
-- Source : message du directeur du 17/12/2026 ("Quand la personne invitee se connecte sur son interface, beaucoup de
-- choses ne se chargent pas, ca donne des erreurs, ca dit que les infos ne se chargent pas [...] Tu relances a l'infini,
-- ca ne marche pas"), cahier docs/current/HARMONISATION-2026-12-17/H5-H6-STUDIO-CONTEXTES.md (STU-1), diagnostic
-- docs/current/HARMONISATION-2026-12-17/H5-DIAGNOSTIC.md.
--
-- Le constat (journal de l'API de production, session du seul porteur de mission actif, 14/12/2026) : le dossier d'un
-- candidat s'ouvre (lire_candidature accepte deja la mission), mais deux lectures du meme dossier, utiles a ses gestes,
-- refusaient la personne (403, garde "app_role() = 'admin'") : l'historique du dossier (historique_candidature) et le
-- personnel d'un entretien a planifier (personnel_pour_entretien), alors que le geste planifier_entretien, qui demande
-- les participants, accepte deja la mission.
--
-- Regles de ce lot :
--   1. la barriere reste celle de lire_candidature, recopiee mot pour mot : "(admin OU mission_porteuse) ET compte
--      valide", lecteur lu par private.mission_acteur(), et pour un porteur de mission le dossier doit etre dans son
--      perimetre (private.mission_permis(dossier, 'lire'), meme cote, langues, etapes, dossiers) ; hors perimetre, la
--      reponse est "hors_portee", comme avant ;
--   2. personnel_pour_entretien s'ouvre a qui peut planifier l'entretien de CE dossier : la direction du cote
--      (private.entretien_peut_agir, inchange) ou le porteur d'une mission qui a le geste planifier_entretien sur ce
--      dossier (private.mission_droit_dossier) ;
--   3. rien d'autre ne s'ouvre. Restent reservees a la direction, sans changement : la piece d'identite et son etat
--      (piece_dossier_candidat, autoriser_lecture_piece_identite : decision BE-2a du 16/11/2026, "la piece d'identite
--      n'est jamais lisible par une mission", CAHIER-BE-2A-MISSION.md, scenario 7 de scenarios_be2a_mission.sql), la
--      photo du dossier (photo_dossier_candidat, dont le fichier n'est lisible qu'a la direction par la regle du
--      stockage photos_enseignants), les
--      attentes du recrutement (attentes_recrutement, des comptes sur tout un cote), le travail de Praxis
--      (direction_praxis_*), les alertes (signalements_ouverts_direction). L'application ne les demande plus pour un
--      collaborateur (meme PR) : une demande perdue d'avance n'est plus envoyee.
--
-- Fonctions retouchees par ancre (md5(prosrc) de production relus le 17/12/2026, identiques a ceux du depot rejoue sur
-- un Postgres nu ; arret si l'un differe) : public.historique_candidature(uuid,bigint,integer),
-- public.personnel_pour_entretien(uuid). Proprietaire, droits, SECURITY DEFINER,
-- search_path et volatilite verifies inchanges apres chaque retouche.
--
-- MOTS D'EFFACEMENT : 0. Aucune donnee existante n'est modifiee a l'installation. Sans BEGIN ni COMMIT de premier
-- niveau. ASCII seulement.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('public.historique_candidature(uuid,bigint,integer)', 'f7ea6ce2088b8771fcf84853960832d6'),
      ('public.personnel_pour_entretien(uuid)', '244f32424cf5a4167954373a1ea6a98d'),
      -- Lues, non retouchees : la barriere des missions et le modele recopie restent ceux relus.
      ('public.lire_candidature(uuid)', 'b04b475a673230c2cb2ac6b3fc365306'),
      ('private.mission_porteuse()', 'a4d664cfe69654a49dd006d265fd74e9'),
      ('private.mission_acteur()', 'c4babf8079b1c074ad35690b86bca980'),
      ('private.mission_permis(uuid,text)', 'ec9e5e011adca158bb50264cfe540de0'),
      ('private.mission_droit_dossier(uuid,text)', 'd5623333346dc2b58d182674a6889dbf'),
      ('private.entretien_peut_agir(public.gender)', 'edd2a04a0b728829fb54162589657915')
    ) AS t(signature, empreinte)
  LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'H5-CONTEXTES : % est absente', v_ligne.signature;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature))
       IS DISTINCT FROM v_ligne.empreinte THEN
      RAISE EXCEPTION 'H5-CONTEXTES : % n''est plus celle relue en production (md5 %), relire',
        v_ligne.signature, v_ligne.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

-- Retouche par ancre : l'ancre doit etre trouvee n fois exactement, sinon la migration s'arrete.
CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'H5-CONTEXTES : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- L'empreinte du commentaire d'une fonction suit sa definition (si le commentaire en porte une, controle F86).
CREATE FUNCTION pg_temp.empreinte(p_f regprocedure)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- Applique une definition retouchee, puis verifie que le proprietaire, les droits et les attributs n'ont pas bouge.
CREATE FUNCTION pg_temp.appliquer(p_f regprocedure, p_def text)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_avant record;
BEGIN
  SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl, p.provolatile INTO v_avant
    FROM pg_catalog.pg_proc p WHERE p.oid = p_f;
  EXECUTE p_def;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = p_f AND p.prosecdef = v_avant.prosecdef AND p.proowner = v_avant.proowner
                    AND p.proconfig IS NOT DISTINCT FROM v_avant.proconfig
                    AND p.proacl IS NOT DISTINCT FROM v_avant.proacl
                    AND p.provolatile = v_avant.provolatile) THEN
    RAISE EXCEPTION 'H5-CONTEXTES : proprietaire, droits ou attributs modifies pour %', p_f;
  END IF;
  PERFORM pg_temp.empreinte(p_f);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. Les retouches par ancre
-- ---------------------------------------------------------------------------
DO $retouches$
DECLARE
  v_f regprocedure;
  v_def text;
BEGIN
  -- 1.1 historique_candidature : l'historique d'un dossier de la mission (perimetre 'lire').
  v_f := 'public.historique_candidature(uuid,bigint,integer)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    'public.app_role() = ''admin'' AND public.app_account_valid()',
    '(public.app_role() = ''admin'' OR private.mission_porteuse()) AND public.app_account_valid()',
    1, 'historique.garde');
  v_def := pg_temp.remplacer(v_def,
    'FROM private.cand_lecteur() l;',
    'FROM private.mission_acteur() l;',
    1, 'historique.lecteur');
  v_def := pg_temp.remplacer(v_def,
    'IF NOT (v_super OR v_c.genre = v_genre) THEN
    RETURN private.cand_hors_portee(p_id, v_lecteur, ''historique'');',
    'IF NOT (v_super OR v_c.genre = v_genre) OR NOT private.mission_permis(v_c.id, ''lire'') THEN
    RETURN private.cand_hors_portee(p_id, v_lecteur, ''historique'');',
    1, 'historique.portee');
  PERFORM pg_temp.appliquer(v_f, v_def);

  -- 1.2 personnel_pour_entretien : qui peut planifier l'entretien de CE dossier (direction du cote, ou mission qui a
  -- le geste planifier_entretien sur ce dossier).
  v_f := 'public.personnel_pour_entretien(uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    'public.app_role() = ''admin'' AND public.app_account_valid()',
    '(public.app_role() = ''admin'' OR private.mission_porteuse()) AND public.app_account_valid()',
    1, 'personnel.garde');
  v_def := pg_temp.remplacer(v_def,
    'IF NOT private.entretien_peut_agir(v_genre) THEN',
    'IF NOT (private.entretien_peut_agir(v_genre)
           OR private.mission_droit_dossier(p_candidature, ''planifier_entretien'')) THEN',
    1, 'personnel.portee');
  PERFORM pg_temp.appliquer(v_f, v_def);
END
$retouches$;

-- ---------------------------------------------------------------------------
-- 2. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_sig text;
BEGIN
  FOREACH v_sig IN ARRAY ARRAY['public.historique_candidature(uuid,bigint,integer)',
                               'public.personnel_pour_entretien(uuid)'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_sig)
                      AND p.prosrc LIKE '%private.mission_porteuse()%'
                      AND p.prosecdef) THEN
      RAISE EXCEPTION 'H5-CONTEXTES : % n''a pas ete retouchee', v_sig;
    END IF;
    IF pg_catalog.has_function_privilege('anon', pg_catalog.to_regprocedure(v_sig), 'EXECUTE') THEN
      RAISE EXCEPTION 'H5-CONTEXTES : % est ouverte a anon', v_sig;
    END IF;
  END LOOP;
  -- La photo, la piece et son etat restent a la direction.
  IF (SELECT p.prosrc FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.photo_dossier_candidat(uuid)'::regprocedure) LIKE '%mission_porteuse%'
     OR (SELECT p.prosrc FROM pg_catalog.pg_proc p
          WHERE p.oid = 'public.piece_dossier_candidat(uuid)'::regprocedure) LIKE '%mission_porteuse%'
     OR (SELECT p.prosrc FROM pg_catalog.pg_proc p
          WHERE p.oid = 'public.autoriser_lecture_piece_identite(uuid)'::regprocedure) LIKE '%mission_porteuse%' THEN
    RAISE EXCEPTION 'H5-CONTEXTES : la photo ou la piece d''identite s''est ouverte a une mission';
  END IF;
END
$postflight$;
