-- CAHIER-PAR-ELEVE, seconde demande : l'élève arrivé tard ou parti tôt (pilote, 25/12/2026 : « l'enseignant doit pouvoir en
-- décider […] un toucher ajoute sa carte s'il l'a écouté […] sans changer sa présence ni la paie »).
--
--   * cahier_lire rend `a_ajouter` : les présents en partie sans carte, chacun avec son étape, son dernier arrêt et la
--     proposition. Rien quand personne n'est « présent » : l'envoi serait refusé, la règle du point ne change pas ;
--   * cahier_envoyer accepte la réponse, les passages et les remarques d'un présent en partie : il entre au point, jamais
--     comme élève tiré. Sans rien pour lui dans l'envoi (une liste vide n'est rien), il reste hors du point. Point déjà
--     envoyé : un élève corrigé depuis en « présent » s'ajoute de la même façon ;
--   * tant que sa carte n'a aucun passage, sa famille lit la leçon de la classe, comme avant ;
--   * sa leçon ne dit où la classe s'est arrêtée, et ce que les absents rattrapent, que si aucun présent n'en a une.
-- Sa présence reste mesurée, « présent en partie » ; la paie se calcule sur la présence, elle ne lit pas ces lignes. Un absent
-- reste refusé.
--
-- Prérequis : 20261226399820. Rejouable. Scénario : scenarios_cahier_par_eleve.sql (12).

ALTER TABLE public.point_seance_eleves
  ADD COLUMN IF NOT EXISTS ajoute text
    CONSTRAINT point_seance_eleves_ajoute_connu CHECK (ajoute IN ('partielle', 'presente'));
COMMENT ON COLUMN public.point_seance_eleves.ajoute IS
  'CAHIER : l''enseignant a ajouté sa carte lui-même : sa présence à ce moment-là (partielle, ou corrigée en presente). NULL : '
  'présent au premier envoi.';

-- Les élèves d'une séance sans carte que l'enseignant peut ajouter : présents en partie, ou présents depuis l'envoi du point.
CREATE OR REPLACE FUNCTION private.cahier_a_ajouter(p_session uuid)
RETURNS TABLE(student_id uuid, prenom text, statut text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT x.profile_id, x.first_name, x.statut
    FROM (SELECT sp.profile_id, p.first_name,
                 (SELECT t.statut FROM private.presence_temps_reel(p_session, sp.profile_id) t) AS statut
            FROM public.session_participants sp
            JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
           WHERE sp.session_id = p_session AND sp.role = 'student' AND sp.deleted_at IS NULL
             AND NOT EXISTS (SELECT 1 FROM public.point_seance_eleves e
                              WHERE e.session_id = p_session AND e.student_id = sp.profile_id)) x
   WHERE x.statut = 'partielle'
      OR (x.statut = 'presente' AND EXISTS (SELECT 1 FROM public.point_seance y WHERE y.session_id = p_session));
$function$;
ALTER FUNCTION private.cahier_a_ajouter(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.cahier_a_ajouter(uuid) FROM PUBLIC, anon, authenticated, service_role;

-- Ce que la classe a fait (20261226399810) : la leçon entière la plus fréquente des présents ; à égalité, la plus loin. Un
-- présent en partie ne compte que si aucun présent n'a de leçon.
CREATE OR REPLACE FUNCTION private.passage_classe(p_session uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT x.passage
    FROM (SELECT private.passage_json(l) AS passage, y.voix,
                 private.passage_place((l).support, (l).edition, (l).fin_ou, (l).fin_rang) AS place
            FROM (SELECT private.passage_lecon(private.passages_gardes(p_session, e.student_id)) AS l,
                         e.ajoute IS DISTINCT FROM 'partielle' AS voix
                    FROM public.point_seance_eleves e WHERE e.session_id = p_session) y
           WHERE (l).support IS NOT NULL) x
   GROUP BY x.passage
   ORDER BY pg_catalog.count(*) FILTER (WHERE x.voix) DESC,
            CASE WHEN pg_catalog.bool_or(x.voix) THEN 0 ELSE pg_catalog.count(*) END DESC,
            pg_catalog.max(x.place) DESC NULLS LAST, x.passage::text
   LIMIT 1;
$function$;

DO $corps$
DECLARE
  v_def text;
  v_com text;
  r record;
BEGIN
  IF pg_catalog.to_regprocedure('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('public.lecon_du_jour(uuid)') IS NULL THEN
    RAISE EXCEPTION 'CAHIER : 20261226399815 ou 399820 absent, rien n''est changé';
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
        FROM private.cahier_a_ajouter(p_session_id) c
       WHERE (v_point ->> 'peut_envoyer')::boolean
         AND pg_catalog.jsonb_array_length(v_point -> 'eleves') > 0), '[]'::jsonb),$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'v_ajoutes jsonb',
     $a$  v_page integer;$a$,
     $n$  v_page integer;
  v_ajoutes jsonb;
  v_sans_voix text[];$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'INTO v_ajoutes',
     $a$  -- Chaque passage est vérifié$a$,
     $n$  -- Une liste vide pour un élève hors du point n'est rien : elle ne lui ouvre pas de carte.
  SELECT coalesce(pg_catalog.jsonb_object_agg(c.student_id::text, c.statut) FILTER (WHERE c.rempli), '{}'::jsonb),
         v_passages - coalesce(pg_catalog.array_agg(c.student_id::text) FILTER (WHERE NOT c.rempli), '{}'),
         v_remarques - coalesce(pg_catalog.array_agg(c.student_id::text) FILTER (WHERE NOT c.rempli), '{}')
    INTO v_ajoutes, v_passages, v_remarques
    FROM (SELECT a.student_id, a.statut,
                 coalesce(v_passages -> a.student_id::text, '[]'::jsonb) <> '[]'::jsonb
                 OR coalesce(v_remarques -> a.student_id::text, '[]'::jsonb) <> '[]'::jsonb
                 OR (pg_catalog.jsonb_typeof(p_reponses) = 'object' AND p_reponses ? a.student_id::text) AS rempli
            FROM private.cahier_a_ajouter(p_session_id) a) c;
  IF EXISTS (SELECT 1 FROM pg_catalog.jsonb_object_keys(v_ajoutes) k
              WHERE coalesce(p_reponses ->> k, 'a_suivi') NOT IN ('a_suivi', 'a_renforcer')) THEN
    RAISE EXCEPTION 'point_seance_reponse_inconnue' USING errcode = '22023';
  END IF;
  -- Les présents en partie, déjà au point ou ajoutés par cet envoi : ils ne disent où la classe s'est arrêtée que si aucun
  -- présent n'a de leçon dans le Coran.
  v_sans_voix := ARRAY(SELECT e.student_id::text FROM public.point_seance_eleves e
                        WHERE e.session_id = p_session_id AND e.ajoute = 'partielle'
                       UNION SELECT x.key FROM pg_catalog.jsonb_each_text(v_ajoutes) x WHERE x.value = 'partielle');
  -- Chaque passage est vérifié$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'x.key = ANY (v_sans_voix)',
     $a$                                                  ORDER BY y.n)) AS page
