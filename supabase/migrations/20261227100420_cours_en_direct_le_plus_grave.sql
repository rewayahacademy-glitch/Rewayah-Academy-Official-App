-- CLASSES « EN CE MOMENT », 3 sur 4 : tous les cours, le plus grave d'abord, et la cause commune.
-- Plan : docs/current/CLASSES-EN-CE-MOMENT-2027-01-02.md, parties 2 et 3. Apres 20261227100410.
--
-- public.cours_en_direct N'EST PAS TOUCHEE : une application deja installee lit les memes cours, dans le meme ordre. Un cours
-- fini dont la salle est encore occupee lui ferait dire « personne pour tenir le cours ». Le nouvel ecran lit
-- public.cours_en_ce_moment : meme porte, les memes cours, plus ceux-la. (Une option de plus sur l'ancienne en ferait deux du
-- meme nom : les appels des applications installees deviendraient ambigus.)
-- Chaque cours n'y est lu qu'une fois par lecture. Mesure : supabase/tests/mesure_cours_en_ce_moment.sql.

-- cause_commune : {salles, depuis} sur chaque cours dont la salle s'est videe en meme temps que d'autres.
-- va_et_vient : lu sur l'historique du 02/01/2027, quatre absences de vingt secondes en dix minutes : 3 cours sur 41.
INSERT INTO public.app_config (key, value) VALUES
  ('cours.va_et_vient_fois', '4'::jsonb), ('cours.va_et_vient_minutes', '10'::jsonb),
  ('cours.va_et_vient_absence_secondes', '20'::jsonb),
  ('cours.coupure_commune_salles', '3'::jsonb), ('cours.coupure_commune_minutes', '2'::jsonb),
  ('cours.coupure_commune_part', '50'::jsonb), ('cours.coupure_commune_fin_minutes', '10'::jsonb)
ON CONFLICT (key) DO NOTHING;

DO $avant$
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.cours_en_direct(uuid,uuid)'))
     IS DISTINCT FROM '2291f437256049c0d19e15c8c760999e' THEN
    RAISE EXCEPTION 'cours_en_direct a change depuis l''ecriture de cette migration : cours_en_ce_moment doit rendre les memes cours';
  END IF;
END $avant$;

-- Les salles videes en meme temps et encore vides, quand elles sont une vraie part des salles ouvertes. Ni une salle que
-- quelqu'un a quittee en le voulant, ni les dix dernieres minutes : des cours qui finissent ensemble ne sont pas une panne.
CREATE FUNCTION private.cours_coupures(p_maintenant timestamptz)
RETURNS TABLE (session_id uuid, depuis timestamptz, salles integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  WITH regle AS MATERIALIZED (
    SELECT GREATEST(public.app_config_int('cours.coupure_commune_salles', 3), 2) AS n,
           LEAST(GREATEST(public.app_config_int('cours.coupure_commune_part', 50), 1), 100) AS part,
           pg_catalog.make_interval(mins => GREATEST(public.app_config_int('cours.coupure_commune_minutes', 2), 1)) AS duree,
           pg_catalog.make_interval(mins => GREATEST(public.app_config_int('cours.coupure_commune_fin_minutes', 10), 0)) AS fin
  ), ouvertes AS MATERIALIZED (
    SELECT s.id, s.started_at, s.ended_at
      FROM public.sessions s
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.session_type IN ('standard', 'child')
       AND s.started_at > p_maintenant - interval '1 day' AND s.started_at <= p_maintenant AND s.ended_at > p_maintenant
       AND EXISTS (SELECT 1 FROM public.session_events e JOIN public.profiles p ON p.id = e.profile_id
                    WHERE e.session_id = s.id AND e.event_type = 'joined' AND e.server_ts <= p_maintenant AND p.role IN ('teacher', 'student'))
       AND NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = s.id)
  ), videes AS MATERIALIZED (
    SELECT s.id, d.le
      FROM ouvertes s
     CROSS JOIN regle
     CROSS JOIN LATERAL (
       SELECT pg_catalog.max(x.le) AS le, pg_catalog.max(x.le) FILTER (WHERE x.volontaire) AS voulu
         FROM private.cours_departs(s.id, p_maintenant) x
         JOIN public.profiles p ON p.id = x.profile_id AND p.role IN ('teacher', 'student')) d
     WHERE d.le > s.started_at AND d.le < s.ended_at - regle.fin
       AND (d.voulu IS NULL OR d.voulu < d.le - regle.duree)
       AND NOT EXISTS (
         SELECT 1 FROM (SELECT DISTINCT e.profile_id AS id FROM public.session_events e
                          JOIN public.profiles p ON p.id = e.profile_id AND p.role IN ('teacher', 'student')
                         WHERE e.session_id = s.id AND e.event_type = 'joined') q
          CROSS JOIN LATERAL private.enseignant_connexion(s.id, q.id, p_maintenant) c WHERE c.ouvertes > 0)
  ), groupes AS (
    SELECT a.le, pg_catalog.count(*)::integer AS salles
      FROM videes a CROSS JOIN regle JOIN videes b ON b.le >= a.le AND b.le <= a.le + regle.duree
     GROUP BY a.id, a.le, regle.n, regle.part
    HAVING pg_catalog.count(*) >= regle.n AND pg_catalog.count(*) * 100 >= regle.part * (SELECT pg_catalog.count(*) FROM ouvertes)
  )
  SELECT v.id, pg_catalog.min(g.le), pg_catalog.max(g.salles)
    FROM videes v CROSS JOIN regle JOIN groupes g ON v.le >= g.le AND v.le <= g.le + regle.duree
   GROUP BY v.id;
