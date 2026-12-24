-- La note posée sur public.offres_remplacement() (règle F86) porte l'empreinte d'un corps plus ancien : la fonction a été
-- réécrite le 19/12/2026 (20261221000000) sans que sa note le soit. Seule la note change. Aucune donnée écrite. Rejouable.
DO $note$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.offres_remplacement()'::pg_catalog.regprocedure;
  v_note text := pg_catalog.obj_description(v_f, 'pg_proc');
BEGIN
  IF v_note IS NULL OR v_note !~ 'md5_functiondef=[0-9a-f]{32}' THEN
    RAISE EXCEPTION 'offres_remplacement : note inattendue, rien n''est changé';
  END IF;
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION public.offres_remplacement() IS %L',
    pg_catalog.regexp_replace(v_note, 'md5_functiondef=[0-9a-f]{32}',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f))));
END
$note$;
