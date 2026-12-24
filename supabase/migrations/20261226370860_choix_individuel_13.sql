DO $m$ DECLARE t text := $charge$
CREATE FUNCTION public.formats_cours_foyer()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_mois date := private.fac_mois_courant();
  v_pol public.politiques_commerciales := private.fac_politique_au(private.fac_aujourdhui());
  v_offre jsonb := private.offre_individuelle();
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false) THEN
    RAISE EXCEPTION 'FormatNonAutorise' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'eleve_id', p.id,
             'format', coalesce(sp.format_souhaite,
                (SELECT a.format_souhaite FROM public.candidature_apprenants a
                   JOIN public.candidatures c ON c.id = a.candidature_id
                  WHERE a.format_souhaite IS NOT NULL
                    AND (a.profil_eleve_id = p.id OR (a.est_titulaire AND c.profile_id = p.id))
                  ORDER BY a.cree_le DESC, a.id LIMIT 1), 'classe'),
             'demande', CASE WHEN d.id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
                'id', d.id, 'duree_minutes', d.duree_minutes, 'seances_semaine', d.seances_semaine,
                -- Un eleve mineur ne recoit aucun prix.
                'prix_mineur', CASE WHEN public.app_role() = 'guardian' OR sp.student_type = 'autonomous' THEN d.prix_mineur END,
                'envoyee_le', private.cy_iso(d.created_at)) END,
             -- Le prix que la direction a accorde, pour chaque facon de suivre ses cours ; jamais dit a un eleve mineur.
             'prix_accorde', CASE WHEN public.app_role() = 'guardian' OR sp.student_type = 'autonomous' THEN (
                SELECT pg_catalog.jsonb_build_object(
                         'classe_mineur', private.fac_prix_accorde(p.id, v_mois, v_pol.devise,
                            CASE WHEN sp.student_type = 'autonomous' THEN v_pol.tarif_adulte_mineur ELSE v_pol.tarif_enfant_mineur END),
                         'individuel_mineur', private.fac_prix_accorde(p.id, v_mois, v_pol.devise,
                            (v_offre ->> CASE WHEN sp.student_type = 'autonomous' THEN 'prixAdulteMineur' ELSE 'prixEnfantMineur' END)::bigint),
                         'devise', v_pol.devise,
                         'offert', b.nature = 'acces_offert',
                         'dernier_mois', pg_catalog.to_char(b.mois_fin, 'YYYY-MM-DD'))
                  FROM private.fac_bourse(p.id, v_mois) b
                 WHERE b.id IS NOT NULL AND v_pol.version IS NOT NULL) END)
           ORDER BY p.created_at, p.id)
      FROM public.profiles p
      JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
      LEFT JOIN public.demandes_horaires_famille d
        ON d.eleve_id = p.id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') AND d.format = 'individuel'
     WHERE p.deleted_at IS NULL
       AND ((public.app_role() = 'student' AND p.id = auth.uid())
            OR (public.app_role() = 'guardian' AND p.household_id IS NOT NULL
                AND p.household_id = public.app_household_id()))), '[]'::jsonb);
END;
$function$;
REVOKE ALL ON FUNCTION public.formats_cours_foyer() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.formats_cours_foyer() TO authenticated;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot)
VALUES ('creer_cours_individuel_depuis_demande', 'classes.gerer', 'classes',
  'Creer le cours individuel demande par une famille : le cours, l''eleve place, la demande fermee',
  '[{"nom": "p_demande", "sens": "la demande individuelle", "type": "uuid", "requis": true},
    {"nom": "p_enseignant", "sens": "l''enseignant trouve", "type": "uuid", "requis": true},
    {"nom": "p_prix_mineur", "sens": "vide : le prix montre a la famille ; jamais plus haut", "type": "bigint", "requis": false},
    {"nom": "p_libelle", "sens": "vide : un nom de la banque", "type": "text", "requis": false},
    {"nom": "p_motif", "sens": "pourquoi, de 3 a 500 signes", "type": "text", "requis": true},
    {"nom": "p_cle", "sens": "cle d''idempotence", "type": "uuid", "requis": true}]'::jsonb,
  false, 'jamais', 'COURS-INDIVIDUEL');

