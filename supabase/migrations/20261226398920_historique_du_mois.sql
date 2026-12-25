-- L'historique des cours se lit un mois à la fois (LISTES-SANS-FIN, point 2, 25/12/2026). Directeur, 25/12 : « la forme de
-- cette page-là est une bombe à retardement parce qu'elle ne se finit jamais ». Aucun écran ne lit encore ces fonctions.
--   * public.historique_du_mois(élève, début, fin) : les cours finis du mois, chacun avec sa présence et son point, et les
--     dates de son premier et de son dernier cours. Pour la famille, l'élève et l'adulte qui apprend ;
--   * public.historique_par_eleve() : le nombre de cours finis de chaque élève de la personne, compté par le serveur ;
--   * private.historique_lecteur et private.historique_lignes : la règle « qui lit » et la ligne d'un cours, sorties mot pour
--     mot de public.historique_seances_eleve, qui les appelle maintenant. Une seule règle, une seule ligne pour les deux
--     lectures : ce qu'on y ajoute (le passage lu par l'élève) arrive dans les deux.
-- Ce que chacun lit ne change pas. Les cours et les présences viennent de mes_seances_v et presence_seance_v : leur règle
-- d'accès s'applique ici aussi. Un enfant de 6 à 9 ans, avec son compte, lit ses cours et ses présences, jamais ses points.
-- Aucune donnée écrite. Rejouable, sauf après le cahier par élève : elle refuse alors (voir ci-dessous).

DO $preflight$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.historique_seances_eleve(uuid,integer)'::pg_catalog.regprocedure);
BEGIN
  IF pg_catalog.md5(v_def) <> 'a2418ddad4467b352795c9167489b1e4'
     AND pg_catalog.strpos(v_def, 'private.historique_lignes') = 0 THEN
    RAISE EXCEPTION 'historique_seances_eleve a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  -- Le cahier par élève écrit, après cette migration, les passages de chaque élève dans private.historique_lignes. Rejouée
  -- par-dessus, elle les retirerait sans rien dire : elle refuse.
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.pronamespace = 'private'::pg_catalog.regnamespace AND p.proname = 'historique_lignes'
                AND pg_catalog.strpos(p.prosrc, 'passages_eleve') > 0) THEN
    RAISE EXCEPTION 'private.historique_lignes porte déjà les passages de chaque élève (passages_eleve) : cette migration les retirerait, rien n''est changé';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.historique_lecteur(p_eleve_id uuid)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_groupe uuid;
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND p_eleve_id IS NOT NULL AND public.app_account_valid(), false) THEN
    RETURN NULL;
  END IF;

  SELECT m.groupe_id INTO v_groupe
    FROM public.groupe_membres m
    JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
   WHERE m.student_id = p_eleve_id AND m.left_at IS NULL
   ORDER BY m.joined_at DESC, m.groupe_id
   LIMIT 1;

  IF coalesce(public.app_role() = 'admin'
              OR (v_groupe IS NOT NULL AND private.cahier_c1_peut_lire_classe(v_groupe)), false) THEN
    RETURN 'academie';
  END IF;

  IF NOT coalesce(
       (public.app_role() = 'student' AND p_eleve_id = v_user)
    OR (public.app_role() = 'guardian' AND p_eleve_id = v_user
        AND EXISTS (SELECT 1 FROM public.student_profiles sp
                     WHERE sp.profile_id = v_user AND sp.titulaire_profile_id = v_user
                       AND sp.deleted_at IS NULL))
    OR (public.app_role() = 'guardian'
        AND EXISTS (SELECT 1 FROM public.profiles p
                     WHERE p.id = p_eleve_id AND p.role = 'student' AND p.deleted_at IS NULL
                       AND p.household_id IS NOT NULL
                       AND p.household_id = public.app_household_id())), false) THEN
    RETURN NULL;
  END IF;

  -- L'enfant de 6 a 9 ans ne lit pas ses points avec son compte : son tuteur les lit (charte, partie 10). Meme regle que
  -- les dates du lot 1.
  RETURN CASE WHEN private.dates_retenues(p_eleve_id, v_groupe) THEN 'enfant' ELSE 'famille' END;
