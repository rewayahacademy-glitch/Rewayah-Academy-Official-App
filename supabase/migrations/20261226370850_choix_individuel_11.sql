DO $m$ DECLARE t text := $charge$
-- Le maximum de classes ne s'applique pas a un cours individuel.
CREATE OR REPLACE FUNCTION app_private.verifier_plafond_classes_enseignant(p_teacher_id uuid, p_sauf_groupe_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_max integer := app_private.classes_max_par_enseignant();
  v_actives integer := app_private.classes_actives_enseignant(p_teacher_id, p_sauf_groupe_id);
BEGIN
  -- Un cours individuel n'est pas une classe de plus : seules ses heures comptent (verifier_affectation_enseignant_base).
  IF EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_sauf_groupe_id AND g.format = 'individuel') THEN
    RETURN;
  END IF;
  IF NOT coalesce(p_teacher_id IS NOT NULL AND v_actives < v_max, false) THEN
    RAISE EXCEPTION 'plafond_classes_atteint'
      USING DETAIL = pg_catalog.format('classes actives : %s ; maximum : %s', v_actives, v_max);
  END IF;
END;
$function$;

-- Un cours individuel n'est jamais "sous le minimum d'eleves".
CREATE OR REPLACE FUNCTION private.cl_etat(p_jour date, p_classes uuid[] DEFAULT NULL::uuid[])
 RETURNS TABLE(id uuid, libelle text, numero integer, type_public text, genre_public text, mixte boolean, langue_code text, niveau text, programme_niveau_id uuid, etat text, teacher_id uuid, capacite integer, effectif integer, created_at timestamp with time zone, ended_at timestamp with time zone, end_reason text, timezone_iana text, phase text, signaux text[], a_surveiller boolean, n_reprogrammer integer, n_choix integer, n_horaire integer, n_sans_etape integer, jours_sans_enseignant integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  WITH cfg AS (
    SELECT public.app_config_int('groupe.minimum_lancement', 4) AS minimum,
           coalesce((private.moteur_reglage('classes.mixite_enfants', 'false'::jsonb) #>> '{}')::boolean, false) AS mixite
  ), g AS (
    SELECT x.id, x.libelle, cn.numero, x.type_public, x.genre_public, x.mixte, x.langue_code, x.niveau,
           x.programme_niveau_id, x.etat, x.teacher_id, x.seuil_max::integer AS capacite, x.created_at, x.ended_at,
           x.end_reason, x.timezone_iana, x.format
      FROM public.groupes x
      LEFT JOIN app_private.classes_numerotees() cn ON cn.groupe_id = x.id
     WHERE p_classes IS NULL OR x.id = ANY (p_classes)
  ), m AS (
    SELECT gm.groupe_id, pg_catalog.count(*)::integer AS eff,
           (pg_catalog.count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM public.eleve_etape_en_cours ee
                                                           WHERE ee.student_id = gm.student_id)))::integer AS sans_etape
      FROM public.groupe_membres gm
     WHERE gm.left_at IS NULL AND gm.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY gm.groupe_id
  ), s AS (
    SELECT se.groupe_id,
           pg_catalog.bool_or(se.status = 'ended') AS tenue,
           pg_catalog.bool_or(se.status = 'teacher_absent'
                              AND (se.started_at AT TIME ZONE g1.timezone_iana)::date = p_jour
                              AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                                               WHERE r.session_id = se.id AND r.evenement = 'remplacement_pris')) AS absent_auj
      FROM public.sessions se
      JOIN g g1 ON g1.id = se.groupe_id
     WHERE se.deleted_at IS NULL
     GROUP BY se.groupe_id
  ), r AS (
    SELECT sr.groupe_id, pg_catalog.count(*)::integer AS n
      FROM public.seances_reportees sr
     WHERE sr.seance_nouvelle_id IS NULL AND sr.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY sr.groupe_id
  ), d AS (
    SELECT dh.groupe_souhaite_id AS groupe_id, pg_catalog.count(DISTINCT dh.eleve_id)::integer AS n
      FROM public.demandes_horaires_famille dh
     WHERE dh.etat = 'envoyee' AND dh.groupe_souhaite_id IN (SELECT g0.id FROM g g0)
     GROUP BY dh.groupe_souhaite_id
  ), h AS (
    SELECT gm.groupe_id, pg_catalog.count(DISTINCT mr.id)::integer AS n
      FROM public.matching_requests mr
      JOIN public.groupe_membres gm ON gm.student_id = mr.subject_profile_id AND gm.left_at IS NULL
     WHERE mr.kind = 'horaire_insatisfait' AND mr.status = 'pending' AND gm.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY gm.groupe_id
  ), b AS (
    SELECT g.*, coalesce(m.eff, 0) AS eff, coalesce(m.sans_etape, 0) AS sans_etape,
           coalesce(s.tenue, false) AS tenue, coalesce(s.absent_auj, false) AS absent_auj,
           coalesce(r.n, 0) AS n_rep, coalesce(d.n, 0) AS n_cho, coalesce(h.n, 0) AS n_hor,
           CASE WHEN g.ended_at IS NOT NULL THEN 'fermee'
                WHEN private.jour_ferme_pour_classe(p_jour, g.id) THEN 'en_pause'
                WHEN g.etat = 'en_attente_enseignant' OR g.teacher_id IS NULL THEN 'sans_enseignant'
                WHEN NOT coalesce(s.tenue, false) THEN 'pas_encore_commencee'
                ELSE 'active' END AS ph,
           (g.genre_public IS NULL OR (g.genre_public = 'indetermine' AND NOT g.mixte)) AS genre_non_regle
      FROM g
      LEFT JOIN m ON m.groupe_id = g.id
      LEFT JOIN s ON s.groupe_id = g.id
      LEFT JOIN r ON r.groupe_id = g.id
      LEFT JOIN d ON d.groupe_id = g.id
      LEFT JOIN h ON h.groupe_id = g.id
  ), c AS (
    SELECT b.*,
           CASE WHEN b.ph = 'fermee' THEN '{}'::text[]
                ELSE (SELECT coalesce(pg_catalog.array_agg(v.code ORDER BY v.o), '{}'::text[])
                        FROM (VALUES
                          (1,  'pleine',                   b.capacite > 0 AND b.eff >= b.capacite),
                          (2,  'places_libres',            b.eff < b.capacite),
                          (3,  'vide',                     b.eff = 0),
                          (4,  'sous_minimum',             b.format IS DISTINCT FROM 'individuel'
                                                           AND b.eff < (SELECT cfg.minimum FROM cfg)),
                          (5,  'sans_enseignant',          b.ph = 'sans_enseignant'),
                          (6,  'enseignant_absent_aujourdhui', b.absent_auj),
                          (7,  'seances_a_reprogrammer',   b.n_rep > 0),
                          (8,  'genre_a_regler',           b.eff > 0 AND b.genre_non_regle),
                          (9,  'premier_eleve_fixera_genre', b.eff = 0 AND b.genre_non_regle),
                          (10, 'mixte_enfants_ferme',      b.mixte AND b.type_public = 'enfant'
                                                           AND NOT (SELECT cfg.mixite FROM cfg)),
                          (11, 'langue_a_poser',           b.langue_code IS NULL),
                          (12, 'etape_a_poser',            b.programme_niveau_id IS NULL),
                          (13, 'eleves_sans_etape',        b.sans_etape > 0),
                          (14, 'choix_familles_attente',   b.n_cho > 0),
                          (15, 'horaire_ne_convient_pas',  b.n_hor > 0),
                          (16, 'enseignant_non_recrute',   b.teacher_id IS NOT NULL
                                                           AND NOT private.enseignant_recrute(b.teacher_id))
                        ,
                          (17, 'mixte_enfants_tranche', b.mixte AND b.type_public = 'enfant'
                                                           AND EXISTS (SELECT 1 FROM public.groupe_membres gm2
                                                                         JOIN public.student_profiles sp2 ON sp2.profile_id = gm2.student_id AND sp2.deleted_at IS NULL
                                                                        WHERE gm2.groupe_id = b.id AND gm2.left_at IS NULL
                                                                          AND private.mix_tranche_hors_limite(sp2.cohorte)))
                        ) v(o, code, actif)
                       WHERE v.actif) END AS sg
      FROM b
  )
  SELECT c.id, c.libelle, c.numero, c.type_public, c.genre_public, c.mixte, c.langue_code, c.niveau,
         c.programme_niveau_id, c.etat, c.teacher_id, c.capacite, c.eff, c.created_at, c.ended_at, c.end_reason,
         c.timezone_iana, c.ph, c.sg,
         coalesce((SELECT pg_catalog.bool_or(x NOT IN ('pleine', 'places_libres', 'premier_eleve_fixera_genre'))
                     FROM pg_catalog.unnest(c.sg) x), false),
         c.n_rep, c.n_cho, c.n_hor, c.sans_etape,
         CASE WHEN c.ph = 'sans_enseignant'
              THEN greatest(0, p_jour - (c.created_at AT TIME ZONE 'UTC')::date) END
    FROM c;
