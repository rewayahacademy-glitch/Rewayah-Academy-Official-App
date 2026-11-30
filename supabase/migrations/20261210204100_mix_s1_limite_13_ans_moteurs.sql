-- MIX-S1 (2/2) : les moteurs disent la meme chose que la porte (30/11/2026).
-- Suite de 20261210204000_mix_s1_limite_13_ans_portes.sql (la regle, la raison `mixite_enfants_tranche`, les aides).
--
-- Parite moteur / porte (CONTRAT MOTEURS §8.4) :
--   1. private.moteur_classer (coeur de classes_conseillees, de la porte de la famille et de la vitrine) : nouveau blocage
--      `MIXITE_ENFANTS_TRANCHE` quand la classe est mixte, d'enfants, et que la tranche de l'eleve depasse 13 ans ; meme
--      condition que la raison de private.ge_placement_refus, reglage allume ou non (le blocage `MIXITE_ENFANTS_FERMEE`
--      existant ne change pas). L'age se lit dans la tranche deja lue par le moteur (`cohorte_ordre`), aucun second calcul ;
--   2. private.cl_etat : un signal `mixte_enfants_tranche` (le dix-septieme) pour une classe d'enfants mixte qui compte deja un
--      eleve de 14 a 17 ans (inscrit avant la regle : jamais deplace, mais visible par la direction). `mixte_enfants_ferme`
--      ne change pas : il dit toujours « reglage eteint », comme la raison `mixite_enfants_fermee` de la porte ;
--   3. public.profils_semblables : « semblable a placer dans une classe mixte » (option `mixte`) exige que les deux tranches
--      soient de 6 a 13 ans pour les enfants.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE : comme la porte, une tranche NULL n'est pas refusee. Rien n'est installe en
-- production ; chaque ancre a ete comptee dans les corps de production le 30/11/2026 (une fois chacune).
-- FICHIER SANS EFFACEMENT. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.mix_tranche_hors_limite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.mix_ordre_hors_limite(integer)') IS NULL THEN
    RAISE EXCEPTION 'MIX-S1 : installer d''abord 20261210204000_mix_s1_limite_13_ans_portes.sql';
  END IF;
  IF pg_catalog.to_regprocedure('private.moteur_classer(uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.cl_etat(date,uuid[])') IS NULL
     OR pg_catalog.to_regprocedure('public.profils_semblables(uuid,uuid,text,text,jsonb,text,integer)') IS NULL THEN
    RAISE EXCEPTION 'MIX-S1 : un moteur manque';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure),
                       'MIXITE_ENFANTS_TRANCHE') > 0 THEN
    RAISE EXCEPTION 'MIX-S1 : moteurs deja retouches';
  END IF;
END
$preflight$;

CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, ''))) / pg_catalog.length(p_avant);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'MIX-S1 : ancre % trouvee % fois (une attendue)', p_nom, v_n;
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

DO $moteurs$
DECLARE
  v_f pg_catalog.regprocedure := 'private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  -- 1. moteur_classer
  v_def := pg_temp.remplacer(v_def,
    E'    IF v_c.mixte AND v_c.type_public = ''enfant'' AND NOT v_mixite THEN\n      v_bloc := v_bloc || pg_catalog.jsonb_build_object(''code'', ''MIXITE_ENFANTS_FERMEE'', ''valeurs'', ''{}''::jsonb);\n    END IF;\n',
    E'    IF v_c.mixte AND v_c.type_public = ''enfant'' AND NOT v_mixite THEN\n      v_bloc := v_bloc || pg_catalog.jsonb_build_object(''code'', ''MIXITE_ENFANTS_FERMEE'', ''valeurs'', ''{}''::jsonb);\n    END IF;\n' ||
    E'    -- MIX-S1 (30/11/2026) : meme condition que la raison `mixite_enfants_tranche` de la porte, reglage allume ou non.\n' ||
    E'    IF v_c.mixte AND v_c.type_public = ''enfant'' AND v_s.type_public = ''enfant''\n' ||
    E'       AND private.mix_ordre_hors_limite(v_s.cohorte_ordre) THEN\n' ||
    E'      v_bloc := v_bloc || pg_catalog.jsonb_build_object(''code'', ''MIXITE_ENFANTS_TRANCHE'',\n' ||
    E'        ''valeurs'', pg_catalog.jsonb_build_object(''tranche_sujet'', v_s.cohorte));\n' ||
    E'    END IF;\n',
    'classer:tranche');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);

  -- 2. cl_etat : le dix-septieme signal.
  v_f := 'private.cl_etat(date,uuid[])'::pg_catalog.regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def, ') v(o, code, actif)',
    E',\n' ||
    E'                          (17, ''mixte_enfants_tranche'', b.mixte AND b.type_public = ''enfant''\n' ||
    E'                                                           AND EXISTS (SELECT 1 FROM public.groupe_membres gm2\n' ||
    E'                                                                         JOIN public.student_profiles sp2 ON sp2.profile_id = gm2.student_id AND sp2.deleted_at IS NULL\n' ||
    E'                                                                        WHERE gm2.groupe_id = b.id AND gm2.left_at IS NULL\n' ||
    E'                                                                          AND private.mix_tranche_hors_limite(sp2.cohorte)))\n' ||
    E'                        ) v(o, code, actif)',
    'cl_etat:signal');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);

  -- 3. profils_semblables
  v_f := 'public.profils_semblables(uuid,uuid,text,text,jsonb,text,integer)'::pg_catalog.regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def, 'AND (v_seed.type_public = ''adulte'' OR v_mixite))',
    'AND (v_seed.type_public = ''adulte'' OR (v_mixite AND NOT private.mix_ordre_hors_limite(v_seed.cohorte_ordre)' ||
    ' AND NOT private.mix_ordre_hors_limite(v_b.cohorte_ordre))))',
    'semblables:mixte');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$moteurs$;

DO $postflight$
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure), 'MIXITE_ENFANTS_TRANCHE') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.cl_etat(date,uuid[])'::pg_catalog.regprocedure), 'mixte_enfants_tranche') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.profils_semblables(uuid,uuid,text,text,jsonb,text,integer)'::pg_catalog.regprocedure), 'mix_ordre_hors_limite') = 0 THEN
    RAISE EXCEPTION 'MIX-S1 : retouche des moteurs absente';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'private.cl_etat(date,uuid[])'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'MIX-S1 : droits alteres';
  END IF;
END
$postflight$;
