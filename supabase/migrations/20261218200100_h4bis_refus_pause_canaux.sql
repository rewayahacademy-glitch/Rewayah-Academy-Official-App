-- H4-BIS « Candidats : la verite, courte » (18/12/2026), questions Q7 et Q8 : le refus et la mise en
-- pause d'un candidat enseignant le previennent, en phrases courtes. Chaine des consequences :
-- docs/current/HARMONISATION-2026-12-17/H4-BIS-CANDIDATS.md, §3.
--
-- Avant ce fichier : `refuser_candidat`, `mettre_en_pause_candidat` et le lot (`executer_lot_candidats`)
-- ecrivaient l'etat sur la candidature (`issue_modele`, `pause_modele`) et posaient dans le journal un
-- marqueur `aNotifier` que rien ne lisait : le candidat n'etait prevenu ni par courriel, ni dans la cloche,
-- ni par push. Il ne le decouvrait qu'en ouvrant l'application.
--
-- Canaux (H3, 17/12/2026, §2 : une decision individuelle part par courriel, cloche et push ; jamais un
-- courriel par personne au-dela de `notifications.seuil_diffusion` destinataires) :
--   1. deux evenements, `candidature_refusee` et `candidature_en_pause` (reecriture du CHECK des
--      evenements), et la destination `/attente` (reecriture du CHECK des destinations) : la page du
--      candidat. Les deux reecritures de CHECK sont le seul effacement du fichier (deux contraintes retirees puis reposees,
--      exception admise) ;
--   2. `private.notification_courriel` : aucun courriel automatique tire de la notification (le courriel
--      part une fois, ci-dessous) ; push par defaut. `private.push_evenements` : categorie `admissions`,
--      que la personne peut couper ;
--   3. `private.courriel_hors_plafond` : les deux modeles sont des messages individuels du recrutement
--      (remplacement ancre de la liste) ;
--   4. `private.h4bis_prevenir_candidat` : pour une candidature d'ENSEIGNANT seulement (les familles et
--      les eleves adultes gardent `admission_refusee`, envoye par `refuser_admission`), la notification
--      (params `modele`, destination `/attente`) puis le courriel du meme nom (`modele` dans les donnees),
--      sauf dans un lot de plus de `notifications.seuil_diffusion` candidatures (ou de taille inconnue) :
--      alors la cloche et le push seulement. Un echec ne bloque jamais le geste (sous-blocs) ;
--   5. remplacement ANCRE dans `private.candidature_geste_groupe` : l'appel du point 4 juste apres
--      `candidature_geste_appliquer`. Le rejeu d'un geste et un geste refuse sortent plus haut : ni l'un
--      ni l'autre ne previent personne ;
--   6. remplacement ANCRE dans `public.executer_lot_candidats` : la taille du lot (`nombre`, celle que la
--      direction a confirmee) rejoint `p_details` (`taille`), pour la regle du seuil.
--
-- Les textes : courriels `candidature_refusee` / `candidature_en_pause` (supabase/functions/_shared/courriel,
-- cinq langues), push (push/textes.ts), cloche (notifications.evenements.*). Un push ne part qu'a un compte
-- autorise (private.push_compte_autorise) : un candidat `pending_kyc` ne le recoit pas, regle inchangee ici.
--
-- Empreintes relues en production le 18/12/2026 (lecture seule), identiques sur une base rejouee :
--   md5(prosrc) private.candidature_geste_groupe = ebe4c4db18c71a5bb2e8199e1db91bc9
--   md5(prosrc) public.executer_lot_candidats   = d54c5db9b17f426c8fd9e3352b28e4b3
--   md5(prosrc) private.courriel_hors_plafond    = 9c3ff3b7594973a19a049e34262eaa33
--
-- Aucune donnee de personne ecrite a l'installation. Sans BEGIN ni COMMIT de premier niveau. Rejouable.
-- Must-pass : supabase/tests/scenarios_h4bis_verite.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
  v_f text;
  v_attendu text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)',
    'public.courriel_adresse_profil(uuid)',
    'public.app_config_int(text,integer)',
    'private.candidature_geste_appliquer(uuid,text,smallint,text,uuid,text,text,jsonb,jsonb)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'H4-BIS : % absente', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('private.push_evenements') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL THEN
    RAISE EXCEPTION 'H4-BIS : PUSH-1 ou DECISION-NOTIFICATIONS-COURRIEL absents';
  END IF;
  FOR v_f, v_attendu IN
    SELECT x.f, x.md5 FROM (VALUES
      ('private.candidature_geste_groupe(uuid,text,uuid,integer,text,text,text,date,jsonb)',
       'ebe4c4db18c71a5bb2e8199e1db91bc9'),
      ('public.executer_lot_candidats(text,uuid[],text,integer,text,text,text,date)',
       'd54c5db9b17f426c8fd9e3352b28e4b3'),
      ('private.courriel_hors_plafond(boolean,text)', '9c3ff3b7594973a19a049e34262eaa33')) AS x(f, md5)
  LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'H4-BIS (18/12/2026)') > 0 THEN
      CONTINUE;  -- deja retouchee (rejeu)
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = v_f::pg_catalog.regprocedure;
    IF v_md5 IS DISTINCT FROM v_attendu THEN
      RAISE EXCEPTION 'H4-BIS : % a change (md5 %), migration a revoir', v_f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_f pg_catalog.regprocedure, p_avant text, p_apres text, p_n integer)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_apres) > 0 THEN
    RETURN;  -- deja remplace (rejeu)
  END IF;
  v_n := (pg_catalog.length(v_def)
          - pg_catalog.length(pg_catalog.replace(v_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION '% : passage trouve % fois au lieu de %, migration a revoir : %',
      p_f, v_n, p_n, pg_catalog.left(p_avant, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_avant, p_apres);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 1. Evenements et destination (reecriture des deux CHECK)
-- ---------------------------------------------------------------------------
DO $contraintes$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                   AND c.conname = 'notifications_evenement_check');
  v_dest text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                   WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                     AND c.conname = 'notifications_destination_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' OR v_dest !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'H4-BIS : forme inattendue d''un CHECK des notifications';
  END IF;
  IF pg_catalog.strpos(v_ev, '''candidature_refusee''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L, %L]))) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'candidature_refusee', 'candidature_en_pause');
  END IF;
  IF pg_catalog.strpos(v_dest, '''/attente''::text') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_destination_check, '
      'ADD CONSTRAINT notifications_destination_check CHECK (%s OR (destination = %L)) NOT VALID',
      pg_catalog.substr(v_dest, 7), '/attente');
  END IF;
END
$contraintes$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_destination_check;

-- ---------------------------------------------------------------------------
-- 2. Aucun courriel tire de la notification (il part une fois, point 4) ; push par defaut.
-- ---------------------------------------------------------------------------
INSERT INTO private.notification_courriel (evenement, portee, courriel, push) VALUES
  ('candidature_refusee', '*', false, NULL),
  ('candidature_en_pause', '*', false, NULL)
ON CONFLICT DO NOTHING;

INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('candidature_refusee', 'admissions', NULL),
  ('candidature_en_pause', 'admissions', NULL)
ON CONFLICT (evenement) DO UPDATE SET categorie = EXCLUDED.categorie, tag = EXCLUDED.tag;

-- ---------------------------------------------------------------------------
-- 3. Hors du plafond quotidien : deux messages individuels du recrutement
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.courriel_hors_plafond(boolean,text)'::pg_catalog.regprocedure,
  $a$                       'candidature_recue');$a$,
  $b$                       'candidature_recue',
                       -- H4-BIS (18/12/2026) : la decision individuelle sur un dossier.
                       'candidature_refusee', 'candidature_en_pause');$b$, 1);

