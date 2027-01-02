-- CLASSES « EN CE MOMENT », 2 sur 3 : un seul probleme par cours, le plus grave, et ce qu'on peut y faire.
-- Plan : docs/current/CLASSES-EN-CE-MOMENT-2027-01-02.md, partie 3.
--
-- private.cours_en_direct_json reste la seule verite d'un cours. Tout ce que l'application en ligne y lit garde son nom et
-- son sens ; s'ajoutent probleme, prochain_changement, fuseau, et pour chaque personne son prenom et son genre (accords).
-- Une seule valeur est corrigee : personne_depuis disait le debut du cours quand l'enseignant remplace etait parti plus
-- tard ; elle dit maintenant l'instant ou la salle est restee sans personne pour tenir le cours.
--
-- probleme : rang 6 eleves_seuls, 5 enseignant_absent, 4 eleve_bloque, 3 va_et_vient, 2 eleves_absents, 1 depassement.
--   geste : remplacer, regler_paiement, regler_compte, readmettre, ecrire, ecrire_famille, ou rien.
--   pris_en_main : enseignant_designe ou remplacant_cherche ; le geste n'est alors pas repropose.
-- cause_commune : {salles, depuis} sur chaque cours dont la salle s'est videe en meme temps que d'autres.
-- Une absence annoncee n'est jamais un probleme. La qualite du lien n'est lue pour personne.
-- jit = off (comme les moteurs de 20261210151000) : sinon Postgres compile la lecture a chaque cours, environ 350 ms par cours
-- pour moins de 5 ms de travail.
-- Le motif d'argent ne sort que d'ici, et cette lecture est fermee a qui n'est pas la direction.

