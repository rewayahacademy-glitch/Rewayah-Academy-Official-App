-- LA SEMAINE (directeur, 02/01/2027 : « D'accord pour les maquettes ») : la page de la semaine dit « Absent, prevenu ».
-- L'enseignant pouvait le lire seance par seance (seance_eleves_a_savoir) ; la famille et l'eleve adulte ne le pouvaient
-- nulle part, et la table est fermee aux clients (20261226402200).
-- Une seule lecture, pour les trois : mes cours des prochaines semaines ou un eleve a prevenu. Qui voit quoi est la regle de
-- public.mes_seances_v, et elle seule. Ni motif, ni dates de l'absence. La direction a deja la sienne
-- (absences_eleves_direction) : elle recoit une liste vide.
-- Lecture seule : aucune donnee ecrite, aucun effacement. Rejouable. Scenario : supabase/tests/scenarios_la_semaine.sql.

CREATE OR REPLACE FUNCTION public.absences_annoncees_de_mes_cours()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce(pg_catalog.jsonb_agg(DISTINCT pg_catalog.jsonb_build_object('seance', v.session_id, 'eleve', v.student_id)), '[]'::jsonb)
    FROM public.mes_seances_v v
   WHERE public.app_account_valid()
     AND public.app_role() IN ('teacher', 'guardian', 'student')
     -- La semaine en cours et la suivante, avec la marge des fuseaux.
     AND v.started_at > pg_catalog.now() - interval '2 days'
     AND v.started_at < pg_catalog.now() + interval '16 days'
     AND private.absence_eleve_couvre(v.student_id, v.started_at);
$$;
ALTER FUNCTION public.absences_annoncees_de_mes_cours() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.absences_annoncees_de_mes_cours() FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.absences_annoncees_de_mes_cours() TO authenticated;
COMMENT ON FUNCTION public.absences_annoncees_de_mes_cours() IS
  'LA-SEMAINE: guard_type=VUE:mes_seances_v; owner=postgres; search_path=""; STABLE; date=2027-01-02. Les cours de la personne connectee, de J-2 a J+16, ou un eleve a prevenu de son absence. Jamais le motif.';

DO $droits$
DECLARE
  v_f constant text := 'public.absences_annoncees_de_mes_cours()';
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION ' || v_f || ' FROM agent_ro';
  END IF;
  IF NOT (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""'] FROM pg_catalog.pg_proc p WHERE p.oid = v_f::pg_catalog.regprocedure)
     OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'LA-SEMAINE : droits de % incorrects', v_f;
  END IF;
END
$droits$;
