DO $m$ DECLARE t text := $charge$
-- 11. Les gestes.
-- La trace commune : la ligne du journal, l'audit, et l'avis a celui qui tenait le cours.
CREATE FUNCTION private.cours_confier(p_session public.sessions, p_a uuid, p_cle uuid, p_motif text, p_hors_genre boolean,
                                      p_precision text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $f$
DECLARE
  v_avant uuid := private.salle_enseignant_effectif(p_session.id);
  v_moi uuid := auth.uid();
BEGIN
  INSERT INTO public.remplacements_seance
    (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence,
     choix_hors_genre, decision_direction, motif)
  VALUES (p_session.id, 'remplacement_designe_admin', p_session.teacher_id, p_a, v_moi, p_cle,
          p_hors_genre, true, p_motif);
  IF v_avant IS NOT NULL AND v_avant <> p_a AND NOT private.est_direction(v_avant) THEN
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES (v_avant, 'remplacement_pris',
            pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
              'session_id', p_session.id, 'portee', 'remplace',
              'titulaire', v_avant = p_session.teacher_id,
              'tenu_par', CASE WHEN private.est_direction(p_a) THEN 'direction' END,
              'nom', CASE WHEN NOT private.est_direction(p_a)
                          THEN (SELECT nullif(pg_catalog.btrim(p.first_name), '') FROM public.profiles p WHERE p.id = p_a) END)),
            '/enseignant/journee');
  END IF;
  PERFORM public.log_sensitive_access('cours_confie', 'remplacements_seance', p_session.id::text,
    pg_catalog.jsonb_build_object('session_id', p_session.id, 'avant', v_avant, 'apres', p_a, 'motif', p_motif,
      'choix_hors_genre', p_hors_genre, 'precision', nullif(pg_catalog.btrim(pg_catalog.left(p_precision, 300)), '')));
END $f$;
REVOKE ALL ON FUNCTION private.cours_confier(public.sessions, uuid, uuid, text, boolean, text) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION private.cours_exiger_direction() RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'admin'
                  AND private.a_capacite('seances.gerer'), false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
END $f$;
REVOKE ALL ON FUNCTION private.cours_exiger_direction() FROM PUBLIC, anon, authenticated;

-- Confier CE cours. Avant l'heure : le geste qui existe. Pendant le cours : meme si l'enseignant est present (apres
-- confirmation), meme apres T + seance_non_tenue tant que la salle vit, et aussi a quelqu'un qui l'a deja tenu.
CREATE FUNCTION public.confier_cours(p_session_id uuid, p_enseignant_id uuid, p_cle uuid, p_motif text DEFAULT 'absent',
                                     p_hors_genre boolean DEFAULT false, p_confirme boolean DEFAULT false,
                                     p_precision text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $f$
DECLARE
  v_s public.sessions;
  v_deja public.remplacements_seance;
  v_tient uuid;
  v_connu boolean;
  v_compatible boolean;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
BEGIN
  PERFORM private.cours_exiger_direction();
  IF p_session_id IS NULL OR p_enseignant_id IS NULL OR p_cle IS NULL OR p_hors_genre IS NULL
     OR NOT coalesce(p_motif IN ('absent', 'connexion', 'autre'), false) THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_s FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  IF NOT FOUND OR v_s.deleted_at IS NOT NULL OR v_s.groupe_id IS NULL OR v_s.teacher_id IS NULL THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  SELECT * INTO v_deja FROM public.remplacements_seance WHERE acteur_id = auth.uid() AND cle_idempotence = p_cle;
  IF FOUND THEN
    IF v_deja.session_id <> p_session_id OR v_deja.enseignant_remplacant_id IS DISTINCT FROM p_enseignant_id THEN
      RAISE EXCEPTION 'CleIdempotenceDejaUtilisee' USING ERRCODE = '23505';
    END IF;
    RETURN pg_catalog.jsonb_build_object('etat', 'confie', 'session_id', p_session_id);
  END IF;
  IF v_s.started_at > v_maintenant THEN
    PERFORM public.designer_remplacant_admin(p_session_id, p_enseignant_id, p_cle, p_hors_genre);
    RETURN pg_catalog.jsonb_build_object('etat', 'confie', 'session_id', p_session_id);
  END IF;
  IF NOT private.cours_vivant(p_session_id, v_maintenant) THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  IF private.seance_sans_eleve(p_session_id) IS NOT NULL THEN
    RAISE EXCEPTION 'RemplacementSansEleve' USING ERRCODE = '22023';
  END IF;
  v_tient := private.salle_enseignant_effectif(p_session_id);
  IF v_tient = p_enseignant_id THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'deja', 'session_id', p_session_id);
  END IF;
  IF NOT coalesce(p_confirme, false) AND private.enseignant_present(p_session_id, v_tient, v_maintenant) THEN
    RAISE EXCEPTION 'SeanceTenue' USING ERRCODE = '22023';
  END IF;
  -- Le titulaire, et qui a deja tenu ce cours, peuvent toujours le reprendre.
  v_connu := p_enseignant_id = v_s.teacher_id OR EXISTS (
    SELECT 1 FROM public.remplacements_seance r
     WHERE r.session_id = p_session_id AND r.enseignant_remplacant_id = p_enseignant_id);
  v_compatible := public.remplacement_enseignant_compatible(p_session_id, p_enseignant_id);
  IF NOT private.remplacant_eligible_sans_genre(p_session_id, p_enseignant_id)
     OR NOT (v_connu OR v_compatible OR p_hors_genre) THEN
    RAISE EXCEPTION 'RemplacantIncompatible' USING ERRCODE = '22023';
  END IF;
  IF NOT private.remplacant_libre_a_l_heure(p_session_id, p_enseignant_id) THEN
    RAISE EXCEPTION 'RemplacantOccupe' USING ERRCODE = '22023';
  END IF;
  PERFORM private.cours_confier(v_s, p_enseignant_id, p_cle,
    CASE WHEN p_enseignant_id = v_s.teacher_id THEN 'retour' ELSE p_motif END, NOT v_compatible AND NOT v_connu, p_precision);
  RETURN pg_catalog.jsonb_build_object('etat', 'confie', 'session_id', p_session_id);
