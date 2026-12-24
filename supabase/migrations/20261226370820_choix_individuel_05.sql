DO $m$ DECLARE t text := $charge$
-- Une classe ne prend jamais une demande individuelle.
CREATE OR REPLACE FUNCTION public.creer_classe_depuis_regroupement(p_regroupement_id uuid, p_cle_idempotence uuid, p_libelle text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_type text;
  v_langue text;
  v_fuseau text;
  v_jours smallint[];
  v_heures smallint[];
  v_genre text;
  v_niveau text;
  v_quota integer;
  v_groupe uuid;
  v_student uuid;
  v_count integer;
BEGIN
  IF NOT coalesce(
       private.a_capacite('classes.gerer'),
       false
     ) THEN
    RAISE EXCEPTION 'creation_classe_non_autorisee'
      USING ERRCODE = '42501';
  END IF;
  IF p_regroupement_id IS NULL
     OR p_cle_idempotence IS NULL THEN
    RAISE EXCEPTION 'parametres_creation_classe_invalides'
      USING ERRCODE = '22023';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('classe-idempotence:' || p_cle_idempotence::text, 0)
  );

  SELECT c.groupe_id INTO v_groupe
    FROM public.demandes_horaires_creation_classe c
   WHERE c.cle_idempotence = p_cle_idempotence;
  IF FOUND THEN
    IF EXISTS (
      SELECT 1 FROM public.demandes_horaires_creation_classe c
       WHERE c.cle_idempotence = p_cle_idempotence
         AND c.regroupement_id = p_regroupement_id::text
    ) THEN
      RETURN v_groupe;
    END IF;
    RAISE EXCEPTION 'cle_idempotence_deja_utilisee';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('regroupement-c11bis:' || p_regroupement_id::text, 0)
  );

  SELECT
    d.type_public,
    d.langue_code,
    CASE p.gender WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END,
    d.niveau_declare,
    d.fuseau_iana,
    d.jours,
    d.heures_locales,
    CASE d.type_public
      WHEN 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
      ELSE public.app_config_int('groupe.capacite_enfant', 5)
    END
  INTO v_type, v_langue, v_genre, v_niveau, v_fuseau, v_jours, v_heures, v_quota
  FROM public.demandes_horaires_famille d
  JOIN public.profiles p ON p.id = d.eleve_id
  JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id
  JOIN public.cohortes_age c ON c.code = sp.cohorte AND c.type_public = d.type_public
  JOIN public.langues_cours l ON l.code = sp.langue_cours AND l.code = d.langue_code
  JOIN public.households h ON h.id = p.household_id
  WHERE d.etat = 'envoyee' AND d.format = 'classe'
    AND p.gender IN ('male', 'female')
    AND sp.niveau_declare = d.niveau_declare
    AND d.niveau_declare IN (
      'debut_lettres', 'lettres_avec_aide', 'lecture_lente',
      'lecture_courante', 'memorisation_partielle'
    )
    AND public.c11bis_id_regroupement(public.c11bis_cle_regroupement(
      d.type_public, d.langue_code, d.jours, d.heures_locales, d.fuseau_iana,
      CASE p.gender WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END,
      d.niveau_declare
    )) = p_regroupement_id
    AND p.deleted_at IS NULL
    AND p.account_status IN ('active', 'provisional_active')
    AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
    AND h.status = 'active' AND h.deleted_at IS NULL
    AND sp.deleted_at IS NULL
    AND c.actif AND l.actif
    AND NOT EXISTS (
      SELECT 1 FROM public.groupe_membres gm
       WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL
    )
  ORDER BY d.created_at, d.id
  LIMIT 1
  FOR UPDATE OF d;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'regroupement_introuvable';
  END IF;

  SELECT count(*)::integer INTO v_count
    FROM public.demandes_horaires_famille d
    JOIN public.profiles p ON p.id = d.eleve_id
    JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id
    JOIN public.cohortes_age c ON c.code = sp.cohorte AND c.type_public = d.type_public
    JOIN public.langues_cours l ON l.code = sp.langue_cours AND l.code = d.langue_code
    JOIN public.households h ON h.id = p.household_id
   WHERE d.etat = 'envoyee' AND d.format = 'classe'
     AND p.gender = (CASE v_genre WHEN 'hommes' THEN 'male' WHEN 'femmes' THEN 'female' END)::public.gender
     AND d.type_public = v_type
     AND d.langue_code = v_langue
     AND d.niveau_declare = v_niveau
     AND sp.niveau_declare = d.niveau_declare
     AND public.c11bis_id_regroupement(public.c11bis_cle_regroupement(
       d.type_public, d.langue_code, d.jours, d.heures_locales, d.fuseau_iana,
       v_genre, d.niveau_declare
     )) = p_regroupement_id
     AND p.deleted_at IS NULL
     AND p.account_status IN ('active', 'provisional_active')
     AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
     AND h.status = 'active' AND h.deleted_at IS NULL
     AND sp.deleted_at IS NULL AND c.actif AND l.actif
     AND NOT EXISTS (
       SELECT 1 FROM public.groupe_membres gm
        WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL
     );

  IF v_count < v_quota THEN
    RAISE EXCEPTION 'regroupement_incoherent';
  END IF;

  INSERT INTO public.groupes
    (teacher_id, etat, type_public, seuil_max, libelle, weekday, hour_local,
     timezone_iana, langue_code, genre_public, niveau)
  VALUES
    (NULL, 'en_attente_enseignant', v_type, v_quota, nullif(btrim(p_libelle), ''),
     v_jours[1], v_heures[1], v_fuseau, v_langue, v_genre, v_niveau)
  RETURNING id INTO v_groupe;

  FOR v_count IN 1..cardinality(v_jours) LOOP
    INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local)
    VALUES (v_groupe, v_jours[v_count], v_heures[v_count])
    ON CONFLICT (groupe_id, weekday, hour_local) DO NOTHING;
  END LOOP;

  FOR v_student IN
    SELECT d.eleve_id
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id
      JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id
      JOIN public.cohortes_age c ON c.code = sp.cohorte AND c.type_public = d.type_public
      JOIN public.langues_cours l ON l.code = sp.langue_cours AND l.code = d.langue_code
      JOIN public.households h ON h.id = p.household_id
     WHERE d.etat = 'envoyee' AND d.format = 'classe'
       AND p.gender = (CASE v_genre WHEN 'hommes' THEN 'male' WHEN 'femmes' THEN 'female' END)::public.gender
       AND d.type_public = v_type AND d.langue_code = v_langue
       AND d.niveau_declare = v_niveau AND sp.niveau_declare = d.niveau_declare
       AND public.c11bis_id_regroupement(public.c11bis_cle_regroupement(
         d.type_public, d.langue_code, d.jours, d.heures_locales, d.fuseau_iana,
         v_genre, d.niveau_declare
       )) = p_regroupement_id
       AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND h.status = 'active' AND h.deleted_at IS NULL
       AND sp.deleted_at IS NULL AND c.actif AND l.actif
       AND NOT EXISTS (
         SELECT 1 FROM public.groupe_membres gm
          WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL
       )
     ORDER BY d.created_at, d.id
     LIMIT v_quota
     FOR UPDATE OF d
  LOOP
    PERFORM private.fratrie_verifier(v_groupe, v_student);
    IF EXISTS (SELECT 1 FROM pg_catalog.unnest(private.ge_placement_refus(v_student, v_groupe)) AS r
                WHERE r <> 'eleve_non_officiel') THEN
      RAISE EXCEPTION 'placement refuse : %', (SELECT r FROM pg_catalog.unnest(private.ge_placement_refus(v_student, v_groupe)) AS r
                                                WHERE r <> 'eleve_non_officiel' LIMIT 1)
        USING ERRCODE = 'P0001';
    END IF;
    INSERT INTO public.groupe_membres (groupe_id, student_id)
    VALUES (v_groupe, v_student);
    UPDATE public.demandes_horaires_famille
       SET etat = 'classe_validee', groupe_id = v_groupe, updated_at = pg_catalog.now()
     WHERE eleve_id = v_student AND etat = 'envoyee' AND format = 'classe';
  END LOOP;

  IF (SELECT count(*) FROM public.groupe_membres
       WHERE groupe_id = v_groupe AND left_at IS NULL) < v_quota THEN
    RAISE EXCEPTION 'regroupement_incoherent';
  END IF;

  INSERT INTO public.demandes_horaires_creation_classe
    (cle_idempotence, regroupement_id, groupe_id, cree_par)
  VALUES (p_cle_idempotence, p_regroupement_id::text, v_groupe, auth.uid());

  PERFORM public.log_sensitive_access(
    'classe_creee_depuis_regroupement', 'groupes', v_groupe::text,
    pg_catalog.jsonb_build_object(
      'regroupement_id', p_regroupement_id,
      'genre_public', v_genre,
      'niveau', v_niveau
    )
  );

  IF pg_catalog.to_regclass('public.notifications') IS NOT NULL THEN
    EXECUTE $sql$
      INSERT INTO public.notifications
        (destinataire, foyer_id, evenement, params, destination)
      SELECT DISTINCT h.primary_guardian_id, h.id, 'classe_validee',
             pg_catalog.jsonb_build_object('groupe_id', $1), '/tuteur/demandes'
        FROM public.groupe_membres gm
        JOIN public.profiles p ON p.id = gm.student_id
        JOIN public.households h ON h.id = p.household_id
       WHERE gm.groupe_id = $1
         AND gm.left_at IS NULL
         AND h.primary_guardian_id IS NOT NULL
    $sql$ USING v_groupe;
  END IF;

  RETURN v_groupe;
