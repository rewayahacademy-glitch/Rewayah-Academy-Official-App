DO $m$ DECLARE t text := $charge$
-- 4. Le jeton de la direction : toutes les salles, a la meme heure que l'enseignant, une identite par personne.
DO $retouches$
DECLARE
  f regprocedure := 'public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure;
BEGIN
  PERFORM private.lot1_inserer(f, 'where p.id = p_profile_id and p.role = ''teacher'') then',
                               'where p.id = p_profile_id and p.role in (''teacher'', ''admin'')) then');
  -- Elle donne ce cours : elle en est l'enseignant effectif, avec les memes droits et la meme presence.
  PERFORM private.lot1_inserer(f, '  if v_seance.session_type in (''entretien'', ''reunion'') then',
    '  if v_role in (''admin_visible'', ''admin_masked'') and v_seance.session_type in (''standard'', ''child'')
     and private.c29_enseignant_effectif_session(p_session_id) = p_profile_id then
    v_role := ''teacher'';
  end if;
  if v_seance.session_type in (''entretien'', ''reunion'') then');
  PERFORM private.lot1_inserer(f, '       v_role = ''teacher'') then', '       v_role in (''teacher'', ''admin_visible'')) then');
  PERFORM private.lot1_inserer(f, 'v_identite := ''Administration Rewayah'';', 'v_identite := ''direction-'' || p_profile_id::text;');
  -- can_moderate reste a qui tient le cours ; can_intervene : couper un micro, une camera, faire sortir un eleve.
  PERFORM private.lot1_inserer(f, '''can_moderate'', v_role = ''teacher''',
    '''can_moderate'', v_role = ''teacher'', ''can_intervene'', v_role in (''teacher'', ''admin_visible'')');
  -- La salle nomme Direction quand c'est elle qui donne le cours.
  PERFORM private.lot1_inserer(f, '    ''role'', v_role,
    ''ttl_seconds''', '    ''role'', v_role,
    ''direction'', v_role = ''admin_visible'' or (v_role = ''teacher'' and private.est_direction(p_profile_id)),
    ''ttl_seconds''');

  f := 'public.entrer_observation(uuid,text)'::regprocedure;
  -- L'entree visible ouvre toutes les salles ; regarder sans etre vu garde la regle du cours d'une enseignante.
  PERFORM private.lot1_inserer(f, '  if v_role in (''admin_masked'', ''admin_visible'')
     and not private.visite_genre_permis', '  if v_role = ''admin_masked''
     and not private.visite_genre_permis');
  PERFORM private.lot1_inserer(f, '  v_visit_num smallint;', '  v_visit_num smallint;
  v_ouvre     timestamptz;');
  PERFORM private.lot1_inserer(f, '  if now() < private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre)
     or now()', '  v_ouvre := private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre);
  if v_role = ''admin_visible'' then
    v_ouvre := private.salle_ouverture_enseignant(v_seance.session_type::text, v_seance.started_at, v_ouvre);
  end if;
  if now() < v_ouvre
     or now()');
  PERFORM private.lot1_inserer(f, 'case when now() < private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre)
        then private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre) end',
    'case when now() < v_ouvre then v_ouvre end');

  -- 5. Le report a T + seance_non_tenue et l'alerte "personne dans la salle" lisent aussi la direction presente.
  -- Son empreinte (F86) suit son texte.
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION public.entrer_observation(uuid,text) IS %L',
    pg_catalog.regexp_replace(pg_catalog.obj_description(f, 'pg_proc'), 'md5_functiondef=[0-9a-f]+;',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f)) || ';'));

  f := 'private.remplacement_auto_passer(timestamp with time zone)'::regprocedure;
  PERFORM private.lot1_inserer(f, '      IF private.snt_seance_tenue(v_s.id, p_maintenant) THEN',
    '      IF private.snt_seance_tenue(v_s.id, p_maintenant) OR private.direction_garde_la_salle(v_s.id, p_maintenant) THEN');
  PERFORM private.lot1_inserer(f, '       AND NOT private.enseignant_present(s.id, s.teacher_id, p_maintenant)
       AND NOT coalesce(', '       AND NOT private.enseignant_present(s.id, s.teacher_id, p_maintenant)
       AND NOT private.direction_en_salle(s.id, p_maintenant)
       AND NOT coalesce(');

  -- La direction qui donnait le cours et qui sort : la recherche reprend, sans lui envoyer l'avertissement d'un enseignant.
  f := 'private.remplacement_remplacant_passer(timestamp with time zone,integer,integer,integer)'::regprocedure;
  PERFORM private.lot1_inserer(f, '      VALUES (v_tient, ''remplacement_avertissement'',
              pg_catalog.jsonb_build_object(''session_id'', v_s.id, ''groupe_id'', v_s.groupe_id,
                ''minutes'', (p_perte - p_avert)::text, ''cycle'', v_cycle),
              ''/enseignant/journee'');', '      SELECT v_tient, ''remplacement_avertissement'',
              pg_catalog.jsonb_build_object(''session_id'', v_s.id, ''groupe_id'', v_s.groupe_id,
                ''minutes'', (p_perte - p_avert)::text, ''cycle'', v_cycle),
              ''/enseignant/journee''
       WHERE NOT private.est_direction(v_tient);');
  PERFORM private.lot1_inserer('private.as_sorties_enseignant(timestamp with time zone)'::regprocedure,
    'CONTINUE WHEN v_ens IS NULL;', 'CONTINUE WHEN v_ens IS NULL OR private.est_direction(v_ens);');

  -- 6. L'assiduite : seule une absence compte ; une connexion en panne, un retour ou un autre motif, jamais.
  PERFORM private.lot1_inserer('private.assiduite_apres_remplacement()'::regprocedure,
    '    SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = NEW.session_id;',
    '    IF NEW.decision_direction AND NEW.motif IS DISTINCT FROM ''absent'' THEN
      RETURN NULL;
    END IF;
    SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = NEW.session_id;');
  PERFORM private.lot1_inserer('private.absence_non_retour_apres_remplacement()'::regprocedure,
    '    PERFORM private.absence_non_retour_constater(NEW.session_id, NEW.enseignant_titulaire_id);',
    '    -- Ce declencheur sert aussi seances_reportees, qui n''a ni decision ni motif.
    IF coalesce(pg_catalog.to_jsonb(NEW) ->> ''decision_direction'', ''false'') = ''false''
       OR pg_catalog.to_jsonb(NEW) ->> ''motif'' = ''absent'' THEN
      PERFORM private.absence_non_retour_constater(NEW.session_id, NEW.enseignant_titulaire_id);
    END IF;');

  -- 7. La paie : chacun ses minutes, jamais une ligne pour la direction. Un cours qu'elle a donne seule ne doit rien et
  --    n'attend aucune decision.
  PERFORM private.lot1_inserer('private.h13_mesures(uuid)'::regprocedure,
    'WHERE s.id = p_seance AND y.ens IS NOT NULL;',
    'WHERE s.id = p_seance AND y.ens IS NOT NULL AND NOT private.est_direction(y.ens);');
  PERFORM private.lot1_inserer('private.pai_due_seance(uuid,politiques_commerciales)'::regprocedure,
    '    IF (v_s.status = ''tech_failure'' AND NOT v_decide)',
    '    IF NOT v_decide AND coalesce(v_minutes_ens, 0) <= 0 AND v_s.status = ''ended''
       AND private.est_direction(private.c29_enseignant_effectif_session(p_seance)) THEN
      RETURN 0;
    END IF;
    IF (v_s.status = ''tech_failure'' AND NOT v_decide)');

  -- 8. Le cahier et le point de seance se demandent a qui tient le cours, direction comprise.
  PERFORM private.lot1_inserer('public.brouillon_cahier(uuid)'::regprocedure,
    'and public.app_role() = ''teacher''', 'and public.app_role() in (''teacher'', ''admin'')');
  PERFORM private.lot1_inserer('public.enregistrer_page_presentee(uuid,integer)'::regprocedure,
    'AND public.app_role() = ''teacher''', 'AND public.app_role() IN (''teacher'', ''admin'')');
END $retouches$;

-- 8 bis. Les familles lisent la direction, jamais le prenom de la personne qui la porte, quand elle donne le cours.
DO $vue$
DECLARE
  v_def text := pg_catalog.pg_get_viewdef('public.mes_seances_v'::regclass);
  v_paire text[];
BEGIN
  FOREACH v_paire SLICE 1 IN ARRAY ARRAY[
    ['ELSE rempl.first_name', 'WHEN rempl.role = ''admin'' THEN NULL::text ELSE rempl.first_name'],
    ['rempl.immutable_id AS remplacant_immutable_id',
     'CASE WHEN rempl.role = ''admin'' AND app_role() <> ''admin'' THEN NULL::text ELSE rempl.immutable_id END AS remplacant_immutable_id'],
    ['COALESCE(remplt.titre,', 'CASE WHEN rempl.role = ''admin'' THEN ''direction''::text ELSE COALESCE(remplt.titre,'],
    ['END) AS remplacant_titre', 'END) END AS remplacant_titre']
  ] LOOP
    IF (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_paire[1], ''))) <> pg_catalog.length(v_paire[1]) THEN
      RAISE EXCEPTION 'cours en direct : mes_seances_v : passage absent ou repete : %', v_paire[1];
    END IF;
    v_def := pg_catalog.replace(v_def, v_paire[1], v_paire[2]);
  END LOOP;
  EXECUTE 'CREATE OR REPLACE VIEW public.mes_seances_v WITH (security_barrier = true) AS ' || v_def;
