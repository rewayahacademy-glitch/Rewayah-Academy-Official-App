-- CL-SANS-PROF (1/2, 03/12/2026) : creer une classe sans enseignant, y placer des eleves, affecter l'enseignant plus tard.
-- Directeur : "pour la creation de classe manuelle et le placement manuel, je dois avoir un prof, c'est obligatoire, alors
-- que je ne vais pas avoir un prof pour l'instant." Point 1 du paragraphe 1 de docs/current/RESTE-A-FAIRE-2026-12-01.md.
--
-- Un seul etat, celui qui existe deja : la classe nait 'en_attente_enseignant', teacher_id NULL, exactement comme celle de
-- public.creer_classe_depuis_demandes (CY-S1) sans enseignant et comme celle d'un regroupement. Aucun etat nouveau.
--
-- Ce que pose ce fichier :
--   1. public.creer_classe_creneaux_admin (la feuille de creation de la direction) : l'enseignant devient facultatif. Sans
--      lui, la classe s'arrete a l'etat qu'elle avait deja avant l'affectation (en_attente_enseignant, tous ses creneaux,
--      leur controle de chevauchement) ; aucune seance n'est creee (materialiser_seances_groupe ne cree rien sans
--      enseignant). Avec lui, rien ne change.
--   2. public.creer_classe (le geste CL-S3, origines main et proposition) : 'enseignant' absent, null ou vide est accepte ;
--      present, il doit etre un uuid (refus parametre_invalide, comme avant). La regle de langue de l'enseignant ne joue
--      que s'il y a un enseignant. La reponse dit 'attend_enseignant' (vrai : la classe attend le sien).
--   3. Le catalogue des gestes dit que l'enseignant est facultatif (UPDATE de la seule ligne 'creer_classe').
--   4. private.notifier_classe : une notification de la famille sur une classe sans enseignant ouvre l'accueil (/tuteur)
--      au lieu de /tuteur/classes/<id>, page lue dans mes_groupes_famille_v qui ne montre que les classes avec enseignant.
--   5. public.classes_attente_enseignant_foyer() : la lecture de la famille (tuteur, ou eleve pour lui-meme) des classes
--      sans enseignant ou ses eleves ont leur place. L'accueil de la famille y lit "Classe confirmee, enseignant a venir"
--      au lieu de l'inviter a choisir un horaire. Lecture seule ; le meme garde que public.suivi_attente_foyer.
--
-- Ce qui ne change pas, verifie sur un Postgres nu (supabase/tests/scenarios_cl_sans_prof.sql) :
--   * le placement dans une classe sans enseignant etait deja permis : private.ge_placement_refus ne regarde ni
--     l'enseignant ni l'etat de la classe (md5 du prosrc f621d14929909064d4e28f3e537f4ec2, non touche) ; placer_eleve,
--     ajouter_eleve_groupe et le moteur (classes_conseillees) les proposent deja ;
--   * l'affectation plus tard : public.changer_enseignant_classe appelle affecter_enseignant_classe_c11bis quand la
--     classe n'a pas d'enseignant ; le declencheur de 0055 cree alors les seances (non touche) ;
--   * la facture (A8, aucune facture tant que la classe attend son enseignant) : fichier suivant, 20261210208100.
--
-- Lecteurs des fonctions retouchees (B1) : creer_classe_creneaux_admin est appelee par la feuille de creation
-- (lib/core/capacites/creation_classe_supabase.dart) et par public.creer_classe ; creer_classe par les ecrans de la
-- direction (Classes, propositions) et par public.creer_classe_depuis_demandes (CY-S1, qui passe toujours un enseignant
-- ou cree sa classe lui-meme : comportement inchange) ; private.notifier_classe par les declencheurs notifications_classe_*
-- (seule la destination d'une notification de famille sur une classe sans enseignant change).
--
-- Preflight : md5(prosrc) des trois fonctions retouchees, ceux de la derniere definition du depot (main b388bda267,
-- rejoue sur un Postgres nu le 03/12) ; arret si l'un differe. NON VERIFIE contre la production (aucune lecture de la
-- production dans ce lot) : le preflight le verifiera a l'installation. Apres : md5 attendus au postflight.
-- CREATE OR REPLACE (par pg_get_functiondef) garde proprietaire, droits et commentaire ; l'empreinte F86 de
-- creer_classe_creneaux_admin (md5_functiondef=) est recalculee. Droits redits et verifies.
-- MOTS D'EFFACEMENT : 0. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans ce fichier.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)', 'df91e40c52ad09e45ad96e60600d88ed'),
      ('public.creer_classe(text,jsonb,text,uuid)', 'b250cb5d50c3a69d5903734eda54d119'),
      ('private.notifier_classe(uuid,text,uuid,timestamp with time zone,uuid[],uuid[],boolean)', 'beade0a67d9324dc1df335aa791509f1')
    ) AS x(f, avant)
  LOOP
    IF pg_catalog.to_regprocedure(v_ligne.f) IS NULL THEN
      RAISE EXCEPTION 'CL-SANS-PROF : % est absente', v_ligne.f;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.f)) IS DISTINCT FROM v_ligne.avant THEN
      RAISE EXCEPTION 'CL-SANS-PROF : % n''est plus celle relue (md5 du prosrc), relire avant d''installer', v_ligne.f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('public.changer_enseignant_classe(uuid,uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.affecter_enseignant_classe_c11bis(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.app_household_id()') IS NULL THEN
    RAISE EXCEPTION 'CL-SANS-PROF : installer d''abord CL-S3 (20261210201100)';
  END IF;
  IF pg_catalog.to_regprocedure('public.classes_attente_enseignant_foyer()') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-SANS-PROF : deja installe';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.gestes_catalogue c WHERE c.nom = 'creer_classe') THEN
    RAISE EXCEPTION 'CL-SANS-PROF : le geste creer_classe manque au catalogue';
  END IF;