$a$,
     $n$                                                  ORDER BY y.n)) AS page,
                     NOT x.key = ANY (v_sans_voix) AS voix
$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'k.student_id::text = ANY (v_sans_voix)',
     $a$              SELECT private.passages_page(private.passages_gardes(p_session_id, k.student_id))
$a$,
     $n$              SELECT private.passages_page(private.passages_gardes(p_session_id, k.student_id)),
                     NOT k.student_id::text = ANY (v_sans_voix)
$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'FILTER (WHERE z.voix)',
     $a$       ORDER BY pg_catalog.count(*) DESC, z.page DESC$a$,
     $n$       ORDER BY pg_catalog.count(*) FILTER (WHERE z.voix) DESC,
                CASE WHEN pg_catalog.bool_or(z.voix) THEN 0 ELSE pg_catalog.count(*) END DESC, z.page DESC$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'p_reponses - ARRAY',
     $a$  PERFORM public.point_seance_envoyer(p_session_id, p_reponses, p_note, v_page);$a$,
     $n$  -- L'élève dont l'enseignant a rempli la carte entre au point ; les autres restent hors du point.
  PERFORM public.point_seance_envoyer(p_session_id,
    CASE WHEN v_ajoutes <> '{}'::jsonb AND pg_catalog.jsonb_typeof(p_reponses) = 'object'
         THEN p_reponses - ARRAY(SELECT pg_catalog.jsonb_object_keys(v_ajoutes)) ELSE p_reponses END, p_note, v_page);
  INSERT INTO public.point_seance_eleves (session_id, student_id, reponse, niveau_id, ajoute)
  SELECT p_session_id, x.key::uuid, coalesce(p_reponses ->> x.key, 'a_suivi'),
         (SELECT f.niveau_id FROM public.eleve_etape_en_cours f WHERE f.student_id::text = x.key), x.value
    FROM pg_catalog.jsonb_each_text(v_ajoutes) x;$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'reponses = j.reponses',
     $a$     SET envoi_id = p_envoi, passages = v_passages, remarques = v_remarques$a$,
     $n$     SET envoi_id = p_envoi, passages = v_passages, remarques = v_remarques,
         reponses = j.reponses || coalesce((SELECT pg_catalog.jsonb_object_agg(e.student_id::text, e.reponse)
                                              FROM public.point_seance_eleves e
                                             WHERE e.session_id = p_session_id AND v_ajoutes ? e.student_id::text), '{}'::jsonb)$n$),
    -- Une carte ajoutée sans passage : la leçon de la classe, comme sans carte.
    ('private.historique_lignes(uuid,boolean,timestamptz,timestamptz,integer)', 'e.ajoute IS NOT NULL',
     $a$           'a_rattraper', CASE WHEN pt.session_id IS NOT NULL AND e.reponse IS NULL$a$,
     $n$           'a_rattraper', CASE WHEN pt.session_id IS NOT NULL
                                    AND (e.reponse IS NULL
                                         OR (e.ajoute IS NOT NULL AND private.passages_eleve(s.id, p_eleve_id) = '[]'::jsonb))$n$),
    ('public.lecon_du_jour(uuid)', 'c.a_lui',
     $a$             'a_rattraper', e.student_id IS NULL,
             'passages', CASE WHEN e.student_id IS NOT NULL THEN$a$,
     $n$             'a_rattraper', NOT c.a_lui,
             'passages', CASE WHEN c.a_lui THEN$n$),
    ('public.lecon_du_jour(uuid)', 'AS a_lui',
     $a$      LEFT JOIN public.point_seance_eleves e ON e.session_id = s.id AND e.student_id = p_eleve_id
$a$,
     $n$      LEFT JOIN public.point_seance_eleves e ON e.session_id = s.id AND e.student_id = p_eleve_id
      CROSS JOIN LATERAL (SELECT e.student_id IS NOT NULL
                                 AND (e.ajoute IS NULL
                                      OR private.passages_eleve(s.id, p_eleve_id) <> '[]'::jsonb) AS a_lui) c
$n$),
    ('public.lecon_du_jour(uuid)', 'AND CASE WHEN c.a_lui',
     $a$       AND CASE WHEN e.student_id IS NOT NULL
$a$,
     $n$       AND CASE WHEN c.a_lui
$n$)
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