END;
$function$;
COMMENT ON FUNCTION private.historique_lecteur(uuid) IS
  'Qui lit l''historique de cet eleve : academie (direction, enseignant de la classe), famille, enfant (ses cours, jamais ses points) ; NULL : personne.';
REVOKE ALL ON FUNCTION private.historique_lecteur(uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.historique_lignes(p_eleve_id uuid, p_academie boolean, p_debut timestamptz,
                                                     p_fin timestamptz, p_limite integer)
RETURNS TABLE (seance uuid, debut timestamptz, ligne jsonb)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT s.id,
         s.started_at,
         pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'session_id', s.id,
           'debut', s.started_at,
           'classe', g.libelle,
           'presence', (SELECT t.statut FROM private.presence_temps_reel(s.id, p_eleve_id) t),
           'minutes_connectees', (SELECT t.minutes FROM private.presence_temps_reel(s.id, p_eleve_id) t),
           'retard_minutes', private.retard_reel(s.id, p_eleve_id),
           'corrige_par', private.presence_corrigee_par(s.id, p_eleve_id),
           'point', pt.session_id IS NOT NULL,
           -- La famille lit « A suivi » ou « A renforcer », et rien d'autre.
           'reponse', CASE
             WHEN e.reponse IS NULL THEN NULL
             WHEN p_academie THEN e.reponse
             WHEN e.reponse = 'a_renforcer' THEN 'a_renforcer'
             WHEN e.reponse = 'pas_ecoute' THEN NULL
             ELSE 'a_suivi' END,
           'etape', n.nom_humain,
           'page_arret', pt.page_arret,
           'travail', CASE WHEN e.reponse IS NULL THEN NULL
                           WHEN e.reponse = 'a_renforcer' THEN 'cible' ELSE 'relire' END,
           'tire', CASE WHEN p_academie THEN e.tire END,
           'note', CASE WHEN p_academie THEN pt.note END,
           -- Ce que l'enseignant a écrit à la classe, retiré de l'écran ou non ; l'élève absent aussi le lit.
           'phrases', (SELECT pg_catalog.jsonb_agg(f.texte ORDER BY f.envoyee_le, f.id)
                         FROM public.phrases_classe f WHERE f.session_id = s.id)))
    FROM public.session_participants sp
    JOIN public.sessions s ON s.id = sp.session_id AND s.deleted_at IS NULL
    JOIN public.groupes g ON g.id = s.groupe_id
    LEFT JOIN public.point_seance pt ON pt.session_id = s.id
    LEFT JOIN public.point_seance_eleves e ON e.session_id = s.id AND e.student_id = p_eleve_id
    LEFT JOIN public.programme_niveaux n ON n.id = e.niveau_id
   WHERE sp.profile_id = p_eleve_id AND sp.role = 'student' AND sp.deleted_at IS NULL
     AND (p_debut IS NULL OR s.started_at >= p_debut)
     AND (p_fin IS NULL OR s.started_at < p_fin)
     AND private.point_seance_tenue(s.id)
   ORDER BY s.started_at DESC
   LIMIT p_limite;
$function$;
COMMENT ON FUNCTION private.historique_lignes(uuid, boolean, timestamptz, timestamptz, integer) IS
  'Les cours tenus d''un eleve et leur point, le plus recent d''abord. Sans droit : l''appelant a deja demande private.historique_lecteur. p_academie : la note et le tirage en plus.';
REVOKE ALL ON FUNCTION private.historique_lignes(uuid, boolean, timestamptz, timestamptz, integer)
  FROM PUBLIC, anon, authenticated, service_role;