END
$preflight$;

-- Outils de retouche par ancre (modele CY-S1 et VT-STOCK) : chaque ancre est trouvee exactement une fois, sinon arret.
CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'CL-SANS-PROF : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

CREATE FUNCTION pg_temp.empreinte(p_f pg_catalog.regprocedure)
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

-- ---------------------------------------------------------------------------
-- 1. public.creer_classe_creneaux_admin : l'enseignant est facultatif
-- ---------------------------------------------------------------------------
DO $creneaux$
DECLARE
  v_f constant pg_catalog.regprocedure :=
    'public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  IF NOT EXISTS (
       SELECT 1 FROM public.profiles p
        WHERE p.id = p_teacher_profile_id AND p.role = 'teacher'$a$,
$b$  -- CL-SANS-PROF (20261210208000) : l'enseignant est facultatif ; donne, il doit exister et avoir un compte valide.
  IF p_teacher_profile_id IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.profiles p
        WHERE p.id = p_teacher_profile_id AND p.role = 'teacher'$b$,
    'creneaux:enseignant connu');
  v_def := pg_temp.remplacer(v_def,
$a$  PERFORM app_private.verifier_affectation_enseignant(v_id, p_teacher_profile_id, false);

  BEGIN
    UPDATE public.groupes
       SET teacher_id = p_teacher_profile_id, etat = 'active'
     WHERE id = v_id;
  EXCEPTION WHEN exclusion_violation THEN
    -- C1 (02/11/2026) : le refus nomme la classe et l'heure (UX-020).
    UPDATE public.groupes SET teacher_id = p_teacher_profile_id WHERE id = v_id;
    PERFORM app_private.verifier_horaire_contre_seances_planifiees(v_id);
    RAISE;
  END;
$a$,
$b$  -- CL-SANS-PROF (20261210208000) : sans enseignant, la classe reste en_attente_enseignant, le meme etat que celle de
  -- creer_classe_depuis_demandes ; aucune seance n'est creee. L'enseignant vient plus tard (changer_enseignant_classe).
  IF p_teacher_profile_id IS NOT NULL THEN
    PERFORM app_private.verifier_affectation_enseignant(v_id, p_teacher_profile_id, false);

    BEGIN
      UPDATE public.groupes
         SET teacher_id = p_teacher_profile_id, etat = 'active'
       WHERE id = v_id;
    EXCEPTION WHEN exclusion_violation THEN
      -- C1 (02/11/2026) : le refus nomme la classe et l'heure (UX-020).
      UPDATE public.groupes SET teacher_id = p_teacher_profile_id WHERE id = v_id;
      PERFORM app_private.verifier_horaire_contre_seances_planifiees(v_id);
      RAISE;
    END;
  END IF;
$b$,
    'creneaux:affectation');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$creneaux$;

