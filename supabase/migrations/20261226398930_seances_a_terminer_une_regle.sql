-- Une seule règle dit qu'une séance attend encore son point ou son cahier (LISTES-SANS-FIN, point 7, 25/12/2026).
--
-- Trois endroits comptaient chacun à sa façon. La paie et « À terminer » savent qu'un point de fin de séance envoyé, ou le
-- cahier de la semaine avant le 12/11, suffit. Qualité et la case du tableau de bord cherchaient seulement l'ancien cahier : une
-- séance dont le point est envoyé, ou un entretien de recrutement, y passait pour un cahier manquant. Accord du pilote,
-- 25/12, 14 h 21 : la règle de la paie et de « À terminer », lue partout ; entretiens et réunions exclus.
--
--   * private.seances_a_terminer(enseignant) : LA règle, par les fonctions que la paie lit déjà (private.point_seance_attendu,
--     private.cahier_semaine_couvert). Elle n'en ajoute aucune ;
--   * points_seance_a_faire et mes_rapports_en_attente (« À terminer ») la lisent : les mêmes lignes qu'avant, sans la coupe
--     à 200, sans les entretiens ni les réunions.
-- Qualité et le tableau de bord la lisent dans les deux migrations suivantes (20261226398935 et 20261226398940).
--
-- La paie n'est pas touchée. Aucune donnée écrite. Rejouable. Scénario : supabase/tests/scenarios_seances_a_terminer.sql.

DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('public.mes_rapports_en_attente()', 'b0727c77757381e0843471d1137c7ae5', 'private.seances_a_terminer('),
      ('public.points_seance_a_faire()', '22310a4ea74cbb508b08a4b148154127', 'private.seances_a_terminer(')
    ) AS x(fonction, avant, neuve)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(v.fonction::pg_catalog.regprocedure);
    IF pg_catalog.md5(v_def) <> v.avant AND pg_catalog.strpos(v_def, v.neuve) = 0 THEN
      RAISE EXCEPTION '% a changé (md5 %), rien n''est changé', v.fonction, pg_catalog.md5(v_def);
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.seances_a_terminer(p_enseignant uuid DEFAULT NULL)
RETURNS TABLE (seance uuid, classe uuid, enseignant uuid, debut timestamptz, fin timestamptz, cahier boolean)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH regle AS MATERIALIZED (
    SELECT private.point_seance_debut() AS points_depuis,
           private.cahier_c3_coupure() AS cahier_par_seance_depuis,
           coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c
                      WHERE c.key = 'point_seance.tient_lieu_de_cahier'), false) AS point_suffit
  ),
  -- D'abord écarter ce qui est déjà en règle : sans cela, chaque lecture interrogerait toutes les séances de l'histoire de
  -- l'académie. Une ligne de public.point_seance veut dire « un point envoyé », rien de plus fin.
  possibles AS MATERIALIZED (
    SELECT s.id, s.groupe_id, s.started_at, s.ended_at, s.status, private.point_seance_enseignant(s.id) AS enseignant
      FROM regle r
     CROSS JOIN public.sessions s
      LEFT JOIN public.point_seance pt ON pt.session_id = s.id
      LEFT JOIN (SELECT DISTINCT lr.session_id FROM public.lesson_reports lr WHERE lr.deleted_at IS NULL) c
        ON c.session_id = s.id
     WHERE s.deleted_at IS NULL
       -- Une séance de classe, comme la paie : un entretien ou une réunion n'a pas de classe.
       AND s.groupe_id IS NOT NULL
       AND s.status IN ('ended', 'in_progress', 'student_absent', 'tech_failure')
       AND ((pt.session_id IS NULL AND s.started_at >= r.points_depuis)
            OR (c.session_id IS NULL AND (pt.session_id IS NULL OR NOT r.point_suffit)))
       AND (p_enseignant IS NULL OR s.teacher_id = p_enseignant
            OR EXISTS (SELECT 1 FROM public.remplacements_seance x
                        WHERE x.session_id = s.id AND x.enseignant_remplacant_id = p_enseignant))
  ),
  dites AS MATERIALIZED (
    SELECT p.id, p.groupe_id, p.enseignant, p.started_at, p.ended_at,
           (p.status IN ('ended', 'student_absent', 'tech_failure') AND p.ended_at < pg_catalog.now()
            AND NOT private.cahier_semaine_couvert(p.id)) AS cahier
      FROM possibles p
     WHERE p_enseignant IS NULL OR p.enseignant = p_enseignant
  )
  SELECT x.id, x.groupe_id, x.enseignant, x.started_at, x.ended_at, x.cahier
    FROM (
      SELECT d.id, d.groupe_id, d.enseignant, d.started_at, d.ended_at,
             -- Avant la coupure, un cahier par classe et par semaine : la dernière séance non couverte le demande pour toutes.
             d.cahier AND (d.started_at >= r.cahier_par_seance_depuis OR NOT EXISTS (
               SELECT 1
                 FROM dites d2
                 JOIN public.groupes g ON g.id = d2.groupe_id
                WHERE d2.cahier AND d2.groupe_id = d.groupe_id AND d2.enseignant = d.enseignant AND d2.id <> d.id
                  AND d2.started_at < r.cahier_par_seance_depuis AND d2.ended_at > d.ended_at
                  AND pg_catalog.date_trunc('week', d2.started_at AT TIME ZONE g.timezone_iana)
                      = pg_catalog.date_trunc('week', d.started_at AT TIME ZONE g.timezone_iana))) AS cahier
        FROM dites d CROSS JOIN regle r
    ) x
   -- Le point se demande en dernier : il relit la présence de chaque élève.
   WHERE CASE WHEN x.cahier THEN true ELSE private.point_seance_attendu(x.id) END;