END $f$;
REVOKE ALL ON FUNCTION public.confier_cours(uuid, uuid, uuid, text, boolean, boolean, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.confier_cours(uuid, uuid, uuid, text, boolean, boolean, text) TO authenticated;

-- "Je donne ce cours" : seulement quand personne ne le tient, et depuis la salle.
CREATE FUNCTION public.donner_ce_cours(p_session_id uuid, p_cle uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $f$
DECLARE
  v_s public.sessions;
  v_moi uuid := auth.uid();
  v_tient uuid;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
BEGIN
  PERFORM private.cours_exiger_direction();
  IF p_session_id IS NULL OR p_cle IS NULL THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_s FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  IF NOT FOUND OR v_s.deleted_at IS NOT NULL OR v_s.groupe_id IS NULL OR v_s.teacher_id IS NULL
     OR NOT private.cours_vivant(p_session_id, v_maintenant) THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  v_tient := private.salle_enseignant_effectif(p_session_id);
  IF v_tient = v_moi THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'deja', 'session_id', p_session_id);
  END IF;
  IF NOT private.direction_visible(p_session_id, v_moi) THEN
    RAISE EXCEPTION 'DirectionHorsDeLaSalle' USING ERRCODE = '22023';
  END IF;
  IF private.enseignant_present(p_session_id, v_tient, v_maintenant) THEN
    RAISE EXCEPTION 'SeanceTenue' USING ERRCODE = '22023';
  END IF;
  PERFORM private.cours_confier(v_s, v_moi, p_cle, 'direction', false);
  RETURN pg_catalog.jsonb_build_object('etat', 'confie', 'session_id', p_session_id);
END $f$;
REVOKE ALL ON FUNCTION public.donner_ce_cours(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.donner_ce_cours(uuid, uuid) TO authenticated;

-- "Reporter le cours" : le report qui existe deja, declenche par la direction au lieu d'attendre.
CREATE FUNCTION public.reporter_cours_en_direct(p_session_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $f$
DECLARE
  v_s public.sessions;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
BEGIN
  PERFORM private.cours_exiger_direction();
  SELECT * INTO v_s FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  IF NOT FOUND OR v_s.deleted_at IS NOT NULL OR v_s.groupe_id IS NULL THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  IF EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = p_session_id) THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'reporte', 'session_id', p_session_id);
  END IF;
  IF v_s.status NOT IN ('planned', 'preflight', 'in_progress') OR v_maintenant >= v_s.ended_at
     OR v_maintenant < v_s.started_at + pg_catalog.make_interval(
          mins => private.remplacement_reglage('remplacement.seance_non_tenue_minutes')) THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  IF private.enseignant_present(p_session_id, private.salle_enseignant_effectif(p_session_id), v_maintenant) THEN
    RAISE EXCEPTION 'SeanceTenue' USING ERRCODE = '22023';
  END IF;
  INSERT INTO private.cours_reports_demandes (session_id, demande_par) VALUES (p_session_id, auth.uid())
  ON CONFLICT (session_id) DO NOTHING;
  PERFORM public.log_sensitive_access('cours_report_demande', 'sessions', p_session_id::text,
    pg_catalog.jsonb_build_object('session_id', p_session_id));
  PERFORM private.remplacement_auto_passer(v_maintenant);
  IF NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = p_session_id) THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  RETURN pg_catalog.jsonb_build_object('etat', 'reporte', 'session_id', p_session_id);