-- ---------------------------------------------------------------------------
-- 4. Prevenir le candidat enseignant
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.h4bis_prevenir_candidat(
  p_id uuid, p_geste text, p_modele text, p_cle text, p_details jsonb, p_auteur uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.candidatures;
  v_evenement text;
  v_taille integer;
  v_adresse text;
BEGIN
  IF p_geste IS NULL OR p_geste NOT IN ('refuser', 'mettre_en_pause') THEN
    RETURN;
  END IF;
  SELECT c.* INTO v_c FROM public.candidatures c WHERE c.id = p_id;
  -- Les familles et les eleves adultes ont leur propre courriel (`admission_refusee`, refuser_admission).
  IF NOT FOUND OR v_c.profile_id IS NULL OR v_c.type_code IS DISTINCT FROM 'enseignant' THEN
    RETURN;
  END IF;
  v_evenement := CASE p_geste WHEN 'refuser' THEN 'candidature_refusee' ELSE 'candidature_en_pause' END;

  -- La cloche (et le push, par le declencheur de PUSH-1). Un echec ne bloque jamais le geste.
  BEGIN
    INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
    VALUES (v_c.profile_id, NULL, v_evenement,
            pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object('modele', p_modele)), '/attente');
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'H4-BIS : notification % non posee (SQLSTATE %), geste poursuivi', v_evenement, SQLSTATE;
  END;

  -- Le courriel : jamais un courriel par personne dans un lot de plus de `notifications.seuil_diffusion`
  -- candidatures (H3) ; un lot dont la taille n'est pas connue compte comme grand.
  IF p_details IS NOT NULL AND p_details ? 'lot' THEN
    v_taille := CASE WHEN pg_catalog.jsonb_typeof(p_details -> 'taille') = 'number'
                     THEN (p_details ->> 'taille')::integer END;
    IF v_taille IS NULL
       OR v_taille > GREATEST(coalesce(public.app_config_int('notifications.seuil_diffusion', 50), 50), 1) THEN
      RETURN;
    END IF;
  END IF;
  BEGIN
    v_adresse := public.courriel_adresse_profil(v_c.profile_id);
    IF v_adresse IS NOT NULL THEN
      PERFORM public.courriel_enfiler(
        'recrutement', v_evenement, v_adresse, v_c.profile_id,
        pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object('modele', p_modele, 'reference', v_c.reference)),
        v_evenement || ':' || p_id::text || ':' || coalesce(p_cle, ''), 'auto', p_auteur);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'H4-BIS : courriel % non enfile (SQLSTATE %), geste poursuivi', v_evenement, SQLSTATE;
  END;