INSERT INTO public.app_config (key, value) VALUES
  ('cours.va_et_vient_fois', '3'::jsonb), ('cours.va_et_vient_minutes', '10'::jsonb),
  ('cours.coupure_commune_salles', '3'::jsonb), ('cours.coupure_commune_minutes', '2'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- Les salles videes en meme temps et encore vides. La fin du cours ne compte pas : plusieurs cours finissent ensemble.
CREATE FUNCTION private.cours_coupures(p_maintenant timestamptz)
RETURNS TABLE (session_id uuid, depuis timestamptz, salles integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  WITH regle AS MATERIALIZED (
    SELECT GREATEST(public.app_config_int('cours.coupure_commune_salles', 3), 2) AS n,
           pg_catalog.make_interval(mins => GREATEST(public.app_config_int('cours.coupure_commune_minutes', 2), 1)) AS duree,
           pg_catalog.make_interval(mins => private.remplacement_reglage('remplacement.alerte_direction_minutes')) AS marge
  ), videes AS MATERIALIZED (
    SELECT s.id, d.server_ts AS le
      FROM public.sessions s
     CROSS JOIN regle
     CROSS JOIN LATERAL (
       SELECT e.server_ts, e.event_type FROM public.session_events e JOIN public.profiles p ON p.id = e.profile_id
        WHERE e.session_id = s.id AND e.event_type IN ('joined', 'left') AND e.server_ts <= p_maintenant
          AND p.role IN ('teacher', 'student')
        ORDER BY e.server_ts DESC, e.event_type = 'joined' DESC LIMIT 1) d
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.session_type IN ('standard', 'child')
       AND s.started_at > p_maintenant - interval '1 day' AND s.started_at <= p_maintenant
       AND s.ended_at > p_maintenant + regle.marge
       AND d.event_type = 'left' AND d.server_ts > s.started_at
       AND NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = s.id)
       AND NOT EXISTS (
         SELECT 1 FROM (SELECT DISTINCT e.profile_id AS id FROM public.session_events e
                          JOIN public.profiles p ON p.id = e.profile_id AND p.role IN ('teacher', 'student')
                         WHERE e.session_id = s.id AND e.event_type = 'joined') q
          CROSS JOIN LATERAL private.enseignant_connexion(s.id, q.id, p_maintenant) c WHERE c.ouvertes > 0)
  ), groupes AS (
    SELECT a.le, pg_catalog.count(*)::integer AS salles
      FROM videes a CROSS JOIN regle JOIN videes b ON b.le >= a.le AND b.le <= a.le + regle.duree
     GROUP BY a.id, a.le, regle.n HAVING pg_catalog.count(*) >= regle.n
  )
  SELECT v.id, pg_catalog.min(g.le), pg_catalog.max(g.salles)
    FROM videes v CROSS JOIN regle JOIN groupes g ON v.le >= g.le AND v.le <= g.le + regle.duree
   GROUP BY v.id;
$f$;
REVOKE ALL ON FUNCTION private.cours_coupures(timestamptz) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.cours_en_direct_json(p_session uuid, p_maintenant timestamptz) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' SET jit TO off AS $f$
DECLARE
  v_s public.sessions;
  v_g public.groupes;
  v_tient uuid;
  v_p public.profiles;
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
  v_fini boolean;
  v_t30 boolean;
  v_recherche boolean;
  v_designe boolean;
  v_proposer boolean;
  v_remplacer boolean;
  -- Le probleme et les delais qui le font apparaitre : tous lus dans les reglages.
  v_alerte interval := pg_catalog.make_interval(mins => private.remplacement_reglage('remplacement.alerte_direction_minutes'));
  v_sortie interval := pg_catalog.make_interval(secs => public.app_config_int('salle.sorties.delai_secondes', 30));
  v_entree interval := pg_catalog.make_interval(mins => private.remplacement_reglage('remplacement.entree_attendue_minutes'));
  v_non_tenue interval := pg_catalog.make_interval(mins => private.remplacement_reglage('remplacement.seance_non_tenue_minutes'));
  v_fois integer := GREATEST(public.app_config_int('cours.va_et_vient_fois', 3), 2);
  v_fenetre integer := GREATEST(public.app_config_int('cours.va_et_vient_minutes', 10), 1);
  v_parti_le timestamptz;
  v_autre_la boolean;
  v_echeance timestamptz;
  v_vides_depuis timestamptz;
  v_attendus integer;
  v_bloques jsonb;
  v_motif text;
  v_va jsonb;
  v_va_depuis timestamptz;
  v_va_fin timestamptz;
  v_pris text;
  v_pb jsonb;
  v_prochain timestamptz;
BEGIN
  SELECT * INTO v_s FROM public.sessions WHERE id = p_session;
  SELECT * INTO v_g FROM public.groupes WHERE id = v_s.groupe_id;
  v_tient := private.salle_enseignant_effectif(p_session);
  SELECT * INTO v_p FROM public.profiles WHERE id = v_tient;
  SELECT * INTO v_c FROM private.enseignant_connexion(p_session, v_tient, p_maintenant);
  v_present := coalesce(v_c.ouvertes > 0, false);
  v_commence := p_maintenant >= v_s.started_at;
  v_fini := p_maintenant >= v_s.ended_at;
  v_t30 := p_maintenant >= v_s.started_at + v_non_tenue;
  SELECT r.* INTO v_r FROM public.remplacements_seance r
   WHERE r.session_id = p_session ORDER BY r.cree_le DESC, r.id DESC LIMIT 1;
  v_designe := v_r.id IS NOT NULL AND v_r.evenement <> 'absence_declaree';
  v_entre := v_present OR EXISTS (
    SELECT 1 FROM public.session_events e
     WHERE e.session_id = p_session AND e.profile_id = v_tient AND e.event_type = 'joined'
       AND (NOT v_designe OR e.server_ts >= v_r.cree_le));
  v_recherche := NOT v_fini AND private.classe_alertes(v_s.groupe_id) AND NOT v_present AND (
    v_r.evenement = 'absence_declaree'
    OR private.remplacement_cycle_remplacant_ouvert(p_session) IS NOT NULL
    OR (v_r.id IS NULL AND EXISTS (
          SELECT 1 FROM public.remplacements_preparation pa
           WHERE pa.session_id = p_session AND pa.evenement = 'pre_alerte'
             AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                              WHERE x.session_id = p_session AND x.evenement = 'remplacement_inutile'
                                AND x.cycle = pa.cycle))));
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', q.id, 'nom', q.nom, 'prenom', q.prenom, 'genre', q.genre, 'etat', q.etat, 'depuis', q.depuis,
           'motif', q.motif, 'prevenu', q.prevenu) ORDER BY q.rang, q.nom), '[]'::jsonb),
         pg_catalog.count(*) FILTER (WHERE q.etat = 'present')::integer,
         pg_catalog.count(*) FILTER (WHERE q.etat IN ('sorti', 'absent') AND NOT q.prevenu)::integer,
         pg_catalog.max(q.depuis) FILTER (WHERE q.etat = 'sorti'),
         pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', q.id, 'nom', q.nom, 'prenom', q.prenom,
           'genre', q.genre, 'qui', 'eleve', 'motif', q.motif) ORDER BY q.gravite, q.nom)
           FILTER (WHERE q.etat = 'bloque' AND NOT q.prevenu)
    INTO v_eleves, v_presents, v_attendus, v_vides_depuis, v_bloques
    FROM (
      SELECT p.id, private.cours_nom(p.id) AS nom, nullif(pg_catalog.btrim(p.first_name), '') AS prenom, p.gender AS genre,
             CASE WHEN c.ouvertes > 0 THEN 'present' WHEN b.motif IS NOT NULL THEN 'bloque'
                  WHEN c.fermee_le IS NOT NULL THEN 'sorti' ELSE 'absent' END AS etat,
             CASE WHEN c.ouvertes > 0 THEN c.ouverte_depuis ELSE c.fermee_le END AS depuis,
             CASE WHEN c.ouvertes > 0 THEN NULL ELSE b.motif END AS motif,
             CASE WHEN c.ouvertes > 0 THEN 0 WHEN b.motif IS NOT NULL THEN 1 ELSE 2 END AS rang,
             CASE b.motif WHEN 'paiement' THEN 0 WHEN 'compte' THEN 1 ELSE 2 END AS gravite,
             c.ouvertes = 0 AND c.fermee_le IS NULL AND private.absence_eleve_couvre(p.id, v_s.started_at) AS prevenu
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
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', d.id, 'nom', private.cours_nom(d.id), 'moi', d.id = auth.uid()) ORDER BY d.id)
           FILTER (WHERE c.ouvertes > 0), '[]'::jsonb), pg_catalog.max(c.fermee_le) FILTER (WHERE c.ouvertes = 0)
    INTO v_direction, v_parti_le
    FROM (SELECT DISTINCT t.profile_id AS id FROM public.video_token_grants t
            JOIN public.profiles p ON p.id = t.profile_id AND p.role = 'admin'
           WHERE t.session_id = p_session AND t.role IN ('admin_visible', 'teacher')) d
   CROSS JOIN LATERAL private.enseignant_connexion(p_session, d.id, p_maintenant) c;
  v_direction_la := pg_catalog.jsonb_array_length(v_direction) > 0;
  -- Le dernier instant ou quelqu'un a tenu ce cours : le titulaire, un remplacant, ou la direction.
  SELECT GREATEST(v_parti_le, pg_catalog.max(c.fermee_le)), coalesce(pg_catalog.bool_or(c.ouvertes > 0), false)
    INTO v_parti_le, v_autre_la
    FROM (SELECT v_s.teacher_id AS id
          UNION SELECT r.enseignant_remplacant_id FROM public.remplacements_seance r WHERE r.session_id = p_session) h
   CROSS JOIN LATERAL private.enseignant_connexion(p_session, h.id, p_maintenant) c
   WHERE h.id IS NOT NULL;
  v_personne_depuis := CASE WHEN v_present OR NOT v_commence THEN NULL
    ELSE GREATEST(v_s.started_at, v_parti_le, CASE WHEN v_autre_la AND v_designe THEN v_r.cree_le END) END;
  v_proposer := NOT v_fini AND coalesce(v_designe AND NOT v_entre AND v_commence
    AND GREATEST(v_r.cree_le, v_s.started_at) + v_entree <= p_maintenant, false);
  v_remplacer := CASE WHEN v_commence THEN private.cours_vivant(p_session, p_maintenant)
                      ELSE v_s.status = 'planned' AND NOT v_designe END;

  -- Une personne qui entre et sort sans cesse : ses sorties seulement, jamais la qualite de son lien.
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', p.id, 'nom', private.cours_nom(p.id),
           'prenom', nullif(pg_catalog.btrim(p.first_name), ''), 'genre', p.gender,
           'qui', CASE WHEN p.id = v_tient THEN 'enseignant' ELSE 'eleve' END, 'fois', q.n) ORDER BY q.n DESC, p.id),
         pg_catalog.min(q.premier), pg_catalog.min(q.seuil) + pg_catalog.make_interval(mins => v_fenetre)
    INTO v_va, v_va_depuis, v_va_fin
    FROM (SELECT x.profile_id, pg_catalog.count(*)::integer AS n, pg_catalog.min(x.server_ts) AS premier,
                 pg_catalog.min(x.server_ts) FILTER (WHERE x.k <= v_fois) AS seuil
            FROM (SELECT e.profile_id, e.server_ts,
                         pg_catalog.row_number() OVER (PARTITION BY e.profile_id ORDER BY e.server_ts DESC) AS k
                    FROM (SELECT DISTINCT e0.profile_id, e0.server_ts FROM public.session_events e0
                           WHERE e0.session_id = p_session AND e0.event_type = 'left' AND e0.server_ts <= p_maintenant
                             AND e0.server_ts > GREATEST(v_s.started_at,
                                   p_maintenant - pg_catalog.make_interval(mins => v_fenetre))) e) x
           GROUP BY x.profile_id HAVING pg_catalog.count(*) >= v_fois) q
    JOIN public.profiles p ON p.id = q.profile_id
   WHERE NOT v_fini AND (p.id = v_tient OR p.id IN (SELECT a FROM private.acces_eleves_seance(p_session) a))
     AND p.role <> 'admin';

  -- Personne ne tient le cours : trois minutes pour qui n'est pas venu, trente secondes pour qui est sorti (reglages).
  IF v_commence AND NOT v_fini AND NOT v_present AND NOT v_direction_la THEN
    v_echeance := v_personne_depuis
      + CASE WHEN v_personne_depuis > v_s.started_at THEN v_sortie ELSE v_alerte END;
  END IF;
  v_pris := CASE WHEN v_designe AND NOT v_entre AND NOT v_proposer THEN 'enseignant_designe'
                 WHEN v_recherche THEN 'remplacant_cherche' END;
  v_vides_depuis := GREATEST(v_s.started_at, v_vides_depuis);

  v_pb := CASE
    WHEN v_fini THEN CASE WHEN (v_present OR v_presents > 0) AND p_maintenant >= v_s.ended_at + v_sortie THEN
      pg_catalog.jsonb_build_object('code', 'depassement', 'rang', 1, 'depuis', v_s.ended_at) END
    WHEN v_echeance <= p_maintenant AND v_presents > 0 THEN pg_catalog.jsonb_build_object(
      'code', 'eleves_seuls', 'rang', 6, 'depuis', v_personne_depuis, 'pris_en_main', v_pris,
      'geste', CASE WHEN v_pris IS NULL AND v_remplacer THEN 'remplacer' END,
      'personnes', (SELECT pg_catalog.jsonb_agg((x - ARRAY['etat', 'depuis', 'motif', 'prevenu']) || '{"qui":"eleve"}'::jsonb)
                      FROM pg_catalog.jsonb_array_elements(v_eleves) x WHERE x ->> 'etat' = 'present'))
    -- Aucun eleve ne viendra (absence annoncee, acces coupe, classe vide) : personne n'a besoin d'un enseignant.
    WHEN v_echeance <= p_maintenant AND private.seance_sans_eleve(p_session) IS NULL THEN pg_catalog.jsonb_build_object(
      'code', 'enseignant_absent', 'rang', 5, 'depuis', v_personne_depuis, 'pris_en_main', v_pris,
      'geste', CASE WHEN v_pris IS NULL AND v_remplacer THEN 'remplacer' END,
      'personnes', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('id', v_tient, 'nom', private.cours_nom(v_tient),
        'prenom', nullif(pg_catalog.btrim(v_p.first_name), ''), 'genre', v_p.gender, 'qui', 'enseignant')))
    WHEN v_bloques IS NOT NULL THEN pg_catalog.jsonb_build_object(
      'code', 'eleve_bloque', 'rang', 4, 'personnes', v_bloques, 'depuis', (
        SELECT pg_catalog.min(x.exclu_le) FROM public.salle_exclusions x
         WHERE x.session_id = p_session AND x.readmis_le IS NULL AND v_bloques #>> '{0,motif}' = 'exclu'),
      'geste', CASE v_bloques #>> '{0,motif}' WHEN 'paiement' THEN 'regler_paiement'
                    WHEN 'compte' THEN 'regler_compte' ELSE 'readmettre' END)
    WHEN v_va IS NOT NULL THEN pg_catalog.jsonb_build_object(
      'code', 'va_et_vient', 'rang', 3, 'depuis', v_va_depuis, 'minutes', v_fenetre, 'geste', 'ecrire', 'personnes', v_va)
    WHEN v_commence AND v_presents = 0 AND v_attendus > 0 AND v_vides_depuis + v_alerte <= p_maintenant THEN
      pg_catalog.jsonb_build_object('code', 'eleves_absents', 'rang', 2, 'depuis', v_vides_depuis, 'geste', 'ecrire_famille',
        'personnes', (SELECT pg_catalog.jsonb_agg((x - ARRAY['etat', 'depuis', 'motif', 'prevenu']) || '{"qui":"eleve"}'::jsonb)
                        FROM pg_catalog.jsonb_array_elements(v_eleves) x
                       WHERE x ->> 'etat' IN ('sorti', 'absent') AND NOT (x ->> 'prevenu')::boolean))
  END;
  IF v_pb IS NOT NULL THEN
    v_pb := '{"geste":null,"personnes":[],"pris_en_main":null}'::jsonb || v_pb;
  END IF;

  -- Le prochain instant ou la seule marche de l'heure change cette lecture : l'ecran relit a cet instant, pas avant.
  SELECT pg_catalog.min(i) INTO v_prochain FROM pg_catalog.unnest(ARRAY[
      v_s.started_at, v_s.ended_at, v_s.ended_at + v_sortie, v_echeance, v_va_fin,
      CASE WHEN v_commence AND NOT v_present THEN v_s.started_at + v_non_tenue END,
      CASE WHEN v_designe AND NOT v_entre THEN GREATEST(v_r.cree_le, v_s.started_at) + v_entree END,
      CASE WHEN v_commence AND v_presents = 0 AND v_attendus > 0 THEN v_vides_depuis + v_alerte END,
      CASE WHEN v_fini THEN v_s.ended_at
             + pg_catalog.make_interval(mins => public.app_config_int('grace_after_end_minutes', 15)) END]) i
   WHERE i > p_maintenant;

  RETURN pg_catalog.jsonb_build_object(
    'session_id', v_s.id, 'classe_id', v_s.groupe_id, 'classe', nullif(pg_catalog.btrim(v_g.libelle), ''),
    'debut', v_s.started_at, 'fin', v_s.ended_at, 'commence', v_commence, 'maintenant', p_maintenant,
    'fuseau', v_g.timezone_iana, 'probleme', v_pb, 'prochain_changement', v_prochain,
    'tenu_par', pg_catalog.jsonb_build_object(
      'id', v_tient, 'nom', private.cours_nom(v_tient),
      'prenom', nullif(pg_catalog.btrim(v_p.first_name), ''), 'genre', v_p.gender,
      'role', CASE WHEN v_p.role = 'admin' THEN 'direction'
                   WHEN v_tient = v_s.teacher_id THEN 'titulaire' ELSE 'remplacant' END,
      'present', v_present, 'depuis', CASE WHEN v_present THEN v_c.ouverte_depuis END,
      'sorti_le', CASE WHEN NOT v_present THEN v_c.fermee_le END,
      'moi', v_tient = auth.uid()),
    'titulaire', pg_catalog.jsonb_build_object('id', v_s.teacher_id, 'nom', private.cours_nom(v_s.teacher_id)),
    'personne_depuis', v_personne_depuis,
    'eleves', v_eleves, 'eleves_presents', v_presents,
    'direction', v_direction,
    'recherche', v_recherche,
    'designe_le', CASE WHEN v_designe THEN v_r.cree_le END,
    'designe_entre', CASE WHEN v_designe THEN v_entre END,
    'proposer_autre', v_proposer,
    'peut_remplacer', v_remplacer,
    'peut_donner', v_commence AND v_remplacer AND NOT private.enseignant_present(p_session, v_tient, p_maintenant),
    'peut_reporter', v_commence AND v_t30 AND NOT v_fini AND NOT v_present AND v_direction_la,
    'regarder_permis', private.visite_genre_permis(p_session, auth.uid()),
    'motif_suggere', CASE WHEN v_c.ouverte_depuis IS NULL AND v_c.fermee_le IS NULL THEN 'absent' ELSE 'connexion' END,
    -- Lu par l'application en ligne. Le nouvel ecran lit probleme.rang.
    'urgence', CASE WHEN NOT v_commence THEN 0 WHEN v_present THEN 1
                    WHEN v_presents > 0 THEN 3 ELSE 2 END);
END $f$;
REVOKE ALL ON FUNCTION private.cours_en_direct_json(uuid, timestamptz) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.cours_en_direct(p_classe uuid DEFAULT NULL, p_session uuid DEFAULT NULL) RETURNS jsonb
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
    -- Le plus grave d'abord ; a gravite egale, le plus ancien : l'ordre ne saute pas d'une lecture a l'autre.
    SELECT pg_catalog.jsonb_agg(x.j || pg_catalog.jsonb_build_object('cause_commune', CASE WHEN c.session_id IS NOT NULL
               THEN pg_catalog.jsonb_build_object('salles', c.salles, 'depuis', c.depuis) END)
             ORDER BY coalesce((x.j #>> '{probleme,rang}')::integer, 0) DESC, (x.j ->> 'urgence')::integer DESC,
                      coalesce((x.j #>> '{probleme,depuis}')::timestamptz, x.started_at), x.started_at, x.id)
      FROM (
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
           AND (p_session IS NOT NULL OR private.seance_sans_eleve(s.id) IS DISTINCT FROM 'absence_annoncee'
                OR private.direction_en_salle(s.id, v_maintenant)
                OR private.enseignant_present(s.id, private.salle_enseignant_effectif(s.id), v_maintenant))
           AND v_maintenant >= private.salle_ouverture_enseignant(s.session_type::text, s.started_at,
                 private.salle_ouverture(s.session_type::text, s.started_at, s.join_opens_at, v_fenetre))) x
      LEFT JOIN private.cours_coupures(v_maintenant) c ON c.session_id = x.id), '[]'::jsonb);
END $f$;
REVOKE ALL ON FUNCTION public.cours_en_direct(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cours_en_direct(uuid, uuid) TO authenticated;
