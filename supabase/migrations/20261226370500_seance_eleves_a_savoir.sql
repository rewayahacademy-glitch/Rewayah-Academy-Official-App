-- « Ses élèves » (carte principale de l'enseignant, décision du 23/12/2026) : avant d'entrer, la seule chose à savoir de
-- chaque élève. Tout est déjà enregistré ; rien de nouveau à saisir. Cahier :
-- docs/current/ENSEIGNANT-ACCUEIL-SEANCE-2026-12-23/04-SES-ELEVES.md.
--   * nouveau : il n'était inscrit à aucune séance tenue de la classe ;
--   * absent_derniere : absent à la dernière séance tenue de la classe (règle de private.presence_temps_reel, celle de la
--     paie). Si la salle n'a enregistré l'entrée de personne ce jour-là, la présence est inconnue : rien n'est dit ;
--   * a_renforcer : ce que l'enseignant a noté au point de fin de la dernière séance.
-- Un fait au plus, dans cet ordre. Jamais le paiement, la santé, la famille ni la conduite.
-- Avec la page ou la classe reprend (celle que la salle retient deja), sa sourate et le jour ou elle a ete vue : l'enseignant
-- et son remplacant la lisent deja aujourd'hui.
-- Qui lit : l'enseignant de la séance. Un remplaçant lit les prénoms, sans aucun fait. Toute autre personne, et une séance
-- inconnue, reçoivent la même erreur 42501. Lecture seule.
-- Deux fonctions nouvelles, aucune n'est remplacée : si l'une existe déjà, ou si une fonction lue manque, rien n'est installé.

DO $garde$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.seance_eleves_a_savoir(uuid)', 'public.seance_je_suis_en_salle(uuid)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NOT NULL THEN
      RAISE EXCEPTION 'ses eleves : % existe deja, rien n''est refait', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY['private.point_seance_enseignant(uuid)', 'private.point_seance_tenue(uuid)',
    'private.presence_temps_reel(uuid,uuid)', 'private.enseignant_connexion(uuid,uuid,timestamptz)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'ses eleves : % manque, rien n''est installe', v_f;
    END IF;
  END LOOP;
END
$garde$;

CREATE FUNCTION public.seance_eleves_a_savoir(p_session_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  s public.sessions%ROWTYPE;
  v_titulaire boolean;
  v_derniere uuid;
  v_presence_connue boolean := false;
BEGIN
  SELECT * INTO s FROM public.sessions x
   WHERE x.id = p_session_id AND x.deleted_at IS NULL AND x.groupe_id IS NOT NULL;
  IF NOT coalesce(v_user IS NOT NULL AND s.id IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() = 'teacher'
                  AND private.point_seance_enseignant(s.id) = v_user, false) THEN
    RAISE EXCEPTION 'eleves de la seance refuses' USING errcode = '42501';
  END IF;
  -- Le titulaire de la séance est aussi celui de la classe ; sinon c'est un remplacement.
  v_titulaire := s.teacher_id = v_user
    AND EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = s.groupe_id AND g.teacher_id = v_user);

  IF v_titulaire THEN
    SELECT d.id INTO v_derniere
      FROM public.sessions d
     WHERE d.groupe_id = s.groupe_id AND d.started_at < s.started_at AND private.point_seance_tenue(d.id)
     ORDER BY d.started_at DESC, d.id DESC
     LIMIT 1;
    v_presence_connue := EXISTS (SELECT 1 FROM public.session_events e
                                  WHERE e.session_id = v_derniere AND e.event_type = 'joined');
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'remplacement', NOT v_titulaire,
    'reprise', (
      SELECT pg_catalog.jsonb_build_object('page', c.page, 'vue_le', c.presentee_le,
                                           'sourate', so.nom_translittere, 'sourate_ar', so.nom_arabe)
        FROM public.classe_position_reprise c
        LEFT JOIN LATERAL (
          SELECT v.sourate_numero FROM public.verset v JOIN public.mushaf m ON m.id = v.mushaf_id
           WHERE m.code = 'madina-hafs-604' AND v.page_numero = c.page
           ORDER BY v.sourate_numero, v.id LIMIT 1) d ON true
        LEFT JOIN public.sourate so ON so.numero = d.sourate_numero
       WHERE c.groupe_id = s.groupe_id AND c.support = 'mushaf'),
    'eleves', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('eleve_id', x.id, 'prenom', x.prenom, 'fait', x.fait)
                                  ORDER BY x.fait IS NULL, x.prenom, x.id)
        FROM (
          SELECT p.id, p.first_name AS prenom,
                 CASE
                   WHEN v_derniere IS NULL THEN NULL
                   WHEN NOT EXISTS (
                     SELECT 1 FROM public.session_participants a
                       JOIN public.sessions d ON d.id = a.session_id
                      WHERE a.profile_id = p.id AND a.role = 'student' AND a.deleted_at IS NULL
                        AND d.groupe_id = s.groupe_id AND d.started_at < s.started_at
                        AND private.point_seance_tenue(d.id)) THEN 'nouveau'
                   WHEN v_presence_connue AND EXISTS (
                     SELECT 1 FROM public.session_participants a
                      WHERE a.session_id = v_derniere AND a.profile_id = p.id AND a.role = 'student'
                        AND a.deleted_at IS NULL)
                     AND (SELECT t.statut FROM private.presence_temps_reel(v_derniere, p.id) t)
                         IN ('absente', 'excusee') THEN 'absent_derniere'
                   WHEN EXISTS (
                     SELECT 1 FROM public.point_seance_eleves e
                      WHERE e.session_id = v_derniere AND e.student_id = p.id
                        AND e.reponse = 'a_renforcer') THEN 'a_renforcer'
                 END AS fait
            FROM public.session_participants sp
            JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
           WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL
        ) x), '[]'::jsonb));
END;
$function$;

COMMENT ON FUNCTION public.seance_eleves_a_savoir(uuid) IS
  'Carte principale de l''enseignant : les élèves attendus et un fait d''enseignement au plus par élève.';

REVOKE ALL ON FUNCTION public.seance_eleves_a_savoir(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.seance_eleves_a_savoir(uuid) TO authenticated;

-- « En direct » se dit à l'enseignant seulement quand il est dans la salle, sur cet appareil ou un autre. La lecture de
-- présence de la séance ne porte que les élèves : l'enseignant n'y a pas de ligne. Même compte de connexions que
-- le remplacement (private.enseignant_connexion). Chacun ne lit que sa propre présence. Lecture seule.
CREATE FUNCTION public.seance_je_suis_en_salle(p_session_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT c.ouvertes > 0
      FROM public.sessions s
     CROSS JOIN LATERAL private.enseignant_connexion(s.id, auth.uid(), pg_catalog.clock_timestamp()) c
     WHERE s.id = p_session_id AND s.deleted_at IS NULL AND s.status = 'in_progress'
       AND public.app_account_valid() AND public.app_role() = 'teacher'), false);
$function$;

COMMENT ON FUNCTION public.seance_je_suis_en_salle(uuid) IS
  'Accueil de l''enseignant : vrai quand il est lui-même dans la salle de cette séance en cours.';

REVOKE ALL ON FUNCTION public.seance_je_suis_en_salle(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.seance_je_suis_en_salle(uuid) TO authenticated;