-- Le seul geste de la direction : tout, ou rien. Rejoue avec la meme cle, il rend la meme reponse.
CREATE FUNCTION public.creer_cours_individuel_depuis_demande(p_demande uuid, p_enseignant uuid, p_prix_mineur bigint,
  p_libelle text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g constant text := 'creer_cours_individuel_depuis_demande';
  v_o jsonb;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_foyer uuid;
  v_genre text;
  v_niveau text;
  v_prix bigint;
  v_classe uuid;
  v_res jsonb;
  v_code text;
  v_msg text;
  v_detail text;
  v_conflit jsonb;
BEGIN
  v_o := private.ge_ouvrir(v_g, p_cle, pg_catalog.jsonb_build_object('demande', p_demande, 'enseignant', p_enseignant,
           'prix', p_prix_mineur, 'libelle', nullif(pg_catalog.btrim(p_libelle), '')), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  -- Un prix se pose et un eleve se place ici.
  PERFORM private.exiger_capacite('classes.placer');
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_demande IS NULL OR p_enseignant IS NULL THEN
    RETURN private.ge_refuser(v_g, v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ',
             CASE WHEN p_demande IS NULL THEN 'p_demande' ELSE 'p_enseignant' END), 'demande', p_demande);
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND OR v_d.format <> 'individuel' THEN
    RETURN private.ge_refuser(v_g, v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;
  IF v_d.etat <> 'envoyee' OR v_d.format <> 'individuel' THEN
    RETURN private.ge_refuser(v_g, v_o, 'demande_deja_traitee', pg_catalog.jsonb_build_object('etat', v_d.etat),
             'demande', p_demande);
  END IF;
  -- La famille n'a pas encore repondu a l'autre creneau propose : son accord d'abord.
  IF v_d.contre_proposition IS NOT NULL AND v_d.contre_proposition_reponse IS NULL THEN
    RETURN private.ge_refuser(v_g, v_o, 'etat_incompatible', pg_catalog.jsonb_build_object('etat', 'contre_proposee'),
             'demande', p_demande);
  END IF;
  v_prix := coalesce(p_prix_mineur, v_d.prix_mineur);
  IF v_prix > v_d.prix_mineur THEN
    RETURN private.ge_refuser(v_g, v_o, 'prix_plus_haut', pg_catalog.jsonb_build_object('montre', v_d.prix_mineur),
             'demande', p_demande);
  END IF;
  SELECT CASE p.gender::text WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END,
         coalesce(v_d.niveau_declare, sp.niveau_declare)
    INTO v_genre, v_niveau
    FROM public.profiles p
    LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
   WHERE p.id = v_d.eleve_id;

  BEGIN
    v_classe := private.ind_creer(p_enseignant, v_d.type_public, nullif(pg_catalog.btrim(p_libelle), ''), v_d.fuseau_iana,
      (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', v_d.jours[i], 'heure', v_d.heures_locales[i],
                'minute', coalesce(v_d.minutes_locales[i], 0), 'duree', v_d.duree_minutes) ORDER BY i)
         FROM pg_catalog.generate_subscripts(v_d.jours, 1) i),
      v_genre, v_prix, NULL, v_d.langue_code, v_niveau);
    PERFORM private.ge_verrouiller('classe', v_classe);
    v_res := private.ge_pl_placer(v_d.eleve_id, v_classe, p_motif);
    IF NOT (v_res ->> 'ok')::boolean THEN
      v_code := v_res ->> 'code';
      RAISE EXCEPTION 'placement refuse : %', v_code USING ERRCODE = 'P0001';
    END IF;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_detail = PG_EXCEPTION_DETAIL;
    -- L'enseignant est pris : son autre cours, le jour et l'heure, quand la regle les nomme.
    IF v_code IS NULL AND v_msg LIKE 'chevauchement%' THEN
      BEGIN
        v_conflit := pg_catalog.substring(v_detail, '\{.*\}')::jsonb;
      EXCEPTION WHEN OTHERS THEN
        v_conflit := NULL;
      END;
      RETURN private.ge_refuser(v_g, v_o, 'enseignant_occupe', pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
               'classe', v_conflit ->> 'classe', 'jour', v_conflit -> 'jour', 'heure', v_conflit -> 'heure',
               'minute', v_conflit -> 'minute', 'fuseau', v_conflit ->> 'fuseau')), 'demande', p_demande);
    END IF;
    RETURN private.ge_refuser(v_g, v_o, coalesce(v_code, 'cours_impossible'),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg, 300), 'sqlstate', SQLSTATE), 'demande', p_demande);
  END;

  UPDATE public.demandes_horaires_famille
     SET etat = 'classe_validee', groupe_id = v_classe, updated_at = pg_catalog.now() WHERE id = p_demande;
  UPDATE public.demandes_horaires_famille
     SET etat = 'enseignant_affecte', updated_at = pg_catalog.now() WHERE id = p_demande;
  PERFORM private.ge_notifier_personne(h.primary_guardian_id, 'classe_validee',
            pg_catalog.jsonb_build_object('groupe_id', v_classe, 'demande_id', p_demande, 'format', 'individuel'),
            CASE WHEN (SELECT r.role::text FROM public.profiles r WHERE r.id = h.primary_guardian_id) = 'student'
              THEN '/eleve' ELSE '/tuteur/classes/' || v_classe::text END,
            'cy_classe:' || p_demande::text)
     FROM public.households h WHERE h.id = v_foyer AND h.primary_guardian_id IS NOT NULL;

  RETURN private.ge_conclure(v_g, p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(v_classe), 'demande', p_demande,
             'enseignant', p_enseignant, 'prix_mineur', v_prix),
           'demande', p_demande, v_foyer, v_o ->> 'motif',
           pg_catalog.jsonb_build_object('classe', v_classe, 'enseignant', p_enseignant, 'prix_mineur', v_prix));