END $vue$;

DO $retouches2$
DECLARE
  f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_catalog.pg_proc p
            WHERE p.pronamespace = 'public'::regnamespace
              AND p.proname IN ('point_seance_envoyer', 'cahier_envoyer', 'enregistrer_position_support') LOOP
    PERFORM private.lot1_inserer(f, 'AND public.app_role() = ''teacher''', 'AND public.app_role() IN (''teacher'', ''admin'')');
  END LOOP;
  PERFORM private.lot1_inserer('public.point_seance_lire(uuid)'::regprocedure,
    '    public.app_role() = ''teacher''', '    public.app_role() IN (''teacher'', ''admin'')');

  -- 9. La direction visible coupe un micro, une camera, fait sortir et readmet, comme l'enseignant.
  PERFORM private.lot1_inserer('public.autoriser_geste_salle(uuid,uuid,uuid,text)'::regprocedure,
    'IF NOT coalesce(private.salle_enseignant_effectif(p_session_id) = p_profile_id, false) THEN',
    'IF NOT (coalesce(private.salle_enseignant_effectif(p_session_id) = p_profile_id, false)
          OR private.direction_visible(p_session_id, p_profile_id)) THEN');
  PERFORM private.lot1_inserer('public.readmettre_eleve_salle(uuid,uuid)'::regprocedure,
    'AND private.salle_enseignant_effectif(p_session_id) = v_uid,',
    'AND (private.salle_enseignant_effectif(p_session_id) = v_uid
            OR private.direction_visible(p_session_id, v_uid)),');

  -- 10. Ce que lisent les autres.
  -- L'eleve : le titulaire qui revient, ou la direction sortie un instant, ne sont pas "un remplacant arrive".
  PERFORM private.lot1_inserer('public.salle_etat_attente(uuid)'::regprocedure,
    '      RETURN pg_catalog.jsonb_build_object(''etat'', ''remplacant_arrive'', ''depuis'', v_dernier.cree_le)',
    '      IF EXISTS (SELECT 1 FROM public.sessions s5
                   WHERE s5.id = p_session
                     AND (private.c29_enseignant_effectif_session(p_session) = s5.teacher_id
                          OR private.est_direction(private.c29_enseignant_effectif_session(p_session)))) THEN
        RETURN pg_catalog.jsonb_build_object(''etat'', ''attente_titulaire'') || private.salle_enseignant_vu(p_session);
      END IF;
      RETURN pg_catalog.jsonb_build_object(''etat'', ''remplacant_arrive'', ''depuis'', v_dernier.cree_le)');
  -- La famille : un seul avis par cours ; rien quand le cours est rendu au titulaire.
  PERFORM private.lot1_inserer('private.notifier_classe_remplacements()'::regprocedure,
    '  IF v_debut <= pg_catalog.now() THEN',
    '  IF NEW.decision_direction
     AND (NEW.enseignant_remplacant_id = NEW.enseignant_titulaire_id
          OR EXISTS (SELECT 1 FROM public.notifications n
                      WHERE n.evenement = ''remplacant_arrive'' AND n.params ->> ''session_id'' = NEW.session_id::text
                        AND n.cree_le >= v_debut)) THEN
    RETURN NULL;
  END IF;
  IF v_debut <= pg_catalog.now() THEN');
  PERFORM private.lot1_inserer('private.notifier_classe(uuid,text,uuid,timestamp with time zone,uuid[],uuid[],boolean)'::regprocedure,
    '           ''portee'', d.portee,',
    '           ''portee'', d.portee,
           ''tenu_par'', CASE WHEN p_evenement = ''remplacant_arrive'' AND p_session IS NOT NULL
                               AND private.est_direction(private.c29_enseignant_effectif_session(p_session))
                             THEN ''direction'' END,');
  PERFORM private.lot1_inserer('private.push_depuis_notification()'::regprocedure,
    '              ELSE NEW.params ->> ''portee''',
    '              WHEN NEW.evenement = ''remplacant_arrive'' AND NEW.params ->> ''tenu_par'' = ''direction''
                THEN ''tenu_direction''
              ELSE NEW.params ->> ''portee''');
  -- La fin du cours que la direction a donne : son accueil (l'application en fait le point de fin de seance).
  PERFORM private.lot1_inserer('private.avis_seance_terminee_enseignant(uuid)'::regprocedure,
    '         ''/enseignant/journee''
    FROM public.profiles p', '         CASE WHEN private.est_direction(v_ens) THEN ''/admin'' ELSE ''/enseignant/journee'' END
    FROM public.profiles p');
  -- Celui qui tenait le cours lit sa propre phrase (private.cours_confier), pas en plus celle de l'equipe.
  PERFORM private.lot1_inserer('public.remplacements_seance_notifier_enseignants()'::regprocedure,
    '     AND d.destinataire <> NEW.enseignant_titulaire_id
', '     AND d.destinataire <> NEW.enseignant_titulaire_id
     AND NOT (NEW.decision_direction AND EXISTS (
           SELECT 1 FROM public.remplacements_seance r0
            WHERE r0.session_id = NEW.session_id AND r0.enseignant_remplacant_id = d.destinataire))
');
  -- L'enseignant remplace : sa phrase part meme si les alertes de la classe sont eteintes (une personne l'a decide).
  PERFORM private.lot1_inserer('private.classe_alertes_garde()'::regprocedure,
    'IN (''remplacant'', ''remplacant_maintenant'') THEN', 'IN (''remplacant'', ''remplacant_maintenant'', ''remplace'') THEN');
  -- Ce n'est pas "sa seance en remplacement" quand on lui rend son propre cours.
  PERFORM private.lot1_inserer('public.seances_prises_en_remplacement()'::regprocedure,
    'WHERE r.enseignant_remplacant_id = auth.uid()',
    'WHERE r.enseignant_remplacant_id = auth.uid() AND r.enseignant_titulaire_id <> auth.uid()');
  PERFORM private.lot1_inserer('public.motif_refus_salle(uuid,uuid,uuid)'::regprocedure,
    '  v_a3_titulaire  uuid;', '  v_confiee  jsonb;
  v_a3_titulaire  uuid;');
  PERFORM private.lot1_inserer('public.motif_refus_salle(uuid,uuid,uuid)'::regprocedure,
    '  if p_eleve_id is null then
    select s2.teacher_id, x.enseignant_remplacant_id,',
    '  -- COURS EN DIRECT (01/01/2027) : la direction a confie ce cours a quelqu''un d''autre ; celui qui le tenait lit qui.
  if p_eleve_id is null and v_seance.status in (''planned'', ''preflight'', ''in_progress'') then
    select jsonb_build_object(
             ''motif'', ''confiee_direction'',
             ''tenu_par'', case when private.est_direction(x.enseignant_remplacant_id) then null
                              else (select nullif(btrim(p.first_name), '''') from public.profiles p
                                     where p.id = x.enseignant_remplacant_id) end,
             ''tenu_par_direction'', private.est_direction(x.enseignant_remplacant_id),
             ''titulaire'', x.enseignant_titulaire_id = p_profile_id,
             ''fin_utc'', v_seance.ended_at, ''ouverture_utc'', null, ''grace_minutes'', v_grace)
      into v_confiee
      from (select r.* from public.remplacements_seance r
             where r.session_id = p_session_id
             order by r.cree_le desc, r.id desc limit 1) x
     where x.decision_direction and x.enseignant_remplacant_id <> p_profile_id
       and (x.enseignant_titulaire_id = p_profile_id
            or exists (select 1 from public.remplacements_seance r6
                        where r6.session_id = p_session_id and r6.enseignant_remplacant_id = p_profile_id));
    if v_confiee is not null and not private.est_direction(p_profile_id) then
      return v_confiee;
    end if;
  end if;
  if p_eleve_id is null then
    select s2.teacher_id, x.enseignant_remplacant_id,');
END $retouches2$;

CREATE FUNCTION private.direction_visible(p_session uuid, p_profil uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  SELECT private.est_direction(p_profil) AND EXISTS (
    SELECT 1 FROM public.session_participants sp
     WHERE sp.session_id = p_session AND sp.profile_id = p_profil AND sp.role = 'admin_visible' AND sp.deleted_at IS NULL);
$f$;
REVOKE ALL ON FUNCTION private.direction_visible(uuid, uuid) FROM PUBLIC, anon, authenticated;
$charge$; BEGIN IF pg_catalog.md5(t) <> '9ea595ce55d71f8a6496094a4875a1d1' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.snt_seance_tenue(uuid,timestamp with time zone)')) IS DISTINCT FROM '96e641a561a3935e60ba6b6b77cd974a' THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.direction_visible(uuid,uuid)')) = '8ebfb7aa136e2cd93ae820f9178ba296' THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
