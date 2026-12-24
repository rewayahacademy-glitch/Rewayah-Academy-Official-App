-- L'espagnol dans la liste des langues du formulaire des candidats enseignants (pilote, 24/12/2026).
--   * private.questionnaire_langues : « es » s'ajoute aux langues hors des langues de cours, juste avant « autre ».
-- La version du questionnaire ne change pas : une version publiée est immuable, et en publier une nouvelle rendrait
-- « périmé » chaque dossier déjà envoyé (private.candidature_questionnaire_envoye). Même choix que 20261130920000 (juz).
-- L'espagnol n'est pas une langue de cours (public.langues_cours inchangée) ; s'il le devient, il n'y figure qu'une fois.
-- Aucune donnée écrite. Rejouable.
DO $langues$
DECLARE
  v_f constant pg_catalog.regprocedure := 'private.questionnaire_langues(jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre constant text := $a$             coalesce(p_definition -> 'languesHorsReferentiel', '[]'::jsonb)) WITH ORDINALITY AS h(code, rang)
     WHERE NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = h.code)
$a$;
BEGIN
  IF pg_catalog.strpos(v_def, $a$'es'$a$) > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> '4933f414f4cbe140ba6631e998c872ed' THEN
    RAISE EXCEPTION 'questionnaire_langues a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) <> 2 THEN
    RAISE EXCEPTION 'questionnaire_langues : ancre inattendue';
  END IF;
  v_def := pg_catalog.replace(v_def, v_ancre, $a$             coalesce(p_definition -> 'languesHorsReferentiel', '[]'::jsonb)) WITH ORDINALITY AS h(code, rang)
     WHERE NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = h.code)
    UNION ALL
    -- L'espagnol (24/12/2026), au rang de « autre » : le tri par code le place juste avant.
    SELECT pg_catalog.jsonb_build_object('code', 'es', 'referentiel', false), 1, a.rang, 'aa_es'
      FROM pg_catalog.jsonb_array_elements_text(
             coalesce(p_definition -> 'languesHorsReferentiel', '[]'::jsonb)) WITH ORDINALITY AS a(code, rang)
     WHERE a.code = 'autre'
       AND NOT (p_definition -> 'languesHorsReferentiel') ? 'es'
       AND NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = 'es')
$a$);
  EXECUTE v_def;
END
$langues$;
