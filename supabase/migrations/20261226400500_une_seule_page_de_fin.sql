-- UNE SEULE PAGE DE FIN DE SÉANCE (directeur, 26/12/2026 : « sur le cahier de fin de séance, rien n'a changé sur l'application »).
--
-- Une séance où aucun élève n'est resté assez longtemps ouvrait encore l'ancien cahier. La nouvelle page la clôt : ce que
-- l'ancien envoi déclenchait passe par elle, et l'ancienne page disparaît de l'application.
--   1. Le point s'envoie sans aucun présent, et pour une séance « élève absent » ou « panne » : la même ligne de
--      public.point_seance, qui couvre déjà la paie (private.point_seance_couvre) et sort la séance d'« À terminer ».
--      Une séance déjà close par un ancien cahier reste close : l'envoi est refusé, et la page rend ce cahier à lire.
--   2. public.point_presence_corriger : « il était bien là », avec un motif ; même table et même trace que le déclencheur
--      private.cahier_appliquer_exceptions, qui reste pour les cahiers gardés hors ligne. Seul l'enseignant qui a tenu la
--      séance le peut. Une paie déjà écrite (l'absent au mois payé, compté pour moitié) ne bouge pas après ce geste, comme avant.
--   3. public.valider_sourate et public.dire_pret_bilan : ce que l'ancien cahier écrivait de l'élève, depuis la page de la classe.
-- Inchangé : private.point_seance_attendu (une séance sans présent ne fait jamais attendre le versement du mois), toute la
-- règle de paie, l'ancien envoi (lesson_reports et ses déclencheurs). Rien ne part vers une famille.
-- Rejouable. Scénario : supabase/tests/scenarios_une_seule_page_de_fin.sql.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.cahier_a_ajouter(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.seances_a_terminer(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.retirer_sourate_validee(uuid,integer,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.observations_classe(uuid)') IS NULL THEN
    RAISE EXCEPTION 'une seule page : une migration d''avant manque, rien n''est changé';
  END IF;
END;
$preflight$;

-- 1. Quelles séances ont une page de fin ------------------------------------------------------------------------------------
-- Une séance tenue (private.point_seance_tenue), ou finie sur « élève absent » ou « panne » : la paie attend aussi leur cahier.
-- point_seance_tenue ne change pas : private.point_seance_attendu la lit.
CREATE OR REPLACE FUNCTION private.point_seance_ouvrable(p_session uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT private.point_seance_tenue(p_session) OR coalesce((
    SELECT s.groupe_id IS NOT NULL AND s.status IN ('student_absent', 'tech_failure') AND s.ended_at <= pg_catalog.now()
      FROM public.sessions s WHERE s.id = p_session AND s.deleted_at IS NULL), false);
$function$;
COMMENT ON FUNCTION private.point_seance_ouvrable(uuid) IS
  'La séance a une page de fin : tenue, ou finie sur « élève absent » ou « panne ». Lue par la page et l''envoi, jamais par la paie. Privée.';

-- Close par un ancien cahier : un cahier déposé, aucun point, et la paie n'en attend pas (personne n'est venu, ou la séance
-- date d'avant la règle du point : private.point_seance_attendu). La date de ce cahier, sinon null.
CREATE OR REPLACE FUNCTION private.point_seance_close_avant(p_session uuid)
RETURNS timestamptz
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT pg_catalog.max(lr.created_at)
    FROM public.lesson_reports lr
   WHERE lr.session_id = p_session AND lr.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM public.point_seance pt WHERE pt.session_id = p_session)
     AND NOT private.point_seance_attendu(p_session);
$function$;
COMMENT ON FUNCTION private.point_seance_close_avant(uuid) IS
  'Quand l''ancien cahier a clos une séance sans point et dont la paie n''attend pas de point ; null sinon. Privée.';

DO $corps$
DECLARE
  r record;
  v_def text;
  v_com text;
BEGIN
  FOR r IN SELECT x.nom::regprocedure AS f, x.ancre, x.neuf FROM (VALUES
    ('private.point_seance_etat(uuid,boolean)',
     $a$  v_tenue boolean := private.point_seance_tenue(p_session);$a$,
     $n$  v_tenue boolean := private.point_seance_ouvrable(p_session);
  v_close timestamptz := private.point_seance_close_avant(p_session);$n$),
    ('private.point_seance_etat(uuid,boolean)',
     $a$    'peut_envoyer', coalesce(p_peut_ecrire AND v_tenue$a$,
     $n$    'close_le', v_close,
    -- Ce que l'enseignant avait écrit dans cet ancien cahier, à relire.
    'ancien', CASE WHEN v_close IS NOT NULL THEN (
      SELECT lr.content FROM public.lesson_reports lr WHERE lr.session_id = p_session AND lr.deleted_at IS NULL
       ORDER BY lr.created_at DESC, lr.id LIMIT 1) END,
    'peut_envoyer', coalesce(p_peut_ecrire AND v_tenue AND v_close IS NULL$n$),
    ('public.point_seance_envoyer(uuid,jsonb,text,integer)',
     $a$  IF NOT private.point_seance_tenue(p_session_id) THEN$a$,
     $n$  IF NOT private.point_seance_ouvrable(p_session_id) THEN$n$),
    ('public.point_seance_envoyer(uuid,jsonb,text,integer)',
     $a$    IF NOT EXISTS (SELECT 1 FROM private.point_seance_presents(p_session_id)) THEN
      RAISE EXCEPTION 'point_seance_aucun_present' USING errcode = '22023';$a$,
     $n$    -- Le point clôt la séance, même sans présent ; un ancien cahier l'a peut-être déjà fait.
    IF private.point_seance_close_avant(p_session_id) IS NOT NULL THEN
      RAISE EXCEPTION 'point_seance_deja_close' USING errcode = '22023';$n$),
    -- Un élève présent en partie reçoit sa carte même quand personne d'autre n'est là.
    ('public.cahier_lire(uuid)',
     $a$       WHERE (v_point ->> 'peut_envoyer')::boolean
         AND pg_catalog.jsonb_array_length(v_point -> 'eleves') > 0), '[]'::jsonb),$a$,
     $n$       WHERE (v_point ->> 'peut_envoyer')::boolean), '[]'::jsonb),$n$),
    -- « Prêt pour le petit bilan » dit depuis la page de la classe : l'observation porte la séance, à la place d'un cahier.
    ('public.observations_classe(uuid)',
     $a$      JOIN dernier d ON d.id = o.lesson_report_id
$a$,
     $n$      JOIN (SELECT x.id, x.started_at FROM dernier x
            UNION ALL
            SELECT s.id, s.started_at FROM public.sessions s
             WHERE s.groupe_id = p_groupe_id AND s.deleted_at IS NULL) d ON d.id = o.lesson_report_id
     WHERE o.retiree_le IS NULL
$n$)
  ) AS x(nom, ancre, neuf)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(r.f);
    IF pg_catalog.strpos(v_def, r.neuf) > 0 THEN
      CONTINUE;
    END IF;
    IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, r.ancre, '')) <> pg_catalog.length(r.ancre) THEN
      RAISE EXCEPTION 'une seule page : ancre absente ou répétée dans %', r.f;
    END IF;
    EXECUTE pg_catalog.replace(v_def, r.ancre, r.neuf);
    v_com := pg_catalog.obj_description(r.f, 'pg_proc');
    IF v_com LIKE '%md5_functiondef=%' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', r.f, pg_catalog.regexp_replace(v_com,
        'md5_functiondef=[0-9A-Za-z_]+', 'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(r.f))));
    END IF;
  END LOOP;
