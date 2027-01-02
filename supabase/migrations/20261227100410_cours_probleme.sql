-- CLASSES « EN CE MOMENT », 2 sur 4 : un seul probleme par cours, le plus grave, et ce qu'on peut y faire.
-- Plan : docs/current/CLASSES-EN-CE-MOMENT-2027-01-02.md, partie 3.
--
-- private.cours_en_direct_json reste la seule verite d'un cours. Tout ce que l'application en ligne y lit garde son nom et
-- son sens ; s'ajoutent probleme, prochain_changement, fuseau, et pour chaque personne son prenom et son genre (accords).
-- personne_depuis garde son sens exact pour les applications deja installees ; sans_personne_depuis dit l'instant ou la salle
-- est vraiment restee sans personne pour tenir le cours, l'enseignant remplace compris.
--
-- probleme : rang 6 eleves_seuls, 5 enseignant_absent ou remplacant_attendu (celui qu'on remplace est encore la : les eleves
--   ne sont pas seuls), 4 eleve_bloque, 3 va_et_vient, 2 eleves_absents, 1 depassement.
--   geste : remplacer, regler_paiement, regler_compte, readmettre, ecrire, ecrire_famille, ou rien.
--   pris_en_main : enseignant_designe ou remplacant_cherche ; le geste n'est alors pas repropose.
-- Les reglages cours.* et la cause commune : 20261227100420 (d'ici la, les valeurs par defaut).
-- Une absence annoncee n'est jamais un probleme. La qualite du lien n'est lue pour personne.
-- jit = off (comme les moteurs de 20261210151000) : la production l'a deja eteint (lu le 02/01/2027) ; la ou il est allume,
-- Postgres compile la lecture a chaque cours, environ 350 ms par cours pour moins de 10 ms de travail.
-- Le motif d'argent ne sort que d'ici, et cette lecture est fermee a qui n'est pas la direction.

DO $avant$
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = pg_catalog.to_regprocedure('private.cours_en_direct_json(uuid,timestamp with time zone)'))
     IS DISTINCT FROM '4d7f75e9b86cde171b044fb1b0b0ce1c' THEN
    RAISE EXCEPTION 'cours_en_direct_json a change depuis l''ecriture de cette migration : rien n''est remplace';
  END IF;
END $avant$;

