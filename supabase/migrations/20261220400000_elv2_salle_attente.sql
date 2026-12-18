-- ELV-2-BIS SALLE ATTENTE (pilote, 18/12/2026) : dans la salle, l'eleve lit ce qui se passe vraiment, et une seance
-- annulee dit pourquoi, partout.
-- Constat (lu sur main et en production, lecture seule, le 18/12/2026) :
--   * la pancarte de l'eleve dans la salle dit toujours "Votre enseignant arrive bientot.", meme quand le titulaire
--     est en retard et qu'un remplacant est recherche, qu'un remplacant arrive, que la seance est reportee ou annulee ;
--   * sessions.motif_annulation (H18-BIS, fermeture d'une classe, changement d'horaire par la direction) n'est lu par
--     aucune vue de l'enseignant ni de la famille : les ecrans disent "Motif non communique".
-- Carte des consequences et preuves : docs/current/HARMONISATION-2026-12-17/ELV2-SALLE-ATTENTE.md.
--
-- Ce que fait cette migration, et rien d'autre :
--   1. mes_seances_v et mes_seances_enseignant_v : CREATE OR REPLACE, corps recopies a l'identique de leur definition
--      installee (20261213200100_age_genre_classe.sql ; md5 de pg_get_viewdef verifie en preflight, le meme en
--      production le 18/12/2026), deux colonnes ajoutees en DERNIERE position :
--        motif_annulation_code : 'acces_suspendu' ou 'aucun_eleve' (public.seances_sans_eleve, H18-BIS),
--                                'classe_fermee' (fermeture de la classe, groupes.nature_fermeture) ; sinon NULL ;
--        motif_annulation      : le texte libre de la direction (changement d'horaire), ou ce qu'elle a ecrit apres
--                                "fermeture de la classe (nature) :" ; NULL quand un code dit tout (H18-BIS : l'ecran
--                                le dit dans la langue de la personne) ; NULL pour un agent a identite masquee.
--      Les deux ne valent que pour une seance annulee (canceled, canceled_late). Options (security_barrier) et droits
--      inchanges : CREATE OR REPLACE les garde.
--   2. public.salle_etat_attente(p_session) : lecture seule, l'etat d'attente de la seance pour la pancarte de la
--      salle. Lisent : l'eleve de la seance (private.acces_eleves_seance) et le tuteur d'un eleve de la seance
--      (public.est_du_foyer), compte valide ; tout autre appelant, ou une seance inconnue, recoit la meme erreur
--      42501 SalleAttenteNonAutorisee. Etats, dans cet ordre :
--        annulee            : statut canceled ou canceled_late, avec motif et motif_code (memes regles que les vues) ;
--        reportee           : une ligne dans public.seances_reportees (H18) ; nouvelle_debut quand la nouvelle seance
--                             est fixee (ni supprimee ni annulee) ;
--        terminee           : ended, student_absent, tech_failure, teacher_absent sans report ;
--        remplacant_arrive  : dernier evenement de public.remplacements_seance remplacement_pris ou
--                             remplacement_designe_admin ;
--        remplacant_cherche : dernier evenement absence_declaree, ou pre-alerte du cycle courant encore ouverte
--                             (public.remplacements_preparation, H2 : pas de remplacement_inutile au meme cycle, aucun
--                             cycle plus recent) ;
--        attente_titulaire  : sinon.
--      Aucune promesse de delai : la fonction ne rend aucune heure d'arrivee.
--
-- Aucun mot d'effacement. Aucune donnee ecrite. Sans BEGIN ni COMMIT de premier niveau. Rejouable. ASCII seulement.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : H18 et H18-BIS installees ; les vues sont celles de la production du 18/12/2026 (md5 de
--    pg_get_viewdef), ou deja celles de ce lot ; les fonctions lues sont celles de la production.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('public.seances_sans_eleve') IS NULL
     OR pg_catalog.to_regclass('public.seances_reportees') IS NULL
     OR pg_catalog.to_regclass('public.remplacements_seance') IS NULL
     OR pg_catalog.to_regclass('public.remplacements_preparation') IS NULL THEN
    RAISE EXCEPTION 'ELV-2-BIS : H18-BIS (20261220100000) ou H18 (20261219400000) n''est pas installee';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                  WHERE table_schema = 'public' AND table_name = 'seances_reportees' AND column_name = 'seance_nouvelle_id')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns
                     WHERE table_schema = 'public' AND table_name = 'remplacements_preparation' AND column_name = 'cycle')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns
                     WHERE table_schema = 'public' AND table_name = 'groupes' AND column_name = 'nature_fermeture')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns
                     WHERE table_schema = 'public' AND table_name = 'sessions' AND column_name = 'motif_annulation') THEN
    RAISE EXCEPTION 'ELV-2-BIS : une colonne lue manque, relire la production';
  END IF;
  IF pg_catalog.to_regprocedure('public.app_role()') IS NULL
     OR pg_catalog.to_regprocedure('public.app_account_valid()') IS NULL
     OR pg_catalog.to_regprocedure('public.agent_identite_masquee()') IS NULL THEN
    RAISE EXCEPTION 'ELV-2-BIS : une fonction appelee manque, relire la production';
  END IF;
  FOR v_attendu IN
    SELECT v.column1 AS f, v.column2 AS attendu
      FROM (VALUES
        -- Lues, pas remplacees : la porte de lecture s'appuie sur elles telles qu'elles sont.
        ('private.acces_eleves_seance(uuid)', '6ef8c50c7c1443bb6e7acdb6be8520af'),
        ('public.est_du_foyer(uuid)', '1ba5b091a750892c41259d3b3d26c282')
      ) AS v
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 <> v_attendu.attendu THEN
      RAISE EXCEPTION 'ELV-2-BIS preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_attendu.f, v_md5;
    END IF;
  END LOOP;
  -- Les vues : un autre lot qui les aurait changees entre-temps arrete l'installation (sinon ce CREATE OR REPLACE
  -- effacerait son travail).
  FOR v_attendu IN
    SELECT v.column1 AS f, v.column2 AS avant, v.column3 AS apres
      FROM (VALUES
        ('public.mes_seances_v', '30b1225362c7bfec187e2d0270b0559b', '14bd21f3c64eec6822f7c3b993235b4e'),
        ('public.mes_seances_enseignant_v', '9b2d1554151de5dde36d82df96d9b242', 'c9ac9ab2e33e7ca4fbbeb4980b7f5875')
      ) AS v
  LOOP
    SELECT pg_catalog.md5(pg_catalog.pg_get_viewdef(c.oid, true)) INTO v_md5 FROM pg_catalog.pg_class c
     WHERE c.oid = pg_catalog.to_regclass(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_attendu.avant, v_attendu.apres) THEN
      RAISE EXCEPTION 'ELV-2-BIS preflight : definition inattendue pour % (md5 %), relire la production', v_attendu.f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Les seances de la famille et de l'eleve : le motif d'une seance annulee, en derniere position.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.mes_seances_v WITH (security_barrier = true) AS