-- ---------------------------------------------------------------------------
-- 2. public.creer_classe : 'enseignant' facultatif (main, proposition) ; la reponse dit si la classe attend le sien
-- ---------------------------------------------------------------------------
DO $geste$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.creer_classe(text,jsonb,text,uuid)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$    IF (v_d ->> 'enseignant') IS NULL OR (v_d ->> 'enseignant') !~* v_uuid THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'enseignant'), 'classe', NULL);
    END IF;
    v_ens := (v_d ->> 'enseignant')::uuid;
$a$,
$b$    -- CL-SANS-PROF (20261210208000) : absent, null ou vide, la classe attend son enseignant ; donne, c'est un uuid.
    IF nullif(v_d ->> 'enseignant', '') IS NOT NULL AND (v_d ->> 'enseignant') !~* v_uuid THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'enseignant'), 'classe', NULL);
    END IF;
    v_ens := nullif(v_d ->> 'enseignant', '')::uuid;
$b$,
    'geste:enseignant facultatif');
  v_def := pg_temp.remplacer(v_def,
$a$      PERFORM app_private.verifier_affectation_enseignant_base(v_id, v_ens, false);
$a$,
$b$      IF v_ens IS NOT NULL THEN
        PERFORM app_private.verifier_affectation_enseignant_base(v_id, v_ens, false);
      END IF;
$b$,
    'geste:langue de l''enseignant');
  v_def := pg_temp.remplacer(v_def,
$a$                                         'phase', private.cl_phase(v_id, private.ge_jour()), 'origine', p_origine),
$a$,
$b$                                         'phase', private.cl_phase(v_id, private.ge_jour()), 'origine', p_origine,
                                         'attend_enseignant', coalesce((SELECT g.teacher_id IS NULL FROM public.groupes g
                                                                         WHERE g.id = v_id), false)),
$b$,
    'geste:reponse');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$geste$;

-- ---------------------------------------------------------------------------
-- 3. Le catalogue des gestes : l'enseignant est facultatif
-- ---------------------------------------------------------------------------
UPDATE private.gestes_catalogue
   SET description = 'Creer une classe (a la main, depuis un regroupement, une proposition ou une offre) ; a la main ou '
                     || 'depuis une proposition, l''enseignant est facultatif (la classe attend alors son enseignant)',
       parametres = pg_catalog.jsonb_build_array(
         pg_catalog.jsonb_build_object('nom', 'p_origine', 'sens', 'main, regroupement, proposition ou offre',
                                       'type', 'text', 'requis', true),
         pg_catalog.jsonb_build_object('nom', 'p_donnees',
           'sens', 'main et proposition : type_public, genre, langue, creneaux, enseignant (facultatif : vide, la classe '
                   || 'attend son enseignant), niveau, libelle, capacite, fuseau, eleves (proposition) ; regroupement : '
                   || 'regroupement, libelle ; offre : offre, enseignant, eleves, libelle',
           'type', 'jsonb', 'requis', true),
         pg_catalog.jsonb_build_object('nom', 'p_motif', 'sens', 'pourquoi', 'type', 'text', 'requis', true),
         pg_catalog.jsonb_build_object('nom', 'p_cle', 'sens', 'cle d idempotence', 'type', 'uuid', 'requis', true))
 WHERE nom = 'creer_classe';

-- ---------------------------------------------------------------------------
-- 4. private.notifier_classe : la famille d'une classe sans enseignant est conduite a l'accueil
-- ---------------------------------------------------------------------------
DO $notifier$
DECLARE
  v_f constant pg_catalog.regprocedure :=
    'private.notifier_classe(uuid,text,uuid,timestamp with time zone,uuid[],uuid[],boolean)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$               WHEN p_evenement IN ('eleve_retire', 'classe_supprimee') THEN '/tuteur'
$a$,
$b$               -- CL-SANS-PROF (20261210208000) : une classe sans enseignant n'a pas encore de page pour la famille
               -- (mes_groupes_famille_v) ; son accueil la montre.
               WHEN p_evenement IN ('eleve_retire', 'classe_supprimee') OR v_groupe.teacher_id IS NULL THEN '/tuteur'
$b$,
    'notifier:destination famille');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$notifier$;