END;
$corps$;

ALTER TABLE public.cahier_observations ADD COLUMN IF NOT EXISTS retiree_le timestamptz;
COMMENT ON COLUMN public.cahier_observations.lesson_report_id IS
  'Le cahier d''où vient l''observation ; pour celle dite depuis la page de la classe (dire_pret_bilan), la séance elle-même.';
COMMENT ON COLUMN public.sourates_validees.lesson_report_id IS
  'Le cahier qui l''a validée ; pour celle validée depuis la page de la classe (valider_sourate), la séance elle-même.';

-- 2. « Il était bien là » ----------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.point_presence_corriger(p_session_id uuid, p_eleve uuid, p_motif text)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_motif text := nullif(pg_catalog.btrim(coalesce(p_motif, '')), '');
BEGIN
  -- Qui a tenu la séance, comme pour l'envoi : le titulaire remplacé n'en décide plus.
  IF NOT coalesce(v_user IS NOT NULL AND p_session_id IS NOT NULL AND p_eleve IS NOT NULL
                  AND public.app_account_valid() AND public.app_role() = 'teacher'
                  AND private.point_seance_enseignant(p_session_id) = v_user, false) THEN
    RAISE EXCEPTION 'ExceptionNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF v_motif IS NULL OR pg_catalog.char_length(v_motif) > 500 THEN
    RAISE EXCEPTION 'presence_motif' USING ERRCODE = '22023';
  END IF;
  IF NOT private.point_seance_ouvrable(p_session_id) THEN
    RAISE EXCEPTION 'point_seance_seance_non_tenue' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.session_participants sp
                  WHERE sp.session_id = p_session_id AND sp.profile_id = p_eleve
                    AND sp.role = 'student' AND sp.deleted_at IS NULL) THEN
    RAISE EXCEPTION 'point_seance_eleve_absent' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.session_presence_override AS o (session_id, profile_id, etat, motif, decide_par, decide_le)
  VALUES (p_session_id, p_eleve, 'corrigee_manuel', v_motif, v_user, pg_catalog.now())
  ON CONFLICT (session_id, profile_id) DO UPDATE
     SET motif = EXCLUDED.motif, decide_par = EXCLUDED.decide_par, decide_le = EXCLUDED.decide_le
   WHERE o.etat = 'corrigee_manuel';
  -- La direction a déjà décidé (excusée, finalisée) : sa décision reste, et l'écran le dit.
  IF NOT FOUND THEN
    RAISE EXCEPTION 'presence_deja_decidee' USING ERRCODE = '22023';
  END IF;
  PERFORM public.log_sensitive_access(
    'presence_exception_cahier', 'session_presence_override', p_session_id::text || ':' || p_eleve::text,
    pg_catalog.jsonb_build_object('session_id', p_session_id, 'profile_id', p_eleve, 'etat', 'corrigee_manuel',
                                  'motif', v_motif, 'depuis', 'point_de_fin_de_seance'));