SELECT s.id AS session_id,
    s.started_at,
    s.ended_at,
    s.status,
    s.session_type,
    s.prayer_pause_minutes,
    eleve.id AS student_id,
        CASE
            WHEN agent_identite_masquee() THEN eleve.immutable_id
            ELSE eleve.first_name
        END AS student_first_name,
    eleve.immutable_id AS student_immutable_id,
    ens.id AS teacher_id,
        CASE
            WHEN agent_identite_masquee() THEN ens.immutable_id
            ELSE ens.first_name
        END AS teacher_first_name,
    ens.immutable_id AS teacher_immutable_id,
        CASE
            WHEN agent_identite_masquee() THEN NULL::text
            ELSE tp.country
        END AS teacher_country,
    s.groupe_id,
    cl.libelle AS groupe_libelle,
        CASE
            WHEN s.groupe_id IS NOT NULL AND (s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) THEN ( SELECT count(*)::integer AS count
               FROM sessions rg
              WHERE rg.groupe_id = s.groupe_id AND rg.deleted_at IS NULL AND (rg.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) AND ((ROW(rg.started_at, rg.id) <= ROW(s.started_at, s.id))))
            ELSE NULL::integer
        END AS seance_numero,
    cl.type_public AS groupe_type_public,
    CASE WHEN cl.id IS NULL THEN NULL::text WHEN cl.mixte THEN 'mixte' ELSE coalesce(cl.genre_public, 'indetermine') END AS groupe_genre,
        CASE
            WHEN s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status]) THEN NULL::text
            WHEN agent_identite_masquee() THEN NULL::text
            WHEN (EXISTS ( SELECT 1
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)) THEN NULL::text
            WHEN cl.nature_fermeture IS NOT NULL AND s.motif_annulation LIKE 'fermeture de la classe (%' AND strpos(s.motif_annulation, ') : ') > 0 THEN NULLIF(btrim(substr(s.motif_annulation, strpos(s.motif_annulation, ') : ') + 4)), '')
            ELSE NULLIF(btrim(s.motif_annulation), '')
        END AS motif_annulation,
        CASE
            WHEN s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status]) THEN NULL::text
            WHEN (EXISTS ( SELECT 1
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)) THEN ( SELECT sse.motif
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)
            WHEN cl.nature_fermeture IS NOT NULL AND s.motif_annulation LIKE 'fermeture de la classe (%' THEN 'classe_fermee'::text
            ELSE NULL::text
        END AS motif_annulation_code
   FROM sessions s
     JOIN session_participants spe ON spe.session_id = s.id AND spe.role = 'student'::participant_role AND spe.deleted_at IS NULL
     JOIN profiles eleve ON eleve.id = spe.profile_id AND eleve.deleted_at IS NULL
     JOIN profiles ens ON ens.id = s.teacher_id AND ens.deleted_at IS NULL
     LEFT JOIN teacher_profiles tp ON tp.profile_id = ens.id AND tp.deleted_at IS NULL
     LEFT JOIN groupes cl ON cl.id = s.groupe_id
  WHERE s.deleted_at IS NULL AND app_account_valid() AND (app_role() = 'teacher'::app_role AND s.teacher_id = auth.uid() OR (app_role() = 'student'::app_role AND spe.profile_id = auth.uid() OR app_role() = 'guardian'::app_role AND eleve.household_id IS NOT NULL AND eleve.household_id = app_household_id()) AND NOT (EXISTS ( SELECT 1
           FROM groupe_membres gm
          WHERE gm.groupe_id = s.groupe_id AND gm.student_id = eleve.id AND gm.left_at IS NOT NULL AND gm.left_at <= s.started_at AND NOT (EXISTS ( SELECT 1
                   FROM groupe_membres gm2
                  WHERE gm2.groupe_id = s.groupe_id AND gm2.student_id = eleve.id AND gm2.left_at IS NULL)))) AND NOT (EXISTS ( SELECT 1
           FROM groupes g
          WHERE g.id = s.groupe_id AND g.ended_at IS NOT NULL AND g.ended_at <= s.started_at)) OR app_role() = 'admin'::app_role OR controleur_voit_session(s.id));

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Les seances de l'enseignant (titulaire ou remplacant) : le motif d'une seance annulee, en derniere position.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.mes_seances_enseignant_v WITH (security_barrier = true) AS
SELECT s.id AS session_id,
    s.started_at,
    s.ended_at,
    s.status,
    s.session_type,
    s.prayer_pause_minutes,
    s.groupe_id,
    g.libelle AS groupe_libelle,
    g.type_public,
    g.seuil_max,
    count(DISTINCT sp.profile_id) FILTER (WHERE sp.role = 'student'::participant_role AND sp.deleted_at IS NULL)::integer AS nb_participants,
    (EXISTS ( SELECT 1
           FROM lesson_reports lr
          WHERE lr.session_id = s.id AND lr.deleted_at IS NULL)) AS cahier_depose,
    cahier_semaine_depose(s.id) AS cahier_semaine_depose,
        CASE
            WHEN s.groupe_id IS NOT NULL AND (s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) THEN ( SELECT count(*)::integer AS count
               FROM sessions rg
              WHERE rg.groupe_id = s.groupe_id AND rg.deleted_at IS NULL AND (rg.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status])) AND ((ROW(rg.started_at, rg.id) <= ROW(s.started_at, s.id))))
            ELSE NULL::integer
        END AS seance_numero,
    CASE WHEN g.id IS NULL THEN NULL::text WHEN g.mixte THEN 'mixte' ELSE coalesce(g.genre_public, 'indetermine') END AS groupe_genre,
        CASE
            WHEN s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status]) THEN NULL::text
            WHEN (EXISTS ( SELECT 1
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)) THEN NULL::text
            WHEN g.nature_fermeture IS NOT NULL AND s.motif_annulation LIKE 'fermeture de la classe (%' AND strpos(s.motif_annulation, ') : ') > 0 THEN NULLIF(btrim(substr(s.motif_annulation, strpos(s.motif_annulation, ') : ') + 4)), '')
            ELSE NULLIF(btrim(s.motif_annulation), '')
        END AS motif_annulation,
        CASE
            WHEN s.status <> ALL (ARRAY['canceled'::session_status, 'canceled_late'::session_status]) THEN NULL::text
            WHEN (EXISTS ( SELECT 1
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)) THEN ( SELECT sse.motif
               FROM seances_sans_eleve sse
              WHERE sse.session_id = s.id)
            WHEN g.nature_fermeture IS NOT NULL AND s.motif_annulation LIKE 'fermeture de la classe (%' THEN 'classe_fermee'::text
            ELSE NULL::text
        END AS motif_annulation_code
   FROM sessions s
     LEFT JOIN groupes g ON g.id = s.groupe_id
     LEFT JOIN session_participants sp ON sp.session_id = s.id
  WHERE s.deleted_at IS NULL AND (s.teacher_id = auth.uid() OR (EXISTS ( SELECT 1
           FROM ( SELECT x.evenement,
                    x.enseignant_remplacant_id
                   FROM remplacements_seance x
                  WHERE x.session_id = s.id
                  ORDER BY x.cree_le DESC, x.id DESC
                 LIMIT 1) r
          WHERE (r.evenement = ANY (ARRAY['remplacement_pris'::text, 'remplacement_designe_admin'::text])) AND r.enseignant_remplacant_id = auth.uid())))
  GROUP BY s.id, s.started_at, s.ended_at, s.status, s.session_type, s.prayer_pause_minutes, s.groupe_id, g.libelle, g.type_public, g.seuil_max, g.id, g.mixte, g.genre_public;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. L'etat d'attente de la salle, pour la pancarte de l'eleve et du tuteur qui observe.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.salle_etat_attente(p_session uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role public.app_role := public.app_role();
  v_autorise boolean := false;
  v_seance record;
  v_code text;
  v_motif text;
  v_depuis timestamptz;
  v_report record;
  v_nouvelle timestamptz;
  v_dernier record;
