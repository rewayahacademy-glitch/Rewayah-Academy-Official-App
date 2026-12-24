-- L'élève et sa famille lisent l'enseignant qui donne vraiment la séance (pilote, 24/12/2026) : mes_seances_v rend
-- toujours l'enseignant prévu (sessions.teacher_id), alors qu'un remplaçant peut donner le cours.
--   * public.enseignant_remplacant_seance(séance) : le remplaçant de la séance (règle unique, private.c29_enseignant_effectif_session),
--     NULL quand l'enseignant prévu la donne, et NULL pour qui n'est pas de la séance ;
--   * public.mes_seances_v : quatre colonnes de plus, en dernière position : remplacant_id, remplacant_first_name,
--     remplacant_immutable_id, remplacant_titre. Les colonnes d'avant ne changent pas ; qui lit quoi non plus ;
--   * public.whatsapp_modeles_eleve : le message « absence » n'est plus proposé pour un cours que l'enseignant n'a pas tenu,
--     ou arrêté par une panne : l'enfant n'a rien manqué.
-- Aucune donnée écrite. Les corps repartent de ceux de la production (empreintes ci-dessous). Rejouable.

CREATE OR REPLACE FUNCTION public.enseignant_remplacant_seance(p_session_id uuid)
RETURNS uuid
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role public.app_role := public.app_role();
  v_titulaire uuid;
  v_effectif uuid;
BEGIN
  SELECT s.teacher_id INTO v_titulaire FROM public.sessions s WHERE s.id = p_session_id AND s.deleted_at IS NULL;
  -- Sans remplacement, rien à chercher : le cas de presque toutes les séances.
  IF v_titulaire IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = p_session_id) THEN
    RETURN NULL;
  END IF;
  v_effectif := private.c29_enseignant_effectif_session(p_session_id);
  IF v_effectif IS NULL OR v_effectif = v_titulaire THEN
    RETURN NULL;
  END IF;
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_account_valid() AND (
       v_role = ANY (ARRAY['admin', 'controller']::public.app_role[])
       OR v_uid IN (v_titulaire, v_effectif)
       OR EXISTS (SELECT 1 FROM public.session_participants sp
                   WHERE sp.session_id = p_session_id AND sp.role = 'student' AND sp.deleted_at IS NULL
                     AND (sp.profile_id = v_uid
                          OR v_role = 'guardian' AND public.est_du_foyer(sp.profile_id)))), false) THEN
    RETURN NULL;
  END IF;
  RETURN v_effectif;
END;
$function$;
COMMENT ON FUNCTION public.enseignant_remplacant_seance(uuid) IS
  'Le remplaçant qui donne la séance (private.c29_enseignant_effectif_session) ; NULL quand l''enseignant prévu la donne, ou pour qui n''est pas de la séance.';
REVOKE ALL ON FUNCTION public.enseignant_remplacant_seance(uuid) FROM PUBLIC, anon;
-- agent_ro (Praxis en lecture) lit déjà la vue : il exécute ce qu'elle appelle.
GRANT EXECUTE ON FUNCTION public.enseignant_remplacant_seance(uuid) TO authenticated, service_role, agent_ro;

DO $vue$
DECLARE
  v_def text := pg_catalog.pg_get_viewdef('public.mes_seances_v'::pg_catalog.regclass);
  v_colonnes constant text := $a$ AS motif_annulation_code
   FROM (((((sessions s$a$;
  v_jointures constant text := $a$     LEFT JOIN groupes cl ON ((cl.id = s.groupe_id)))
  WHERE$a$;
  v_ancre text;
BEGIN
  IF pg_catalog.strpos(v_def, 'enseignant_remplacant_seance') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> 'dd1757c79439fe513a83981daa4641dd' THEN
    RAISE EXCEPTION 'mes_seances_v a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  FOREACH v_ancre IN ARRAY ARRAY[v_colonnes, v_jointures] LOOP
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) <> 2 THEN
      RAISE EXCEPTION 'mes_seances_v : ancre inattendue (%)', v_ancre;
    END IF;
  END LOOP;
  v_def := pg_catalog.replace(v_def, v_colonnes, $a$ AS motif_annulation_code,
    rempl.id AS remplacant_id,
        CASE
            WHEN public.agent_identite_masquee() THEN rempl.immutable_id
            ELSE rempl.first_name
        END AS remplacant_first_name,
    rempl.immutable_id AS remplacant_immutable_id,
    -- Titre non saisi : celui de son genre, jamais « Sayyid » pour une enseignante.
    coalesce(remplt.titre, CASE rempl.gender WHEN 'female' THEN 'sayyida' WHEN 'male' THEN 'sayyid' END) AS remplacant_titre
   FROM (((((sessions s$a$);
  v_def := pg_catalog.replace(v_def, v_jointures, $a$     LEFT JOIN groupes cl ON ((cl.id = s.groupe_id)))
     LEFT JOIN public.profiles rempl ON rempl.id = public.enseignant_remplacant_seance(s.id) AND rempl.deleted_at IS NULL
     LEFT JOIN public.teacher_profiles remplt ON remplt.profile_id = rempl.id AND remplt.deleted_at IS NULL
  WHERE$a$);
  EXECUTE 'CREATE OR REPLACE VIEW public.mes_seances_v WITH (security_barrier = true) AS ' || v_def;
END
$vue$;

DO $whatsapp$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.whatsapp_modeles_eleve(uuid,text)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre constant text := $a$     AND s.status IN ('ended', 'teacher_absent', 'student_absent', 'tech_failure')
     AND public.etat_presence(s.id, p_eleve)::text = 'absente'$a$;
  v_neuf constant text := $a$     -- Un cours que l'enseignant n'a pas tenu, ou arrêté par une panne, n'est pas une absence de l'élève (24/12/2026).
     AND s.status IN ('ended', 'student_absent')
     AND public.etat_presence(s.id, p_eleve)::text = 'absente'$a$;
BEGIN
  IF pg_catalog.strpos(v_def, v_neuf) > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> '18be666f416cfd3e36ab71fb7a910f3f' THEN
    RAISE EXCEPTION 'whatsapp_modeles_eleve a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) <> 2 THEN
    RAISE EXCEPTION 'whatsapp_modeles_eleve : ancre inattendue';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre, v_neuf);
END
$whatsapp$;
