-- LOT 1-A (13/12/2026), ligne 1 de docs/current/GESTION-ELEVES/INVENTAIRE-ACTIONS-2026-12-13.md : un seul seuil.
-- Decision du directeur (13/12/2026, au soir), mot pour mot : « Pour le seuil c'est un faux debat, le vrai existe il faut
-- juste supprimer le doublon ».
--   * Le vrai reglage : groupe.minimum_lancement (20261017110800 ; 4 en production, regle par le directeur).
--   * Le doublon : demandes_creneaux.seuil_ouverture (2 en production), cree par 20261210207000 (CY-S1). Il est SUPPRIME
--     a la fin de ce fichier, apres que plus aucune fonction ne le lit (verifie juste avant). Aucun nouveau reglage.
--
-- Retouches PAR ANCRAGE de la definition en vigueur (chaque ancre comptee, sinon arret ; empreintes md5 relues sur une
-- base rejouee ET en production le 13/12, identiques) :
--   1. Le doublon remplace par le vrai reglage, repli 4, dans : private.cy_verifier_seuil (notification « une classe peut
--      ouvrir »), private.cy_tache_horaire (resume du matin), public.demandes_creneaux_direction (le geste « Creer la
--      classe » et les reglages rendus), public.demandes_par_creneau_direction, public.demande_creneau_direction. Les noms
--      des champs JSON rendus ne changent pas (seuil, reglages.seuil_ouverture) : aucun ecran casse.
--   2. private.cy_reglages_valider : la cle demandes_creneaux.seuil_ouverture n'est plus un reglage connu (elle serait
--      refusee si on la recreait).
--   3. public.creer_classe_depuis_demandes refuse sous le minimum : reponse uniforme GE, code sous_minimum, params
--      minimum et nb, journalisee (ge_refuser). Avant : aucune verification.
--   4. Le repli faux 3 -> 4 dans les lectures de groupe.minimum_lancement hors moteur : private.cl_etat,
--      private.cl_par_horaire, private.cl_par_horaire_minutes, public.offres_admin, public.publier_groupe_depuis_offre,
--      public.regles_academie (private.vitrine_cartes : 20261213300100). NON touchees, moteur d'un autre lot :
--      private.moteur_classer, public.regroupements_conseilles (repli 3 encore : voir la PR).
-- Non change, a faire trancher : « au moins 2 familles » ecrit en dur (demandes_creneaux_direction,
-- demandes_par_creneau_direction, demande_creneau_direction).
--
-- MOTS D'EFFACEMENT : 1, le seul permis par le directeur : la ligne demandes_creneaux.seuil_ouverture de public.app_config,
-- en derniere instruction. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code executable.

DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.app_config c WHERE c.key = 'groupe.minimum_lancement') THEN
    RAISE EXCEPTION 'LOT1A-SEUIL : le reglage groupe.minimum_lancement est absent';
  END IF;
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('private.cy_reglages_valider()', '3ba1d2b7225e72a6bcfae94b168d7502'),
      ('private.cy_verifier_seuil(uuid)', 'ea9f45e96591a68578835420f83cf44d'),
      ('private.cy_tache_horaire()', '062bc3ffaa6d030babcd132231807677'),
      ('public.demandes_creneaux_direction(text,text,integer)', 'b44f203bedd176509ebe4409f79ae04e'),
      ('public.demandes_par_creneau_direction(text,integer)', '5ff721f66d63b3852a71539a54930f8d'),
      ('public.demande_creneau_direction(uuid)', '03ddd9784108934a8d96eab6ecd2959d'),
      ('public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)', 'eb5e3cc1c619c7672e17b533f662c72b'),
      ('private.cl_etat(date,uuid[])', '9061fd3e9cb4f2fa7b2db21b43a8b32c'),
      ('private.cl_par_horaire()', 'e878fe0949970da945ebd322b83df187'),
      ('private.cl_par_horaire_minutes()', '3decad24b8a70eb9dff211a89581183b'),
      ('public.offres_admin()', '0bfa1a3c5bb224f02389e6f21bcdc369'),
      ('public.publier_groupe_depuis_offre(uuid,uuid,text,uuid[])', '0205a1f7042402bc4aab515892075af4'),
      ('public.regles_academie()', 'd9461b667595f880722703372d6c70b3')
    ) AS t(signature, empreinte)
  LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'LOT1A-SEUIL : % est absente', v_ligne.signature;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature)) IS DISTINCT FROM v_ligne.empreinte THEN
      RAISE EXCEPTION 'LOT1A-SEUIL : % n''est plus celle relue le 13/12 (md5 %), relire avant d''installer',
        v_ligne.signature, v_ligne.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.lot1a_remplacer(p_def text, p_avant text, p_apres text, p_nom text, p_fois integer DEFAULT 1)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> p_fois THEN
    RAISE EXCEPTION 'LOT1A-SEUIL : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_fois;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- 1. Le doublon remplace par le vrai reglage.
