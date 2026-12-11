-- GUIDE-PRIME, langues (11/12/2026). Decision du directeur, 11/12/2026 : le guide de l'enseignant prime.
-- Le guide (partie 3) : « Vous expliquez dans la langue de vos eleves : francais, anglais, arabe, poular,
-- portugais, et d'autres. Une classe d'eleves arabophones recoit un enseignant arabophone. » La decision du
-- 22/10/2026 (« l'arabe n'est pas une langue de cours », D6) est caduque.
--
-- Etat avant ce fichier : `ar` est deja une langue de cours active (`langues_cours`, CANDIDATS-FLUX du
-- 06/11/2026), deja proposee au questionnaire et a la famille. Deux lectures l'ecartaient encore :
--   * `public.entretiens_a_faire` (OF-S1) : la file des entretiens ne rangeait ni un candidat qui explique
--     en arabe, ni une demande d'eleve en arabe ;
--   * `private.of_nombres_profil` (calcul d'OF-S4a deplace par VT-ADMIN, partage par
--     `private.of_nombres_cartes` et la vitrine d'un profil) : la vitrine ne comptait aucun enseignant
--     arabophone.
-- Ce fichier retire ce filtre des deux, par remplacement ancre dans la definition en place (rien d'autre ne
-- change), et s'assure que `ar` reste active.
--
-- Fichier SANS mot d'effacement (B5), sans BEGIN ni COMMIT de premier niveau, rejouable. Le pilote
-- l'installe. Scenarios : supabase/tests/scenarios_of_s1_entretiens.sql (cas F),
-- supabase/tests/scenarios_of_s4a.sql (cas A et E).

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.entretiens_a_faire(integer,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.of_nombres_profil(text,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'GUIDE-PRIME langues : OF-S1 ou VT-ADMIN absente';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.langues_cours WHERE code = 'ar') THEN
    RAISE EXCEPTION 'GUIDE-PRIME langues : la langue ar est absente du referentiel (CANDIDATS-FLUX)';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.gp_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text, p_min integer)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  -- Deja applique (rejeu) : le texte neuf est la ; il peut contenir l'ancre, on ne recommence pas.
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  IF v_n < p_min THEN
    RAISE EXCEPTION 'GUIDE-PRIME : ancre trouvee % fois dans % (au moins % attendue) : %',
      v_n, p_fonction, p_min, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

SELECT pg_temp.gp_remplacer('public.entretiens_a_faire(integer,uuid)'::regprocedure,
  $a$    -- Les langues de cours : actives, sauf l'arabe (D6, decision du 22/10).
    SELECT l.code FROM public.langues_cours l WHERE l.actif AND l.code <> 'ar'$a$,
  $b$    -- Les langues de cours : toutes les actives, l'arabe compris (GUIDE-PRIME, 11/12/2026).
    SELECT l.code FROM public.langues_cours l WHERE l.actif$b$, 1);

SELECT pg_temp.gp_remplacer('private.of_nombres_profil(text,text,jsonb)'::regprocedure,
  $a$    SELECT l.code FROM public.langues_cours l WHERE l.actif AND l.code <> 'ar'$a$,
  $b$    -- GUIDE-PRIME (11/12/2026) : l'arabe est une langue de cours.
    SELECT l.code FROM public.langues_cours l WHERE l.actif$b$, 1);

UPDATE public.langues_cours SET actif = true WHERE code = 'ar' AND NOT actif;

DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.prosrc LIKE '%l.code <> ''ar''%') THEN
    RAISE EXCEPTION 'GUIDE-PRIME langues postflight : l''arabe est encore ecarte';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.langues_cours WHERE code = 'ar' AND actif) THEN
    RAISE EXCEPTION 'GUIDE-PRIME langues postflight : ar inactive';
  END IF;
  IF NOT (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
            FROM pg_catalog.pg_proc p WHERE p.oid = 'public.entretiens_a_faire(integer,uuid)'::pg_catalog.regprocedure)
     OR NOT (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
               FROM pg_catalog.pg_proc p WHERE p.oid = 'private.of_nombres_profil(text,text,jsonb)'::pg_catalog.regprocedure) THEN
    RAISE EXCEPTION 'GUIDE-PRIME langues postflight : SECURITY DEFINER ou search_path perdu';
  END IF;
END;
$postflight$;
