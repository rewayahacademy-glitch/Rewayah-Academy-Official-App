-- CAHIER-PAR-ELEVE, étape 1, fichier 4 : ce que l'élève, la famille, le remplaçant et la direction lisent.
--
--   * private.historique_lignes, la ligne d'un cours, lue par l'ancien historique (historique_seances_eleve) ET par le
--     calendrier du mois (historique_du_mois) : elle porte les passages de l'élève (`passages`), ses remarques quand la réponse
--     est « À renforcer » (`remarques`), et, pour un absent ou un présent en partie, la leçon de la classe
--     (`a_rattraper`), calculée à la lecture ;
--   * lecon_du_jour (neuve) : la dernière leçon envoyée d'un élève. L'enfant de 6 à 9 ans la lit avec son compte, sans la
--     réponse ni les remarques ; son historique lui reste fermé (charte, partie 10) ;
--   * seance_eleves_a_savoir : le dernier arrêt de chaque élève (`arret`), pour l'enseignant et le remplaçant.
--
-- Les corps en place sont repris par ancre ; un corps inattendu arrête le fichier. Aucune rubrique existante ne change.
-- Prérequis : 20261226398920 (historique du mois) et 20261226399815. Rejouable. Scénario : scenarios_cahier_par_eleve.sql.

DO $corps$
DECLARE
  v_def text;
  v_com text;
  r record;
BEGIN
  IF pg_catalog.to_regprocedure('private.historique_lignes(uuid,boolean,timestamptz,timestamptz,integer)') IS NULL
     OR pg_catalog.to_regprocedure('private.passage_dernier(uuid,timestamptz,text)') IS NULL THEN
    RAISE EXCEPTION 'CAHIER : 20261226398920 (historique du mois) ou 20261226399815 absent, rien n''est changé';
  END IF;
  FOR r IN SELECT x.nom::regprocedure AS f, x.fait, x.ancre, x.neuf FROM (VALUES
    ('private.historique_lignes(uuid,boolean,timestamptz,timestamptz,integer)', 'private.passages_eleve',
     $a$           'page_arret', pt.page_arret,$a$,
     $n$           'page_arret', pt.page_arret,
           'passages', CASE WHEN e.reponse IS NOT NULL
                            THEN nullif(private.passages_eleve(s.id, p_eleve_id), '[]'::jsonb) END,
           'remarques', CASE WHEN e.reponse = 'a_renforcer' AND pg_catalog.cardinality(e.remarques) > 0
                             THEN pg_catalog.to_jsonb(e.remarques) END,
           'a_rattraper', CASE WHEN pt.session_id IS NOT NULL AND e.reponse IS NULL
                               THEN private.passage_classe(s.id) END,$n$),
    ('public.seance_eleves_a_savoir(uuid)', 'private.passage_dernier',
     $a$pg_catalog.jsonb_build_object('eleve_id', x.id, 'prenom', x.prenom, 'fait', x.fait)$a$,
     $n$pg_catalog.jsonb_build_object('eleve_id', x.id, 'prenom', x.prenom, 'fait', x.fait,
                                                              'arret', (SELECT private.passage_json(d)
                                                                          FROM private.passage_dernier(x.id, s.started_at) d
                                                                         WHERE d.session_id IS NOT NULL))$n$)
  ) AS x(nom, fait, ancre, neuf)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(r.f);
    CONTINUE WHEN pg_catalog.strpos(v_def, r.fait) > 0;
    IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, r.ancre, '')) <> pg_catalog.length(r.ancre) THEN
      RAISE EXCEPTION 'CAHIER : ancre absente ou répétée dans %', r.f;
    END IF;
    EXECUTE pg_catalog.replace(v_def, r.ancre, r.neuf);
    v_com := pg_catalog.obj_description(r.f, 'pg_proc');
    IF v_com LIKE '%md5_functiondef=%' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', r.f, pg_catalog.regexp_replace(v_com,
        'md5_functiondef=[0-9A-Za-z_]+',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(r.f))));
    END IF;
  END LOOP;
END;
$corps$;

CREATE OR REPLACE FUNCTION public.lecon_du_jour(p_eleve_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  -- La même règle que l'historique, avec l'enfant en plus : il lit sa leçon.
  v_lecteur text := private.historique_lecteur(p_eleve_id);
BEGIN
  IF v_lecteur IS NULL THEN
    RAISE EXCEPTION 'lecon refusee' USING errcode = '42501';
  END IF;
  RETURN (
    SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'session_id', s.id,
             'debut', s.started_at,
             'classe', g.libelle,
             -- L'enfant de 6 à 9 ans ne lit ni sa réponse ni ses remarques : son tuteur les lit (charte, partie 10).
             'reponse', CASE WHEN v_lecteur = 'enfant' THEN NULL
                             WHEN e.reponse = 'a_renforcer' THEN 'a_renforcer'
                             WHEN e.reponse IN ('a_suivi', 'acquis') THEN 'a_suivi' END,
             'remarques', CASE WHEN v_lecteur <> 'enfant' AND e.reponse = 'a_renforcer' AND pg_catalog.cardinality(e.remarques) > 0
                               THEN pg_catalog.to_jsonb(e.remarques) END,
             'a_rattraper', e.student_id IS NULL,
             'passages', CASE WHEN e.student_id IS NOT NULL THEN private.passages_eleve(s.id, p_eleve_id)
                              ELSE pg_catalog.jsonb_build_array(private.passage_classe(s.id)) END))
      FROM public.session_participants sp
      JOIN public.sessions s ON s.id = sp.session_id AND s.deleted_at IS NULL
      JOIN public.groupes g ON g.id = s.groupe_id
      JOIN public.point_seance pt ON pt.session_id = s.id
      LEFT JOIN public.point_seance_eleves e ON e.session_id = s.id AND e.student_id = p_eleve_id
     WHERE sp.profile_id = p_eleve_id AND sp.role = 'student' AND sp.deleted_at IS NULL
       AND CASE WHEN e.student_id IS NOT NULL
                THEN EXISTS (SELECT 1 FROM public.point_seance_passages p
                              WHERE p.session_id = s.id AND p.student_id = p_eleve_id AND p.actif)
                ELSE private.passage_classe(s.id) IS NOT NULL END
     ORDER BY s.started_at DESC LIMIT 1);
END;
$function$;
COMMENT ON FUNCTION public.lecon_du_jour(uuid) IS
  'CAHIER : la dernière leçon envoyée d''un élève : ses passages, ou celle de la classe s''il était absent ou présent en '
  'partie (a_rattraper). NULL : aucune. Élève à tout âge, famille, enseignant de la classe, direction. Jamais la note libre.';

ALTER FUNCTION public.lecon_du_jour(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.lecon_du_jour(uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.lecon_du_jour(uuid) TO authenticated;
