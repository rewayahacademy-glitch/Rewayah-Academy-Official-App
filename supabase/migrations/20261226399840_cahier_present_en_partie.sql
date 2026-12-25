-- CAHIER-PAR-ELEVE, seconde demande : l'élève arrivé tard ou parti tôt (pilote, 25/12/2026 : « l'enseignant doit pouvoir en
-- décider […] un toucher ajoute sa carte s'il l'a écouté […] sans changer sa présence ni la paie »).
--
--   * cahier_lire rend `a_ajouter` : les présents en partie sans carte, chacun avec son étape, son dernier arrêt et la
--     proposition ;
--   * cahier_envoyer accepte la réponse, les passages et les remarques d'un présent en partie : il entre au point, jamais
--     comme élève tiré. Sans rien pour lui dans l'envoi, il reste hors du point et reçoit la leçon de la classe, comme avant.
-- Sa présence reste mesurée, « présent en partie » ; la paie se calcule sur la présence, elle ne lit pas ces lignes. Un absent
-- reste refusé.
--
-- Prérequis : 20261226399815. Rejouable. Scénario : scenarios_cahier_par_eleve.sql (12).

-- Les présents en partie d'une séance qui n'ont pas encore de carte.
CREATE OR REPLACE FUNCTION private.cahier_en_partie(p_session uuid)
RETURNS TABLE(student_id uuid, prenom text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT sp.profile_id, p.first_name
    FROM public.session_participants sp
    JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
   WHERE sp.session_id = p_session AND sp.role = 'student' AND sp.deleted_at IS NULL
     AND (SELECT t.statut FROM private.presence_temps_reel(p_session, sp.profile_id) t) = 'partielle'
     AND NOT EXISTS (SELECT 1 FROM public.point_seance_eleves e
                      WHERE e.session_id = p_session AND e.student_id = sp.profile_id);
$function$;
ALTER FUNCTION private.cahier_en_partie(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.cahier_en_partie(uuid) FROM PUBLIC, anon, authenticated, service_role;

DO $corps$
DECLARE
  v_def text;
  r record;
BEGIN
  IF pg_catalog.to_regprocedure('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('public.cahier_lire(uuid)') IS NULL THEN
    RAISE EXCEPTION 'CAHIER : 20261226399815 absent, rien n''est changé';
  END IF;
  FOR r IN SELECT x.nom::regprocedure AS f, x.fait, x.ancre, x.neuf FROM (VALUES
    ('public.cahier_lire(uuid)', '''a_ajouter''',
     $a$    'passage_classe', private.passage_classe(p_session_id),$a$,
     $n$    'passage_classe', private.passage_classe(p_session_id),
    'a_ajouter', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'student_id', c.student_id, 'prenom', c.prenom,
               'etape', (SELECT n.nom_humain FROM public.eleve_etape_en_cours f
                           JOIN public.programme_niveaux n ON n.id = f.niveau_id WHERE f.student_id = c.student_id),
               'dernier', (SELECT private.passage_json(d) FROM private.passage_dernier(c.student_id, v_debut) d
                            WHERE d.session_id IS NOT NULL),
               'propose', private.passage_propose(p_session_id, c.student_id))
             ORDER BY c.prenom, c.student_id)
        FROM private.cahier_en_partie(p_session_id) c
       WHERE (v_point ->> 'peut_envoyer')::boolean), '[]'::jsonb),$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'v_en_partie uuid[]',
     $a$  v_page integer;$a$,
     $n$  v_page integer;
  v_en_partie uuid[];$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'v_en_partie::text[]',
     $a$  PERFORM public.point_seance_envoyer(p_session_id, p_reponses, p_note, v_page);$a$,
     $n$  -- Un présent en partie dont l'enseignant a rempli la carte entre au point ; les autres restent hors du point.
  SELECT coalesce(pg_catalog.array_agg(c.student_id), '{}') INTO v_en_partie
    FROM private.cahier_en_partie(p_session_id) c
   WHERE v_passages ? c.student_id::text OR v_remarques ? c.student_id::text
      OR (pg_catalog.jsonb_typeof(p_reponses) = 'object' AND p_reponses ? c.student_id::text);
  IF EXISTS (SELECT 1 FROM pg_catalog.unnest(v_en_partie) k
              WHERE coalesce(p_reponses ->> k::text, 'a_suivi') NOT IN ('a_suivi', 'a_renforcer')) THEN
    RAISE EXCEPTION 'point_seance_reponse_inconnue' USING errcode = '22023';
  END IF;
  PERFORM public.point_seance_envoyer(p_session_id,
    CASE WHEN pg_catalog.cardinality(v_en_partie) > 0 AND pg_catalog.jsonb_typeof(p_reponses) = 'object'
         THEN p_reponses - v_en_partie::text[] ELSE p_reponses END, p_note, v_page);
  INSERT INTO public.point_seance_eleves (session_id, student_id, reponse, niveau_id)
  SELECT p_session_id, k, coalesce(p_reponses ->> k::text, 'a_suivi'),
         (SELECT f.niveau_id FROM public.eleve_etape_en_cours f WHERE f.student_id = k)
    FROM pg_catalog.unnest(v_en_partie) k;$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'reponses = j.reponses',
     $a$     SET envoi_id = p_envoi, passages = v_passages, remarques = v_remarques$a$,
     $n$     SET envoi_id = p_envoi, passages = v_passages, remarques = v_remarques,
         reponses = j.reponses || coalesce((SELECT pg_catalog.jsonb_object_agg(e.student_id::text, e.reponse)
                                              FROM public.point_seance_eleves e
                                             WHERE e.session_id = p_session_id AND e.student_id = ANY (v_en_partie)), '{}'::jsonb)$n$)
  ) AS x(nom, fait, ancre, neuf)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(r.f);
    CONTINUE WHEN pg_catalog.strpos(v_def, r.fait) > 0;
    IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, r.ancre, '')) <> pg_catalog.length(r.ancre) THEN
      RAISE EXCEPTION 'CAHIER : ancre absente ou répétée dans %', r.f;
    END IF;
    EXECUTE pg_catalog.replace(v_def, r.ancre, r.neuf);
  END LOOP;
END;
$corps$;
