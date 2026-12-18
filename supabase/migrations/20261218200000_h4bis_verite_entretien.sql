-- H4-BIS « Candidats : la verite, courte » (18/12/2026). Chaine des consequences :
-- docs/current/HARMONISATION-2026-12-17/H4-BIS-CANDIDATS.md, §2 (admission) et §1 (guide).
--
-- Directeur : un dossier accepte n'est pas un appel automatique a l'entretien ; aucune promesse
-- (ni delai, ni entretien, ni « nous vous ecrirons »). Le texte ne contredit jamais l'ecran : si un
-- moment d'entretien est vraiment ouvert, l'ecran le montre.
--
-- Deux choses :
--   1. remplacement ANCRE dans public.admettre_salle_verification(uuid,integer,text) : la
--      notification `retenu_entretien` porte `params.portee` = `moment_ouvert` quand un moment
--      d'entretien du bon cote est ouvert et choisissable (la meme lecture que le courriel,
--      private.entretien_creneaux_ouverts_pour), sinon `sans_moment`. La cloche et le push lisent
--      cette portee pour dire la verite du moment (contenu_notification.dart, push/textes.ts). Rien
--      d'autre ne change dans la fonction ; la fiche F86 suit l'empreinte reelle ;
--   2. une version `2026-12-18` du guide de l'enseignant, en francais, anglais et arabe, copiee de la
--      derniere version de chaque langue : partie 7, un avis court apres l'etape 4 ; partie 13, la
--      premiere reponse ne promet plus l'entretien. Chaque passage est remplace une fois exactement,
--      sinon la migration s'arrete. Les avis et commentaires sont attaches au code de la partie : ils
--      restent. Source identique : docs/current/CANDIDATURES/LETTRE-CANDIDATS/LETTRE-{fr,en,ar}.md.
--
-- Empreintes relues en production le 18/12/2026 (lecture seule), identiques sur une base rejouee :
--   md5(prosrc) public.admettre_salle_verification = 3010207ee697d9de42106c38671759c6
--   md5(corps) partie 7 : fr 157daed13669f66e8de6fb12d8920a27 (2026-11-20),
--     en 482543637e6707474865c6f0ba25ffa5 (2026-11-21), ar f2ff0874eb78760d93056b3d72ec2f2d (2026-11-21)
--   md5(corps) partie 13 : fr 6ce228921814dda64026c00d1ff9a167, en 3c92085a02efa9c30484aa7d924c5fc7,
--     ar 2de5eb6cfc5481b08ed948d99a247d65
--
-- Additive : aucune table, aucune donnee de personne ecrite. Aucun mot d'effacement. Sans BEGIN ni
-- COMMIT de premier niveau. Rejouable : deja appliquee, rien n'est refait.
-- Must-pass : supabase/tests/scenarios_h4bis_verite.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.entretien_creneaux_ouverts_pour(public.candidatures)') IS NULL THEN
    RAISE EXCEPTION 'H4-BIS : private.entretien_creneaux_ouverts_pour absente (installer COURRIEL-ENTRETIEN)';
  END IF;
  IF pg_catalog.to_regclass('private.lettre_candidats_parties') IS NULL THEN
    RAISE EXCEPTION 'H4-BIS : le guide de l''enseignant n''est pas installe';
  END IF;
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.admettre_salle_verification(uuid,integer,text)'::pg_catalog.regprocedure;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.admettre_salle_verification(uuid,integer,text)'::pg_catalog.regprocedure),
       'H4-BIS (18/12/2026)') > 0 THEN
    RAISE NOTICE 'H4-BIS : admission deja retouchee, rien n''est refait';
  ELSIF v_md5 IS DISTINCT FROM '3010207ee697d9de42106c38671759c6' THEN
    RAISE EXCEPTION 'H4-BIS : admettre_salle_verification a change (md5 %), migration a revoir', v_md5;
  END IF;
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
-- 1. La portee de la notification d'admission
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.admettre_salle_verification(uuid,integer,text)'::pg_catalog.regprocedure,
  $a$      VALUES (v_c.profile_id, NULL, 'retenu_entretien', '{}'::jsonb, '/attente/entretien');$a$,
  $b$      -- H4-BIS (18/12/2026) : la portee dit si un moment d'entretien est vraiment ouvert ; la cloche
      -- et le push disent la verite du moment, jamais une promesse.
      VALUES (v_c.profile_id, NULL, 'retenu_entretien',
              pg_catalog.jsonb_build_object('portee',
                CASE WHEN private.entretien_creneaux_ouverts_pour(v_c) THEN 'moment_ouvert' ELSE 'sans_moment' END),
              '/attente/entretien');$b$, 1);

DO $f86$
DECLARE
  v_f CONSTANT pg_catalog.regprocedure :=
    'public.admettre_salle_verification(uuid,integer,text)'::pg_catalog.regprocedure;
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
      || ' H4-BIS (18/12/2026) : la notification retenu_entretien porte params.portee (moment_ouvert ou sans_moment).'
         ' Must-pass aussi : supabase/tests/scenarios_h4bis_verite.sql.';
  END IF;
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f, v_apres);
END
$f86$;

-- ---------------------------------------------------------------------------
-- 2. Le guide, version du 18/12/2026
-- ---------------------------------------------------------------------------
DO $guide$
DECLARE
  -- langue, ancre de la partie 7 (etape 4), avis ajoute apres elle, ancre de la partie 13, remplacement.
  v_l record;
  v_source text;
  v_p7 text;
  v_p13 text;
  v_n integer;
