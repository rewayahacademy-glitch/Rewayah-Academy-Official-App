DO $m$ DECLARE t text := $charge$
CREATE OR REPLACE FUNCTION public.enseignants_cours_individuel(p_demande uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_genre public.gender;
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_seule integer := public.app_config_int('session_duration_minutes', 60);
BEGIN
  PERFORM private.exiger_capacite('classes.placer');
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande AND d.format = 'individuel';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'demande individuelle introuvable' USING ERRCODE = 'P0002';
  END IF;
  SELECT p.gender INTO v_genre FROM public.profiles p WHERE p.id = v_d.eleve_id;
  RETURN coalesce((
    WITH voulu AS MATERIALIZED (
      SELECT v_d.jours[i]::integer AS jour, v_d.heures_locales[i]::integer AS heure,
             coalesce(v_d.minutes_locales[i], 0)::integer AS minute, v_d.duree_minutes::integer AS duree
        FROM pg_catalog.generate_subscripts(v_d.jours, 1) i
    ), ens AS MATERIALIZED (
      SELECT p.id, p.immutable_id AS identifiant, tp.weekly_hours_cap AS plafond,
             CASE WHEN v_masque THEN p.immutable_id
                  ELSE coalesce(nullif(pg_catalog.btrim(pg_catalog.concat_ws(' ', p.first_name, p.last_name)), ''), p.immutable_id)
             END AS nom
        FROM public.profiles p
        JOIN public.teacher_profiles tp ON tp.profile_id = p.id AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
       WHERE p.role = 'teacher' AND p.deleted_at IS NULL AND p.gender = v_genre
         AND p.account_status IN ('active', 'provisional_active')
         AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
         AND (v_d.langue_code IS NULL OR v_d.langue_code = ANY (tp.languages))
         AND private.enseignant_recrute(p.id)
    ), occupe AS MATERIALIZED (
      SELECT g.teacher_id AS id, s.jour, s.heure, s.minute, g.timezone_iana AS fuseau, s.duree
        FROM public.groupes g
        CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) s(jour, heure, minute, duree)
       WHERE g.ended_at IS NULL AND g.etat = 'active' AND g.teacher_id IN (SELECT e.id FROM ens e)
      UNION ALL
      SELECT a.teacher_id, w.weekday::integer, w.hour_local::integer, 0, w.timezone_iana, v_seule
        FROM public.teacher_student_assignments a
        JOIN public.weekly_availability w ON w.profile_id = a.student_id
       WHERE a.ended_at IS NULL AND a.teacher_id IN (SELECT e.id FROM ens e)
    ), lu AS (
      SELECT e.id, e.nom, e.identifiant,
             EXISTS (SELECT 1 FROM occupe o CROSS JOIN voulu v
                      WHERE o.id = e.id AND app_private.creneaux_recurrents_se_chevauchent_durees_minutes(
                              v.jour, v.heure, v.minute, v_d.fuseau_iana, v.duree,
                              o.jour, o.heure, o.minute, o.fuseau, o.duree))
             OR EXISTS (SELECT 1 FROM public.sessions s CROSS JOIN voulu v
                         WHERE s.teacher_id = e.id AND s.groupe_id IS NULL AND s.deleted_at IS NULL
                           AND s.status NOT IN ('canceled') AND s.ended_at > pg_catalog.now()
                           -- A la minute, comme la creation du cours : une seance finie avant la demie ne gene pas.
                           AND EXISTS (SELECT 1 FROM pg_catalog.generate_series(0, 51) w(n)
                                         CROSS JOIN LATERAL (SELECT private.hmc_instant(v.jour, v.heure, v.minute, v_d.fuseau_iana,
                                                                      w.n, pg_catalog.now()) AS debut OFFSET 0) c
                                        WHERE c.debut < s.ended_at
                                          AND s.started_at < c.debut + pg_catalog.make_interval(mins => v.duree))) AS pris,
             e.plafond IS NULL OR (coalesce((SELECT pg_catalog.sum(o.duree) FROM occupe o WHERE o.id = e.id), 0)
                                   + (SELECT pg_catalog.sum(v.duree) FROM voulu v)) / 60.0 > e.plafond AS plein,
             NOT EXISTS (SELECT 1 FROM voulu v
                          WHERE NOT app_private.creneau_couvert_par_disponibilites(
                                      e.id, v.jour, v.heure, v_d.fuseau_iana, v.minute + v.duree)) AS declare
        FROM ens e
    ), etat AS (
      SELECT l.id, l.nom, l.identifiant, CASE WHEN l.pris THEN 'pris' WHEN l.plein THEN 'heures_pleines'
                               WHEN l.declare THEN 'libre' ELSE 'hors_disponibilites' END AS etat FROM lu l
    )
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', x.id, 'nom', x.nom, 'identifiant', x.identifiant, 'etat', x.etat)
             ORDER BY pg_catalog.array_position(ARRAY['libre', 'hors_disponibilites', 'pris', 'heures_pleines'], x.etat),
                      pg_catalog.lower(x.nom), x.id)
      FROM etat x), '[]'::jsonb);
