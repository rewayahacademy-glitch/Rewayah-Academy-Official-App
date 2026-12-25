-- CAHIER-PAR-ELEVE, étape 1, fichier 2 : vérifier un passage, lire ceux d'un élève, en proposer un.
--
-- La proposition (elle se dit comme telle ; elle ne devient vraie qu'à l'envoi) :
--   support : celui montré en dernier à cette séance ; sinon le dernier de l'élève ;
--   début : juste après le dernier arrêt de cet élève dans la même famille ; sinon après celui de la classe ; sinon, pour le
--           Coran, le premier verset de la page où la classe s'était arrêtée ; sinon rien ;
--   fin : Coran seulement, le dernier verset de la page montrée, s'il n'est pas avant le début ; sinon rien.
-- Fonctions privées, neuves. Prérequis : 20261226399800. Rejouable. Scénario : scenarios_cahier_par_eleve.sql.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.point_seance_passages') IS NULL
     OR pg_catalog.to_regprocedure('private.point_seance_page_depart(uuid)') IS NULL THEN
    RAISE EXCEPTION 'CAHIER : 20261226399800 ou le point de séance absent';
  END IF;
END;
$preflight$;

-- Un passage reçu de l'application, vérifié : support connu, bornes qui existent, fin jamais avant le début.
CREATE OR REPLACE FUNCTION private.passage_lu(p jsonb)
RETURNS public.point_seance_passages
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v public.point_seance_passages;
BEGIN
  IF pg_catalog.jsonb_typeof(p) = 'object'
     AND p ->> 'support' ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     AND coalesce(p ->> 'edition', '1') ~ '^[0-9]{1,6}$'
     AND p #>> '{debut,rang}' ~ '^[0-9]{1,6}$'
     AND p #>> '{fin,rang}' ~ '^[0-9]{1,6}$' THEN
    v.support := (p ->> 'support')::uuid;
    v.famille := private.passage_famille(v.support);
    v.edition := (p ->> 'edition')::integer;
    v.debut_ou := p #>> '{debut,ou}';
    v.debut_rang := (p #>> '{debut,rang}')::integer;
    v.fin_ou := p #>> '{fin,ou}';
    v.fin_rang := (p #>> '{fin,rang}')::integer;
    v.revision := coalesce(p -> 'revision' = 'true'::jsonb, false);
    IF coalesce(p -> 'revision', 'false'::jsonb) IN ('true'::jsonb, 'false'::jsonb, 'null'::jsonb) AND private.passage_place(v.support, v.edition, v.debut_ou, v.debut_rang)
       <= private.passage_place(v.support, v.edition, v.fin_ou, v.fin_rang) THEN
      RETURN v;
    END IF;
  END IF;
  RAISE EXCEPTION 'cahier_passage_invalide' USING errcode = '22023';
END;
$function$;

-- La page du Coran où finit un passage ; NULL hors du Coran.
CREATE OR REPLACE FUNCTION private.passage_page(p public.point_seance_passages)
RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT v.page_numero FROM public.verset v JOIN public.mushaf m ON m.id = v.mushaf_id
   WHERE p.famille = 'coran' AND m.code = 'madina-hafs-604'
     AND v.sourate_numero = CASE WHEN p.famille = 'coran' THEN p.fin_ou::integer END AND v.numero = p.fin_rang;
$function$;

-- Les passages d'un élève à une séance, dans l'ordre.
CREATE OR REPLACE FUNCTION private.passages_eleve(p_session uuid, p_eleve uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.jsonb_agg(private.passage_json(p) ORDER BY p.rang), '[]'::jsonb)
    FROM public.point_seance_passages p
   WHERE p.session_id = p_session AND p.student_id = p_eleve AND p.actif;
$function$;

-- Le bout d'un passage : tant qu'un autre de [p_tous] (ceux du même élève à la même séance) le prolonge (2:6-2:10 puis
-- 2:11-2:20), c'est ce dernier. Chaque pas avance strictement : la boucle finit toujours.
CREATE OR REPLACE FUNCTION private.passage_bout(p public.point_seance_passages, p_tous public.point_seance_passages[])
RETURNS public.point_seance_passages
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v public.point_seance_passages := p;
  v_suite public.point_seance_passages;
  v_apres jsonb;
BEGIN
  LOOP
    v_apres := private.passage_apres(v.support, v.edition, v.fin_ou, v.fin_rang);
    EXIT WHEN v_apres IS NULL;
    SELECT q.* INTO v_suite
      FROM pg_catalog.unnest(p_tous) q
     WHERE q.famille = v.famille AND q.edition IS NOT DISTINCT FROM v.edition
       AND q.debut_ou IS NOT DISTINCT FROM (v_apres ->> 'ou') AND q.debut_rang = (v_apres ->> 'rang')::integer
       AND private.passage_place(q.support, q.edition, q.fin_ou, q.fin_rang)
           > private.passage_place(v.support, v.edition, v.fin_ou, v.fin_rang)
     ORDER BY q.rang LIMIT 1;
    EXIT WHEN NOT FOUND;
    v := v_suite;
  END LOOP;
  RETURN v;
END;
$function$;

-- La leçon gardée d'un élève à une séance, ses passages dans l'ordre. Jamais une révision.
CREATE OR REPLACE FUNCTION private.passages_gardes(p_session uuid, p_eleve uuid)
RETURNS public.point_seance_passages[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT ARRAY(SELECT q FROM public.point_seance_passages q
                WHERE q.session_id = p_session AND q.student_id = p_eleve AND q.actif AND NOT q.revision
                ORDER BY q.rang);
$function$;

-- La page du Coran où un élève s'est arrêté, d'après les passages de sa leçon, dans l'ordre : le bout du premier qui est dans
-- le Coran. NULL : aucun.
CREATE OR REPLACE FUNCTION private.passages_page(p_tous public.point_seance_passages[])
RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT private.passage_page(private.passage_bout(p_tous[x.n], p_tous))
    FROM pg_catalog.generate_subscripts(p_tous, 1) AS x(n)
   WHERE (p_tous[x.n]).famille = 'coran'
   ORDER BY x.n LIMIT 1;
$function$;

-- La leçon entière d'un élève : son premier passage, jusqu'au bout de ceux qui le prolongent (2:6-2:16 puis 2:17-2:60 : une
-- seule leçon, 2:6-2:60).
CREATE OR REPLACE FUNCTION private.passage_lecon(p_tous public.point_seance_passages[])
RETURNS public.point_seance_passages
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v public.point_seance_passages := p_tous[1];
  v_bout public.point_seance_passages;
BEGIN
  IF v.support IS NULL THEN
    RETURN NULL;
  END IF;
  v_bout := private.passage_bout(v, p_tous);
  v.fin_ou := v_bout.fin_ou;
  v.fin_rang := v_bout.fin_rang;
  RETURN v;
END;
$function$;

-- Ce que la classe a fait, et que l'absent rattrape seul : la leçon entière la plus fréquente des présents ; à égalité, celle
-- qui va le plus loin. Calculé à la lecture, jamais écrit pour un absent comme s'il l'avait suivie.
CREATE OR REPLACE FUNCTION private.passage_classe(p_session uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT x.passage
    FROM (SELECT private.passage_json(l) AS passage,
                 private.passage_place((l).support, (l).edition, (l).fin_ou, (l).fin_rang) AS place
            FROM (SELECT private.passage_lecon(private.passages_gardes(p_session, k.student_id)) AS l
                    FROM (SELECT DISTINCT p.student_id FROM public.point_seance_passages p
                           WHERE p.session_id = p_session AND p.actif) k) y
           WHERE (l).support IS NOT NULL) x
   GROUP BY x.passage
   ORDER BY pg_catalog.count(*) DESC, pg_catalog.max(x.place) DESC NULLS LAST, x.passage::text
   LIMIT 1;
$function$;

-- Le dernier arrêt d'un élève avant une séance : dans une famille, ou tous supports confondus (p_famille nul).
CREATE OR REPLACE FUNCTION private.passage_dernier(p_eleve uuid, p_avant timestamptz, p_famille text DEFAULT NULL)
RETURNS public.point_seance_passages
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT private.passage_bout(p, private.passages_gardes(p.session_id, p.student_id))
    FROM public.point_seance_passages p
    JOIN public.sessions s ON s.id = p.session_id AND s.deleted_at IS NULL
   WHERE p.student_id = p_eleve AND p.actif AND NOT p.revision AND s.started_at < p_avant
     AND (p_famille IS NULL OR p.famille = p_famille)
   ORDER BY s.started_at DESC, p.rang
   LIMIT 1;
$function$;

-- La proposition pour un élève présent ; NULL quand on ne sait rien.
CREATE OR REPLACE FUNCTION private.passage_propose(p_session uuid, p_eleve uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  c_coran constant uuid := 'c0a4a000-0000-4000-8000-0000000c0a4a';
  s public.sessions%ROWTYPE;
  v_support uuid;
  v_famille text;
  v_page smallint := private.point_seance_page_salle(p_session);
  d public.point_seance_passages;
  v_debut jsonb;
  v_fin jsonb;
  v_edition integer;
BEGIN
  SELECT * INTO s FROM public.sessions x WHERE x.id = p_session;
  SELECT x.support INTO v_support
    FROM (SELECT c_coran AS support, c.presentee_le
            FROM public.classe_position_reprise c
           WHERE c.groupe_id = s.groupe_id AND c.session_id = p_session
          UNION ALL
          SELECT r.id, c.presentee_le
            FROM public.classe_position_support c
            JOIN public.library_resource r ON r.id::text = c.support
           WHERE c.groupe_id = s.groupe_id AND c.session_id = p_session) x
   ORDER BY x.presentee_le DESC LIMIT 1;
  IF v_support IS NULL THEN
    d := private.passage_dernier(p_eleve, s.started_at);
    v_support := d.support;
  END IF;
  v_famille := private.passage_famille(v_support);
  IF v_famille IS NULL THEN
    RETURN NULL;
  END IF;

  d := private.passage_dernier(p_eleve, s.started_at, v_famille);
  IF d.session_id IS NULL THEN
    -- La classe : le passage principal le plus récent de la même famille.
    SELECT p.* INTO d
      FROM public.point_seance_passages p
      JOIN public.sessions a ON a.id = p.session_id AND a.deleted_at IS NULL
     WHERE a.groupe_id = s.groupe_id AND a.started_at < s.started_at AND p.famille = v_famille
       AND p.rang = (SELECT pg_catalog.min(q.rang) FROM public.point_seance_passages q
                      WHERE q.session_id = p.session_id AND q.student_id = p.student_id AND q.actif AND NOT q.revision)
     ORDER BY a.started_at DESC,
              private.passage_place(p.support, p.edition, p.fin_ou, p.fin_rang) DESC NULLS LAST
     LIMIT 1;
    IF FOUND THEN
      d := private.passage_bout(d, private.passages_gardes(d.session_id, d.student_id));
    END IF;
  END IF;
  IF d.session_id IS NOT NULL THEN
    v_debut := private.passage_apres(d.support, d.edition, d.fin_ou, d.fin_rang);
    v_edition := d.edition;
  ELSIF v_famille = 'coran' THEN
    SELECT pg_catalog.jsonb_build_object('ou', v.sourate_numero::text, 'rang', v.numero) INTO v_debut
      FROM public.verset v JOIN public.mushaf m ON m.id = v.mushaf_id
     WHERE m.code = 'madina-hafs-604' AND v.page_numero = private.point_seance_page_depart(p_session)
     ORDER BY v.sourate_numero, v.numero LIMIT 1;
  END IF;

  IF v_debut IS NOT NULL AND v_famille = 'coran' AND v_page IS NOT NULL THEN
    SELECT pg_catalog.jsonb_build_object('ou', v.sourate_numero::text, 'rang', v.numero) INTO v_fin
      FROM public.verset v JOIN public.mushaf m ON m.id = v.mushaf_id
     WHERE m.code = 'madina-hafs-604' AND v.page_numero = v_page
     ORDER BY v.sourate_numero DESC, v.numero DESC LIMIT 1;
    IF private.passage_place(v_support, NULL, v_fin ->> 'ou', (v_fin ->> 'rang')::integer)
       < private.passage_place(v_support, NULL, v_debut ->> 'ou', (v_debut ->> 'rang')::integer) THEN
      v_fin := NULL;
    END IF;
  END IF;
  RETURN pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
    'support', v_support, 'famille', v_famille, 'edition', v_edition, 'debut', v_debut, 'fin', v_fin));
END;
$function$;

DO $droits$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.passage_lu(jsonb)', 'private.passage_page(public.point_seance_passages)',
    'private.passage_bout(public.point_seance_passages,public.point_seance_passages[])',
    'private.passages_gardes(uuid,uuid)', 'private.passage_lecon(public.point_seance_passages[])', 'private.passages_page(public.point_seance_passages[])',
    'private.passages_eleve(uuid,uuid)', 'private.passage_classe(uuid)',
    'private.passage_dernier(uuid,timestamptz,text)', 'private.passage_propose(uuid,uuid)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
END;
$droits$;