END $f$;
REVOKE ALL ON FUNCTION public.reporter_cours_en_direct(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reporter_cours_en_direct(uuid) TO authenticated;

-- 12. Les lectures de la carte et de la feuille.
-- Un cours en direct, avec ses quatre faits : qui le tient, qui est la, qui est dehors et pourquoi, ce qui est en cours.
CREATE FUNCTION private.cours_en_direct_json(p_session uuid, p_maintenant timestamptz) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
DECLARE
  v_s public.sessions;
  v_g public.groupes;
  v_tient uuid;
  v_c record;
  v_r public.remplacements_seance;
  v_present boolean;
  v_entre boolean;
  v_eleves jsonb;
  v_presents integer;
  v_personne_depuis timestamptz;
  v_direction jsonb;
  v_direction_la boolean;
  v_commence boolean;
  v_t30 boolean;
  v_recherche boolean;
  v_designe boolean;
BEGIN
  SELECT * INTO v_s FROM public.sessions WHERE id = p_session;
  SELECT * INTO v_g FROM public.groupes WHERE id = v_s.groupe_id;
  v_tient := private.salle_enseignant_effectif(p_session);
  SELECT * INTO v_c FROM private.enseignant_connexion(p_session, v_tient, p_maintenant);
  v_present := coalesce(v_c.ouvertes > 0, false);
  v_commence := p_maintenant >= v_s.started_at;
  v_t30 := p_maintenant >= v_s.started_at + pg_catalog.make_interval(
             mins => private.remplacement_reglage('remplacement.seance_non_tenue_minutes'));
  SELECT r.* INTO v_r FROM public.remplacements_seance r
   WHERE r.session_id = p_session ORDER BY r.cree_le DESC, r.id DESC LIMIT 1;
  v_designe := v_r.id IS NOT NULL AND v_r.evenement <> 'absence_declaree';
  v_entre := v_present OR EXISTS (
    SELECT 1 FROM public.session_events e
     WHERE e.session_id = p_session AND e.profile_id = v_tient AND e.event_type = 'joined'
       AND (NOT v_designe OR e.server_ts >= v_r.cree_le));
  v_recherche := private.classe_alertes(v_s.groupe_id) AND NOT v_present AND (
    v_r.evenement = 'absence_declaree'
    OR private.remplacement_cycle_remplacant_ouvert(p_session) IS NOT NULL
    OR (v_r.id IS NULL AND EXISTS (
          SELECT 1 FROM public.remplacements_preparation pa
           WHERE pa.session_id = p_session AND pa.evenement = 'pre_alerte'
             AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                              WHERE x.session_id = p_session AND x.evenement = 'remplacement_inutile'
                                AND x.cycle = pa.cycle))));
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', q.id, 'nom', q.nom, 'etat', q.etat, 'depuis', q.depuis, 'motif', q.motif)
           ORDER BY q.rang, q.nom), '[]'::jsonb),
         pg_catalog.count(*) FILTER (WHERE q.etat = 'present')::integer
    INTO v_eleves, v_presents
    FROM (
      SELECT p.id, private.cours_nom(p.id) AS nom,
             CASE WHEN c.ouvertes > 0 THEN 'present' WHEN b.motif IS NOT NULL THEN 'bloque'
                  WHEN c.fermee_le IS NOT NULL THEN 'sorti' ELSE 'absent' END AS etat,
             CASE WHEN c.ouvertes > 0 THEN c.ouverte_depuis ELSE c.fermee_le END AS depuis,
             CASE WHEN c.ouvertes > 0 THEN NULL ELSE b.motif END AS motif,
             CASE WHEN c.ouvertes > 0 THEN 0 WHEN b.motif IS NOT NULL THEN 1 ELSE 2 END AS rang
        FROM private.acces_eleves_seance(p_session) AS e(id)
        JOIN public.profiles p ON p.id = e.id AND p.deleted_at IS NULL
       CROSS JOIN LATERAL private.enseignant_connexion(p_session, e.id, p_maintenant) c
       CROSS JOIN LATERAL (
         SELECT CASE
           WHEN EXISTS (SELECT 1 FROM public.salle_exclusions x
                         WHERE x.session_id = p_session AND x.profile_id = e.id AND x.readmis_le IS NULL) THEN 'exclu'
           WHEN private.fac_eleve_suspendu(e.id) OR NOT private.acces_paye(e.id) THEN 'paiement'
           WHEN p.account_status NOT IN ('active', 'provisional_active')
                OR p.access_until <= p_maintenant THEN 'compte'
         END AS motif) b
    ) q;
  v_personne_depuis := CASE WHEN v_present OR NOT v_commence THEN NULL
                            ELSE GREATEST(v_s.started_at, v_c.fermee_le) END;
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', d.id, 'nom', private.cours_nom(d.id), 'moi', d.id = auth.uid()) ORDER BY d.id), '[]'::jsonb)
    INTO v_direction
    FROM (SELECT DISTINCT t.profile_id AS id FROM public.video_token_grants t
            JOIN public.profiles p ON p.id = t.profile_id AND p.role = 'admin'
           WHERE t.session_id = p_session AND t.role IN ('admin_visible', 'teacher')) d
   CROSS JOIN LATERAL private.enseignant_connexion(p_session, d.id, p_maintenant) c
   WHERE c.ouvertes > 0;
  v_direction_la := pg_catalog.jsonb_array_length(v_direction) > 0;
  RETURN pg_catalog.jsonb_build_object(
    'session_id', v_s.id, 'classe_id', v_s.groupe_id, 'classe', nullif(pg_catalog.btrim(v_g.libelle), ''),
    'debut', v_s.started_at, 'fin', v_s.ended_at, 'commence', v_commence, 'maintenant', p_maintenant,
    'tenu_par', pg_catalog.jsonb_build_object(
      'id', v_tient, 'nom', private.cours_nom(v_tient),
      'role', CASE WHEN private.est_direction(v_tient) THEN 'direction'
                   WHEN v_tient = v_s.teacher_id THEN 'titulaire' ELSE 'remplacant' END,
      'present', v_present, 'depuis', CASE WHEN v_present THEN v_c.ouverte_depuis END,
      'moi', v_tient = auth.uid()),
    'titulaire', pg_catalog.jsonb_build_object('id', v_s.teacher_id, 'nom', private.cours_nom(v_s.teacher_id)),
    'personne_depuis', v_personne_depuis,
    'eleves', v_eleves, 'eleves_presents', v_presents,
    'direction', v_direction,
    'recherche', v_recherche,
    'designe_le', CASE WHEN v_designe THEN v_r.cree_le END,
    'designe_entre', CASE WHEN v_designe THEN v_entre END,
    'proposer_autre', coalesce(v_designe AND NOT v_entre AND v_commence
      AND GREATEST(v_r.cree_le, v_s.started_at) + pg_catalog.make_interval(
            mins => private.remplacement_reglage('remplacement.entree_attendue_minutes')) <= p_maintenant, false),
    'peut_remplacer', CASE WHEN v_commence THEN private.cours_vivant(p_session, p_maintenant)
                           ELSE v_s.status = 'planned' AND NOT v_designe END,
    'peut_donner', v_commence AND NOT private.enseignant_present(p_session, v_tient, p_maintenant)
      AND private.cours_vivant(p_session, p_maintenant),
    'peut_reporter', v_commence AND v_t30 AND NOT v_present AND v_direction_la,
    'regarder_permis', private.visite_genre_permis(p_session, auth.uid()),
    'motif_suggere', CASE WHEN v_c.ouverte_depuis IS NULL AND v_c.fermee_le IS NULL THEN 'absent' ELSE 'connexion' END,
    -- Le plus en difficulte d'abord : des eleves seuls, puis personne, puis un cours tenu, puis un cours a venir.
    'urgence', CASE WHEN NOT v_commence THEN 0 WHEN v_present THEN 1
                    WHEN v_presents > 0 THEN 3 ELSE 2 END);
END $f$;
REVOKE ALL ON FUNCTION private.cours_en_direct_json(uuid, timestamptz) FROM PUBLIC, anon, authenticated;
$charge$; BEGIN IF pg_catalog.md5(t) <> '3e5dbc8258872e848c358762ebf650a2' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.direction_visible(uuid,uuid)')) IS DISTINCT FROM '8ebfb7aa136e2cd93ae820f9178ba296' THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.cours_en_direct_json(uuid,timestamp with time zone)')) = '4d7f75e9b86cde171b044fb1b0b0ce1c' THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