BEGIN
  -- Qui lit : l'eleve de la seance, ou le tuteur d'un eleve de la seance. Exigence positive ; la meme reponse pour une
  -- seance inconnue et pour une seance d'un autre.
  IF v_uid IS NOT NULL AND public.app_account_valid() THEN
    IF v_role = 'student' THEN
      v_autorise := EXISTS (SELECT 1 FROM private.acces_eleves_seance(p_session) AS e(id) WHERE e.id = v_uid);
    ELSIF v_role = 'guardian' THEN
      v_autorise := EXISTS (SELECT 1 FROM private.acces_eleves_seance(p_session) AS e(id)
                             WHERE public.est_du_foyer(e.id));
    END IF;
  END IF;
  IF v_autorise IS NOT TRUE THEN
    RAISE EXCEPTION 'SalleAttenteNonAutorisee' USING ERRCODE = '42501';
  END IF;

  SELECT s.status, s.motif_annulation, g.nature_fermeture
    INTO v_seance
    FROM public.sessions s
    LEFT JOIN public.groupes g ON g.id = s.groupe_id
   WHERE s.id = p_session AND s.deleted_at IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'SalleAttenteNonAutorisee' USING ERRCODE = '42501';
  END IF;

  -- Annulee : le motif, avec les regles des vues mes_seances_v et mes_seances_enseignant_v.
  IF v_seance.status IN ('canceled', 'canceled_late') THEN
    SELECT sse.motif, sse.constatee_le INTO v_code, v_depuis
      FROM public.seances_sans_eleve sse
     WHERE sse.session_id = p_session;
    IF v_code IS NULL THEN
      IF v_seance.nature_fermeture IS NOT NULL AND v_seance.motif_annulation LIKE 'fermeture de la classe (%' THEN
        v_code := 'classe_fermee';
        IF pg_catalog.strpos(v_seance.motif_annulation, ') : ') > 0 THEN
          v_motif := NULLIF(pg_catalog.btrim(pg_catalog.substr(v_seance.motif_annulation,
                       pg_catalog.strpos(v_seance.motif_annulation, ') : ') + 4)), '');
        END IF;
      ELSE
        v_motif := NULLIF(pg_catalog.btrim(v_seance.motif_annulation), '');
      END IF;
    END IF;
    RETURN pg_catalog.jsonb_build_object('etat', 'annulee', 'motif', v_motif, 'motif_code', v_code,
                                         'depuis', v_depuis);
  END IF;

  -- Reportee (H18) : la nouvelle date quand elle est fixee.
  SELECT r.cree_le, r.seance_nouvelle_id INTO v_report
    FROM public.seances_reportees r
   WHERE r.session_id = p_session;
  IF FOUND THEN
    SELECT n.started_at INTO v_nouvelle
      FROM public.sessions n
     WHERE n.id = v_report.seance_nouvelle_id AND n.deleted_at IS NULL
       AND n.status NOT IN ('canceled', 'canceled_late');
    RETURN pg_catalog.jsonb_build_object('etat', 'reportee', 'depuis', v_report.cree_le,
                                         'nouvelle_debut', v_nouvelle);
  END IF;

  -- Terminee : plus rien a attendre (l'ecran de fin le dit deja).
  IF v_seance.status IN ('ended', 'student_absent', 'tech_failure', 'teacher_absent') THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'terminee');
  END IF;

  -- Le remplacement : le dernier evenement de la seance.
  SELECT r.evenement, r.cree_le INTO v_dernier
    FROM public.remplacements_seance r
   WHERE r.session_id = p_session
   ORDER BY r.cree_le DESC, r.id DESC
   LIMIT 1;
  IF FOUND THEN
    IF v_dernier.evenement IN ('remplacement_pris', 'remplacement_designe_admin') THEN
      RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_arrive', 'depuis', v_dernier.cree_le);
    END IF;
    IF v_dernier.evenement = 'absence_declaree' THEN
      RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_cherche', 'depuis', v_dernier.cree_le);
    END IF;
  END IF;

  -- La pre-alerte du cycle courant encore ouverte (H2) : un remplacant est recherche.
  SELECT pa.cree_le INTO v_depuis
    FROM public.remplacements_preparation pa
   WHERE pa.session_id = p_session AND pa.evenement = 'pre_alerte'
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                      WHERE x.session_id = p_session AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                      WHERE y.session_id = p_session AND y.cycle > pa.cycle)
   ORDER BY pa.cycle DESC
   LIMIT 1;
  IF FOUND THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_cherche', 'depuis', v_depuis);
  END IF;

  RETURN pg_catalog.jsonb_build_object('etat', 'attente_titulaire');
