-- REPRENDRE, 1 sur 2 : le terrain (directeur, 24/12/2026 : « dire où la personne s'est arrêtée, dernière visite, et où
-- reprendre […] retenir le dernier document ouvert »).
-- La chaîne : docs/current/BIBLIOTHEQUE-VIVANTE/MOTEUR.md, partie 3.
--
-- Ce que fait ce fichier :
--   * private.lecture_affichages : la taille des mots et les dessins choisis, la grille ou la liste ;
--   * private.lecture_avec_un_parent : la place d'un enfant que son parent a fait avancer. Elle se dit ainsi tant que
--     l'enfant n'a pas lu seul depuis : la date retenue est alors celle de sa place, au même instant ;
--   * private.lecture_lecteur(uuid) : la personne dont on garde la place. Soi-même, ou un élève mineur de son foyer pour
--     un tuteur (« chez un parent, la place est celle de l'enfant », pilote, 24/12). Personne d'autre ;
--   * public.coran_lu_avec_un_parent(uuid) : pour l'enseignant de la classe, les élèves dont la page du Coran a été lue
--     avec un parent (pilote, 24/12 : « pour que l'enseignant ne la prenne pas pour une lecture de l'élève seul »). La même
--     garde que public.groupe_roster_enseignant, qui lui donne déjà cette page ;
--   * public.mes_donnees_export() : les places s'ajoutent à la copie que chacun peut demander.
--
-- Ce qui existait : `library_reading_position` attend les places depuis 0032, et personne ne les écrivait : celles des
-- livres restaient sur l'appareil. Le Coran d'un parent, d'un enseignant ou de la direction ne se gardait nulle part.
-- QUI VOIT QUOI : la personne ; le tuteur, pour ses enfants ; l'enseignant, ce mot de plus. Les droits des deux tables de
-- places ne changent pas.
-- UN COMPTE SUPPRIMÉ : son profil devient anonyme, comme aujourd'hui ; il ne reste qu'une page d'un livre, sans nom.
-- À L'INSTALLATION, aucune donnée ne change. Aucun mot d'effacement SQL, aucun réglage. Rejouée, elle s'arrête.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.lecture_affichages') IS NOT NULL THEN
    RAISE EXCEPTION 'reprendre 1 : déjà installée, rien n''est refait';
  END IF;
  -- Ce que ces fonctions appellent ou reprennent.
  IF pg_catalog.md5(pg_catalog.pg_get_functiondef('private.cahier_c1_peut_lire_classe(uuid)'::pg_catalog.regprocedure))
     <> '2d884d815e696c98f82ff2aeb0adb9a1' THEN
    RAISE EXCEPTION 'reprendre 1 : cahier_c1_peut_lire_classe a changé, rien n''est installé';
  END IF;
  IF pg_catalog.md5(pg_catalog.pg_get_functiondef('public.mes_donnees_export()'::pg_catalog.regprocedure))
     <> 'e965dc9ae2a2f61881ec701f60537e0b' THEN
    RAISE EXCEPTION 'reprendre 1 : mes_donnees_export a changé, rien n''est installé';
  END IF;
END;
$preflight$;

CREATE TABLE private.lecture_affichages (
  profile_id uuid PRIMARY KEY REFERENCES public.profiles (id),
  -- L'âge, les dessins d'une fille ou d'une femme, « Lecture et sens » : « adolescents|1|0 », comme sur l'appareil.
  mode text CHECK (mode ~ '^(enfants|adolescents|adultes)\|[01]\|[01]$'),
  bibliotheque text CHECK (bibliotheque IN ('grille', 'liste')),
  modifie_le timestamptz NOT NULL DEFAULT pg_catalog.now()
);
COMMENT ON TABLE private.lecture_affichages IS
  'REPRENDRE : comment chacun lit (taille des mots, dessins, grille ou liste). Par public.ma_lecture seulement.';
ALTER TABLE private.lecture_affichages ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.lecture_affichages FROM PUBLIC, anon, authenticated, service_role;

CREATE TABLE private.lecture_avec_un_parent (
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  resource_id uuid NOT NULL REFERENCES public.library_resource (id),
  -- La date de la place qu'un parent a fait avancer. Une lecture plus récente, de l'enfant seul, porte une autre date :
  -- ce mot tombe de lui-même, sans rien effacer.
  lu_le timestamptz NOT NULL,
  PRIMARY KEY (profile_id, resource_id)
);
COMMENT ON TABLE private.lecture_avec_un_parent IS
  'REPRENDRE : la place d''un enfant lue avec un parent. Écrite par public.ma_lecture seulement.';