$function$;
COMMENT ON FUNCTION private.seances_a_terminer(uuid) IS
  'LA regle : les seances de classe tenues qui attendent encore leur point de fin de seance ou leur cahier, avec l''enseignant qui le doit. cahier : la paie attend tant que rien ne couvre la seance. Lue par « A terminer », Qualite et le tableau de bord ; la paie lit les memes private.point_seance_attendu et private.cahier_semaine_couvert. Sans argument : toute l''academie, sans aucun droit demande ; l''appelant l''a deja fait.';
REVOKE ALL ON FUNCTION private.seances_a_terminer(uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.points_seance_a_faire()
RETURNS TABLE (session_id uuid, groupe_id uuid, classe text, debut timestamptz, fin timestamptz)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
#variable_conflict use_column
DECLARE
  v_user uuid := auth.uid();
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'points de seance refuses' USING errcode = '42501';
  END IF;
  RETURN QUERY
    SELECT a.seance, a.classe, g.libelle, a.debut, a.fin
      FROM private.seances_a_terminer(v_user) a
      JOIN public.groupes g ON g.id = a.classe
     WHERE a.enseignant = v_user AND private.point_seance_attendu(a.seance)
     ORDER BY a.debut;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mes_rapports_en_attente()
RETURNS TABLE (session_id uuid, started_at timestamptz, ended_at timestamptz, groupe_id uuid, groupe_libelle text,
               nb_participants integer, heures_de_retard integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- CAHIER-REMPLACANT : l'enseignant effectif de la seance (private.c29_enseignant_effectif_session, lu par la regle).
  -- CAHIER-C3-LISTE : a partir de la coupure, une ligne par seance ; avant, une ligne par Classe et par semaine.
  SELECT a.seance, a.debut, a.fin, a.classe, g.libelle,
         (SELECT pg_catalog.count(DISTINCT sp.profile_id)::integer FROM public.session_participants sp
           WHERE sp.session_id = a.seance AND sp.role = 'student' AND sp.deleted_at IS NULL),
         greatest(0, (extract(epoch FROM (pg_catalog.now() - a.fin)) / 3600)::integer)
    FROM private.seances_a_terminer((SELECT auth.uid())) a
    JOIN public.groupes g ON g.id = a.classe
   WHERE a.cahier
     AND a.enseignant = (SELECT auth.uid())
     AND (SELECT public.app_role()) = 'teacher'
     AND (SELECT public.app_account_valid())
   ORDER BY a.fin;
$function$;
