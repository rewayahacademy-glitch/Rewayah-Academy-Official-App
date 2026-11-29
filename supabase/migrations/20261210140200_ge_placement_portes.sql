-- GESTION-ELEVES V1-S-PLACEMENT (29/11/2026), contrat CONTRAT-V1 §3.3 « Fonctions existantes : une seule version reste ».
-- Les quatre portes d'ecriture des classes passent par UNE source de regles (`private.ge_placement_refus`) et par
-- les capacites au lieu du role `admin` :
--   * ajouter_eleve_groupe  : capacite `classes.placer` ; ses controles propres sont remplaces par ge_placement_refus
--                             (elle gagne la photo, la mixite, le type, l'horaire) ;
--   * retirer_eleve_groupe  : capacite `classes.placer` ;
--   * transferer_eleve      : capacite `classes.transferer` ; fratrie, genre, photo, classe cible fermee par D3 ou D4 ;
--                             verrou du foyer avant les classes ;
--   * fusionner_classes     : capacite `classes.gerer` ; fratrie et genre de tous les eleves deplaces ; verrous des
--                             foyers (identifiants croissants) avant les classes.
--
-- Formes de reponse EXISTANTES gardees (les ecrans les lisent) : `fusionner_classes` refuse par
-- {"statut": "refusee", "raison": "autre", "motif": ...} (le contrat ecrit `refuse` ; l'adaptateur Dart installe ne lit que
-- `refusee` pour la fusion et leverait une erreur sur `refuse` : ECART ASSUME, signale a la PR) ; `transferer_eleve`
-- refuse par {"statut": "refuse", "raison": "autre", "motif": ...} comme avant.
-- `ajouter_eleve_groupe` leve toujours une exception ; les trois messages historiques que les ecrans traduisent sont gardes
-- mot pour mot, les autres refus sont « placement refuse : <code> » avec la liste complete en DETAIL.
--
-- FICHIER SANS EFFACEMENT. Retouches par ancrage : chaque ancre est trouvee exactement une fois, sinon la migration
-- s'arrete (aucune retouche partielle : une seule transaction). Sans BEGIN/COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_placement_refus(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.a_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_verrouiller(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_foyer_de(uuid)') IS NULL THEN
    RAISE EXCEPTION 'PL portes preflight : socle ou ge_placement_refus manquant';
  END IF;
  IF pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure)
       LIKE '%ge_placement_refus%' THEN
    RAISE EXCEPTION 'PL portes preflight : deja installee';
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
    RAISE EXCEPTION 'PL portes : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- Remplace, de la premiere ancre a la seconde (comprise), un bloc ; chacune doit etre trouvee une seule fois.
CREATE OR REPLACE FUNCTION pg_temp.remplacer_entre(p_def text, p_debut text, p_fin text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_i integer;
  v_j integer;
BEGIN
  IF (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_debut, ''))) <> pg_catalog.length(p_debut)
     OR (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_fin, ''))) <> pg_catalog.length(p_fin) THEN
    RAISE EXCEPTION 'PL portes : ancres de % absentes ou multiples', p_nom;
  END IF;
  v_i := pg_catalog.strpos(p_def, p_debut);
  v_j := pg_catalog.strpos(p_def, p_fin) + pg_catalog.length(p_fin);
  IF v_j <= v_i THEN
    RAISE EXCEPTION 'PL portes : ancres de % dans le mauvais ordre', p_nom;
  END IF;
  RETURN pg_catalog.substr(p_def, 1, v_i - 1) || p_apres || pg_catalog.substr(p_def, v_j);
END;
$f$;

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
    v_com := pg_catalog.regexp_replace(v_com, 'guard_type=[A-Za-z0-9_:.]+', 'guard_type=' || p_garde);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- 1. ajouter_eleve_groupe