END;
$function$;
COMMENT ON FUNCTION public.point_presence_corriger(uuid, uuid, text) IS
  'L''enseignant qui a tenu la séance dit qu''un élève était bien là, avec un motif : session_presence_override (corrigee_manuel), '
  'que lisent la présence, l''historique et la paie à venir. Une paie déjà écrite ne bouge pas. Même trace que l''ancien cahier. '
  'Ne remplace jamais une décision de la direction.';

-- 3. Ce que l'enseignant dit d'un élève, depuis la page de la classe -----------------------------------------------------------
-- La séance qui porte la validation : la dernière commencée de la classe où l'élève était inscrit et que cette personne a tenue.
CREATE OR REPLACE FUNCTION private.seance_de_validation(p_groupe uuid, p_eleve uuid, p_enseignant uuid)
RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT s.id
    FROM public.sessions s
   WHERE s.groupe_id = p_groupe AND s.deleted_at IS NULL AND s.started_at <= pg_catalog.now()
     AND s.status IN ('in_progress', 'ended')
     AND EXISTS (SELECT 1 FROM public.session_participants sp
                  WHERE sp.session_id = s.id AND sp.profile_id = p_eleve AND sp.role = 'student' AND sp.deleted_at IS NULL)
     AND private.point_seance_enseignant(s.id) = p_enseignant
   ORDER BY s.started_at DESC, s.id
   LIMIT 1;
$function$;
COMMENT ON FUNCTION private.seance_de_validation(uuid, uuid, uuid) IS
  'La dernière séance de la classe tenue par cette personne, où l''élève était inscrit ; null : elle ne peut rien valider pour lui. Privée.';

