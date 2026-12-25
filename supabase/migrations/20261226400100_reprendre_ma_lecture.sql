-- REPRENDRE, 2 sur 2 : la place lue et l'affichage suivent la personne d'un appareil à l'autre. Le terrain, qui voit quoi
-- et ce qui arrive à un compte supprimé : 20261226400000. La chaîne : docs/current/BIBLIOTHEQUE-VIVANTE/MOTEUR.md, partie 3.
--
-- Ce que fait ce fichier : public.ma_lecture(...) reçoit les places lues sur l'appareil, rend celles du compte, et celles
-- de ses enfants pour un tuteur. La lecture la plus récente gagne. Sans rien recevoir, elle ne fait que lire.
-- À L'INSTALLATION, aucune donnée ne change. Aucun mot d'effacement SQL, aucun réglage. Rejouée, elle s'arrête.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.lecture_avec_un_parent') IS NULL THEN
    RAISE EXCEPTION 'reprendre 2 : 20261226400000 manque, rien n''est installé';
  END IF;
  IF pg_catalog.to_regprocedure('public.ma_lecture(jsonb,text,text,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'reprendre 2 : déjà installée, rien n''est refait';
  END IF;
  -- Ce que la fonction appelle.
  PERFORM 'private.n4_ressource_lisible(uuid)'::pg_catalog.regprocedure;
END;
$preflight$;

-- La lecture d'une personne : ses places, la plus récente d'abord (un document que l'appelant ne voit plus n'y est pas, sa
-- place l'attend), et son affichage. Avant le premier choix, l'âge du profil : un tuteur est un adulte ; d'un enseignant,
-- rien n'est dit.
CREATE FUNCTION private.lecture_de(p_lecteur uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'lecteur', p.id, 'prenom', p.first_name,
    'places', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
               'ressource', x.ressource, 'le', x.le, 'endroit', x.endroit, 'sourate', x.sourate, 'verset', x.verset,
               'page', x.page, 'zoom', x.zoom,
               'avec_un_parent', CASE WHEN EXISTS (
                 SELECT 1 FROM private.lecture_avec_un_parent a
                  WHERE a.profile_id = p.id AND a.resource_id = x.ressource AND a.lu_le = x.le) THEN true END))
             ORDER BY x.le DESC, x.ressource)
        FROM (
          SELECT lp.resource_id AS ressource, lp.vue_le AS le, lp.section_id AS endroit, lp.sourate, lp.ayah AS verset,
                 NULL::integer AS page, NULL::real AS zoom
            FROM public.library_reading_position lp JOIN public.library_resource r ON r.id = lp.resource_id
           WHERE lp.profile_id = p.id AND NOT (e.profile_id IS NOT NULL AND r.resource_type = 'quran')
          UNION ALL
          SELECT r.id, rp.updated_at, NULL, rp.sourate, rp.verset, rp.page_mushaf, rp.zoom_level
            FROM public.student_reading_position rp
            JOIN public.mushaf m ON m.id = rp.mushaf_id AND m.code = 'madina-hafs-604'
            JOIN public.library_resource r ON r.resource_type = 'quran'
           WHERE rp.student_profile_id = p.id
        ) x WHERE private.n4_ressource_lisible(x.ressource)), '[]'::jsonb),
    'mode', (SELECT a.mode FROM private.lecture_affichages a WHERE a.profile_id = p.id),
    'age', CASE WHEN e.cohorte IN ('enfant_6_9', 'enfant_10_13') THEN 'enfants'
                WHEN e.cohorte = 'ado_14_17' THEN 'adolescents'
                WHEN e.cohorte = 'adulte_18_plus' OR e.student_type = 'autonomous' OR p.role = 'guardian' THEN 'adultes' END,
    'femme', p.gender = 'female')
    FROM public.profiles p LEFT JOIN public.student_profiles e ON e.profile_id = p.id AND e.deleted_at IS NULL
   WHERE p.id = p_lecteur;
$function$;
COMMENT ON FUNCTION private.lecture_de(uuid) IS
  'REPRENDRE : les places et l''affichage d''une personne, pour public.ma_lecture seulement.';
REVOKE ALL ON FUNCTION private.lecture_de(uuid) FROM PUBLIC, anon, authenticated, service_role;