END;
$function$;
COMMENT ON FUNCTION public.salle_etat_attente(uuid) IS
  'ELV-2-BIS (18/12/2026) : etat d''attente de la seance pour la pancarte de la salle (eleve de la seance, tuteur d''un eleve de la seance) : annulee (motif, motif_code), reportee (nouvelle_debut), terminee, remplacant_arrive, remplacant_cherche, attente_titulaire. Lecture seule.';
REVOKE ALL ON FUNCTION public.salle_etat_attente(uuid) FROM PUBLIC, anon, agent_ro;
GRANT EXECUTE ON FUNCTION public.salle_etat_attente(uuid) TO authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Postflight : colonnes en derniere position, options, droits et corps installes.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_vue text;
BEGIN
  FOREACH v_vue IN ARRAY ARRAY['public.mes_seances_v', 'public.mes_seances_enseignant_v'] LOOP
    IF (SELECT pg_catalog.array_agg(a.attname::text ORDER BY a.attnum DESC)
          FROM pg_catalog.pg_attribute a
         WHERE a.attrelid = pg_catalog.to_regclass(v_vue) AND a.attnum > 0 AND NOT a.attisdropped)[1:2]
       IS DISTINCT FROM ARRAY['motif_annulation_code', 'motif_annulation'] THEN
      RAISE EXCEPTION 'ELV-2-BIS postflight : % ne finit pas par motif_annulation, motif_annulation_code', v_vue;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                    WHERE c.oid = pg_catalog.to_regclass(v_vue)
                      AND 'security_barrier=true' = ANY (c.reloptions)) THEN
      RAISE EXCEPTION 'ELV-2-BIS postflight : % a perdu security_barrier', v_vue;
    END IF;
    IF pg_catalog.has_table_privilege('anon', v_vue, 'SELECT')
       OR NOT pg_catalog.has_table_privilege('authenticated', v_vue, 'SELECT') THEN
      RAISE EXCEPTION 'ELV-2-BIS postflight : droits inattendus sur %', v_vue;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.md5(pg_catalog.pg_get_viewdef('public.mes_seances_v'::pg_catalog.regclass, true)))
       <> '14bd21f3c64eec6822f7c3b993235b4e'
     OR (SELECT pg_catalog.md5(pg_catalog.pg_get_viewdef('public.mes_seances_enseignant_v'::pg_catalog.regclass, true)))
       <> 'c9ac9ab2e33e7ca4fbbeb4980b7f5875' THEN
    RAISE EXCEPTION 'ELV-2-BIS postflight : definition de vue inattendue apres installation';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.salle_etat_attente(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('agent_ro', 'public.salle_etat_attente(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.salle_etat_attente(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'ELV-2-BIS postflight : droits inattendus sur salle_etat_attente';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.salle_etat_attente(uuid)'::pg_catalog.regprocedure) <> '59eef0858ac6d3f7b5ffce304b4477c3' THEN
    RAISE EXCEPTION 'ELV-2-BIS postflight : corps inattendu de salle_etat_attente apres installation';
  END IF;
END
$postflight$;