BEGIN
  IF EXISTS (SELECT 1 FROM private.lettre_candidats_parties t WHERE t.version = '2026-12-18') THEN
    RAISE NOTICE 'H4-BIS : guide du 18/12/2026 deja present, rien n''est refait';
    RETURN;
  END IF;
  FOR v_l IN
    SELECT * FROM (VALUES
      ('fr',
       '4. **Une classe vous est confiée.** Vous recevez un message, et la classe apparaît sur votre accueil.',
       E'\n\n**Un dossier accepté n''est pas un appel automatique à l''entretien.** L''académie n''appelle une personne que lorsqu''elle a besoin d''elle : cela dépend des inscriptions des élèves et de leur langue.',
       'Il reste l''étude de votre dossier, puis l''entretien.',
       'Votre dossier est étudié ; l''académie n''appelle à l''entretien que les personnes dont elle a besoin.'),
      ('en',
       '4. **A class is given to you.** You get a message, and the class appears on your home page.',
       E'\n\n**An accepted file is not an automatic call to an interview.** The academy calls a person only when it needs them: this depends on student enrolments and on their language.',
       'Your file still has to be reviewed, then comes the interview.',
       'Your file is reviewed; the academy calls to an interview only the people it needs.'),
      ('ar',
       '4. **يُسند إليك فصل.** تصلك رسالة، ويظهر الفصل في الصفحة الرئيسية.',
       E'\n\n**قبول الملف لا يعني دعوة تلقائية إلى المقابلة.** لا تتصل الأكاديمية بأحد إلا حين تحتاج إليه، وذلك بحسب تسجيلات الطلاب ولغتهم.',
       'وبقيت دراسة ملفك ثم المقابلة.',
       'ويُدرس ملفك، ولا تدعو الأكاديمية إلى المقابلة إلا من تحتاج إليه.')
    ) AS x(langue, ancre7, avis7, ancre13, nouveau13)
  LOOP
    SELECT max(t.version) INTO v_source FROM private.lettre_candidats_parties t WHERE t.langue = v_l.langue;
    IF v_source IS NULL THEN
      RAISE EXCEPTION 'H4-BIS : aucune version du guide en %', v_l.langue;
    END IF;
    SELECT t.corps INTO v_p7 FROM private.lettre_candidats_parties t
     WHERE t.langue = v_l.langue AND t.version = v_source AND t.code = 'p7';
    SELECT t.corps INTO v_p13 FROM private.lettre_candidats_parties t
     WHERE t.langue = v_l.langue AND t.version = v_source AND t.code = 'p13';
    v_n := (pg_catalog.length(v_p7) - pg_catalog.length(pg_catalog.replace(v_p7, v_l.ancre7, '')))
           / pg_catalog.length(v_l.ancre7);
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'H4-BIS : partie 7 (%) : etape 4 trouvee % fois au lieu de 1', v_l.langue, v_n;
    END IF;
    v_n := (pg_catalog.length(v_p13) - pg_catalog.length(pg_catalog.replace(v_p13, v_l.ancre13, '')))
           / pg_catalog.length(v_l.ancre13);
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'H4-BIS : partie 13 (%) : passage trouve % fois au lieu de 1', v_l.langue, v_n;
    END IF;
    INSERT INTO private.lettre_candidats_parties (langue, version, rang, code, titre, corps)
    SELECT t.langue, '2026-12-18', t.rang, t.code, t.titre,
           CASE t.code
             WHEN 'p7' THEN pg_catalog.replace(t.corps, v_l.ancre7, v_l.ancre7 || v_l.avis7)
             WHEN 'p13' THEN pg_catalog.replace(t.corps, v_l.ancre13, v_l.nouveau13)
             ELSE t.corps
           END
      FROM private.lettre_candidats_parties t
     WHERE t.langue = v_l.langue AND t.version = v_source;
  END LOOP;
END
$guide$;

-- ---------------------------------------------------------------------------
-- 3. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(
    'public.admettre_salle_verification(uuid,integer,text)'::pg_catalog.regprocedure);
  v_f CONSTANT pg_catalog.regprocedure :=
    'public.admettre_salle_verification(uuid,integer,text)'::pg_catalog.regprocedure;
BEGIN
  IF pg_catalog.strpos(v_def, 'H4-BIS (18/12/2026)') = 0
     OR pg_catalog.strpos(v_def, '''sans_moment''') = 0
     OR pg_catalog.strpos(v_def, '''{}''::jsonb, ''/attente/entretien''') > 0 THEN
    RAISE EXCEPTION 'H4-BIS : remplacement de l''admission incomplet';
  END IF;
  IF NOT (SELECT pg_catalog.obj_description(v_f, 'pg_proc') LIKE '%md5_functiondef=' || pg_catalog.md5(v_def) || '%') THEN
    RAISE EXCEPTION 'H4-BIS : la fiche F86 de l''admission n''est pas a l''empreinte reelle';
  END IF;
  IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'H4-BIS : admettre_salle_verification est ouverte a anon';
  END IF;
  IF (SELECT pg_catalog.count(DISTINCT t.langue) FROM private.lettre_candidats_parties t
       WHERE t.version = '2026-12-18') <> 3 THEN
    RAISE EXCEPTION 'H4-BIS : le guide du 18/12/2026 manque dans une langue';
  END IF;
  IF EXISTS (SELECT 1 FROM private.lettre_candidats_parties t
              WHERE t.version = '2026-12-18' AND t.code = 'p13'
                AND (t.corps LIKE '%puis l''entretien.%' OR t.corps LIKE '%then comes the interview.%'
                     OR t.corps LIKE '%ثم المقابلة.%')) THEN
    RAISE EXCEPTION 'H4-BIS : la partie 13 promet encore l''entretien';
  END IF;
END
$postflight$;