ALTER TABLE private.lecture_avec_un_parent ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.lecture_avec_un_parent FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION private.lecture_lecteur(p_lecteur uuid)
RETURNS uuid
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_moi uuid := public.app_user_id();
BEGIN
  IF v_moi IS NULL OR NOT coalesce(public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'non autorise' USING ERRCODE = '42501';
  END IF;
  IF p_lecteur IS NULL OR p_lecteur = v_moi THEN
    RETURN v_moi;
  END IF;
  IF public.app_role() = 'guardian' AND EXISTS (
       SELECT 1 FROM public.profiles p JOIN public.student_profiles e ON e.profile_id = p.id
        WHERE p.id = p_lecteur AND p.deleted_at IS NULL AND e.deleted_at IS NULL AND e.student_type = 'minor'
          AND p.household_id IS NOT NULL AND p.household_id = public.app_household_id()) THEN
    RETURN p_lecteur;
  END IF;
  RAISE EXCEPTION 'non autorise' USING ERRCODE = '42501';
END;
$function$;
COMMENT ON FUNCTION private.lecture_lecteur(uuid) IS
  'REPRENDRE : soi-même, ou un élève mineur de son foyer pour un tuteur ; sinon 42501.';
REVOKE ALL ON FUNCTION private.lecture_lecteur(uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.coran_lu_avec_un_parent(p_groupe_id uuid)
RETURNS uuid[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $function$
  SELECT coalesce(pg_catalog.array_agg(m.student_id ORDER BY m.student_id), '{}'::uuid[])
    FROM public.groupe_membres m
   WHERE m.groupe_id = p_groupe_id AND m.left_at IS NULL
     AND private.cahier_c1_peut_lire_classe(p_groupe_id) AND public.app_role() = 'teacher' AND public.app_account_valid()
     AND EXISTS (
       SELECT 1 FROM private.lecture_avec_un_parent a
         JOIN public.library_resource r ON r.id = a.resource_id AND r.resource_type = 'quran'
         JOIN public.student_reading_position rp ON rp.student_profile_id = a.profile_id AND rp.updated_at = a.lu_le
        WHERE a.profile_id = m.student_id);
$function$;
COMMENT ON FUNCTION public.coran_lu_avec_un_parent(uuid) IS
  'REPRENDRE : les élèves d''une classe dont la page du Coran a été lue avec un parent. Leur enseignant ; sinon vide.';
REVOKE ALL ON FUNCTION public.coran_lu_avec_un_parent(uuid) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.coran_lu_avec_un_parent(uuid) TO authenticated;

-- La copie de ses données : le corps lu en base est repris avec deux rubriques de plus.
DO $export$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.mes_donnees_export()'::pg_catalog.regprocedure);
  v_ancre constant text := E'    ''disponibilites'', coalesce((';
BEGIN
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, '')) <> pg_catalog.length(v_ancre) THEN
    RAISE EXCEPTION 'mes_donnees_export : phrase d''ancrage introuvable ou répétée';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre,
    E'    ''places_de_lecture'', coalesce((SELECT pg_catalog.jsonb_agg(\n'
    || E'                 pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(\n'
    || E'                   ''profil_id'', lp.profile_id, ''document'', lr.title, ''endroit'', lp.section_id,\n'
    || E'                   ''sourate'', lp.sourate, ''verset'', lp.ayah, ''lu_le'', lp.vue_le))\n'
    || E'                 ORDER BY lp.profile_id, lp.vue_le)\n'
    || E'                 FROM public.library_reading_position lp\n'
    || E'                 JOIN public.library_resource lr ON lr.id = lp.resource_id\n'
    || E'                WHERE lp.profile_id = ANY (v_ids)), ''[]''::jsonb),\n'
    || E'    ''lectures_avec_un_parent'', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(\n'
    || E'                 ''profil_id'', la.profile_id, ''document'', lr.title, ''lu_le'', la.lu_le)\n'
    || E'                 ORDER BY la.profile_id, la.lu_le)\n'
    || E'                 FROM private.lecture_avec_un_parent la\n'
    || E'                 JOIN public.library_resource lr ON lr.id = la.resource_id\n'
    || E'                WHERE la.profile_id = ANY (v_ids)), ''[]''::jsonb),\n'
    || v_ancre);
END
$export$;

DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.coran_lu_avec_un_parent(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.coran_lu_avec_un_parent(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.lecture_lecteur(uuid)', 'EXECUTE')
     OR pg_catalog.has_table_privilege('authenticated', 'private.lecture_affichages', 'SELECT, INSERT, UPDATE')
     OR pg_catalog.has_table_privilege('authenticated', 'private.lecture_avec_un_parent', 'SELECT, INSERT, UPDATE')
     OR (SELECT pg_catalog.count(*) FROM pg_catalog.pg_class c
          WHERE c.relrowsecurity AND c.oid IN ('private.lecture_affichages'::pg_catalog.regclass,
                                               'private.lecture_avec_un_parent'::pg_catalog.regclass)) <> 2
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.mes_donnees_export()'::pg_catalog.regprocedure),
                          '''lectures_avec_un_parent''') = 0 THEN
    RAISE EXCEPTION 'reprendre 1 : droits ou copie des données inattendus, rien n''est installé';
  END IF;
END;
$postflight$;