-- p_places : [{ressource, le, endroit}] pour un livre de l'académie (la partie, les pages, la leçon et la ligne, comme sur
-- l'appareil) ; [{ressource, le, sourate, verset, page, zoom}] pour le Coran ; [{ressource, le}] pour un document qui
-- s'ouvre ailleurs : on retient seulement qu'il a été ouvert.
-- p_mode : l'affichage des livres du lecteur. p_bibliotheque : la grille ou la liste, de la personne connectée.
CREATE FUNCTION public.ma_lecture(
  p_places jsonb DEFAULT '[]'::jsonb, p_mode text DEFAULT NULL, p_bibliotheque text DEFAULT NULL, p_lecteur uuid DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_moi uuid := public.app_user_id();
  v_lecteur uuid := private.lecture_lecteur(p_lecteur);
  v_eleve boolean := EXISTS (
    SELECT 1 FROM public.student_profiles e WHERE e.profile_id = v_lecteur AND e.deleted_at IS NULL);
BEGIN
  IF p_places IS NULL OR pg_catalog.jsonb_typeof(p_places) <> 'array' OR pg_catalog.jsonb_array_length(p_places) > 50
     OR p_mode !~ '^(enfants|adolescents|adultes)\|[01]\|[01]$' OR p_bibliotheque NOT IN ('grille', 'liste') THEN
    RAISE EXCEPTION 'lecture illisible' USING ERRCODE = '22023';
  END IF;

  IF pg_catalog.jsonb_array_length(p_places) > 0 THEN
    -- Un document que la personne ne voit pas, un verset qui n'existe pas, un endroit illisible : rien ne se garde. Une
    -- date du futur est ramenée à maintenant.
    WITH garde AS (
      INSERT INTO public.library_reading_position AS lp
             (profile_id, resource_id, type_ancrage, section_id, sourate, ayah, fraction, vue_le)
      SELECT DISTINCT ON (g.ressource)
             v_lecteur, g.ressource,
             CASE WHEN g.endroit IS NOT NULL THEN 'section' WHEN g.sourate IS NOT NULL THEN 'ayah'
                  ELSE 'fraction' END::public.type_ancrage_contenu,
             g.endroit, g.sourate, g.verset,
             CASE WHEN g.endroit IS NULL AND g.sourate IS NULL THEN 0 END,
             least(g.le, pg_catalog.now())
        FROM pg_catalog.jsonb_to_recordset(p_places)
               AS g(ressource uuid, le timestamptz, endroit text, sourate integer, verset integer)
        JOIN public.library_resource r ON r.id = g.ressource
       WHERE g.le IS NOT NULL AND private.n4_ressource_lisible(r.id)
         AND CASE WHEN r.resource_type = 'quran'
                  THEN NOT v_eleve AND g.endroit IS NULL AND EXISTS (
                         SELECT 1 FROM public.sourate s
                          WHERE s.numero = g.sourate AND g.verset BETWEEN 1 AND s.nombre_versets)
                  ELSE g.sourate IS NULL AND g.verset IS NULL AND coalesce(
                         g.endroit ~ '^[a-z]{2,20}\|[a-z-]{2,40}(@[0-9a-f]{8})?\|[0-9]{1,4}(\|[0-9]{1,4}){3}$', true) END
       ORDER BY g.ressource, g.le DESC
      ON CONFLICT (profile_id, resource_id) DO UPDATE
         SET type_ancrage = excluded.type_ancrage, resource_version_id = NULL, page = NULL, section_id = excluded.section_id,
             sourate = excluded.sourate, ayah = excluded.ayah, fraction = excluded.fraction, vue_le = excluded.vue_le
       WHERE excluded.vue_le > lp.vue_le
      RETURNING lp.resource_id, lp.vue_le)
    -- Un parent lisait avec son enfant : la place qui vient de changer le dit.
    INSERT INTO private.lecture_avec_un_parent AS a (profile_id, resource_id, lu_le)
    SELECT v_lecteur, g.resource_id, g.vue_le FROM garde g WHERE v_lecteur <> v_moi
    ON CONFLICT (profile_id, resource_id) DO UPDATE SET lu_le = excluded.lu_le;

    -- Le Coran d'un élève garde sa place d'avant, au même endroit. Sans `zoom` (un parent qui lit avec lui), sa taille ne
    -- bouge pas.
    IF v_eleve THEN
      WITH garde AS (
        INSERT INTO public.student_reading_position AS rp
               (student_profile_id, mushaf_id, page_mushaf, sourate, verset, zoom_level, updated_at)
        SELECT v_lecteur, m.id, g.page, g.sourate, g.verset,
               least(greatest(coalesce(g.zoom, d.zoom_level, 1), 0.5), 4), least(g.le, pg_catalog.now())
          FROM pg_catalog.jsonb_to_recordset(p_places)
                 AS g(ressource uuid, le timestamptz, sourate integer, verset integer, page integer, zoom real)
          JOIN public.library_resource r ON r.id = g.ressource AND r.resource_type = 'quran'
          JOIN public.mushaf m ON m.code = 'madina-hafs-604' AND m.deleted_at IS NULL
          LEFT JOIN public.student_reading_position d ON d.student_profile_id = v_lecteur AND d.mushaf_id = m.id
         WHERE g.le IS NOT NULL AND private.n4_ressource_lisible(r.id) AND g.page BETWEEN 1 AND m.nombre_pages
           AND EXISTS (SELECT 1 FROM public.sourate s
                        WHERE s.numero = g.sourate AND g.verset BETWEEN 1 AND s.nombre_versets)
         ORDER BY g.le DESC
         LIMIT 1
        ON CONFLICT (student_profile_id, mushaf_id) DO UPDATE
           SET page_mushaf = excluded.page_mushaf, sourate = excluded.sourate, verset = excluded.verset,
               zoom_level = excluded.zoom_level, updated_at = excluded.updated_at
         WHERE excluded.updated_at > rp.updated_at
        RETURNING rp.updated_at)
      INSERT INTO private.lecture_avec_un_parent AS a (profile_id, resource_id, lu_le)
      SELECT v_lecteur, r.id, g.updated_at FROM garde g JOIN public.library_resource r ON r.resource_type = 'quran'
       WHERE v_lecteur <> v_moi
      ON CONFLICT (profile_id, resource_id) DO UPDATE SET lu_le = excluded.lu_le;
    END IF;
  END IF;

  IF p_mode IS NOT NULL THEN
    INSERT INTO private.lecture_affichages AS a (profile_id, mode) VALUES (v_lecteur, p_mode)
    ON CONFLICT (profile_id) DO UPDATE SET mode = excluded.mode, modifie_le = excluded.modifie_le
     WHERE a.mode IS DISTINCT FROM excluded.mode;
  END IF;
  IF p_bibliotheque IS NOT NULL THEN
    INSERT INTO private.lecture_affichages AS a (profile_id, bibliotheque) VALUES (v_moi, p_bibliotheque)
    ON CONFLICT (profile_id) DO UPDATE SET bibliotheque = excluded.bibliotheque, modifie_le = excluded.modifie_le
     WHERE a.bibliotheque IS DISTINCT FROM excluded.bibliotheque;
  END IF;

  RETURN private.lecture_de(v_lecteur) || pg_catalog.jsonb_build_object(
    'bibliotheque', (SELECT a.bibliotheque FROM private.lecture_affichages a WHERE a.profile_id = v_moi),
    -- Ceux avec qui la personne peut lire : les élèves mineurs du foyer d'un tuteur, avec leur place.
    'enfants', CASE WHEN v_lecteur = v_moi THEN coalesce((
      SELECT pg_catalog.jsonb_agg(private.lecture_de(p.id) ORDER BY p.first_name, p.id)
        FROM public.profiles p JOIN public.student_profiles e ON e.profile_id = p.id
       WHERE public.app_role() = 'guardian' AND p.household_id = public.app_household_id() AND p.deleted_at IS NULL
         AND e.deleted_at IS NULL AND e.student_type = 'minor'), '[]'::jsonb) END);
END;
$function$;
COMMENT ON FUNCTION public.ma_lecture(jsonb, text, text, uuid) IS
  'REPRENDRE : les places et l''affichage du compte connecté, ou d''un enfant de son foyer. Sans rien recevoir, elle lit.';
REVOKE ALL ON FUNCTION public.ma_lecture(jsonb, text, text, uuid) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.ma_lecture(jsonb, text, text, uuid) TO authenticated;

DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.ma_lecture(jsonb,text,text,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.lecture_de(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.ma_lecture(jsonb,text,text,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'reprendre 2 : droits inattendus, rien n''est installé';
  END IF;
END;
$postflight$;
