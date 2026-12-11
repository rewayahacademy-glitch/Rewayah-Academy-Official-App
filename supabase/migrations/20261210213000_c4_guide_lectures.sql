-- C4 CANDIDATS (directeur, 03/12/2026 : « le guide, qui est tres important, est hyper cache [...] Jusqu'a present, il y a
-- seulement 100 et quelques personnes qui l'ont lu, alors qu'il y en a plus de 700 sur l'application ») ; PDF du 01/12 §8
-- (le courriel apres une candidature : confirmer, remercier, les prochaines etapes, sans promesse chiffree, le lien du guide).
-- Lot : docs/current/REFONTE-ESPACES/ORCHESTRATION-2026-12-03.md, lot C4. Plage de numeros donnee par le pilote :
-- 20261210213000 a 20261210213900.
--
-- LIVRE ICI (tout est NEUF, sauf le point 5, retouche par ancre) :
--   1. private.guide_lectures : une ligne par lecteur du guide (premiere et derniere lecture, nombre d'ouvertures). Schema
--      prive, RLS activee, AUCUNE politique, aucun droit aux roles clients. Aucune donnee de personne au-dela de l'identifiant
--      du profil et de trois horodatages ; aucune ligne n'est ecrite a l'installation.
--      LE COMPTEUR PART DE ZERO (arbitrage du pilote, 03/12/2026) : aucune trace des lectures d'avant n'existe, les lectures
--      sont comptees a partir du jour d'installation. Un candidat qui a lu le guide avant voit « Pas encore lu » jusqu'a sa
--      prochaine ouverture : c'est accepte et dit au directeur.
--   2. public.marquer_guide_lu() -> jsonb, SECURITY DEFINER, search_path vide, executable par authenticated seul. Elle
--      n'ecrit que pour l'appelant, et seulement si public.lire_lettre_candidats() lui ouvre le guide (meme regle d'acces,
--      lue a la source, jamais recopiee) : un compte qui ne peut pas lire le guide ne peut pas se dire lecteur.
--      Rend {"lu": true, "premiere_lecture": ISO} ; refus : {"lu": false, "raison": "acces"}.
--   3. public.guide_lecture_etat() -> jsonb, STABLE, SECURITY DEFINER : {"lu": bool, "premiere_lecture": ISO | null} pour
--      l'appelant seul (la carte « Lu / Pas encore lu » de l'accueil du candidat).
--   4. L'accuse de reception d'une candidature d'enseignant : un declencheur AFTER INSERT sur public.candidature_evenements,
--      a l'envoi par le candidat (type 'transition', details.transition = 6), met en file le courriel « candidature_recue »
--      (supabase/functions/_shared/courriel/modeles_*.ts) par public.courriel_enfiler, UNE fois par candidature (cle
--      d'idempotence 'candidature_recue:<id>'). Une adresse absente ou un echec de la file n'empeche JAMAIS l'envoi de la
--      candidature (avertissement seulement). Rien n'est envoye aux candidatures deja envoyees avant l'installation, et
--      AUCUN INSERT retroactif. Consequence acceptee (arbitrage du pilote, 03/12/2026) : une candidature envoyee avant
--      l'installation recoit l'accuse de reception a son prochain renvoi (transition 6 apres un complement demande).
--   5. private.courriel_hors_plafond : « candidature_recue » rejoint les messages individuels du recrutement servis hors
--      plafond (20261126100000), retouche par ANCRE trouvee exactement une fois ; volatilite, search_path, proprietaire et
--      droits gardes ; postflight.
--   6. public.lire_guide_public(p_langue text) -> jsonb : la lecture SANS compte, PREPAREE ET ETEINTE. Elle rend
--      {"acces": false, "raison": "ferme"} tant que app_config 'guide.lecture_publique' ne vaut pas exactement true. CE FICHIER
--      N'ECRIT PAS ce reglage : l'ouvrir est une decision du directeur (le guide donne la paie des enseignants). Ouverte, elle
--      rend le texte de l'academie seul (aucune donnee de personne), forme identique a lire_lettre_candidats.
--
-- LECTEURS (B1) : aucune colonne existante ne change de sens ; aucune fonction existante n'est remplacee hors du point 5.
-- MOTS D'EFFACEMENT : ZERO (compte en mots entiers, commentaires compris). Aucune cle etrangere a action en cascade.
-- Sans BEGIN ni COMMIT de premier niveau. S'installe par apply_migration, apres 20261130970000 (lettre) et
-- 20261126100000 (hors plafond), deja en production.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.lire_lettre_candidats(text)') IS NULL
     OR pg_catalog.to_regprocedure('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.courriel_adresse_profil(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.courriel_hors_plafond(boolean,text)') IS NULL
     OR pg_catalog.to_regclass('public.candidature_evenements') IS NULL
     OR pg_catalog.to_regclass('public.app_config') IS NULL THEN
    RAISE EXCEPTION 'C4 : dependances absentes (lettre, file des courriels, candidatures, app_config) ; rien n''est modifie';
  END IF;
  IF pg_catalog.to_regclass('private.guide_lectures') IS NOT NULL THEN
    RAISE EXCEPTION 'C4 : deja installe ; rien n''est modifie';
  END IF;
END
$preflight$;

-- 1. Les lectures du guide ---------------------------------------------------------------------------------------------------
CREATE TABLE private.guide_lectures (
  profil_id uuid PRIMARY KEY,
  premiere_lecture timestamptz NOT NULL DEFAULT pg_catalog.now(),
  derniere_lecture timestamptz NOT NULL DEFAULT pg_catalog.now(),
  ouvertures integer NOT NULL DEFAULT 1 CHECK (ouvertures >= 1)
);
COMMENT ON TABLE private.guide_lectures IS
  'C4 CANDIDATS (03/12/2026) : qui a ouvert le guide de l''enseignant, et quand. Ecrite seulement par public.marquer_guide_lu(), '
  'pour l''appelant et s''il a acces au guide. RLS sans politique, aucun droit client.';
ALTER TABLE private.guide_lectures ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.guide_lectures FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- 2. Marquer le guide lu -----------------------------------------------------------------------------------------------------
CREATE FUNCTION public.marquer_guide_lu()
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_premiere timestamptz;
BEGIN
  IF v_uid IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('lu', false, 'raison', 'acces');
  END IF;
  -- La regle d'acces est celle du guide, lue a sa source : exigence positive, un refus ou une reponse illisible n'ecrit rien.
  IF NOT coalesce((public.lire_lettre_candidats('fr') ->> 'acces')::boolean, false) THEN
    RETURN pg_catalog.jsonb_build_object('lu', false, 'raison', 'acces');
  END IF;
  INSERT INTO private.guide_lectures AS g (profil_id)
  VALUES (v_uid)
  ON CONFLICT (profil_id) DO UPDATE
     SET derniere_lecture = pg_catalog.now(),
         ouvertures = LEAST(g.ouvertures, 2147483646) + 1
  RETURNING g.premiere_lecture INTO v_premiere;
  RETURN pg_catalog.jsonb_build_object('lu', true, 'premiere_lecture', v_premiere);
END;
$function$;
REVOKE ALL ON FUNCTION public.marquer_guide_lu() FROM PUBLIC, anon, service_role, agent_ro;
GRANT EXECUTE ON FUNCTION public.marquer_guide_lu() TO authenticated;

-- 3. L'etat de lecture de l'appelant ------------------------------------------------------------------------------------------
CREATE FUNCTION public.guide_lecture_etat()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
           WHEN auth.uid() IS NULL THEN pg_catalog.jsonb_build_object('lu', false, 'premiere_lecture', NULL)
           ELSE coalesce(
             (SELECT pg_catalog.jsonb_build_object('lu', true, 'premiere_lecture', g.premiere_lecture)
                FROM private.guide_lectures g WHERE g.profil_id = auth.uid()),
             pg_catalog.jsonb_build_object('lu', false, 'premiere_lecture', NULL))
         END;
$function$;
REVOKE ALL ON FUNCTION public.guide_lecture_etat() FROM PUBLIC, anon, service_role, agent_ro;
GRANT EXECUTE ON FUNCTION public.guide_lecture_etat() TO authenticated;

-- 4. L'accuse de reception d'une candidature d'enseignant ---------------------------------------------------------------------
CREATE FUNCTION private.c4_candidature_recue_enfiler()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_type text;
  v_profil uuid;
  v_adresse text;
BEGIN
  BEGIN
    SELECT c.type_code, c.profile_id INTO v_type, v_profil
      FROM public.candidatures c WHERE c.id = NEW.candidature_id;
    IF v_type = 'enseignant' AND v_profil IS NOT NULL THEN
      v_adresse := public.courriel_adresse_profil(v_profil);
      IF v_adresse IS NOT NULL THEN
        PERFORM public.courriel_enfiler(
          'recrutement', 'candidature_recue', v_adresse, v_profil, '{}'::jsonb,
          'candidature_recue:' || NEW.candidature_id::text, 'auto', NULL);
      END IF;
    END IF;
  EXCEPTION WHEN OTHERS THEN
    -- Jamais l'envoi de la candidature ne depend de son courriel.
    RAISE WARNING 'C4 : accuse de reception non mis en file (%)', SQLSTATE;
  END;
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION private.c4_candidature_recue_enfiler() FROM PUBLIC, anon, authenticated, service_role, agent_ro;

CREATE TRIGGER c4_candidature_recue
AFTER INSERT ON public.candidature_evenements
FOR EACH ROW
WHEN (NEW.type = 'transition' AND (NEW.details ->> 'transition') = '6')
EXECUTE FUNCTION private.c4_candidature_recue_enfiler();

-- 5. Hors plafond, par ancre --------------------------------------------------------------------------------------------------
DO $hors_plafond$
DECLARE
  v_f regprocedure := 'private.courriel_hors_plafond(boolean,text)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre constant text := '''message_candidat_recu'')';
  v_n integer;
  v_avant record;
  v_apres record;
BEGIN
  IF pg_catalog.strpos(v_def, '''candidature_recue''') > 0 THEN
    RAISE NOTICE 'C4 hors plafond : deja fait, rien ne change';
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, ''))) / pg_catalog.length(v_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'C4 hors plafond : ancre trouvee % fois (attendu 1), a revoir', v_n;
  END IF;
  SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl, p.provolatile INTO v_avant FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
  EXECUTE pg_catalog.replace(v_def, v_ancre, '''message_candidat_recu'',' || pg_catalog.chr(10)
    || '                       -- 03/12/2026 (C4) : l''accuse de reception d''une candidature.' || pg_catalog.chr(10)
    || '                       ''candidature_recue'')');
  SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl, p.provolatile INTO v_apres FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
  IF v_apres IS DISTINCT FROM v_avant THEN
    RAISE EXCEPTION 'C4 hors plafond : proprietes de la fonction changees';
  END IF;
  IF NOT private.courriel_hors_plafond(false, 'candidature_recue')
     OR NOT private.courriel_hors_plafond(false, 'message_candidat_recu')
     OR NOT private.courriel_hors_plafond(false, 'retenu_entretien')
     OR private.courriel_hors_plafond(false, 'lien_inscription') THEN
    RAISE EXCEPTION 'C4 hors plafond : postflight en echec';
  END IF;
END
$hors_plafond$;

-- 6. La lecture sans compte, preparee et eteinte ------------------------------------------------------------------------------
CREATE FUNCTION public.lire_guide_public(p_langue text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_ouverte boolean;
  v_langue text;
  v_version text;
BEGIN
  -- Exigence positive : seul le booleen true ouvre ; absent, nul, texte ou autre : ferme.
  SELECT coalesce(c.value = 'true'::jsonb, false) INTO v_ouverte
    FROM public.app_config c WHERE c.key = 'guide.lecture_publique';
  IF NOT coalesce(v_ouverte, false) THEN
    RETURN pg_catalog.jsonb_build_object('acces', false, 'raison', 'ferme');
  END IF;
  v_langue := pg_catalog.split_part(
    pg_catalog.replace(pg_catalog.lower(pg_catalog.btrim(coalesce(p_langue, ''))), '_', '-'), '-', 1);
  SELECT max(t.version) INTO v_version FROM private.lettre_candidats_parties t WHERE t.langue = v_langue;
  IF v_version IS NULL THEN
    v_langue := 'fr';
    SELECT max(t.version) INTO v_version FROM private.lettre_candidats_parties t WHERE t.langue = v_langue;
  END IF;
  IF v_version IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('acces', false, 'raison', 'ferme');
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'acces', true,
    'version', v_version,
    'langue', v_langue,
    'parties', (SELECT pg_catalog.jsonb_agg(
                         pg_catalog.jsonb_build_object('code', t.code, 'titre', t.titre, 'corps', t.corps) ORDER BY t.rang)
                  FROM private.lettre_candidats_parties t
                 WHERE t.langue = v_langue AND t.version = v_version));
END;
$function$;
REVOKE ALL ON FUNCTION public.lire_guide_public(text) FROM PUBLIC, service_role, agent_ro;
-- anon : c'est l'objet meme de la fonction (lecture sans compte), et elle reste fermee tant que le directeur ne l'ouvre pas.
GRANT EXECUTE ON FUNCTION public.lire_guide_public(text) TO anon, authenticated;

-- 7. F86 : les empreintes ------------------------------------------------------------------------------------------------------
DO $f86$
DECLARE
  v_f regprocedure;
  v_garde text;
BEGIN
  FOR v_f, v_garde IN
    SELECT x.f::regprocedure, x.g FROM (VALUES
      ('public.marquer_guide_lu()', 'SELF_ONLY_AND_GUIDE_ACCESS (lire_lettre_candidats)'),
      ('public.guide_lecture_etat()', 'SELF_ONLY (auth.uid)'),
      ('private.c4_candidature_recue_enfiler()', 'TRIGGER_ONLY (aucun droit client)'),
      ('public.lire_guide_public(text)', 'CONFIG_FLAG_OFF_BY_DEFAULT (app_config guide.lecture_publique = true)')) AS x(f, g)
  LOOP
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f::text,
      'F86 candidate allowlist: signature=' || v_f::text || '; md5_functiondef='
      || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f))
      || '; guard_type=' || v_garde || '; owner=postgres; search_path=""; reviewer=Claude a relire; date=2026-12-03. C4 CANDIDATS. '
      || 'Must-pass: supabase/tests/scenarios_c4_guide_lectures.sql.');
  END LOOP;
END
$f86$;

-- 8. Controle final ------------------------------------------------------------------------------------------------------------
DO $controle$
BEGIN
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.guide_lectures'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'C4 : RLS non activee sur private.guide_lectures';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_policy p WHERE p.polrelid = 'private.guide_lectures'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'C4 : private.guide_lectures ne doit porter aucune politique';
  END IF;
  IF has_table_privilege('anon', 'private.guide_lectures', 'SELECT,INSERT,UPDATE,REFERENCES,TRIGGER')
     OR has_table_privilege('authenticated', 'private.guide_lectures', 'SELECT,INSERT,UPDATE,REFERENCES,TRIGGER')
     OR has_table_privilege('agent_ro', 'private.guide_lectures', 'SELECT,INSERT,UPDATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'C4 : un role client garde un droit sur private.guide_lectures';
  END IF;
  IF has_function_privilege('anon', 'public.marquer_guide_lu()', 'EXECUTE')
     OR has_function_privilege('anon', 'public.guide_lecture_etat()', 'EXECUTE')
     OR has_function_privilege('authenticated', 'private.c4_candidature_recue_enfiler()', 'EXECUTE')
     OR has_function_privilege('anon', 'private.c4_candidature_recue_enfiler()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated', 'public.marquer_guide_lu()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated', 'public.guide_lecture_etat()', 'EXECUTE')
     OR NOT has_function_privilege('anon', 'public.lire_guide_public(text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'C4 : droits d''execution inattendus';
  END IF;
  IF EXISTS (SELECT 1 FROM public.app_config c WHERE c.key = 'guide.lecture_publique' AND c.value = 'true'::jsonb) THEN
    RAISE NOTICE 'C4 : la lecture sans compte est OUVERTE par app_config (decision anterieure) ; ce fichier ne l''a pas ecrite';
  END IF;
  IF (public.lire_guide_public('fr') ->> 'acces') = 'true'
     AND NOT EXISTS (SELECT 1 FROM public.app_config c WHERE c.key = 'guide.lecture_publique' AND c.value = 'true'::jsonb) THEN
    RAISE EXCEPTION 'C4 : la lecture sans compte doit etre fermee par defaut';
  END IF;
END
$controle$;