DO $seuil$
DECLARE
  v_sig text;
  v_def text;
  v_fois integer;
BEGIN
  FOR v_sig, v_fois IN
    SELECT * FROM (VALUES
      ('private.cy_verifier_seuil(uuid)', 1),
      ('private.cy_tache_horaire()', 1),
      ('public.demandes_creneaux_direction(text,text,integer)', 2),
      ('public.demandes_par_creneau_direction(text,integer)', 1),
      ('public.demande_creneau_direction(uuid)', 1)
    ) AS t(s, n)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(v_sig::pg_catalog.regprocedure);
    v_def := pg_temp.lot1a_remplacer(v_def,
      E'public.app_config_int(''demandes_creneaux.seuil_ouverture'', 2)',
      E'public.app_config_int(''groupe.minimum_lancement'', 4)', v_sig, v_fois);
    EXECUTE v_def;
  END LOOP;
END
$seuil$;

-- 2. La cle doublon n'est plus un reglage connu.
DO $valider$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.cy_reglages_valider()'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'  IF NEW.key = ''demandes_creneaux.seuil_ouverture'' THEN\n    v_min := 1; v_max := 6;\n  ELSIF NEW.key = ''demandes_creneaux.alerte_heures'' THEN',
    E'  -- LOT1-A (13/12/2026) : le doublon du seuil d''ouverture est supprime ; le seuil est groupe.minimum_lancement.\n  IF NEW.key = ''demandes_creneaux.alerte_heures'' THEN',
    'cy_reglages_valider');
  EXECUTE v_def;
END
$valider$;

-- 3. Le serveur refuse de creer une classe sous le minimum.
DO $creer$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(
    'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'             pg_catalog.jsonb_build_object(''taille'', v_taille), ''demande'', v_ids[1]);\n  END IF;\n',
    E'             pg_catalog.jsonb_build_object(''taille'', v_taille), ''demande'', v_ids[1]);\n  END IF;\n'
    || E'  -- LOT1-A (13/12/2026) : jamais une classe sous le minimum d''ouverture (le seul reglage, groupe.minimum_lancement).\n'
    || E'  IF v_n < public.app_config_int(''groupe.minimum_lancement'', 4) THEN\n'
    || E'    RETURN private.ge_refuser(''creer_classe_depuis_demandes'', v_o, ''sous_minimum'',\n'
    || E'             pg_catalog.jsonb_build_object(''minimum'', public.app_config_int(''groupe.minimum_lancement'', 4), ''nb'', v_n),\n'
    || E'             ''demande'', v_ids[1]);\n'
    || E'  END IF;\n',
    'creer_classe_depuis_demandes');
  EXECUTE v_def;
END
$creer$;

-- 4. Le repli faux 3 -> 4 (hors moteur).
DO $repli$
DECLARE
  v_sig text;
  v_def text;
  v_fois integer;
BEGIN
  FOR v_sig, v_fois IN
    SELECT * FROM (VALUES
      ('private.cl_etat(date,uuid[])', 1),
      ('private.cl_par_horaire()', 1),
      ('private.cl_par_horaire_minutes()', 1),
      ('public.offres_admin()', 2),
      ('public.publier_groupe_depuis_offre(uuid,uuid,text,uuid[])', 1),
      ('public.regles_academie()', 1)
    ) AS t(s, n)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(v_sig::pg_catalog.regprocedure);
    v_def := pg_temp.lot1a_remplacer(v_def,
      E'public.app_config_int(''groupe.minimum_lancement'', 3)',
      E'public.app_config_int(''groupe.minimum_lancement'', 4)', v_sig, v_fois);
    EXECUTE v_def;
  END LOOP;
END
$repli$;

-- Postflight : plus aucune fonction ne lit le doublon ; le refus est en place ; droits inchanges.
DO $postflight$
DECLARE
  v_reste text;
BEGIN
  SELECT pg_catalog.string_agg(p.oid::pg_catalog.regprocedure::text, ', ') INTO v_reste
    FROM pg_catalog.pg_proc p WHERE p.prosrc LIKE '%demandes_creneaux.seuil_ouverture%';
  IF v_reste IS NOT NULL THEN
    RAISE EXCEPTION 'LOT1A-SEUIL : le doublon est encore lu par %', v_reste;
  END IF;
  IF pg_catalog.pg_get_functiondef('public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)'::pg_catalog.regprocedure)
       NOT LIKE '%sous_minimum%' THEN
    RAISE EXCEPTION 'LOT1A-SEUIL : le refus sous le minimum manque';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.demandes_par_creneau_direction(text,integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'LOT1A-SEUIL : droits inattendus';
  END IF;
END
$postflight$;

-- Ordre du directeur (13/12/2026) : supprimer le doublon. Derniere instruction, seul effacement de ce fichier.
DELETE FROM public.app_config WHERE key = 'demandes_creneaux.seuil_ouverture';
