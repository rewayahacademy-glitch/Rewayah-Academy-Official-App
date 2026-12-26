-- La page Qualité lit la règle de « À terminer », vingt lignes à la fois (LISTES-SANS-FIN, point 7, 25/12/2026).
--
-- Elle recevait tout d'un coup, la plus ancienne ligne d'abord : le serveur ne rend jamais plus de 1 000 lignes, et ce sont les plus
-- récentes qui auraient manqué.
--   * private.qualite_lignes() : ce qui est en défaut aujourd'hui (private.seances_a_terminer, blocages, évaluations), et tout ce
--     que la direction a marqué traité, même quand le point est arrivé depuis (pilote, 25/12 : lignes traitées gardées) ;
--   * public.qualite_page(vue, curseur, taille) : une page, la plus récente d'abord dans chaque groupe, avec le total de chaque
--     vue ;
--   * public.anomalies_qualite() lit les mêmes lignes : l'application d'aujourd'hui et Praxis voient la même chose.
--
-- Aucune donnée écrite. Rejouable. Scénario : supabase/tests/scenarios_seances_a_terminer.sql.

DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  IF pg_catalog.to_regprocedure('private.seances_a_terminer(uuid)') IS NULL THEN
    RAISE EXCEPTION 'installer d''abord 20261226398930, rien n''est changé';
  END IF;
  FOR v IN SELECT * FROM (VALUES
      ('public.anomalies_qualite()', 'cc4216e342fc0346371a6980b2399bea', 'private.qualite_lignes(')
    ) AS x(fonction, avant, neuve)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(v.fonction::pg_catalog.regprocedure);
    IF pg_catalog.md5(v_def) <> v.avant AND pg_catalog.strpos(v_def, v.neuve) = 0 THEN
      RAISE EXCEPTION '% a changé (md5 %), rien n''est changé', v.fonction, pg_catalog.md5(v_def);
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.qualite_lignes()
RETURNS TABLE (rang integer, type_anomalie text, ref_id uuid, eleve uuid, enseignant uuid, depuis timestamptz, statut text,
               note text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH en_cours AS (
    SELECT 'rapport_manquant'::text AS quoi, a.seance AS ref, NULL::uuid AS eleve, a.enseignant, a.debut AS depuis
      FROM private.seances_a_terminer() a
    UNION ALL
    SELECT 'blocage_sans_suivi', e.id, e.student_id, NULL::uuid, e.created_at
      FROM public.progression_exceptions e
     WHERE e.type = 'blocage' AND e.closed_at IS NULL AND e.created_at < pg_catalog.now() - interval '7 days'
    UNION ALL
    SELECT 'evaluation_en_retard', ev.id, ev.student_id, NULL::uuid, ev.date_prevue::timestamptz
      FROM public.evaluations ev
     WHERE ev.statut = 'planifiee' AND ev.date_prevue < current_date
  ),
  -- Ce que la direction a traité reste, même quand la séance, le blocage ou l'évaluation est rentré dans l'ordre depuis.
  traitees AS (
    SELECT c.type_anomalie AS quoi, c.ref_id AS ref, c.note,
           coalesce(e.student_id, ev.student_id) AS eleve,
           coalesce(private.point_seance_enseignant(s.id), s.teacher_id) AS enseignant,
           coalesce(s.started_at, e.created_at, ev.date_prevue::timestamptz, c.traite_at) AS depuis
      FROM public.controles_qualite c
      LEFT JOIN public.sessions s ON c.type_anomalie = 'rapport_manquant' AND s.id = c.ref_id
      LEFT JOIN public.progression_exceptions e ON c.type_anomalie = 'blocage_sans_suivi' AND e.id = c.ref_id
      LEFT JOIN public.evaluations ev ON c.type_anomalie = 'evaluation_en_retard' AND ev.id = c.ref_id
     WHERE c.statut = 'traite'
  )
  SELECT CASE coalesce(x.quoi, d.quoi) WHEN 'rapport_manquant' THEN 1 WHEN 'blocage_sans_suivi' THEN 2 ELSE 3 END,
         coalesce(x.quoi, d.quoi), coalesce(x.ref, d.ref), coalesce(x.eleve, d.eleve), coalesce(x.enseignant, d.enseignant),
         coalesce(x.depuis, d.depuis), CASE WHEN d.ref IS NULL THEN 'ouvert' ELSE 'traite' END, d.note
    FROM en_cours x
    FULL JOIN traitees d ON d.quoi = x.quoi AND d.ref = x.ref;
$function$;
COMMENT ON FUNCTION private.qualite_lignes() IS
  'Les lignes de la page Qualite : ce qui est en defaut aujourd''hui, et tout ce que la direction a marque traite. rang : l''ordre des groupes a l''ecran. Sans droit : l''appelant l''a deja demande.';
REVOKE ALL ON FUNCTION private.qualite_lignes() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.anomalies_qualite()
RETURNS TABLE (type_anomalie text, ref_id uuid, student_id uuid, student_prenom text, student_nom text, teacher_id uuid,
               teacher_prenom text, teacher_nom text, depuis timestamptz, controle_statut text, controle_note text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT l.type_anomalie, l.ref_id, sp.id,
         CASE WHEN public.agent_identite_masquee() THEN NULL ELSE sp.first_name END,
         CASE WHEN public.agent_identite_masquee() THEN NULL ELSE sp.last_name END,
         tp.id,
         CASE WHEN public.agent_identite_masquee() THEN NULL ELSE tp.first_name END,
         CASE WHEN public.agent_identite_masquee() THEN NULL ELSE tp.last_name END,
         l.depuis, l.statut, l.note
    FROM private.qualite_lignes() l
    LEFT JOIN public.profiles sp ON sp.id = l.eleve
    LEFT JOIN public.profiles tp ON tp.id = l.enseignant
   WHERE public.app_role() = 'admin' AND public.app_account_valid()
   ORDER BY l.rang, l.depuis DESC, l.ref_id DESC;
$function$;

COMMENT ON FUNCTION public.anomalies_qualite() IS
  'Les memes lignes que qualite_page(''toutes''), toutes d''un coup, la plus recente d''abord dans chaque groupe : seances a terminer, blocages sans suivi, evaluations en retard, et ce que la direction a marque traite.';

CREATE OR REPLACE FUNCTION public.qualite_page(p_vue text DEFAULT 'ouvertes', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_rang integer;
  v_depuis timestamptz;
  v_ref uuid;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'qualite reservee a la direction' USING ERRCODE = '42501';
  END IF;
  IF NOT coalesce(p_vue IN ('ouvertes', 'traitees', 'toutes'), false) THEN
    RAISE EXCEPTION 'vue inconnue' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT pg_catalog.split_part(c.cle, '|', 1)::integer, pg_catalog.split_part(c.cle, '|', 2)::timestamptz, c.id
        INTO v_rang, v_depuis, v_ref
        FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    WITH lignes AS MATERIALIZED (
      SELECT l.* FROM private.qualite_lignes() l
    ), vue AS MATERIALIZED (
      SELECT l.* FROM lignes l
       WHERE p_vue = 'toutes' OR l.statut = CASE p_vue WHEN 'traitees' THEN 'traite' ELSE 'ouvert' END
    ), page AS MATERIALIZED (
      SELECT v.*, pg_catalog.row_number() OVER (ORDER BY v.rang, v.depuis DESC, v.ref_id DESC) AS n
        FROM vue v
       WHERE p_curseur IS NULL OR (- v.rang, v.depuis, v.ref_id) < (- v_rang, v_depuis, v_ref)
       ORDER BY v.rang, v.depuis DESC, v.ref_id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'type_anomalie', p.type_anomalie, 'ref_id', p.ref_id,
                 'student_id', p.eleve,
                 'student_prenom', CASE WHEN NOT v_masque THEN sp.first_name END,
                 'student_nom', CASE WHEN NOT v_masque THEN sp.last_name END,
                 'teacher_id', p.enseignant,
                 'teacher_prenom', CASE WHEN NOT v_masque THEN tp.first_name END,
                 'teacher_nom', CASE WHEN NOT v_masque THEN tp.last_name END,
                 'depuis', p.depuis, 'controle_statut', p.statut, 'controle_note', p.note) ORDER BY p.n)
          FROM page p
          LEFT JOIN public.profiles sp ON sp.id = p.eleve
          LEFT JOIN public.profiles tp ON tp.id = p.enseignant
         WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM vue),
      'suivant', (SELECT private.ge_curseur_coder(
                           p.rang || '|' || pg_catalog.to_char(p.depuis AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.ref_id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille,
      'comptes', (SELECT pg_catalog.jsonb_build_object(
                           'ouvertes', pg_catalog.count(*) FILTER (WHERE l.statut = 'ouvert'),
                           'traitees', pg_catalog.count(*) FILTER (WHERE l.statut = 'traite'),
                           'toutes', pg_catalog.count(*)) FROM lignes l)));
END;
$function$;
COMMENT ON FUNCTION public.qualite_page(text, text, integer) IS
  'La page Qualite de la direction : vue ouvertes, traitees ou toutes, vingt lignes a la fois, la plus recente d''abord dans chaque groupe. Rend lignes, total de la vue, curseur de la page suivante et le nombre de chaque vue.';
REVOKE ALL ON FUNCTION public.qualite_page(text, text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.qualite_page(text, text, integer) TO authenticated;