END;
$function$;

-- Les enseignants libres, pour la duree demandee.
CREATE OR REPLACE FUNCTION private.cy_enseignants(p_demandes uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  r record;
  v_nb jsonb;
  v_res jsonb := '{}'::jsonb;
BEGIN
  IF p_demandes IS NULL OR pg_catalog.cardinality(p_demandes) = 0 THEN
    RETURN v_res;
  END IF;
  FOR r IN
    SELECT (pg_catalog.array_agg(d.eleve_id ORDER BY d.eleve_id))[1] AS rep,
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'jeton', d.id::text, 'langue', d.langue_code, 'groupe', NULL,
             'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'jour', d.jours[i], 'heure', d.heures_locales[i],
                                   'duree', coalesce(d.duree_minutes::integer, app_private.duree_seance_minutes(NULL, d.type_public)), 'fuseau', d.fuseau_iana))
                            FROM pg_catalog.generate_subscripts(d.jours, 1) i))) AS cartes
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id
      JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
     WHERE d.id = ANY (p_demandes) AND p.gender IS NOT NULL AND sp.cohorte IS NOT NULL
     GROUP BY p.gender, sp.cohorte
  LOOP
    v_nb := coalesce(private.of_nombres_cartes(r.rep, r.cartes), '{}'::jsonb);
    SELECT v_res || coalesce(pg_catalog.jsonb_object_agg(x.key, (x.value ->> 'nb_enseignants')::integer), '{}'::jsonb)
      INTO v_res
      FROM pg_catalog.jsonb_each(v_nb) x;
  END LOOP;
  RETURN v_res;
END;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '2728c56b23351218c458c1f91724d269' THEN RAISE EXCEPTION 'morceau 5 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.regroupements_demandes_horaires_admin()')) IS DISTINCT FROM 'a7ffb21e6795afeb532cc1a0c7d1ed26' THEN
  RAISE EXCEPTION 'morceau 5 : le morceau 4 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.cy_enseignants(uuid[])')) = 'e313c80619e047a24fc752f99b56cdce' THEN
  RAISE EXCEPTION 'morceau 5 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
