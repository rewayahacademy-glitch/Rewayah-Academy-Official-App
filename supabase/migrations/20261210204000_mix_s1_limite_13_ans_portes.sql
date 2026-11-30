-- MIX-S1 (1/2) : la mixite des enfants s'arrete a 13 ans, aux portes (30/11/2026).
-- Source : docs/current/DECISION-MIXITE-ENFANTS-2026-11-30.md (directeur, 30/11/2026 : « pour le mixage on peut monter
-- jusqu'a 13 ans pour les filles et garcons »).
--
-- La regle : une classe d'enfants MIXTE n'accueille que les tranches `enfant_6_9` et `enfant_10_13`. A partir de 14 ans
-- (tranche `ado_14_17`) la regle D1 reste en vigueur : classe d'un genre, la mixite des 14 ans et plus ne s'ouvre pas par
-- ce reglage. Cette limite vaut REGLAGE ALLUME OU NON (`classes.mixite_enfants`, qui reste a `false` : ce lot ne l'allume
-- pas). Les eleves deja inscrits ne sont JAMAIS deplaces : aucune donnee n'est ecrite.
--
-- Ce que ce fichier retouche, par ancrage (chaque ancre doit etre trouvee exactement une fois, sinon la migration s'arrete) :
--   1. deux aides privees : private.mix_tranche_hors_limite(cohorte) et private.mix_ordre_hors_limite(ordre) (UNE seule
--      definition de « au-dela de 13 ans » : la tranche, jamais un second calcul d'age) ;
--   2. private.ge_placement_refus : nouvelle raison `mixite_enfants_tranche` (classe mixte d'enfants + eleve de 14 a 17 ans) ;
--   3. les deux portes qui filtrent la liste des raisons : public.transferer_eleve et public.fusionner_classes ;
--      ajouter_eleve_groupe, ge_pl_placer, creer_classe_depuis_regroupement et la porte de la vitrine lisent la liste entiere ;
--   4. public.regler_genre_classe_admin : rendre mixte une classe d'enfants qui compte un eleve de 14 a 17 ans est refuse
--      (`MixiteTrancheHorsLimite`, code stable `mixite_enfants_tranche` par private.cl_code_refus, donc par regler_classe).
--
-- creer_classe : aucune retouche necessaire. Une classe n'a pas de colonne d'age ; pour `genre = 'mixte'` d'enfants, la classe
-- nait vide (origine `main`) ou ses eleves de la proposition passent par private.ge_pl_placer, donc par la porte (6 a 13 ans
-- seulement). C'est la porte qui « reserve » la classe aux 6 a 13 ans, a chaque entree, jamais un champ a part.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Un eleve dont la tranche (`student_profiles.cohorte`) est NULL n'est PAS refuse : seule une tranche connue au-dela de
--     13 ans refuse. Production au 30/11 : 1 mineur sans tranche sur 15. Le refuser casserait des scenarios existants et un
--     dossier incomplet ; a trancher avec le directeur si on veut « tranche inconnue = refus ».
--   * Rien n'est installe en production ; les corps ont ete verifies en production le 30/11/2026 (chaque ancre une fois).
-- FICHIER SANS EFFACEMENT. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_placement_refus(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.transferer_eleve(uuid,uuid,uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.fusionner_classes(uuid,uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.regler_genre_classe_admin(uuid,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.cl_code_refus(text)') IS NULL
     OR pg_catalog.to_regclass('public.cohortes_age') IS NULL THEN
    RAISE EXCEPTION 'MIX-S1 : une dependance manque (GE placement, CL-S3 ou cohortes_age)';
  END IF;
  IF pg_catalog.to_regprocedure('private.mix_tranche_hors_limite(text)') IS NOT NULL THEN
    RAISE EXCEPTION 'MIX-S1 : deja installe';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM public.cohortes_age z WHERE z.code IN ('enfant_6_9', 'enfant_10_13', 'ado_14_17')) <> 3 THEN
    RAISE EXCEPTION 'MIX-S1 : les tranches enfant_6_9, enfant_10_13 et ado_14_17 doivent exister';
  END IF;
END
$preflight$;

-- 1. Les aides. UNE definition : la tranche. L'ordre (utilise par les moteurs, qui lisent des ordres de tranche) en derive.
CREATE FUNCTION private.mix_tranche_hors_limite(p_cohorte text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  -- Vrai seulement pour une tranche CONNUE hors des deux tranches de 6 a 13 ans (NULL : pas de refus, voir l'en-tete).
  SELECT coalesce(p_cohorte NOT IN ('enfant_6_9', 'enfant_10_13'), false);
$f$;

CREATE FUNCTION private.mix_ordre_hors_limite(p_ordre integer)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT coalesce((SELECT private.mix_tranche_hors_limite(z.code) FROM public.cohortes_age z WHERE z.ordre = p_ordre LIMIT 1), false);
$f$;

REVOKE ALL ON FUNCTION private.mix_tranche_hors_limite(text) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
REVOKE ALL ON FUNCTION private.mix_ordre_hors_limite(integer) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
ALTER FUNCTION private.mix_tranche_hors_limite(text) OWNER TO postgres;
ALTER FUNCTION private.mix_ordre_hors_limite(integer) OWNER TO postgres;
COMMENT ON FUNCTION private.mix_tranche_hors_limite(text) IS
  'MIX-S1: guard_type=PRIVATE_HELPER; vrai si la tranche connue depasse 13 ans (mixite des enfants limitee a 6-13 ans); date=2026-11-30.';
COMMENT ON FUNCTION private.mix_ordre_hors_limite(integer) IS
  'MIX-S1: guard_type=PRIVATE_HELPER; meme regle sur l''ordre de tranche lu par les moteurs; date=2026-11-30.';

-- Outils de retouche par ancrage.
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

-- L'empreinte de la CI (F86) suit la nouvelle definition ; le type de garde ne change pas.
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

-- 2. La porte : private.ge_placement_refus.
DO $refus$
DECLARE
  v_f pg_catalog.regprocedure := 'private.ge_placement_refus(uuid,uuid)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def, E'  v_duree integer;\nBEGIN\n',
    E'  v_duree integer;\n  v_cohorte text;\nBEGIN\n', 'refus:declare');
  v_def := pg_temp.remplacer(v_def, 'SELECT sp.student_type INTO v_type FROM public.student_profiles sp',
    'SELECT sp.student_type, sp.cohorte INTO v_type, v_cohorte FROM public.student_profiles sp', 'refus:cohorte');
  v_def := pg_temp.remplacer(v_def,
    E'    v_r := pg_catalog.array_append(v_r, ''mixite_enfants_fermee'');\n  END IF;\n',
    E'    v_r := pg_catalog.array_append(v_r, ''mixite_enfants_fermee'');\n  END IF;\n\n' ||
    E'  -- MIX-S1 (30/11/2026) : une classe d''enfants mixte n''accepte que les tranches de 6 a 13 ans, reglage allume ou non.\n' ||
    E'  -- Un eleve de 14 a 17 ans n''y entre jamais ; ceux qui y sont deja ne sont pas deplaces.\n' ||
    E'  IF coalesce(v_g.mixte, false) AND v_g.type_public = ''enfant'' AND v_type = ''minor''\n' ||
    E'     AND private.mix_tranche_hors_limite(v_cohorte) THEN\n' ||
    E'    v_r := pg_catalog.array_append(v_r, ''mixite_enfants_tranche'');\n  END IF;\n',
    'refus:tranche');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$refus$;

-- 3. transferer_eleve et fusionner_classes : la liste des raisons qu'elles filtrent gagne la nouvelle.
DO $portes$
DECLARE
  v_f pg_catalog.regprocedure := 'public.transferer_eleve(uuid,uuid,uuid,text)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def, '''mixite_enfants_fermee'', ''photo_manquante'')',
    '''mixite_enfants_fermee'', ''mixite_enfants_tranche'', ''photo_manquante'')', 'transferer:liste');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);

  v_f := 'public.fusionner_classes(uuid,uuid,text)'::pg_catalog.regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def, '''mixite_enfants_fermee'') ORDER BY',
    '''mixite_enfants_fermee'', ''mixite_enfants_tranche'') ORDER BY', 'fusionner:liste');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$portes$;

-- 4. Rendre mixte une classe d'enfants qui compte un eleve de 14 a 17 ans : refuse.
DO $genre$
DECLARE
  v_f pg_catalog.regprocedure := 'public.regler_genre_classe_admin(uuid,text,text)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def, E'  UPDATE public.groupes\n     SET mixte = (p_genre = ''mixte''),',
    E'  -- MIX-S1 (30/11/2026) : la mixite des enfants s''arrete a 13 ans, reglage allume ou non.\n' ||
    E'  IF p_genre = ''mixte'' AND v_g.type_public = ''enfant'' AND EXISTS (\n' ||
    E'       SELECT 1 FROM public.groupe_membres m\n' ||
    E'         JOIN public.student_profiles sp ON sp.profile_id = m.student_id AND sp.deleted_at IS NULL\n' ||
    E'        WHERE m.groupe_id = p_groupe_id AND m.left_at IS NULL AND private.mix_tranche_hors_limite(sp.cohorte)) THEN\n' ||
    E'    RAISE EXCEPTION ''MixiteTrancheHorsLimite'' USING ERRCODE = ''22023'';\n' ||
    E'  END IF;\n' ||
    E'  UPDATE public.groupes\n     SET mixte = (p_genre = ''mixte''),',
    'genre:garde');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);

  -- Le code stable de ce refus, pour regler_classe et creer_classe (leurs reponses portent un code, jamais un message).
  v_f := 'private.cl_code_refus(text)'::pg_catalog.regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def, E'    WHEN p_message = ''GenreInvalide'' THEN ''genre_invalide''',
    E'    WHEN p_message = ''GenreInvalide'' THEN ''genre_invalide''\n' ||
    E'    WHEN p_message = ''MixiteTrancheHorsLimite'' THEN ''mixite_enfants_tranche''',
    'code_refus');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$genre$;

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_placement_refus(uuid,uuid)'::pg_catalog.regprocedure,
    'public.transferer_eleve(uuid,uuid,uuid,text)'::pg_catalog.regprocedure,
    'public.fusionner_classes(uuid,uuid,text)'::pg_catalog.regprocedure,
    'public.regler_genre_classe_admin(uuid,text,text)'::pg_catalog.regprocedure,
    'private.cl_code_refus(text)'::pg_catalog.regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.proconfig @> ARRAY['search_path=""'])
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR (pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f), 'mixite_enfants_tranche') = 0
           AND pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f), 'MixiteTrancheHorsLimite') = 0) THEN
      RAISE EXCEPTION 'MIX-S1 : retouche absente ou droits alteres pour %', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('anon', 'private.mix_tranche_hors_limite(text)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.mix_ordre_hors_limite(integer)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'MIX-S1 : une aide privee est executable par l''API';
  END IF;
END
$postflight$;