CREATE OR REPLACE FUNCTION public.valider_sourate(p_groupe uuid, p_eleve uuid, p_sourate integer)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_seance uuid;
  v_retiree boolean;
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'validation refusee' USING ERRCODE = '42501';
  END IF;
  v_seance := private.seance_de_validation(p_groupe, p_eleve, v_user);
  IF v_seance IS NULL THEN
    RAISE EXCEPTION 'validation refusee' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.sourates_des_bases b WHERE b.numero = p_sourate) THEN
    RAISE EXCEPTION 'sourate_hors_des_bases' USING ERRCODE = '22023';
  END IF;
  SELECT v.retiree_le IS NOT NULL INTO v_retiree
    FROM public.sourates_validees v WHERE v.student_id = p_eleve AND v.sourate_numero = p_sourate;
  INSERT INTO public.sourates_validees (student_id, sourate_numero, session_id, lesson_report_id, validee_par)
  VALUES (p_eleve, p_sourate, v_seance, v_seance, v_user)
  ON CONFLICT (student_id, sourate_numero) DO UPDATE
    SET retiree_le = NULL, retiree_par = NULL, motif_retrait = NULL, valide_le = pg_catalog.now(),
        validee_par = EXCLUDED.validee_par, session_id = EXCLUDED.session_id, lesson_report_id = EXCLUDED.lesson_report_id
    -- Une validation active ne bouge jamais.
    WHERE public.sourates_validees.retiree_le IS NOT NULL;
  IF v_retiree IS TRUE THEN
    PERFORM public.log_sensitive_access('sourate_reactivee', 'sourates_validees', p_eleve::text || ':' || p_sourate::text,
      pg_catalog.jsonb_build_object('sourate', p_sourate, 'session_id', v_seance, 'validee_par', v_user));
  END IF;
END;
$function$;
COMMENT ON FUNCTION public.valider_sourate(uuid, uuid, integer) IS
  'L''enseignant valide une des 17 sourates des bases pour un élève de sa classe, sans passer par un cahier. Se retire par retirer_sourate_validee.';

CREATE OR REPLACE FUNCTION public.dire_pret_bilan(p_groupe uuid, p_eleve uuid, p_pret boolean)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_seance uuid;
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'observation refusee' USING ERRCODE = '42501';
  END IF;
  v_seance := private.seance_de_validation(p_groupe, p_eleve, v_user);
  IF v_seance IS NULL OR p_pret IS NULL THEN
    RAISE EXCEPTION 'observation refusee' USING ERRCODE = '42501';
  END IF;
  -- Deux touchers à la fois n'écrivent qu'une ligne.
  PERFORM 1 FROM public.sessions s WHERE s.id = v_seance FOR UPDATE;
  IF p_pret THEN
    INSERT INTO public.cahier_observations (lesson_report_id, session_id, student_id, nature)
    SELECT v_seance, v_seance, p_eleve, 'pret_bilan'
     WHERE NOT EXISTS (SELECT 1 FROM public.cahier_observations o
                        WHERE o.lesson_report_id = v_seance AND o.student_id = p_eleve
                          AND o.nature = 'pret_bilan' AND o.retiree_le IS NULL);
  ELSE
    UPDATE public.cahier_observations o SET retiree_le = pg_catalog.now()
     WHERE o.student_id = p_eleve AND o.nature = 'pret_bilan' AND o.retiree_le IS NULL
       AND EXISTS (SELECT 1 FROM public.sessions s WHERE s.id = o.session_id AND s.groupe_id = p_groupe);
  END IF;
END;
$function$;
COMMENT ON FUNCTION public.dire_pret_bilan(uuid, uuid, boolean) IS
  'L''enseignant dit qu''un élève de sa classe est prêt pour le petit bilan, ou revient dessus. Lu par observations_classe.';

DO $droits$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.point_seance_ouvrable(uuid)', 'private.point_seance_close_avant(uuid)',
    'private.seance_de_validation(uuid,uuid,uuid)', 'public.point_presence_corriger(uuid,uuid,text)',
    'public.valider_sourate(uuid,uuid,integer)', 'public.dire_pret_bilan(uuid,uuid,boolean)']::regprocedure[]
  LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles x WHERE x.rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
END;
$droits$;
GRANT EXECUTE ON FUNCTION public.point_presence_corriger(uuid, uuid, text), public.valider_sourate(uuid, uuid, integer),
  public.dire_pret_bilan(uuid, uuid, boolean) TO authenticated;

DO $postflight$
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.point_seance_envoyer(uuid,jsonb,text,integer)'::regprocedure),
                       'point_seance_aucun_present') > 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.point_seance_attendu(uuid)'::regprocedure),
                          'point_seance_ouvrable') > 0
     OR pg_catalog.has_function_privilege('anon', 'public.point_presence_corriger(uuid,uuid,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.valider_sourate(uuid,uuid,integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.dire_pret_bilan(uuid,uuid,boolean)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.point_seance_ouvrable(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'une seule page : contrôle final';
  END IF;
END;
$postflight$;