-- Le même résultat qu'avant, à la virgule près : la règle et la ligne sont dans les deux fonctions ci-dessus
-- (private.retard_reel, private.presence_corrigee_par et private.presence_temps_reel y sont appelées).
CREATE OR REPLACE FUNCTION public.historique_seances_eleve(p_eleve_id uuid, p_limite integer DEFAULT 30)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_lecteur text := private.historique_lecteur(p_eleve_id);
  v_ecole boolean := coalesce(v_lecteur = 'academie', false);
  v_limite int := least(greatest(coalesce(p_limite, 30), 1), 100);
  v_par_semaine int := private.point_seance_reglage_int('point_seance.a_suivi_par_semaine', 1);
  v_etape uuid;
  v_seances jsonb;
  v_synthese jsonb;
BEGIN
  IF NOT coalesce(v_lecteur IN ('academie', 'famille'), false) THEN
    RAISE EXCEPTION 'historique des seances refuse' USING errcode = '42501';
  END IF;

  SELECT f.niveau_id INTO v_etape FROM public.eleve_etape_en_cours f WHERE f.student_id = p_eleve_id;

  -- La ligne d'un cours (presence, private.retard_reel, reponse, phrases) : private.historique_lignes.
  SELECT coalesce(pg_catalog.jsonb_agg(l.ligne ORDER BY l.debut DESC), '[]'::jsonb)
    INTO v_seances
    FROM private.historique_lignes(p_eleve_id, v_ecole, NULL, NULL, v_limite) l;

  WITH obs AS (
    SELECT e.reponse, e.niveau_id, s.started_at,
           pg_catalog.date_trunc('week', s.started_at AT TIME ZONE coalesce(g.timezone_iana, 'UTC')) AS semaine,
           pg_catalog.row_number() OVER (PARTITION BY e.niveau_id ORDER BY s.started_at DESC) AS recul
      FROM public.point_seance_eleves e
      JOIN public.sessions s ON s.id = e.session_id AND s.deleted_at IS NULL
      JOIN public.groupes g ON g.id = s.groupe_id
     WHERE e.student_id = p_eleve_id AND e.reponse <> 'pas_ecoute'
       AND e.niveau_id IS NOT DISTINCT FROM v_etape
  ),
  defauts AS (
    SELECT least(pg_catalog.count(*), v_par_semaine)::int AS n
      FROM obs WHERE reponse = 'a_suivi' GROUP BY semaine
  )
  SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'etape', (SELECT n.nom_humain FROM public.programme_niveaux n WHERE n.id = v_etape),
           'points', (SELECT pg_catalog.count(*)::int FROM obs),
           'acquis', (SELECT pg_catalog.count(*)::int FROM obs WHERE reponse = 'acquis')
                     + coalesce((SELECT pg_catalog.sum(d.n)::int FROM defauts d), 0),
           'a_renforcer', coalesce((SELECT o.reponse = 'a_renforcer' FROM obs o WHERE o.recul = 1), false),
           'a_renforcer_depuis', (SELECT o.started_at FROM obs o
                                   WHERE o.recul = 1 AND o.reponse = 'a_renforcer'),
           'travail', (SELECT CASE WHEN o.reponse = 'a_renforcer' THEN 'cible' ELSE 'relire' END
                         FROM obs o WHERE o.recul = 1),
           'deux_de_suite', CASE WHEN v_ecole THEN
             coalesce((SELECT pg_catalog.count(*) = 2 FROM obs o
                        WHERE o.recul <= 2 AND o.reponse = 'a_renforcer'), false) END))
    INTO v_synthese;

  RETURN pg_catalog.jsonb_build_object(
    'eleve_id', p_eleve_id,
    'lecteur', CASE WHEN v_ecole THEN 'academie' ELSE 'famille' END,
    'synthese', v_synthese,
    'seances', v_seances);
END;
$function$;