-- Les departs d'un cours : chaque instant ou une personne n'a plus AUCUNE connexion ouverte (le compte de
-- private.enseignant_connexion, pour tous a la fois). Un changement d'appareil n'en est pas un ; un depart note deux fois
-- (par la video et par la personne) n'en fait qu'un. volontaire : elle a touche « Quitter », ou la salle a ete fermee.
CREATE FUNCTION private.cours_departs(p_session uuid, p_maintenant timestamptz)
RETURNS TABLE (profile_id uuid, le timestamptz, retour timestamptz, volontaire boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  WITH g AS (
    SELECT e.profile_id, e.server_ts AS ts,
           pg_catalog.count(*) FILTER (WHERE e.event_type = 'joined') - pg_catalog.count(*) FILTER (WHERE e.event_type = 'left') AS solde
      FROM public.session_events e
     WHERE e.session_id = p_session AND e.profile_id IS NOT NULL AND e.event_type IN ('joined', 'left') AND e.server_ts <= p_maintenant
     GROUP BY e.profile_id, e.server_ts
  ), s AS (
    SELECT g.profile_id, g.ts, pg_catalog.sum(g.solde) OVER (PARTITION BY g.profile_id ORDER BY g.ts) AS cumul FROM g
  ), o AS (
    -- Jamais sous zero : un depart sans rien d'ouvert est ignore.
    SELECT s.profile_id, s.ts, s.cumul - LEAST(0, pg_catalog.min(s.cumul) OVER (PARTITION BY s.profile_id ORDER BY s.ts)) AS ouvertes FROM s
  ), d AS (
    SELECT o.profile_id, o.ts, o.ouvertes, pg_catalog.lag(o.ouvertes) OVER (PARTITION BY o.profile_id ORDER BY o.ts) AS avant,
           pg_catalog.min(o.ts) FILTER (WHERE o.ouvertes > 0)
             OVER (PARTITION BY o.profile_id ORDER BY o.ts ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING) AS retour FROM o
  )
  SELECT d.profile_id, d.ts, d.retour, EXISTS (
           SELECT 1 FROM public.session_events v
            WHERE v.session_id = p_session AND v.profile_id = d.profile_id AND v.event_type = 'left'
              AND v.source IN ('user_action', 'server') AND v.server_ts <= p_maintenant
              AND v.server_ts BETWEEN d.ts - interval '5 seconds' AND d.ts + interval '30 seconds')
    FROM d WHERE d.ouvertes = 0 AND d.avant > 0;
$f$;
REVOKE ALL ON FUNCTION private.cours_departs(uuid, timestamptz) FROM PUBLIC, anon, authenticated, service_role;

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
  v_fois integer := GREATEST(public.app_config_int('cours.va_et_vient_fois', 4), 2);
  v_fenetre integer := GREATEST(public.app_config_int('cours.va_et_vient_minutes', 10), 1);
  v_absence interval := pg_catalog.make_interval(secs => GREATEST(public.app_config_int('cours.va_et_vient_absence_secondes', 20), 0));
  v_parti_le timestamptz;
  v_sans_personne timestamptz;
  v_remplace_la boolean;
  v_tot boolean;
  v_va_suite timestamptz;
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
             b.motif,
             CASE WHEN c.ouvertes > 0 THEN 0 WHEN b.motif IS NOT NULL THEN 1 ELSE 2 END AS rang,
             CASE b.motif WHEN 'paiement' THEN 0 WHEN 'compte' THEN 1 ELSE 2 END AS gravite,
             c.ouvertes = 0 AND c.fermee_le IS NULL AND private.absence_eleve_couvre(p.id, v_s.started_at) AS prevenu
        FROM private.acces_eleves_seance(p_session) AS e(id)
        JOIN public.profiles p ON p.id = e.id AND p.deleted_at IS NULL
       CROSS JOIN LATERAL private.enseignant_connexion(p_session, e.id, p_maintenant) c
       CROSS JOIN LATERAL (
         -- Un eleve dans la salle n'est pas bloque : rien a chercher (ce compte est la part la plus longue de la lecture).
         SELECT CASE WHEN c.ouvertes > 0 THEN NULL
           WHEN EXISTS (SELECT 1 FROM public.salle_exclusions x
                         WHERE x.session_id = p_session AND x.profile_id = e.id AND x.readmis_le IS NULL) THEN 'exclu'
           WHEN NOT private.acces_paye(e.id) THEN 'paiement'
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
  v_personne_depuis := CASE WHEN v_present OR NOT v_commence THEN NULL ELSE GREATEST(v_s.started_at, v_c.fermee_le) END;
  v_sans_personne := CASE WHEN v_present OR NOT v_commence THEN NULL
    ELSE GREATEST(v_s.started_at, v_parti_le, CASE WHEN v_autre_la AND v_designe THEN v_r.cree_le END) END;
  v_proposer := NOT v_fini AND coalesce(v_designe AND NOT v_entre AND v_commence
    AND GREATEST(v_r.cree_le, v_s.started_at) + v_entree <= p_maintenant, false);
  v_remplacer := CASE WHEN v_commence THEN private.cours_vivant(p_session, p_maintenant)
                      ELSE v_s.status = 'planned' AND NOT v_designe END;

  -- Une personne qui entre et sort sans cesse : ses absences d'au moins v_absence, jamais la qualite de son lien. Une sortie
  -- voulue, un changement d'appareil et la fin du cours n'en sont pas.
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', p.id, 'nom', private.cours_nom(p.id),
           'prenom', nullif(pg_catalog.btrim(p.first_name), ''), 'genre', p.gender,
           'qui', CASE WHEN p.id = v_tient THEN 'enseignant' ELSE 'eleve' END, 'fois', q.n) ORDER BY q.n DESC, p.id)
           FILTER (WHERE q.n >= v_fois),
         pg_catalog.min(q.premier) FILTER (WHERE q.n >= v_fois),
         pg_catalog.min(q.seuil) FILTER (WHERE q.n >= v_fois) + pg_catalog.make_interval(mins => v_fenetre),
         pg_catalog.min(q.suite)
    INTO v_va, v_va_depuis, v_va_fin, v_va_suite
    FROM (SELECT x.profile_id, pg_catalog.count(*) FILTER (WHERE x.compte)::integer AS n,
                 pg_catalog.min(x.le) FILTER (WHERE x.compte) AS premier,
                 pg_catalog.min(x.le) FILTER (WHERE x.compte AND x.k <= v_fois) AS seuil,
                 pg_catalog.min(x.le + v_absence) FILTER (WHERE NOT x.compte) AS suite
            FROM (SELECT d.profile_id, d.le, d.le + v_absence <= p_maintenant AS compte,
                         pg_catalog.row_number() OVER (PARTITION BY d.profile_id, d.le + v_absence <= p_maintenant ORDER BY d.le DESC) AS k
                    FROM private.cours_departs(p_session, p_maintenant) d
                   WHERE NOT d.volontaire AND coalesce(d.retour, 'infinity') >= d.le + v_absence
                     AND d.le > GREATEST(v_s.started_at, p_maintenant - pg_catalog.make_interval(mins => v_fenetre))) x
           GROUP BY x.profile_id HAVING pg_catalog.count(*) >= v_fois) q
    JOIN public.profiles p ON p.id = q.profile_id
   WHERE NOT v_fini AND (p.id = v_tient OR p.id IN (SELECT a FROM private.acces_eleves_seance(p_session) a))
     AND p.role <> 'admin';

  -- Personne ne tient le cours : trois minutes pour qui n'est pas venu, trente secondes pour qui est sorti (reglages).
  IF v_commence AND NOT v_fini AND NOT v_present AND NOT v_direction_la THEN
    v_echeance := v_sans_personne
      + CASE WHEN v_sans_personne > v_s.started_at THEN v_sortie ELSE v_alerte END;
  END IF;
  -- L'enseignant qu'on remplace est encore dans la salle.
  v_remplace_la := v_designe AND NOT v_present AND v_autre_la;
  -- Le cours s'est fini plus tot : il a ete tenu, les eleves sont partis avec l'enseignant, la salle est vide. Ou bien
  -- l'enseignant a touche « Quitter », ou bien la moitie du cours etait passee ; sinon c'est peut-etre une coupure.
  v_tot := coalesce(v_commence AND NOT v_present AND NOT v_autre_la AND NOT v_direction_la AND v_presents = 0
    AND NOT (v_designe AND NOT v_entre) AND v_parti_le > v_s.started_at AND v_vides_depuis <= v_parti_le + v_alerte
    AND (v_parti_le >= v_s.started_at + (v_s.ended_at - v_s.started_at) / 2 OR EXISTS (
          SELECT 1 FROM private.cours_departs(p_session, p_maintenant) d
           WHERE d.le = v_parti_le AND d.volontaire)), false);
  v_pris := CASE WHEN v_designe AND NOT v_entre AND NOT v_proposer THEN 'enseignant_designe'
                 WHEN v_recherche THEN 'remplacant_cherche' END;
  v_vides_depuis := GREATEST(v_s.started_at, v_vides_depuis);

  v_pb := CASE
    WHEN v_fini THEN CASE WHEN (v_present OR v_presents > 0) AND p_maintenant >= v_s.ended_at + v_sortie THEN
      pg_catalog.jsonb_build_object('code', 'depassement', 'rang', 1, 'depuis', v_s.ended_at) END
    WHEN v_tot THEN NULL
    WHEN v_echeance <= p_maintenant AND v_remplace_la THEN pg_catalog.jsonb_build_object(
      'code', 'remplacant_attendu', 'rang', 5, 'depuis', v_sans_personne, 'pris_en_main', v_pris,
      'geste', CASE WHEN v_pris IS NULL AND v_remplacer THEN 'remplacer' END,
      'personnes', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('id', v_tient, 'nom', private.cours_nom(v_tient),
        'prenom', nullif(pg_catalog.btrim(v_p.first_name), ''), 'genre', v_p.gender, 'qui', 'enseignant')))
    WHEN v_echeance <= p_maintenant AND v_presents > 0 THEN pg_catalog.jsonb_build_object(
      'code', 'eleves_seuls', 'rang', 6, 'depuis', v_sans_personne, 'pris_en_main', v_pris,
      'geste', CASE WHEN v_pris IS NULL AND v_remplacer THEN 'remplacer' END,
      'personnes', (SELECT pg_catalog.jsonb_agg((x - ARRAY['etat', 'depuis', 'motif', 'prevenu']) || '{"qui":"eleve"}'::jsonb)
                      FROM pg_catalog.jsonb_array_elements(v_eleves) x WHERE x ->> 'etat' = 'present'))
    -- Aucun eleve ne viendra (absence annoncee, acces coupe, classe vide) : personne n'a besoin d'un enseignant.
    WHEN v_echeance <= p_maintenant AND private.seance_sans_eleve(p_session) IS NULL THEN pg_catalog.jsonb_build_object(
      'code', 'enseignant_absent', 'rang', 5, 'depuis', v_sans_personne, 'pris_en_main', v_pris,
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
      v_s.started_at, v_s.ended_at, v_s.ended_at + v_sortie, v_echeance, v_va_fin, v_va_suite,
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
    'personne_depuis', v_personne_depuis, 'sans_personne_depuis', v_sans_personne,
    'termine_tot_le', CASE WHEN v_tot THEN v_parti_le END,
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