END;
$function$;
REVOKE ALL ON FUNCTION private.h4bis_prevenir_candidat(uuid,text,text,text,jsonb,uuid)
  FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.h4bis_prevenir_candidat(uuid,text,text,text,jsonb,uuid) IS
  'H4-BIS (18/12/2026) : apres un refus ou une mise en pause d''une candidature d''enseignant, la notification '
  '(candidature_refusee ou candidature_en_pause, params modele, destination /attente) puis le courriel du meme nom, '
  'sauf dans un lot de plus de notifications.seuil_diffusion candidatures. Appelee par private.candidature_geste_groupe '
  'seulement. Must-pass : supabase/tests/scenarios_h4bis_verite.sql.';

-- ---------------------------------------------------------------------------
-- 5. L'appel, juste apres le geste applique
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer(
  'private.candidature_geste_groupe(uuid,text,uuid,integer,text,text,text,date,jsonb)'::pg_catalog.regprocedure,
  $a$  PERFORM private.candidature_geste_appliquer(p_id, p_geste, (v_o ->> 'variante')::smallint, 'direction',
    p_auteur, p_motif, p_modele, v_ch, v_details);$a$,
  $b$  PERFORM private.candidature_geste_appliquer(p_id, p_geste, (v_o ->> 'variante')::smallint, 'direction',
    p_auteur, p_motif, p_modele, v_ch, v_details);
  -- H4-BIS (18/12/2026) : le candidat enseignant est prevenu (cloche, push, courriel sauf grand lot).
  PERFORM private.h4bis_prevenir_candidat(p_id, p_geste, p_modele, p_cle, p_details, p_auteur);$b$, 1);

