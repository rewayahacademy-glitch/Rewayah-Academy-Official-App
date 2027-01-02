DO $m$ DECLARE t text := $charge$
CREATE FUNCTION public.cours_en_direct(p_classe uuid DEFAULT NULL, p_session uuid DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
DECLARE
  v_maintenant timestamptz := pg_catalog.now();
  v_fenetre integer := public.app_config_int('join_window_minutes', 20);
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'cours en direct reserve a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(x.j ORDER BY (x.j ->> 'urgence')::integer DESC, x.started_at, x.id)
      FROM (
        SELECT s.id, s.started_at, private.cours_en_direct_json(s.id, v_maintenant) AS j
          FROM public.sessions s
          JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
         WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
           AND s.session_type IN ('standard', 'child') AND s.teacher_id IS NOT NULL
           AND s.started_at <= v_maintenant + interval '1 day' AND s.ended_at > v_maintenant
           AND (p_classe IS NULL OR s.groupe_id = p_classe)
           AND (p_session IS NULL OR s.id = p_session)
           AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
           AND NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = s.id)
           -- Tous les eleves ont prevenu (20261226402200) : pas de cours, donc pas d'alerte, sauf si quelqu'un est la.
           AND (p_session IS NOT NULL OR private.seance_sans_eleve(s.id) IS DISTINCT FROM 'absence_annoncee'
                OR private.direction_en_salle(s.id, v_maintenant)
                OR private.enseignant_present(s.id, private.salle_enseignant_effectif(s.id), v_maintenant))
           AND v_maintenant >= private.salle_ouverture_enseignant(s.session_type::text, s.started_at,
                 private.salle_ouverture(s.session_type::text, s.started_at, s.join_opens_at, v_fenetre))
         LIMIT 50) x), '[]'::jsonb);
END $f$;
REVOKE ALL ON FUNCTION public.cours_en_direct(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cours_en_direct(uuid, uuid) TO authenticated;

-- La feuille "Remplacer l'enseignant" : le cours, qui le tient, et qui peut le prendre. Le titulaire et qui a deja tenu ce
-- cours y restent ; les libres d'abord.
CREATE FUNCTION public.enseignants_pour_cours(p_session_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
DECLARE
  v_s public.sessions;
  v_tient uuid;
  v_c record;
  v_maintenant timestamptz := pg_catalog.now();
  v_liste jsonb;
BEGIN
  PERFORM private.cours_exiger_direction();
  SELECT * INTO v_s FROM public.sessions WHERE id = p_session_id AND deleted_at IS NULL AND groupe_id IS NOT NULL;
  IF NOT FOUND OR v_s.teacher_id IS NULL THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  v_tient := private.salle_enseignant_effectif(p_session_id);
  SELECT * INTO v_c FROM private.enseignant_connexion(p_session_id, v_tient, v_maintenant);
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', q.id, 'nom', q.nom, 'identifiant', q.immutable_id, 'genre_compatible', q.compatible,
           'libre', q.libre, 'lien', q.lien, 'tient', q.id = v_tient)
         ORDER BY q.libre DESC, q.lien = 'titulaire' DESC NULLS LAST, q.compatible DESC, q.nom, q.id), '[]'::jsonb)
    INTO v_liste
    FROM (
      SELECT p.id, p.immutable_id, private.cours_nom(p.id) AS nom,
             public.remplacement_enseignant_compatible(p_session_id, p.id) AS compatible,
             private.remplacant_libre_a_l_heure(p_session_id, p.id) AS libre,
             CASE WHEN p.id = v_s.teacher_id THEN 'titulaire'
                  WHEN EXISTS (SELECT 1 FROM public.remplacements_seance r
                                WHERE r.session_id = p_session_id AND r.enseignant_remplacant_id = p.id)
                    THEN 'deja_passe' END AS lien
        FROM public.profiles p
       WHERE p.role = 'teacher' AND private.remplacant_eligible_sans_genre(p_session_id, p.id)
       LIMIT 200) q;
  RETURN pg_catalog.jsonb_build_object(
    'classe_id', v_s.groupe_id, 'debut', v_s.started_at, 'commence', v_maintenant >= v_s.started_at,
    'titulaire', pg_catalog.jsonb_build_object('id', v_s.teacher_id, 'nom', private.cours_nom(v_s.teacher_id)),
    'tenu_par', pg_catalog.jsonb_build_object('id', v_tient, 'nom', private.cours_nom(v_tient),
      'present', v_maintenant >= v_s.started_at AND private.enseignant_present(p_session_id, v_tient, v_maintenant)),
    'motif_suggere', CASE WHEN v_c.ouverte_depuis IS NULL AND v_c.fermee_le IS NULL THEN 'absent' ELSE 'connexion' END,
    'enseignants', v_liste);
END $f$;
REVOKE ALL ON FUNCTION public.enseignants_pour_cours(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enseignants_pour_cours(uuid) TO authenticated;

-- A qui la direction a confie ce cours, pour la salle (create-room-token et salle-gestes font sortir celui qui le tenait).
-- NULL sans decision de la direction : la salle ne fait alors sortir personne.
CREATE FUNCTION public.enseignant_du_cours(p_session_id uuid) RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  SELECT CASE WHEN x.decision_direction THEN private.salle_enseignant_effectif(p_session_id) END
    FROM (SELECT r.decision_direction FROM public.remplacements_seance r
           WHERE r.session_id = p_session_id ORDER BY r.cree_le DESC, r.id DESC LIMIT 1) x;
$f$;
REVOKE ALL ON FUNCTION public.enseignant_du_cours(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enseignant_du_cours(uuid) TO service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> '2dd17f27241988812518fcd6c46fdf59' THEN RAISE EXCEPTION 'morceau 4 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.cours_en_direct_json(uuid,timestamp with time zone)')) IS DISTINCT FROM '4d7f75e9b86cde171b044fb1b0b0ce1c' THEN
  RAISE EXCEPTION 'morceau 4 : le morceau 3 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.enseignant_du_cours(uuid)')) = '61eabc2fccb095cab0903c0f8ab81116' THEN
  RAISE EXCEPTION 'morceau 4 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