$f$;
REVOKE ALL ON FUNCTION private.cours_coupures(timestamptz) FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.cours_en_ce_moment(p_classe uuid DEFAULT NULL, p_session uuid DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' SET jit TO off AS $f$
DECLARE
  v_maintenant timestamptz := pg_catalog.now();
  v_fenetre integer := public.app_config_int('join_window_minutes', 20);
  v_grace interval := pg_catalog.make_interval(mins => public.app_config_int('grace_after_end_minutes', 15));
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'cours en direct reserve a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    -- MATERIALIZED : sans lui, chaque mention de x.j relit le cours en entier.
    WITH x AS MATERIALIZED (
        SELECT s.id, s.started_at, private.cours_en_direct_json(s.id, v_maintenant) AS j
          FROM public.sessions s
          JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
         WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
           AND s.session_type IN ('standard', 'child') AND s.teacher_id IS NOT NULL
           AND s.started_at <= v_maintenant + interval '1 day' AND s.ended_at > v_maintenant - v_grace
           -- L'heure de fin est passee : le cours reste lu tant que quelqu'un est dans la salle, jusqu'a sa fermeture.
           AND (s.ended_at > v_maintenant OR private.eleves_en_salle(s.id, v_maintenant) > 0
                OR private.enseignant_present(s.id, private.salle_enseignant_effectif(s.id), v_maintenant))
           AND (p_classe IS NULL OR s.groupe_id = p_classe)
           AND (p_session IS NULL OR s.id = p_session)
           AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
           AND NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = s.id)
           -- Tous les eleves ont prevenu (20261226402200) : pas de cours, donc pas d'alerte, sauf si quelqu'un est la.
           AND (p_session IS NOT NULL
                OR NOT EXISTS (SELECT 1 FROM private.acces_eleves_seance(s.id) AS e(id)
                                WHERE private.absence_eleve_couvre(e.id, s.started_at))
                OR private.seance_sans_eleve(s.id) IS DISTINCT FROM 'absence_annoncee'
                OR private.direction_en_salle(s.id, v_maintenant)
                OR private.enseignant_present(s.id, private.salle_enseignant_effectif(s.id), v_maintenant))
           AND v_maintenant >= private.salle_ouverture_enseignant(s.session_type::text, s.started_at,
                 private.salle_ouverture(s.session_type::text, s.started_at, s.join_opens_at, v_fenetre)))
    -- Le plus grave d'abord ; a gravite egale, le plus ancien : l'ordre ne saute pas d'une lecture a l'autre.
    SELECT pg_catalog.jsonb_agg(x.j || pg_catalog.jsonb_build_object('cause_commune', CASE WHEN c.session_id IS NOT NULL
               THEN pg_catalog.jsonb_build_object('salles', c.salles, 'depuis', c.depuis) END)
             ORDER BY coalesce((x.j #>> '{probleme,rang}')::integer, 0) DESC, (x.j ->> 'urgence')::integer DESC,
                      coalesce((x.j #>> '{probleme,depuis}')::timestamptz, x.started_at), x.started_at, x.id)
      FROM x
      LEFT JOIN private.cours_coupures(v_maintenant) c ON c.session_id = x.id), '[]'::jsonb);
END $f$;
REVOKE ALL ON FUNCTION public.cours_en_ce_moment(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cours_en_ce_moment(uuid, uuid) TO authenticated;
COMMENT ON FUNCTION public.cours_en_ce_moment(uuid, uuid) IS
  'Les cours ouverts ou en cours, et ceux dont l''heure est passee et dont la salle est encore occupee ; le plus grave '
  'd''abord. La direction seule. public.cours_en_direct reste pour les applications deja installees.';