-- ---------------------------------------------------------------------------
-- 6. La taille du lot rejoint les details
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer(
  'public.executer_lot_candidats(text,uuid[],text,integer,text,text,text,date)'::pg_catalog.regprocedure,
  $a$        pg_catalog.jsonb_build_object('lot', pg_catalog.md5(p_cle_idempotence)));$a$,
  $b$        -- H4-BIS (18/12/2026) : la taille confirmee du lot, pour le seuil des courriels.
        pg_catalog.jsonb_build_object('lot', pg_catalog.md5(p_cle_idempotence),
                                      'taille', (v_ex ->> 'nombre')::integer));$b$, 1);

DO $f86$
DECLARE
  v_f CONSTANT pg_catalog.regprocedure :=
    'public.executer_lot_candidats(text,uuid[],text,integer,text,text,text,date)'::pg_catalog.regprocedure;
  v_avant text;
  v_apres text;
BEGIN
  v_avant := pg_catalog.obj_description(v_f, 'pg_proc');
  IF v_avant IS NULL OR v_avant NOT LIKE 'F86 candidate allowlist:%md5_functiondef=%' THEN
    RAISE EXCEPTION 'H4-BIS : fiche F86 de % introuvable', v_f;
  END IF;
  v_apres := pg_catalog.regexp_replace(v_avant, 'md5_functiondef=[0-9a-f]{32}',
                                       'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f)));
  IF pg_catalog.strpos(v_apres, 'H4-BIS (18/12/2026)') = 0 THEN
    v_apres := v_apres
      || ' H4-BIS (18/12/2026) : la taille confirmee du lot rejoint p_details (taille), pour le seuil des courriels.'
         ' Must-pass aussi : supabase/tests/scenarios_h4bis_verite.sql.';
  END IF;
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f, v_apres);
END
$f86$;

-- ---------------------------------------------------------------------------
-- 7. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_lot CONSTANT pg_catalog.regprocedure :=
    'public.executer_lot_candidats(text,uuid[],text,integer,text,text,text,date)'::pg_catalog.regprocedure;
  v_aide CONSTANT pg_catalog.regprocedure :=
    'private.h4bis_prevenir_candidat(uuid,text,text,text,jsonb,uuid)'::pg_catalog.regprocedure;
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'private.candidature_geste_groupe(uuid,text,uuid,integer,text,text,text,date,jsonb)'::pg_catalog.regprocedure),
       'private.h4bis_prevenir_candidat(') = 0 THEN
    RAISE EXCEPTION 'H4-BIS : candidature_geste_groupe ne previent pas le candidat';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_lot), '''taille''') = 0 THEN
    RAISE EXCEPTION 'H4-BIS : executer_lot_candidats ne passe pas la taille du lot';
  END IF;
  IF NOT private.courriel_hors_plafond(false, 'candidature_refusee')
     OR NOT private.courriel_hors_plafond(false, 'candidature_en_pause')
     OR NOT private.courriel_hors_plafond(false, 'candidature_recue') THEN
    RAISE EXCEPTION 'H4-BIS : la liste hors plafond est incomplete';
  END IF;
  IF NOT (SELECT pg_catalog.obj_description(v_lot, 'pg_proc')
          LIKE '%md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_lot)) || '%') THEN
    RAISE EXCEPTION 'H4-BIS : la fiche F86 du lot n''est pas a l''empreinte reelle';
  END IF;
  IF pg_catalog.has_function_privilege('anon', v_aide, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', v_aide, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', v_lot, 'EXECUTE') THEN
    RAISE EXCEPTION 'H4-BIS : une fonction est ouverte a tort';
  END IF;
END
$postflight$;