END;
$function$;
REVOKE ALL ON FUNCTION public.creer_cours_individuel_depuis_demande(uuid, uuid, bigint, text, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.creer_cours_individuel_depuis_demande(uuid, uuid, bigint, text, text, uuid) TO authenticated;

-- Pour la direction : les enseignants que ce cours peut recevoir (genre de l'eleve, langue du cours, recrutes), et ce que
-- chacun a a l'horaire demande : "libre", "hors_disponibilites" (rien de pris, mais il n'a pas declare ces heures : le cours se
-- cree quand meme), "pris" ou "heures_pleines" (la creation serait refusee). Les libres d'abord. Lecture seule.
CREATE FUNCTION public.enseignants_cours_individuel(p_demande uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = off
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
                           AND app_private.creneau_recurrent_chevauche_session(
                                 v.jour, v.heure, v_d.fuseau_iana, v.minute + v.duree, s.started_at, s.ended_at)) AS pris,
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
REVOKE ALL ON FUNCTION public.enseignants_cours_individuel(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.enseignants_cours_individuel(uuid) TO authenticated;
$charge$; BEGIN IF pg_catalog.md5(t) <> '8072249d43ac878dd00ff63a4a516549' THEN RAISE EXCEPTION 'morceau 13 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.fac_prix_accorde(uuid,date,text,bigint)')) IS DISTINCT FROM 'e569d48ae3a0f6b63b2acb421ae4aae6' THEN
  RAISE EXCEPTION 'morceau 13 : le morceau 12 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.enseignants_cours_individuel(uuid)')) = 'e0b797ede58259f0ff73820fc2d2ee83' THEN
  RAISE EXCEPTION 'morceau 13 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
