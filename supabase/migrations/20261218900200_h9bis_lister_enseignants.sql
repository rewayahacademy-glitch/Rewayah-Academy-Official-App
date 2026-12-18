-- H9-BIS (harmonisation du 17/12/2026). Troisieme migration du lot : public.lister_enseignants (la liste des
-- enseignants de la direction).
--
-- MESURE (production, lecture seule, pg_stat_statements, 18/12/2026) : 336 appels, 711 ms en moyenne, 10 739 blocs par
-- appel. Le corps installe en production est celui du depot (md5 de prosrc ee0aaf217e0b0d76c03b388b5802acb4).
-- Cause : la phase de chaque candidature (private.lp_phase : le profil, les classes, les absences, les prerequis) est
-- calculee DEUX fois, une fois pour la liste (CTE base), une fois pour les compteurs (une deuxieme lecture de toutes les
-- candidatures de la portee), avec aussi « nouveau » (private.be_nouvelle) dans la seconde. Local, a 3 000 dossiers
-- d'enseignants : 19 965 blocs, dont 11 984 pour la liste et 5 338 pour les compteurs.
--
-- CE QUI CHANGE : la phase et « nouveau » sont calcules une fois par candidature, dans base ; les compteurs lisent base
-- (meme portee : type enseignant, genre du lecteur ou exception du super-administrateur ; memes expressions, donc
-- memes nombres). Meme jsonb, octet pour octet, pour tout lecteur et tout filtre. Preuve :
-- supabase/tests/scenarios_h9bis_enseignants.sql (ancien corps recopie, comparaison pour une direction
-- super-administrateur, une direction de chaque genre, un compte sans droit, et vingt filtres et tris).
-- Inchange : la garde, la validation du filtre, le journal d'acces (public.log_sensitive_access), la volatilite
-- (VOLATILE : le journal est ecrit), les droits.
--
-- MOTS D'EFFACEMENT : DROP 0, DELETE 0, TRUNCATE 0. Aucune donnee ecrite (hors le commentaire F86 de la fonction, dont
-- l'empreinte suit le nouveau corps, comme le fait H9). Sans BEGIN ni COMMIT de premier niveau. Rejouable.

DO $preflight$
DECLARE
  v_md5 text;
  v_src text;
