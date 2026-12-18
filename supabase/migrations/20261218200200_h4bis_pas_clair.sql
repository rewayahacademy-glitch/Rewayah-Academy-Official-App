-- H4-BIS « Candidats : la verite, courte » (18/12/2026) : un « Pas clair » du guide se lit par la direction.
-- Chaine des consequences : docs/current/HARMONISATION-2026-12-17/H4-BIS-CANDIDATS.md, §4.
--
-- Avant ce fichier : la direction ne lisait qu'un total de « Pas clair » par partie ; elle ne savait ni qui, ni
-- depuis quand, ni ce qui n'etait pas clair. Le fil prive s'ouvrait apres un « Pas clair », mais la phrase y
-- arrivait comme un commentaire quelconque.
--
-- Trois choses :
--   1. `private.guide_commentaires.pas_clair` (booleen, faux par defaut) : vrai pour la ligne qu'un lecteur ecrit
--      juste apres son « Pas clair ». Colonne ajoutee, aucune ligne existante modifiee ;
--   2. `public.preciser_pas_clair(p_partie, p_phrase)` (lecteur du guide) : une ligne facultative, 1 a 280
--      caracteres, sauts de ligne remplaces par une espace ; refusee si le lecteur n'a pas pose « Pas clair » sur
--      cette partie. Elle entre dans son fil prive (la direction peut y repondre) et rend le commentaire cree ;
--   3. remplacement ANCRE dans `public.commentaires_guide_direction()` : chaque partie porte
--      `pas_clair_lecteurs`, qui a pose « Pas clair », depuis quand (`guide_avis.maj_le`) et sa phrase : la
--      derniere ligne marquee `pas_clair` ecrite depuis cet avis, sinon le premier commentaire qu'il a ecrit
--      depuis (avant ce fichier, le fil s'ouvrait avec la question apres un « Pas clair ») ; nulle sinon.
--      Le plus recent d'abord. Lire n'ecrit rien.
--
-- Empreinte relue en production le 18/12/2026 (lecture seule), identique sur une base rejouee :
--   md5(prosrc) public.commentaires_guide_direction = 195f00b1d758016981dfee8a3ca63cb9
--
-- Aucun mot d'effacement. Sans BEGIN ni COMMIT de premier niveau. Rejouable.
-- Must-pass : supabase/tests/scenarios_h4bis_verite.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('private.guide_commentaires') IS NULL
     OR pg_catalog.to_regclass('private.guide_avis') IS NULL
     OR pg_catalog.to_regprocedure('private.guide_avis_acces()') IS NULL
     OR pg_catalog.to_regprocedure('private.guide_commentaire_lecteur(private.guide_commentaires)') IS NULL THEN
    RAISE EXCEPTION 'H4-BIS : GUIDE-AVIS ou GUIDE-COMMENTAIRES absents';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.commentaires_guide_direction()'::pg_catalog.regprocedure),
                       'H4-BIS (18/12/2026)') > 0 THEN
    RAISE NOTICE 'H4-BIS : lecture de la direction deja retouchee';
    RETURN;
  END IF;
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.commentaires_guide_direction()'::pg_catalog.regprocedure;
  IF v_md5 IS DISTINCT FROM '195f00b1d758016981dfee8a3ca63cb9' THEN
    RAISE EXCEPTION 'H4-BIS : commentaires_guide_direction a change (md5 %), migration a revoir', v_md5;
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
-- 1. La marque de la ligne « ce qui n'est pas clair »
-- ---------------------------------------------------------------------------
ALTER TABLE private.guide_commentaires ADD COLUMN IF NOT EXISTS pas_clair boolean NOT NULL DEFAULT false;
COMMENT ON COLUMN private.guide_commentaires.pas_clair IS
  'H4-BIS (18/12/2026) : vrai pour la ligne qu''un lecteur ecrit apres son « Pas clair » (public.preciser_pas_clair) ; '
  'lue par public.commentaires_guide_direction (pas_clair_lecteurs).';

-- ---------------------------------------------------------------------------
-- 2. Le geste du lecteur
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.preciser_pas_clair(p_partie text, p_phrase text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_phrase text := pg_catalog.btrim(pg_catalog.regexp_replace(coalesce(p_phrase, ''), '[[:space:]]+', ' ', 'g'));
  v_ligne private.guide_commentaires;
BEGIN
  IF NOT private.guide_avis_acces() THEN
    RAISE EXCEPTION 'H4-BIS : reserve aux lecteurs du guide' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.lettre_candidats_parties t WHERE t.langue = 'fr' AND t.code = p_partie) THEN
    RAISE EXCEPTION 'H4-BIS : partie inconnue' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.guide_avis a
                  WHERE a.profil_id = auth.uid() AND a.partie = p_partie AND a.avis = 'pas_clair') THEN
    RAISE EXCEPTION 'H4-BIS : aucun « Pas clair » de ce lecteur sur cette partie' USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.length(v_phrase) NOT BETWEEN 1 AND 280 THEN
    RAISE EXCEPTION 'H4-BIS : une ligne de 1 a 280 caracteres' USING ERRCODE = '22023';
  END IF;
  INSERT INTO private.guide_commentaires (lecteur_id, partie, corps, auteur, auteur_id, pas_clair)
  VALUES (auth.uid(), p_partie, v_phrase, 'lecteur', auth.uid(), true)
  RETURNING * INTO v_ligne;
  RETURN private.guide_commentaire_lecteur(v_ligne) || pg_catalog.jsonb_build_object('pas_clair', true);
