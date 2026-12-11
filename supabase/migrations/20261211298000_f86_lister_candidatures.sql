-- F86-LISTER-CANDIDATURES (pilote, 11/12/2026). La migration 20261130968500_personnes_perf_lectures.sql
-- (PERSONNES-PERF) a recrit public.lister_candidatures(jsonb,text,integer) sans mettre a jour son empreinte F86
-- (md5_functiondef du commentaire). Sept scenarios (be_s1, cand_alertes_bloquees_retard, cand_autres_competences,
-- cand_l1_socle, cand_l2a2_gestes_direction, cand_nom_latin, nouveau_liste) echouent depuis sur une base neuve
-- (constat de SCENARIOS-ROUGES, #889). Ce fichier recalcule seulement cette empreinte : le corps de la fonction,
-- ses droits et le reste du commentaire ne changent pas. Sans mot d'effacement, sans BEGIN ni COMMIT, rejouable.
DO $f86$
DECLARE
  v_f pg_catalog.regprocedure := 'public.lister_candidatures(jsonb,text,integer)'::pg_catalog.regprocedure;
  v_com text := pg_catalog.obj_description(v_f, 'pg_proc');
  v_md5 text := pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f));
BEGIN
  IF v_com IS NULL OR v_com NOT LIKE '%md5_functiondef=%' THEN
    RAISE EXCEPTION 'F86 lister_candidatures : commentaire sans empreinte, rien n''est fait';
  END IF;
  IF v_com LIKE '%md5_functiondef=' || v_md5 || '%' THEN
    RETURN;
  END IF;
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
    pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+', 'md5_functiondef=' || v_md5));
END
$f86$;

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure := 'public.lister_candidatures(jsonb,text,integer)'::pg_catalog.regprocedure;
BEGIN
  IF pg_catalog.obj_description(v_f, 'pg_proc')
       NOT LIKE '%md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f)) || '%' THEN
    RAISE EXCEPTION 'F86 lister_candidatures postflight : empreinte toujours fausse';
  END IF;
END
$postflight$;
