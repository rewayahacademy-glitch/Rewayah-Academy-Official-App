-- CAHIER-PAR-ELEVE, étape 1, fichier 4 : ce que l'élève, la famille, le remplaçant et la direction lisent.
--
--   * private.historique_lignes, la ligne d'un cours, lue par l'ancien historique (historique_seances_eleve) ET par le
--     calendrier du mois (historique_du_mois) : elle porte les passages de l'élève (`passages`), ses remarques quand la réponse
--     est « À renforcer » (`remarques`), et, pour un absent ou un présent en partie, la leçon de la classe
--     (`a_rattraper`), calculée à la lecture ;
--   * lecon_du_jour (neuve) : la dernière leçon envoyée d'un élève. L'enfant de 6 à 9 ans la lit avec son compte ; son
--     historique lui reste fermé (charte, partie 10) ;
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
  v_user uuid := auth.uid();
  v_groupe uuid;
BEGIN
  SELECT m.groupe_id INTO v_groupe
    FROM public.groupe_membres m
    JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
   WHERE m.student_id = p_eleve_id AND m.left_at IS NULL
   ORDER BY m.joined_at DESC, m.groupe_id LIMIT 1;
  -- L'élève (à tout âge), sa famille, et ceux qui lisent sa classe : les mêmes que l'historique, l'enfant en plus.
  IF NOT coalesce(v_user IS NOT NULL AND p_eleve_id IS NOT NULL AND public.app_account_valid() AND (
       (public.app_role() = 'student' AND p_eleve_id = v_user)
       OR (public.app_role() = 'guardian' AND p_eleve_id = v_user
           AND EXISTS (SELECT 1 FROM public.student_profiles sp
                        WHERE sp.profile_id = v_user AND sp.titulaire_profile_id = v_user AND sp.deleted_at IS NULL))
       OR (public.app_role() = 'guardian'
           AND EXISTS (SELECT 1 FROM public.profiles p
                        WHERE p.id = p_eleve_id AND p.role = 'student' AND p.deleted_at IS NULL
                          AND p.household_id IS NOT NULL AND p.household_id = public.app_household_id()))
       OR public.app_role() = 'admin'
       OR (v_groupe IS NOT NULL AND private.cahier_c1_peut_lire_classe(v_groupe))), false) THEN
    RAISE EXCEPTION 'lecon refusee' USING errcode = '42501';
  END IF;
  RETURN (
    SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'session_id', s.id,
             'debut', s.started_at,
             'classe', g.libelle,
             'reponse', CASE WHEN e.reponse = 'a_renforcer' THEN 'a_renforcer'
                             WHEN e.reponse IN ('a_suivi', 'acquis') THEN 'a_suivi' END,
             'remarques', CASE WHEN e.reponse = 'a_renforcer' AND pg_catalog.cardinality(e.remarques) > 0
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