END;
$function$;

CREATE OR REPLACE FUNCTION public.demander_cours_individuel(p_eleve_id uuid, p_fuseau text, p_cle uuid, p_voeu jsonb, p_lu jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_voeu jsonb;
  v_int jsonb;
  v_sujet jsonb;
  v_codes text[];
  v_code text;
  v_fz text;
  v_offre jsonb := private.offre_individuelle();
  v_seances integer := (v_offre ->> 'seancesParSemaine')::integer;
  v_duree integer := (v_offre ->> 'dureeMinutes')::integer;
  v_prix bigint;
  v_jours smallint[]; v_heures smallint[]; v_minutes smallint[];
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_remplace uuid;
  v_nouveau uuid;
  v_reponse jsonb;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'VitrineNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR (p_fuseau IS NOT NULL AND private.moteur_fuseau_valide(p_fuseau) IS NULL) THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_voeu := private.vitrine_voeu_valide(p_voeu);

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('e', p_eleve_id, 'f', p_fuseau, 'v', v_voeu, 'l', p_lu)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'demander_cours_individuel' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_foyer := private.ge_foyer_de(p_eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve_id));
  PERFORM private.ge_verrouiller('eleve', p_eleve_id);

  -- Les memes conditions que pour une classe, lues au meme endroit.
  v_int := private.vitrine_cartes(p_eleve_id, p_fuseau, NULL);
  v_sujet := v_int -> 'sujet';
  v_fz := coalesce(private.moteur_fuseau_valide(v_voeu ->> 'fuseau'), v_sujet ->> 'fuseau');
  SELECT coalesce(pg_catalog.array_agg(e.x ->> 'code'), '{}'::text[]) INTO v_codes
    FROM pg_catalog.jsonb_array_elements(v_int -> 'prerequis') e(x);
  v_code := CASE
    WHEN 'ELEVE_NON_OFFICIEL' = ANY (v_codes) THEN 'eleve_non_officiel'
    WHEN 'DEJA_EN_CLASSE' = ANY (v_codes) THEN 'deja_en_classe'
    WHEN 'COMPTE_NON_VALIDE' = ANY (v_codes) THEN 'compte_non_valide'
    WHEN coalesce(private.dette_famille_ouverte(v_foyer), 0) > 0 THEN 'famille_en_dette'
    WHEN 'PHOTO_ENFANT_MANQUANTE' = ANY (v_codes) THEN 'photo_manquante'
    WHEN v_fz IS NULL THEN 'fuseau_inconnu'
    WHEN v_sujet ->> 'langue' IS NULL THEN 'langue_inconnue'
    WHEN v_voeu IS NULL THEN 'creneau_manquant'
    END;
  IF v_code IS NOT NULL THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, v_code, 'individuel');
  END IF;

  v_prix := CASE v_sujet ->> 'type_public' WHEN 'adulte' THEN (v_offre ->> 'prixAdulteMineur')::bigint
                                           ELSE (v_offre ->> 'prixEnfantMineur')::bigint END;
  -- L'offre lue doit etre celle d'aujourd'hui : jamais un prix, une duree ou un nombre de seances que la famille n'a pas vus.
  IF p_lu IS NULL OR pg_catalog.jsonb_typeof(p_lu) <> 'object'
     OR p_lu -> 'duree_minutes' IS DISTINCT FROM pg_catalog.to_jsonb(v_duree)
     OR p_lu -> 'seances_semaine' IS DISTINCT FROM pg_catalog.to_jsonb(v_seances)
     OR (coalesce(p_lu -> 'prix_mineur', 'null'::jsonb) <> 'null'::jsonb
         AND p_lu -> 'prix_mineur' IS DISTINCT FROM pg_catalog.to_jsonb(v_prix))
     -- Aucun prix montre (version des magasins) se dit : « prix_mineur » vide, jamais absent.
     OR NOT p_lu ? 'prix_mineur'
     -- Le prix accorde a l'eleve, quand l'ecran l'a lu ; un eleve mineur n'en recoit aucun.
     OR (p_lu ? 'prix_accorde_mineur' AND (public.app_role() = 'guardian' OR v_sujet ->> 'type_public' = 'adulte')
         AND p_lu -> 'prix_accorde_mineur' IS DISTINCT FROM coalesce(pg_catalog.to_jsonb(private.fac_prix_accorde(p_eleve_id,
               private.fac_mois_courant(), (private.fac_politique_au(private.fac_aujourdhui())).devise, v_prix)), 'null'::jsonb)) THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'offre_changee', 'individuel');
  END IF;

  SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour),
         pg_catalog.array_agg(q.minute::smallint ORDER BY q.jour)
    INTO v_jours, v_heures, v_minutes
    FROM (SELECT DISTINCT ON ((x ->> 'jour')::integer) (x ->> 'jour')::integer AS jour, (x ->> 'heure')::integer AS heure,
                 coalesce((x ->> 'minute')::integer, 0) AS minute
            FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
           ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, coalesce((x ->> 'minute')::integer, 0)) q;
  IF pg_catalog.cardinality(v_jours) <> v_seances
     OR pg_catalog.jsonb_array_length(v_voeu -> 'creneaux') <> v_seances THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'nombre_de_jours', 'individuel');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_minutes) x WHERE x <> 0) THEN
    v_minutes := NULL;
  END IF;

  -- Une seule demande vivante par eleve, comme pour une classe.
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d
   WHERE d.eleve_id = p_eleve_id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') FOR UPDATE;
  IF FOUND THEN
    IF v_d.etat <> 'envoyee' THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'demande_en_cours', 'individuel');
    END IF;
    IF v_d.format = 'individuel' AND v_d.jours = v_jours AND v_d.heures_locales = v_heures
       AND v_d.minutes_locales IS NOT DISTINCT FROM v_minutes AND v_d.fuseau_iana = v_fz THEN
      v_reponse := private.ge_reponse(true, 'deja_fait', '{}'::jsonb, pg_catalog.jsonb_build_object('demande', v_d.id));
      INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
      VALUES (v_acteur, p_cle, 'demander_cours_individuel', v_emp, v_reponse);
      RETURN v_reponse;
    END IF;
    PERFORM public.retirer_demande_horaire(p_eleve_id, 'remplacee_par_un_nouveau_choix');
    v_remplace := v_d.id;
  END IF;

  INSERT INTO public.demandes_horaires_famille
    (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, minutes_locales, source, format, duree_minutes,
     seances_semaine, prix_mineur)
  VALUES
    (p_eleve_id, v_sujet ->> 'type_public', v_sujet ->> 'langue', v_fz, v_jours, v_heures, v_minutes, 'personnalisee',
     'individuel', v_duree::smallint, v_seances::smallint, v_prix)
  RETURNING id INTO v_nouveau;
  UPDATE public.student_profiles
     SET format_souhaite = 'individuel',
         diagnostic_statut = CASE WHEN diagnostic_statut = 'non_requis' THEN 'a_planifier' ELSE diagnostic_statut END
   WHERE profile_id = p_eleve_id;

  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('demander_cours_individuel', v_acteur, 'eleve', p_eleve_id, v_foyer, 'fait', 'demande_envoyee',
          pg_catalog.jsonb_build_object('demande', v_nouveau, 'remplace', v_remplace, 'duree_minutes', v_duree,
            'seances_semaine', v_seances, 'prix_mineur', v_prix));
  PERFORM public.log_sensitive_access('cours_individuel_demande', 'demandes_horaires_famille', v_nouveau::text,
            pg_catalog.jsonb_build_object('eleve_id', p_eleve_id));
  v_reponse := private.ge_reponse(true, 'demande_envoyee', '{}'::jsonb,
                 pg_catalog.jsonb_build_object('demande', v_nouveau));
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'demander_cours_individuel', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;

-- L'empreinte ecrite dans le commentaire d'une fonction (F86) suit la fonction.
DO $emp$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT p.oid::pg_catalog.regprocedure AS f, pg_catalog.obj_description(p.oid, 'pg_proc') AS c,
                  pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid)) AS m
             FROM pg_catalog.pg_proc p
            WHERE p.oid = pg_catalog.to_regprocedure('public.courriel_depuis_notification()') LOOP
    IF v.c ~ 'md5_functiondef=[0-9a-f]{32};' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v.f,
        pg_catalog.regexp_replace(v.c, 'md5_functiondef=[0-9a-f]{32};', 'md5_functiondef=' || v.m || ';'));
    END IF;
  END LOOP;
END
$emp$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '41db0479989fb1e55a3c6dc4108d563b' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.formats_cours_foyer()')) IS DISTINCT FROM '9000ab6024312334788240b8749bf71f' THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.demander_cours_individuel(uuid,text,uuid,jsonb,jsonb)')) = '5210474aa03175efa8a5ac14f9fd9ed4' THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