CREATE OR REPLACE FUNCTION public.historique_du_mois(p_eleve_id uuid, p_debut timestamptz, p_fin timestamptz)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_lecteur text := private.historique_lecteur(p_eleve_id);
BEGIN
  IF NOT coalesce(v_lecteur IN ('famille', 'enfant'), false) THEN
    RAISE EXCEPTION 'historique du mois refuse' USING errcode = '42501';
  END IF;
  -- Les bornes du mois sont celles du fuseau de la personne : l'écran les calcule, le serveur refuse plus d'un mois.
  IF NOT coalesce(p_debut < p_fin AND p_fin - p_debut <= interval '32 days', false) THEN
    RAISE EXCEPTION 'un mois au plus' USING errcode = '22023';
  END IF;

  RETURN (
    WITH cours AS MATERIALIZED (
      SELECT m.* FROM public.mes_seances_v m
       WHERE m.student_id = p_eleve_id AND m.started_at >= p_debut AND m.started_at < p_fin
         AND m.ended_at <= pg_catalog.now()
    ), bornes AS MATERIALIZED (
      SELECT min(m.started_at) AS premiere, max(m.started_at) AS derniere FROM public.mes_seances_v m
       WHERE m.student_id = p_eleve_id AND m.ended_at <= pg_catalog.now()
    ), presences AS MATERIALIZED (
      SELECT v.* FROM public.presence_seance_v v
       WHERE v.profile_id = p_eleve_id AND v.started_at >= p_debut AND v.started_at < p_fin
    ), points AS MATERIALIZED (
      SELECT l.seance, l.ligne FROM private.historique_lignes(p_eleve_id, false, p_debut, p_fin, NULL) l
       WHERE v_lecteur = 'famille'
    )
    SELECT pg_catalog.jsonb_build_object(
      'eleve_id', p_eleve_id,
      'premiere', (SELECT b.premiere FROM bornes b),
      'derniere', (SELECT b.derniere FROM bornes b),
      'cours', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
                 'seance', pg_catalog.to_jsonb(c), 'presence', pg_catalog.to_jsonb(p), 'point', x.ligne))
                 ORDER BY c.started_at, c.session_id)
          FROM cours c
          LEFT JOIN presences p ON p.session_id = c.session_id
          LEFT JOIN points x ON x.seance = c.session_id), '[]'::jsonb)));
END;
$function$;
COMMENT ON FUNCTION public.historique_du_mois(uuid, timestamptz, timestamptz) IS
  'Les cours finis d''un eleve entre deux instants (un mois au plus), chacun avec sa presence et son point, et les dates de son premier et de son dernier cours. Tuteur, eleve, adulte qui apprend ; l''enfant de 6 a 9 ans n''y lit pas ses points.';
REVOKE ALL ON FUNCTION public.historique_du_mois(uuid, timestamptz, timestamptz) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.historique_du_mois(uuid, timestamptz, timestamptz) TO authenticated;

CREATE OR REPLACE FUNCTION public.historique_par_eleve()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- Élève par élève : le temps suit la famille, pas l'académie. mes_seances_v décide de ce qui se compte.
  SELECT coalesce(pg_catalog.jsonb_object_agg(e.id, c.nombre), '{}'::jsonb)
    FROM public.profiles e
    CROSS JOIN LATERAL (SELECT pg_catalog.count(*)::integer AS nombre FROM public.mes_seances_v m
                         WHERE m.student_id = e.id AND m.ended_at <= pg_catalog.now()) c
   WHERE (e.id = (SELECT auth.uid()) OR e.household_id = (SELECT public.app_household_id()))
     AND c.nombre > 0;
$function$;
COMMENT ON FUNCTION public.historique_par_eleve() IS
  'Le nombre de cours finis de chaque eleve de la personne connectee, compte par le serveur : identifiant de l''eleve vers nombre. Un eleve sans cours fini n''y est pas.';
REVOKE ALL ON FUNCTION public.historique_par_eleve() FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.historique_par_eleve() TO authenticated;