$function$;

-- L'avis dit "cours individuel" quand c'en est un.
CREATE OR REPLACE FUNCTION public.tc_notification_demande_horaire_famille()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_evenement text;
  v_foyer_id uuid;
  v_destinataire uuid;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_evenement := 'demande_recue';
  ELSIF OLD.etat IS DISTINCT FROM NEW.etat
        AND NEW.etat IN ('refusee', 'retiree') THEN
    v_evenement := 'demande_close';
  ELSE
    RETURN NEW;
  END IF;

  SELECT h.id, guardian.id
    INTO v_foyer_id, v_destinataire
    FROM public.profiles student
    JOIN public.households h ON h.id = student.household_id
    JOIN public.profiles guardian ON guardian.id = h.primary_guardian_id
   WHERE student.id = NEW.eleve_id
     AND student.role = 'student'
     AND student.deleted_at IS NULL
     AND guardian.role = 'guardian'
     AND guardian.account_status IN ('active', 'provisional_active')
     AND guardian.deleted_at IS NULL;

  INSERT INTO public.notifications
    (destinataire, foyer_id, evenement, params, destination)
  SELECT DISTINCT destinataire, v_foyer_id, v_evenement,
         jsonb_strip_nulls(jsonb_build_object(
           'demande_id', NEW.id,
           'format', CASE WHEN NEW.format = 'individuel' THEN NEW.format END,
           'etat', NEW.etat,
           'motif', CASE WHEN TG_OP = 'UPDATE' THEN NEW.motif END,
           'raison', CASE WHEN TG_OP = 'UPDATE' THEN NEW.fermeture_raison END
         )),
         '/tuteur/demandes'
    FROM unnest(ARRAY[
      v_destinataire,
      CASE WHEN NEW.type_public = 'adulte' THEN NEW.eleve_id END
    ]::uuid[]) AS destinataire
   WHERE destinataire IS NOT NULL;

  RETURN NEW;