BEGIN
  SELECT pg_catalog.md5(p.prosrc), p.prosrc INTO v_md5, v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure('public.lister_enseignants(jsonb,text,integer)');
  IF v_md5 IS NULL THEN
    RAISE EXCEPTION 'H9-BIS : public.lister_enseignants absente';
  END IF;
  IF v_md5 IS DISTINCT FROM 'ee0aaf217e0b0d76c03b388b5802acb4' AND pg_catalog.strpos(v_src, 'H9-BIS') = 0 THEN
    RAISE EXCEPTION 'H9-BIS : corps inattendu de lister_enseignants (md5 %) : la fonction a change depuis le depot', v_md5;
  END IF;
  IF pg_catalog.to_regprocedure('private.lp_phase(public.candidatures)') IS NULL
     OR pg_catalog.to_regprocedure('private.be_nouvelle(public.candidatures)') IS NULL THEN
    RAISE EXCEPTION 'H9-BIS : une fonction lue par lister_enseignants est absente';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION public.lister_enseignants(p_filtre jsonb DEFAULT '{}'::jsonb, p_tri text DEFAULT 'activite'::text, p_page integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_filtre jsonb := coalesce(p_filtre, '{}'::jsonb);
  v_lecteur uuid;
  v_genre public.gender;
  v_super boolean;
  v_fautives text;
  v_phase text;
  v_etat text;
  v_issue text;
  v_pays text;
  v_recherche text;
  v_recherche_nom text;
  v_en_pause boolean;
  v_avec_classe boolean;
  v_partis boolean;
  v_sous_filtre jsonb;
  v_offset bigint;
  v_total integer;
  v_lignes jsonb;
  v_phases jsonb;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'enseignants reserves a la direction active' USING ERRCODE = '42501';
  END IF;
  SELECT l.profile_id, l.genre, l.super_admin INTO v_lecteur, v_genre, v_super
  FROM private.cand_lecteur() l;
  IF v_lecteur IS NULL OR NOT (v_super OR v_genre IS NOT NULL) THEN
    RAISE EXCEPTION 'genre du lecteur inconnu : aucun enseignant lisible tant qu''il n''est pas renseigne'
      USING ERRCODE = '42501';
  END IF;

  IF pg_catalog.jsonb_typeof(v_filtre) IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'filtre d''enseignants invalide : objet attendu' USING ERRCODE = '22023';
  END IF;
  SELECT pg_catalog.string_agg(k.cle, ', ' ORDER BY k.cle) INTO v_fautives
  FROM pg_catalog.jsonb_object_keys(v_filtre) AS k(cle)
  WHERE k.cle <> ALL (ARRAY['phase', 'etat', 'issue', 'paysResidence', 'recherche', 'genre', 'enPause',
                            'avecClasse', 'partis', 'responsable', 'nouveau', 'pieceEnAttente']);
  IF v_fautives IS NOT NULL THEN
    RAISE EXCEPTION 'filtre d''enseignants inconnu : %', v_fautives USING ERRCODE = '22023';
  END IF;
  SELECT pg_catalog.string_agg(e.key, ', ' ORDER BY e.key) INTO v_fautives
  FROM pg_catalog.jsonb_each(v_filtre) e
  WHERE pg_catalog.jsonb_typeof(e.value) <> 'null'
    AND pg_catalog.jsonb_typeof(e.value)
        <> CASE WHEN e.key IN ('enPause', 'avecClasse', 'partis', 'nouveau', 'pieceEnAttente')
                THEN 'boolean' ELSE 'string' END;
  IF v_fautives IS NOT NULL THEN
    RAISE EXCEPTION 'filtre d''enseignants mal type : %', v_fautives USING ERRCODE = '22023';
  END IF;
  PERFORM private.be_filtre_valider(v_filtre);
  v_phase := v_filtre ->> 'phase';
  v_etat := v_filtre ->> 'etat';
  v_issue := v_filtre ->> 'issue';
  v_pays := v_filtre ->> 'paysResidence';
  v_en_pause := (v_filtre ->> 'enPause')::boolean;
  v_avec_classe := (v_filtre ->> 'avecClasse')::boolean;
  v_partis := coalesce((v_filtre ->> 'partis')::boolean, false);
  v_recherche := nullif(pg_catalog.btrim(v_filtre ->> 'recherche'), '');
  IF (v_phase IS NOT NULL AND v_phase NOT IN
        ('candidat', 'accueil', 'disponible', 'en_poste', 'absent', 'pause', 'suspendu', 'parti'))
     OR (v_etat IS NOT NULL AND v_etat NOT IN ('a_completer', 'en_examen', 'paiement_non_disponible',
        'entretien_a_planifier', 'entretien_planifie', 'decision_en_attente'))
     OR (v_issue IS NOT NULL AND v_issue NOT IN ('en_cours', 'refusee', 'retiree'))
     OR (v_pays IS NOT NULL AND v_pays !~ '^[A-Z]{2}$')
     OR (v_filtre ->> 'genre' IS NOT NULL AND v_filtre ->> 'genre' NOT IN ('male', 'female'))
     OR pg_catalog.length(v_recherche) > 200 THEN
    RAISE EXCEPTION 'valeur de filtre d''enseignants invalide' USING ERRCODE = '22023';
  END IF;
  IF p_tri IS NULL OR p_tri NOT IN ('activite', 'recente', 'nom') THEN
    RAISE EXCEPTION 'tri d''enseignants invalide : activite, recente ou nom' USING ERRCODE = '22023';
  END IF;
  IF p_page IS NULL OR p_page < 1 THEN
    RAISE EXCEPTION 'page d''enseignants invalide : 1 ou plus' USING ERRCODE = '22023';
  END IF;
  v_offset := (p_page::bigint - 1) * 50;
  v_recherche_nom := nullif(private.cand_normaliser(v_recherche), '');
  -- Les filtres que be_predicat sait deja lire.
  SELECT coalesce(pg_catalog.jsonb_object_agg(e.key, e.value), '{}'::jsonb) INTO v_sous_filtre
    FROM pg_catalog.jsonb_each(v_filtre) e
   WHERE e.key IN ('responsable', 'nouveau', 'pieceEnAttente') AND pg_catalog.jsonb_typeof(e.value) <> 'null';

  -- H9-BIS : la phase (private.lp_phase, la plus chere des lectures) et « nouveau » sont calcules UNE fois par
  -- candidature, dans base ; les compteurs lisent base au lieu de relire toutes les candidatures (memes nombres :
  -- meme portee, memes expressions).
  WITH base AS MATERIALIZED (
    SELECT c AS ligne, private.lp_phase(c) ->> 'phase' AS phase,
           EXISTS (SELECT 1 FROM public.groupes g
                    WHERE g.teacher_id = c.profile_id AND g.ended_at IS NULL) AS a_classe,
           (c.issue = 'en_cours' AND private.be_nouvelle(c)) AS nouveau
      FROM public.candidatures c
     WHERE c.type_code = 'enseignant'
       AND (v_super OR c.genre = v_genre)
  ), filtrees AS MATERIALIZED (
    SELECT b.ligne,
           pg_catalog.row_number() OVER (ORDER BY
             CASE WHEN p_tri = 'activite' THEN (b.ligne).derniere_activite END DESC,
             CASE WHEN p_tri = 'recente' THEN (b.ligne).recue_le END DESC,
             CASE WHEN p_tri = 'nom' THEN coalesce((b.ligne).nom_latin, (b.ligne).nom_complet) END ASC,
             (b.ligne).id ASC) AS rang
      FROM base b
     WHERE (v_phase IS NULL AND (v_partis OR b.phase <> 'parti') OR b.phase = v_phase)
       AND (v_etat IS NULL OR (b.ligne).etat = v_etat)
       AND (v_issue IS NULL OR (b.ligne).issue = v_issue)
       AND (v_pays IS NULL OR (b.ligne).pays_residence = v_pays)
       AND (v_filtre ->> 'genre' IS NULL OR (b.ligne).genre::text = v_filtre ->> 'genre')
       AND (v_en_pause IS NULL OR (b.ligne).en_pause = v_en_pause)
       AND (v_avec_classe IS NULL OR b.a_classe = v_avec_classe)
       AND (v_sous_filtre = '{}'::jsonb OR private.be_predicat(b.ligne, v_sous_filtre, v_lecteur))
       AND (v_recherche IS NULL
            OR (b.ligne).reference = pg_catalog.upper(v_recherche)
            OR EXISTS (SELECT 1 FROM public.candidature_contacts k
                        WHERE k.candidature_id = (b.ligne).id
                          AND k.courriel = pg_catalog.lower(v_recherche))
            OR (v_recherche_nom IS NOT NULL
                AND (pg_catalog.strpos(private.cand_normaliser((b.ligne).nom_complet), v_recherche_nom) > 0
                     OR pg_catalog.strpos(private.cand_normaliser((b.ligne).nom_latin), v_recherche_nom) > 0)))
  )
  SELECT pg_catalog.count(*)::integer,
         coalesce(pg_catalog.jsonb_agg(
                    private.lp_ligne_json(f.ligne, coalesce((f.ligne).genre = v_genre, false)) ORDER BY f.rang)
                    FILTER (WHERE f.rang > v_offset AND f.rang <= v_offset + 50),
                  '[]'::jsonb),
         -- Les compteurs : toute la portee, sans les autres filtres.
         (SELECT pg_catalog.jsonb_build_object(
                   'candidat', pg_catalog.count(*) FILTER (WHERE x.phase = 'candidat'),
                   'accueil', pg_catalog.count(*) FILTER (WHERE x.phase = 'accueil'),
                   'disponible', pg_catalog.count(*) FILTER (WHERE x.phase = 'disponible'),
                   'en_poste', pg_catalog.count(*) FILTER (WHERE x.phase = 'en_poste'),
                   'absent', pg_catalog.count(*) FILTER (WHERE x.phase = 'absent'),
                   'pause', pg_catalog.count(*) FILTER (WHERE x.phase = 'pause'),
                   'suspendu', pg_catalog.count(*) FILTER (WHERE x.phase = 'suspendu'),
                   'parti', pg_catalog.count(*) FILTER (WHERE x.phase = 'parti'),
                   'nouveaux', pg_catalog.count(*) FILTER (WHERE x.nouveau),
                   'sansDossier', (SELECT pg_catalog.count(*)::integer FROM public.profiles p
                                    WHERE p.role = 'teacher'::public.app_role AND p.deleted_at IS NULL
                                      AND NOT EXISTS (SELECT 1 FROM public.candidatures c WHERE c.profile_id = p.id)
                                      AND (v_super OR p.gender = v_genre)))
            FROM base x)
    INTO v_total, v_lignes, v_phases
  FROM filtrees f;

  PERFORM public.log_sensitive_access('enseignants_liste', 'candidatures', NULL,
    pg_catalog.jsonb_build_object(
      'reader_gender', v_genre,
      'exception_active', v_super,
      'total', v_total,
      'page', p_page,
      'recherche', v_recherche IS NOT NULL));

  RETURN pg_catalog.jsonb_build_object(
    'lignes', v_lignes,
    'total', v_total,
    'page', p_page,
    'taillePage', 50,
    'compteursPhases', v_phases);
END;
$function$

;

DO $postflight$
DECLARE
  p pg_catalog.pg_proc%ROWTYPE;
  v_com text;
  v_md5_def text;
BEGIN
  SELECT * INTO p FROM pg_catalog.pg_proc x
   WHERE x.oid = pg_catalog.to_regprocedure('public.lister_enseignants(jsonb,text,integer)');
  IF p.oid IS NULL OR pg_catalog.strpos(p.prosrc, 'H9-BIS') = 0 THEN
    RAISE EXCEPTION 'H9-BIS : nouveau corps absent : lister_enseignants';
  END IF;
  IF p.proowner IS DISTINCT FROM 'postgres'::regrole
     OR p.prosecdef IS DISTINCT FROM true
     OR p.provolatile IS DISTINCT FROM 'v'
     OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[]
     OR p.proacl::text IS DISTINCT FROM '{postgres=X/postgres,authenticated=X/postgres}'
     OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'H9-BIS : attributs ou droits modifies : lister_enseignants (%, %, %, %)', p.prosecdef,
      p.provolatile, p.proconfig, p.proacl;
  END IF;
  v_com := pg_catalog.obj_description(p.oid, 'pg_proc');
  v_md5_def := pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid));
  IF v_com IS NOT NULL AND pg_catalog.strpos(v_com, 'md5_functiondef=') > 0
     AND pg_catalog.strpos(v_com, 'md5_functiondef=' || v_md5_def) = 0 THEN
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION public.lister_enseignants(jsonb,text,integer) IS %L',
      pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9a-f]{32}', 'md5_functiondef=' || v_md5_def));
  END IF;
END
$postflight$;