-- ---------------------------------------------------------------------------
-- 5. La lecture de la famille : les classes sans enseignant ou ses eleves ont leur place
-- ---------------------------------------------------------------------------
-- Une ligne par eleve et par classe ouverte sans enseignant (au plus une : groupe_membres_actif_uidx). creneaux : chaque
-- creneau de la classe (jour ISO 1 a 7, heure et duree dans le fuseau de la classe) et sa prochaine occurrence, instant
-- UTC au format ISO, que l'ecran affiche dans le fuseau de la famille.
-- Performance (regle 29 du directeur, 03/12) : le role, l'uid et le foyer du jeton sont lus une fois ; les eleves du
-- foyer viennent de profiles_foyer_idx, leur adhesion ouverte de groupe_membres_actif_uidx, la classe de sa cle : aucun
-- parcours de table, quelle que soit la taille de l'ecole (EXPLAIN dans la description de la PR).
CREATE FUNCTION public.classes_attente_enseignant_foyer()
RETURNS TABLE (eleve_id uuid, groupe_id uuid, libelle text, type_public text, timezone_iana text, creneaux jsonb)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_role public.app_role := public.app_role();
  v_uid uuid := auth.uid();
  v_foyer uuid := public.app_household_id();
BEGIN
  IF NOT coalesce(
    public.app_account_valid()
    AND v_role IN ('guardian', 'student'),
    false
  ) THEN
    RAISE EXCEPTION 'lecture reservee a l''eleve et a son tuteur' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH eleves AS (
    SELECT v_uid AS profil WHERE v_role = 'student' AND v_uid IS NOT NULL
    UNION ALL
    SELECT p.id FROM public.profiles p
     WHERE v_role = 'guardian' AND v_foyer IS NOT NULL
       AND p.household_id = v_foyer AND p.deleted_at IS NULL
  )
  SELECT m.student_id, g.id, g.libelle, g.type_public, g.timezone_iana,
         coalesce((
           SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                    'jour', c.weekday, 'heure', c.hour_local, 'duree', c.duree_minutes,
                    'prochaine', (
                      SELECT pg_catalog.to_char(pg_catalog.min(x.t) AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
                        FROM (SELECT ((d::date + pg_catalog.make_interval(hours => c.hour_local::integer))::timestamp
                                       AT TIME ZONE g.timezone_iana) AS t
                                FROM pg_catalog.generate_series(
                                       (pg_catalog.now() AT TIME ZONE g.timezone_iana)::date::timestamp,
                                       (pg_catalog.now() AT TIME ZONE g.timezone_iana)::date::timestamp + interval '7 days',
                                       interval '1 day') AS d
                               WHERE pg_catalog.date_part('isodow', d) = c.weekday) x
                       WHERE x.t > pg_catalog.now()))
                  ORDER BY c.weekday, c.hour_local)
             FROM public.groupe_creneaux c WHERE c.groupe_id = g.id), '[]'::pg_catalog.jsonb)
    FROM eleves e
    JOIN public.groupe_membres m ON m.student_id = e.profil AND m.left_at IS NULL
    JOIN public.groupes g ON g.id = m.groupe_id
   WHERE g.ended_at IS NULL
     AND g.teacher_id IS NULL
   ORDER BY m.joined_at, g.id;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. Proprietaire, droits, commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  -- Les deux gestes de la direction : authenticated seul (le garde est la capacite classes.gerer).
  FOREACH v_f IN ARRAY ARRAY[
    'public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)'::pg_catalog.regprocedure,
    'public.creer_classe(text,jsonb,text,uuid)'::pg_catalog.regprocedure,
    'public.classes_attente_enseignant_foyer()'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;

  -- L'aide privee : aucun role de l'API.
  v_f := 'private.notifier_classe(uuid,text,uuid,timestamp with time zone,uuid[],uuid[],boolean)'::pg_catalog.regprocedure;
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
    END IF;
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.classes_attente_enseignant_foyer() IS
  'CL-SANS-PROF: guard_type=FAMILLE:app_role guardian ou student, compte valide; owner=postgres; search_path=""; STABLE; date=2026-12-03. Les classes sans enseignant ou les eleves du foyer (ou l''eleve lui-meme) ont leur place ; lecture seule.';

-- ---------------------------------------------------------------------------
-- 7. Postflight : attributs, droits, ASCII, chaque retouche et elle seule (md5 du prosrc)
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_ligne record;
  v_src text;
  v_role text;
BEGIN
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)', 'd0b19ed520d5eea00806583fdf8dbcb1',
       '{postgres=X/postgres,authenticated=X/postgres}', 'p_teacher_profile_id IS NOT NULL AND NOT EXISTS'),
      ('public.creer_classe(text,jsonb,text,uuid)', '86ce56f43c641c9d5014cd8495e80b20',
       '{postgres=X/postgres,authenticated=X/postgres}', '''attend_enseignant'''),
      ('private.notifier_classe(uuid,text,uuid,timestamp with time zone,uuid[],uuid[],boolean)', 'e95a724188db846c527de3b730351959',
       '{postgres=X/postgres}', 'OR v_groupe.teacher_id IS NULL THEN ''/tuteur''')
    ) AS x(f, apres, acl, marque)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.f) AND p.prosecdef AND p.provolatile = 'v'
                      AND p.prolang = (SELECT l.oid FROM pg_catalog.pg_language l WHERE l.lanname = 'plpgsql')
                      AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig = ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'CL-SANS-PROF : % n''a plus ses attributs (plpgsql, VOLATILE, DEFINER, postgres, search_path vide)', v_ligne.f;
    END IF;
    IF (SELECT p.proacl::text FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.f))
       IS DISTINCT FROM v_ligne.acl THEN
      RAISE EXCEPTION 'CL-SANS-PROF : droits inattendus sur %', v_ligne.f;
    END IF;
    -- Pas de controle ASCII du corps entier : creer_classe_creneaux_admin porte deja des guillemets francais dans un
    -- commentaire (D1) ; ce fichier n'en ajoute aucun, et le md5 ci-dessous fixe le corps au caractere pres.
    SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.f);
    IF pg_catalog.strpos(v_src, v_ligne.marque) = 0 THEN
      RAISE EXCEPTION 'CL-SANS-PROF : la retouche de % n''a pas pris', v_ligne.f;
    END IF;
    -- Le corps attendu, au caractere pres (calcule sur un Postgres nu apres toutes les migrations).
    IF pg_catalog.md5(v_src) IS DISTINCT FROM v_ligne.apres THEN
      RAISE EXCEPTION 'CL-SANS-PROF : corps de % inattendu apres la retouche (md5 %)', v_ligne.f, pg_catalog.md5(v_src);
    END IF;
  END LOOP;

  IF pg_catalog.strpos(coalesce(pg_catalog.obj_description(
       'public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)'::pg_catalog.regprocedure,
       'pg_proc'), ''),
       'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(
         'public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)'::pg_catalog.regprocedure))) = 0 THEN
    RAISE EXCEPTION 'CL-SANS-PROF : empreinte F86 de creer_classe_creneaux_admin non recalculee';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = 'public.classes_attente_enseignant_foyer()'::pg_catalog.regprocedure
                    AND p.prosecdef AND p.provolatile = 's'
                    AND p.proowner = 'postgres'::pg_catalog.regrole
                    AND p.proconfig = ARRAY['search_path=""']
                    AND p.proacl::text = '{postgres=X/postgres,authenticated=X/postgres}') THEN
    RAISE EXCEPTION 'CL-SANS-PROF : classes_attente_enseignant_foyer mal posee';
  END IF;
  FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
    IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
       AND (pg_catalog.has_function_privilege(v_role, 'public.classes_attente_enseignant_foyer()', 'EXECUTE')
            OR pg_catalog.has_function_privilege(v_role, 'public.creer_classe(text,jsonb,text,uuid)', 'EXECUTE')) THEN
      RAISE EXCEPTION 'CL-SANS-PROF : % peut executer une fonction de ce lot', v_role;
    END IF;
  END LOOP;
  FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
       AND pg_catalog.has_function_privilege(v_role,
             'private.notifier_classe(uuid,text,uuid,timestamp with time zone,uuid[],uuid[],boolean)', 'EXECUTE') THEN
      RAISE EXCEPTION 'CL-SANS-PROF : % peut executer private.notifier_classe', v_role;
    END IF;
  END LOOP;

  IF NOT EXISTS (SELECT 1 FROM private.gestes_catalogue c
                  WHERE c.nom = 'creer_classe' AND c.description LIKE '%l''enseignant est facultatif%') THEN
    RAISE EXCEPTION 'CL-SANS-PROF : catalogue du geste creer_classe non mis a jour';
  END IF;
END
$postflight$;