END;
$function$;

-- Le meme mot dans l'avis de l'adulte.
CREATE OR REPLACE FUNCTION public.tc_notification_etape_adulte_autonome()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_foyer uuid;
  v_tuteur uuid;
  v_autonome boolean;
  v_evenement text;
  v_params jsonb;
BEGIN
  IF TG_OP <> 'UPDATE'
     OR OLD.etat IS NOT DISTINCT FROM NEW.etat
     OR NEW.etat NOT IN ('classe_validee', 'enseignant_affecte')
     OR NEW.type_public <> 'adulte' THEN
    RETURN NEW;
  END IF;

  SELECT p.household_id, h.primary_guardian_id,
         coalesce(sp.student_type = 'autonomous', false)
    INTO v_foyer, v_tuteur, v_autonome
  FROM public.profiles p
  JOIN public.households h ON h.id = p.household_id
  JOIN public.student_profiles sp ON sp.profile_id = p.id
  WHERE p.id = NEW.eleve_id
    AND p.role = 'student'
    AND p.deleted_at IS NULL
    AND p.account_status IN ('active', 'provisional_active')
    AND h.status = 'active'
    AND h.deleted_at IS NULL;

  IF NOT coalesce(v_autonome, false)
     OR v_foyer IS NULL
     OR v_tuteur = NEW.eleve_id THEN
    RETURN NEW;
  END IF;

  v_evenement := CASE NEW.etat
    WHEN 'classe_validee' THEN 'classe_validee'
    ELSE 'enseignant_affecte'
  END;
  v_params := jsonb_strip_nulls(jsonb_build_object('groupe_id', NEW.groupe_id,
    'format', CASE WHEN NEW.format = 'individuel' THEN NEW.format END));
  IF NEW.etat = 'enseignant_affecte' THEN
    v_params := v_params || jsonb_build_object(
      'debut_local',
      (
        SELECT pg_catalog.to_char(
          min(
            public.instant_creneau(
              gc.weekday, gc.hour_local, g.timezone_iana, 0
            ) AT TIME ZONE h.timezone
          ),
          'YYYY-MM-DD"T"HH24:MI:SS'
        )
        FROM public.groupes g
        JOIN public.groupe_creneaux gc ON gc.groupe_id = g.id
        JOIN public.households h ON h.id = v_foyer
        WHERE g.id = NEW.groupe_id
          AND g.teacher_id IS NOT NULL
          AND g.etat = 'active'
      )
    );
  END IF;

  INSERT INTO public.notifications
    (destinataire, foyer_id, evenement, params, destination)
  VALUES (
    NEW.eleve_id,
    v_foyer,
    v_evenement,
    v_params,
    '/tuteur/demandes'
  );
  RETURN NEW;
END;
$function$;