DO $ajouter$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure);
BEGIN
  v_def := pg_temp.remplacer(v_def, E'AS $function$\nbegin\n', E'AS $function$\ndeclare\n  v_raisons text[];\nbegin\n', 1, 'ajouter:declare');
  v_def := pg_temp.remplacer(v_def,
    $a$if not coalesce(public.app_role() = 'admin' and public.app_account_valid(), false) then$a$,
    $b$if not coalesce(private.a_capacite('classes.placer'), false) then$b$, 1, 'ajouter:garde');
  v_def := pg_temp.remplacer_entre(v_def,
    E'  if not exists (\n    select 1 from public.profiles p\n    where p.id = p_student_profile_id',
    E'  perform private.fratrie_verifier(p_groupe_id, p_student_profile_id);',
    $b$  -- V1-S-PLACEMENT : une seule source de regles. Les liens historiques que les ecrans savent traduire sont gardes
  -- (eleve invalide, deja en classe, classe cloturee, deux enfants du meme foyer) ; l'ancien appel direct a
  -- private.fratrie_verifier est desormais fait par private.ge_placement_refus.
  -- Verrous, dans le meme ordre que public.placer_eleve : foyer, puis eleve, puis classe (reentrants dans la
  -- transaction : placer_eleve les a deja pris). Sans eux, deux freres ajoutes en meme temps par cette porte
  -- contournaient la fratrie (chacun ne voyait pas l'autre).
  if p_student_profile_id is not null and p_groupe_id is not null then
    perform private.ge_verrouiller('foyer', coalesce(private.ge_foyer_de(p_student_profile_id), p_student_profile_id));
    perform private.ge_verrouiller('eleve', p_student_profile_id);
    perform private.ge_verrouiller('classe', p_groupe_id);
  end if;
  v_raisons := private.ge_placement_refus(p_student_profile_id, p_groupe_id);
  if coalesce(pg_catalog.cardinality(v_raisons), 0) > 0 then
    -- Pour un adulte, le refus de type ou de genre garde son message historique (D5 : l'adulte n'est jamais dans une
    -- classe d'enfants ni dans une classe du mauvais genre ; les ecrans et leurs tests le lisent ainsi).
    if v_raisons[1] = 'eleve_non_officiel'
       or (v_raisons[1] in ('type_incompatible', 'genre_incompatible')
           and exists (select 1 from public.student_profiles sp
                        where sp.profile_id = p_student_profile_id and sp.student_type = 'autonomous'
                          and sp.deleted_at is null)) then
      raise exception 'cet eleve n''existe pas ou son compte n''est pas valide'
        using detail = pg_catalog.array_to_string(v_raisons, ',');
    elsif v_raisons[1] in ('classe_introuvable', 'classe_fermee') then
      raise exception 'groupe introuvable ou deja cloture'
        using detail = pg_catalog.array_to_string(v_raisons, ',');
    elsif v_raisons[1] = 'deja_en_classe' then
      raise exception 'cet eleve appartient deja a un groupe actif'
        using detail = pg_catalog.array_to_string(v_raisons, ',');
    elsif v_raisons[1] = 'fratrie_meme_classe' then
      raise exception 'deux enfants du meme foyer : jamais dans la meme classe'
        using errcode = 'P0001', detail = pg_catalog.array_to_string(v_raisons, ','),
              hint = 'Choisissez une autre classe pour cet enfant, ou separez les enfants du foyer.';
    else
      raise exception 'placement refuse : %', v_raisons[1]
        using detail = pg_catalog.array_to_string(v_raisons, ',');
    end if;
  end if;
  -- M4 bis : le premier eleve d'une classe vide non reglee en fixe le genre (apres les regles, sous le verrou de la classe).
  perform private.ge_fixer_genre_classe(p_student_profile_id, p_groupe_id);$b$,
    'ajouter:controles');
  EXECUTE v_def;
END
$ajouter$;
COMMENT ON FUNCTION public.ajouter_eleve_groupe(uuid, uuid, text) IS
  'V1-S-PLACEMENT: guard_type=CAPACITE:classes.placer; verrous foyer, eleve, classe ; regles dures par private.ge_placement_refus (photo, genre, mixite, type, fratrie, horaire); date=2026-11-29.';

-- Aucun agent (service_role) par l'ancienne porte : ces deux fonctions ne sont appelees que par des utilisateurs
-- (capacite) ou par les gestes de ce lot (SECURITY DEFINER). Verifie : aucune fonction Edge ne les appelle.
REVOKE EXECUTE ON FUNCTION public.ajouter_eleve_groupe(uuid, uuid, text), public.retirer_eleve_groupe(uuid, uuid, text)
  FROM service_role;

-- 2. retirer_eleve_groupe
DO $retirer$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    $a$if not coalesce(public.app_role() = 'admin' and public.app_account_valid(), false) then$a$,
    $b$if not coalesce(private.a_capacite('classes.placer'), false) then$b$, 1, 'retirer:garde');
  -- Verrous foyer, eleve, classe (meme ordre que placer_eleve et ajouter_eleve_groupe), apres le motif, avant l'ecriture.
  v_def := pg_temp.remplacer(v_def,
    E'  update public.groupe_membres\n  set left_at = now(), left_by = auth.uid(), left_reason = p_motif',
    E'  if p_student_profile_id is not null and p_groupe_id is not null then\n' ||
    E'    perform private.ge_verrouiller(''foyer'', coalesce(private.ge_foyer_de(p_student_profile_id), p_student_profile_id));\n' ||
    E'    perform private.ge_verrouiller(''eleve'', p_student_profile_id);\n' ||
    E'    perform private.ge_verrouiller(''classe'', p_groupe_id);\n' ||
    E'  end if;\n\n' ||
    E'  update public.groupe_membres\n  set left_at = now(), left_by = auth.uid(), left_reason = p_motif',
    1, 'retirer:verrous');
  EXECUTE v_def;
END
$retirer$;
COMMENT ON FUNCTION public.retirer_eleve_groupe(uuid, uuid, text) IS
  'V1-S-PLACEMENT: guard_type=CAPACITE:classes.placer; verrous foyer, eleve, classe ; date=2026-11-29.';

-- 3. transferer_eleve
DO $transferer$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.transferer_eleve(uuid,uuid,uuid,text)'::regprocedure);
BEGIN
  v_def := pg_temp.remplacer(v_def, E'  v_resultat jsonb;\nBEGIN\n', E'  v_resultat jsonb;\n  v_motif_refus text;\nBEGIN\n', 1, 'transferer:declare');
  v_def := pg_temp.remplacer(v_def,
    $a$IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN$a$,
    $b$IF NOT coalesce(private.a_capacite('classes.transferer'), false) THEN$b$, 1, 'transferer:garde');
  -- Ordre des verrous : foyer, eleve, puis les classes (le verrou de famille de classes existant).
  v_def := pg_temp.remplacer(v_def,
    E'  PERFORM pg_catalog.pg_advisory_xact_lock(\n    pg_catalog.hashtextextended(''classe-famille:'' || v_cle_source, 0));',
    E'  PERFORM private.ge_verrouiller(''foyer'', coalesce(private.ge_foyer_de(p_eleve_id), p_eleve_id));\n' ||
    E'  PERFORM private.ge_verrouiller(''eleve'', p_eleve_id);\n' ||
    E'  PERFORM pg_catalog.pg_advisory_xact_lock(\n    pg_catalog.hashtextextended(''classe-famille:'' || v_cle_source, 0));',
    1, 'transferer:verrous');
  -- Place apres R5 : les refus d'avant gardent leur priorite (chevauchement, classe pleine...).
  v_def := pg_temp.remplacer(v_def,
    E'  PERFORM app_private.deplacer_membre_classe(p_eleve_id, p_source_id, p_cible_id,',
    E'  -- V1-S-PLACEMENT : fratrie, genre et photo (le reste est deja controle ici : classe pleine, R5, cible).\n' ||
    E'  SELECT r INTO v_motif_refus FROM pg_catalog.unnest(private.ge_placement_refus(p_eleve_id, p_cible_id)) WITH ORDINALITY AS u(r, n)\n' ||
    E'   WHERE r IN (''fratrie_meme_classe'', ''genre_incompatible'', ''genre_classe_a_regler'', ''genre_eleve_inconnu'', ''mixite_enfants_fermee'', ''photo_manquante'') ORDER BY n LIMIT 1;\n' ||
    E'  IF v_motif_refus IS NOT NULL THEN\n' ||
    E'    RETURN pg_catalog.jsonb_build_object(''statut'', ''refuse'', ''raison'', ''autre'', ''motif'', v_motif_refus);\n' ||
    E'  END IF;\n\n' ||
    E'  PERFORM private.ge_fixer_genre_classe(p_eleve_id, p_cible_id);\n' ||
    E'  PERFORM app_private.deplacer_membre_classe(p_eleve_id, p_source_id, p_cible_id,',
    1, 'transferer:regles');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte('public.transferer_eleve(uuid,uuid,uuid,text)'::regprocedure, 'CAPACITE:classes.transferer');
END
$transferer$;

-- 4. fusionner_classes
DO $fusionner$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.fusionner_classes(uuid,uuid,text)'::regprocedure);
BEGIN
  v_def := pg_temp.remplacer(v_def, E'  v_resultat jsonb;\nBEGIN\n',
    E'  v_resultat jsonb;\n  v_foyer uuid;\n  v_motif_refus text;\n  v_prenoms text[];\nBEGIN\n', 1, 'fusionner:declare');
  v_def := pg_temp.remplacer(v_def,
    $a$IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN$a$,
    $b$IF NOT coalesce(private.a_capacite('classes.gerer'), false) THEN$b$, 1, 'fusionner:garde');
  -- Verrous des foyers concernes (identifiants croissants) AVANT ceux des classes.
  v_def := pg_temp.remplacer(v_def,
    E'  -- R8 : un verrou par cle de famille, puis les deux classes dans l''ordre.',
    E'  FOR v_foyer IN\n' ||
    E'    SELECT DISTINCT p.household_id FROM public.groupe_membres m JOIN public.profiles p ON p.id = m.student_id\n' ||
    E'     WHERE m.groupe_id IN (p_source_id, p_cible_id) AND m.left_at IS NULL AND p.household_id IS NOT NULL\n' ||
    E'     ORDER BY p.household_id\n' ||
    E'  LOOP\n' ||
    E'    PERFORM private.ge_verrouiller(''foyer'', v_foyer);\n' ||
    E'  END LOOP;\n' ||
    E'  -- R8 : un verrou par cle de famille, puis les deux classes dans l''ordre.',
    1, 'fusionner:verrous');
  -- Fratrie et genre : chaque eleve de la source contre la cible ET contre les autres eleves deplaces.
  v_def := pg_temp.remplacer(v_def,
    E'  FOREACH v_eleve IN ARRAY v_membres LOOP',
    E'  -- V1-S-PLACEMENT : au premier conflit, la fusion entiere est refusee, rien n''est deplace.\n' ||
    E'  v_motif_refus := NULL;\n' ||
    E'  FOREACH v_eleve IN ARRAY v_membres LOOP\n' ||
    E'    SELECT r INTO v_motif_refus FROM pg_catalog.unnest(private.ge_placement_refus(v_eleve, p_cible_id)) WITH ORDINALITY AS u(r, n)\n' ||
    E'     WHERE r IN (''fratrie_meme_classe'', ''genre_incompatible'', ''genre_classe_a_regler'', ''genre_eleve_inconnu'', ''mixite_enfants_fermee'') ORDER BY n LIMIT 1;\n' ||
    E'    EXIT WHEN v_motif_refus IS NOT NULL;\n' ||
    E'  END LOOP;\n' ||
    E'  IF v_motif_refus IS NULL THEN\n' ||
    E'    IF EXISTS (SELECT 1 FROM public.profiles a JOIN public.profiles b ON b.household_id = a.household_id AND b.id > a.id\n' ||
    E'                 JOIN public.student_profiles sa ON sa.profile_id = a.id AND sa.deleted_at IS NULL AND sa.student_type = ''minor''\n' ||
    E'                 JOIN public.student_profiles sb ON sb.profile_id = b.id AND sb.deleted_at IS NULL AND sb.student_type = ''minor''\n' ||
    E'                WHERE a.id = ANY (v_membres) AND b.id = ANY (v_membres) AND a.household_id IS NOT NULL) THEN\n' ||
    E'      v_motif_refus := ''fratrie_meme_classe'';\n' ||
    E'    ELSIF NOT coalesce((SELECT (c.value #>> ''{}'')::boolean FROM public.app_config c WHERE c.key = ''classes.mixite_enfants''), false)\n' ||
    E'          AND EXISTS (SELECT 1 FROM public.profiles a JOIN public.profiles b ON b.id > a.id\n' ||
    E'                 JOIN public.student_profiles sa ON sa.profile_id = a.id AND sa.deleted_at IS NULL AND sa.student_type = ''minor''\n' ||
    E'                 JOIN public.student_profiles sb ON sb.profile_id = b.id AND sb.deleted_at IS NULL AND sb.student_type = ''minor''\n' ||
    E'                WHERE a.id = ANY (v_membres) AND b.id = ANY (v_membres)\n' ||
    E'                  AND a.gender IS NOT NULL AND b.gender IS NOT NULL AND a.gender <> b.gender) THEN\n' ||
    E'      v_motif_refus := ''genre_incompatible'';\n' ||
    E'    END IF;\n' ||
    E'  END IF;\n' ||
    E'  -- M4 bis : vers une classe vide non reglee, tous les eleves deplaces doivent avoir le meme genre (connu).\n' ||
    E'  IF v_motif_refus IS NULL\n' ||
    E'     AND EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_cible_id\n' ||
    E'                  AND (g.genre_public IS NULL OR (g.genre_public = ''indetermine'' AND NOT coalesce(g.mixte, false))))\n' ||
    E'     AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.groupe_id = p_cible_id AND m.left_at IS NULL)\n' ||
    E'     AND (SELECT pg_catalog.count(DISTINCT p.gender) FROM public.profiles p WHERE p.id = ANY (v_membres)) > 1 THEN\n' ||
    E'    v_motif_refus := ''genre_incompatible'';\n' ||
    E'  END IF;\n' ||
    E'  IF v_motif_refus IS NOT NULL THEN\n' ||
    E'    SELECT coalesce(pg_catalog.array_agg(p.first_name ORDER BY p.first_name), ''{}'') INTO v_prenoms\n' ||
    E'      FROM public.profiles p WHERE p.id = ANY (v_membres);\n' ||
    E'    RETURN pg_catalog.jsonb_build_object(''statut'', ''refusee'', ''raison'', ''autre'', ''motif'', v_motif_refus,\n' ||
    E'                                         ''prenoms'', pg_catalog.to_jsonb(v_prenoms));\n' ||
    E'  END IF;\n\n' ||
    E'  PERFORM private.ge_fixer_genre_classe(v_membres[1], p_cible_id);\n\n' ||
    E'  FOREACH v_eleve IN ARRAY v_membres LOOP',
    1, 'fusionner:regles');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte('public.fusionner_classes(uuid,uuid,text)'::regprocedure, 'CAPACITE:classes.gerer');
END
$fusionner$;

-- 5. creer_classe_depuis_regroupement (« Creer la classe ») : ses insertions de membres passaient SOUS la porte (fratrie
--    seulement) : un enfant sans photo y entrait, F1 contournee. Chaque membre passe maintenant par
--    private.ge_placement_refus. Seule exception : `eleve_non_officiel` (le regroupement part de demandes d'horaires deja
--    envoyees : sa population n'est pas jugee ici, c'est une autre decision). Au premier refus, la creation entiere est
--    refusee, rien n'est cree (meme comportement que la fratrie). Corps releve en production le 29/11/2026.
DO $regroupement$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.creer_classe_depuis_regroupement(uuid,uuid,text)'::regprocedure);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'    PERFORM private.fratrie_verifier(v_groupe, v_student);\n',
    E'    PERFORM private.fratrie_verifier(v_groupe, v_student);\n' ||
    E'    IF EXISTS (SELECT 1 FROM pg_catalog.unnest(private.ge_placement_refus(v_student, v_groupe)) AS r\n' ||
    E'                WHERE r <> ''eleve_non_officiel'') THEN\n' ||
    E'      RAISE EXCEPTION ''placement refuse : %'', (SELECT r FROM pg_catalog.unnest(private.ge_placement_refus(v_student, v_groupe)) AS r\n' ||
    E'                                                WHERE r <> ''eleve_non_officiel'' LIMIT 1)\n' ||
    E'        USING ERRCODE = ''P0001'';\n' ||
    E'    END IF;\n',
    1, 'regroupement:regles');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte('public.creer_classe_depuis_regroupement(uuid,uuid,text)'::regprocedure,
    coalesce((SELECT substring(pg_catalog.obj_description(p.oid, 'pg_proc') FROM 'guard_type=([A-Za-z0-9_:.]+)')
                FROM pg_catalog.pg_proc p
               WHERE p.oid = 'public.creer_classe_depuis_regroupement(uuid,uuid,text)'::regprocedure), 'ADMIN'));
END
$regroupement$;

DO $postflight$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure,
                             'public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure,
                             'public.transferer_eleve(uuid,uuid,uuid,text)'::regprocedure,
                             'public.fusionner_classes(uuid,uuid,text)'::regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres'
                      AND p.proconfig IS NOT NULL AND 'search_path=""' = ANY (p.proconfig)) THEN
      RAISE EXCEPTION 'PL portes postflight : % : definer, proprietaire ou search_path perdu', v_f;
    END IF;
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'PL portes postflight : % executable par anon', v_f;
    END IF;
    IF v_f IN ('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure,
               'public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure)
       AND pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'PL portes postflight : % executable par service_role', v_f;
    END IF;
    IF pg_catalog.pg_get_functiondef(v_f) LIKE '%app_role() = ''admin''%' THEN
      RAISE EXCEPTION 'PL portes postflight : % garde encore par le role', v_f;
    END IF;
  END LOOP;
END
$postflight$;