END;
$function$;
REVOKE ALL ON FUNCTION public.preciser_pas_clair(text,text) FROM PUBLIC, anon, service_role, agent_ro;
GRANT EXECUTE ON FUNCTION public.preciser_pas_clair(text,text) TO authenticated;

DO $f86_geste$
DECLARE
  v_f CONSTANT pg_catalog.regprocedure := 'public.preciser_pas_clair(text,text)'::pg_catalog.regprocedure;
BEGIN
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
    'F86 candidate allowlist: signature=public.preciser_pas_clair(text,text); md5_functiondef='
    || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f))
    || '; owner=postgres; search_path=""; date=2026-12-18. H4-BIS. Lecteur du guide (private.guide_avis_acces) '
       'qui a pose « Pas clair » sur la partie ; une ligne de 1 a 280 caracteres dans son fil prive. '
       'Must-pass: supabase/tests/scenarios_h4bis_verite.sql.');
END
$f86_geste$;

-- ---------------------------------------------------------------------------
-- 3. Ce que lit la direction
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.commentaires_guide_direction()'::pg_catalog.regprocedure,
  $a$                 'pas_clair', (SELECT count(*) FROM private.guide_avis a WHERE a.partie = t.code AND a.avis = 'pas_clair'),$a$,
  $b$                 'pas_clair', (SELECT count(*) FROM private.guide_avis a WHERE a.partie = t.code AND a.avis = 'pas_clair'),
                 -- H4-BIS (18/12/2026) : qui, depuis quand, et sa ligne.
                 'pas_clair_lecteurs', coalesce((
                   SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                            'lecteur_id', a.profil_id,
                            'lecteur', coalesce(nullif(pg_catalog.btrim(
                              coalesce(pl.first_name, '') || ' ' || coalesce(pl.last_name, '')), ''), '?'),
                            'depuis', a.maj_le,
                            'phrase', (SELECT c.corps FROM private.guide_commentaires c
                                        WHERE c.lecteur_id = a.profil_id AND c.partie = a.partie
                                          AND c.auteur = 'lecteur' AND c.cree_le >= a.maj_le
                                        ORDER BY c.pas_clair DESC,
                                                 CASE WHEN c.pas_clair THEN c.cree_le END DESC,
                                                 c.cree_le, c.id
                                        LIMIT 1))
                          ORDER BY a.maj_le DESC, a.profil_id)
                     FROM private.guide_avis a
                     LEFT JOIN public.profiles pl ON pl.id = a.profil_id
                    WHERE a.partie = t.code AND a.avis = 'pas_clair'), '[]'::jsonb),$b$, 1);

DO $f86$
DECLARE
  v_f CONSTANT pg_catalog.regprocedure := 'public.commentaires_guide_direction()'::pg_catalog.regprocedure;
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
      || ' H4-BIS (18/12/2026) : chaque partie porte pas_clair_lecteurs (qui, depuis quand, sa ligne).'
         ' Must-pass aussi : supabase/tests/scenarios_h4bis_verite.sql.';
  END IF;
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f, v_apres);
END
$f86$;

-- ---------------------------------------------------------------------------
-- 4. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_geste CONSTANT pg_catalog.regprocedure := 'public.preciser_pas_clair(text,text)'::pg_catalog.regprocedure;
  v_lire CONSTANT pg_catalog.regprocedure := 'public.commentaires_guide_direction()'::pg_catalog.regprocedure;
BEGIN
  IF pg_catalog.has_function_privilege('anon', v_geste, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', v_geste, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', v_lire, 'EXECUTE') THEN
    RAISE EXCEPTION 'H4-BIS : droits inattendus sur preciser_pas_clair ou commentaires_guide_direction';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_lire), '''pas_clair_lecteurs''') = 0 THEN
    RAISE EXCEPTION 'H4-BIS : la direction ne lit pas les lecteurs « Pas clair »';
  END IF;
  IF NOT (SELECT pg_catalog.obj_description(v_lire, 'pg_proc')
          LIKE '%md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_lire)) || '%') THEN
    RAISE EXCEPTION 'H4-BIS : la fiche F86 de la lecture n''est pas a l''empreinte reelle';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'private.guide_commentaires'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'H4-BIS : RLS inactive sur private.guide_commentaires';
  END IF;
END
$postflight$;