-- "Tout est pret" dit aussi que c'est un cours individuel.
CREATE OR REPLACE FUNCTION private.suivi_attente_notifier_pret(p_groupe uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_g public.groupes%ROWTYPE;
  v_n integer := 0;
BEGIN
  IF p_groupe IS NULL THEN
    RETURN 0;
  END IF;
  SELECT * INTO v_g FROM public.groupes g WHERE g.id = p_groupe;
  IF NOT FOUND OR v_g.teacher_id IS NULL OR v_g.ended_at IS NOT NULL
     OR v_g.etat <> 'active' THEN
    RETURN 0;
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('suivi_attente_pret:' || p_groupe::text, 0));
  BEGIN
    WITH eleves AS (
      SELECT d.eleve_id, d.type_public, p.household_id, p.first_name,
             h.timezone AS tz, h.primary_guardian_id,
             (SELECT min(s.started_at)
                FROM public.sessions s
               WHERE s.groupe_id = p_groupe
                 AND s.deleted_at IS NULL
                 AND s.status NOT IN ('canceled', 'canceled_late')
                 AND s.started_at > (SELECT min(gm.joined_at)
                                       FROM public.groupe_membres gm
                                      WHERE gm.groupe_id = p_groupe
                                        AND gm.student_id = d.eleve_id
                                        AND gm.left_at IS NULL)) AS premier
        FROM public.demandes_horaires_famille d
        JOIN public.profiles p ON p.id = d.eleve_id AND p.deleted_at IS NULL
        JOIN public.households h ON h.id = p.household_id
                                AND h.deleted_at IS NULL AND h.status = 'active'
       WHERE d.groupe_id = p_groupe
         AND d.etat NOT IN ('refusee', 'retiree')
         AND (d.etat = 'enseignant_affecte'
              OR EXISTS (SELECT 1 FROM public.demande_evenements e
                          WHERE e.demande_id = d.id AND e.type = 'enseignant_affecte'))
         AND EXISTS (SELECT 1 FROM public.groupe_membres gm
                      WHERE gm.groupe_id = p_groupe AND gm.student_id = d.eleve_id
                        AND gm.left_at IS NULL)
         AND NOT EXISTS (SELECT 1 FROM public.notifications n
                          WHERE n.evenement = 'tout_est_pret'
                            AND n.params ->> 'groupe_id' = p_groupe::text
                            AND n.params ->> 'eleve_id' = d.eleve_id::text)
    ), dest AS (
      -- L'eleve adulte, lui-meme.
      SELECT e.eleve_id AS destinataire, e.household_id AS foyer, 'soi'::text AS portee,
             e.tz, e.eleve_id, NULL::text AS prenom, e.premier
        FROM eleves e
       WHERE e.type_public = 'adulte' AND e.premier > pg_catalog.now()
      UNION ALL
      -- Les tuteurs du foyer d'un mineur : jamais l'enfant.
      SELECT t.id, e.household_id, 'foyer', e.tz, e.eleve_id, e.first_name, e.premier
        FROM eleves e
        JOIN public.profiles t ON t.deleted_at IS NULL
                              AND t.role = 'guardian'
                              AND (t.id = e.primary_guardian_id OR t.household_id = e.household_id)
       WHERE e.type_public <> 'adulte' AND e.premier > pg_catalog.now()
    )
    INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
    SELECT x.destinataire, x.foyer, 'tout_est_pret',
           pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'groupe_id', p_groupe,
             'format', CASE WHEN v_g.format = 'individuel' THEN v_g.format END,
             'eleve_id', x.eleve_id,
             'portee', x.portee,
             'classe', nullif(pg_catalog.btrim(v_g.libelle), ''),
             'fuseau', x.tz,
             'prochaine_local', pg_catalog.to_char(x.premier AT TIME ZONE x.tz,
                                                   'YYYY-MM-DD"T"HH24:MI:SS'),
             'eleves', CASE WHEN x.prenom IS NULL THEN NULL
                            ELSE pg_catalog.jsonb_build_array(x.prenom) END,
             -- Le prenom de l'enfant, pour le tuteur seulement : un tuteur de deux
             -- enfants dans la meme classe recoit deux notifications, chacune
             -- nommant son enfant. Pas `prenom` : le courriel salue le
             -- destinataire par cette cle.
             'eleve_prenom', x.prenom)),
           CASE x.portee WHEN 'soi' THEN '/eleve' ELSE '/tuteur/demandes' END
      FROM dest x;
    GET DIAGNOSTICS v_n = ROW_COUNT;
  EXCEPTION WHEN OTHERS THEN
    -- Jamais d'echec ici : un fait de la classe ne depend pas d'un avis.
    RAISE WARNING 'tout_est_pret : notification non posee (%)', SQLERRM;
    v_n := 0;
  END;
  RETURN v_n;
END;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '55c440cb479ce03e59ab3fe3e28f74d8' THEN RAISE EXCEPTION 'morceau 11 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('app_private.classes_actives_enseignant(uuid,uuid)')) IS DISTINCT FROM '8a496e33ad137a8df46df951937e3d1c' THEN
  RAISE EXCEPTION 'morceau 11 : le morceau 10 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.suivi_attente_notifier_pret(uuid)')) = '088f8687d646f67e37f74b1689fbb822' THEN
  RAISE EXCEPTION 'morceau 11 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
