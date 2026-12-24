-- Les avis d'un cours individuel disent « cours individuel » (pilote, 24/12/2026 : « il doit savoir qu'il a un nouveau
-- cours, avec qui, quels jours, quelle heure ; cloche et notification du telephone, pas de courriel »).
--   * l'enseignant : un seul avis au lieu de deux, avec l'eleve, les jours et l'heure chez lui, sans courriel ;
--   * la famille et l'eleve : le mot juste, et un seul avis quand le cours est cree, au lieu de trois ;
--   * une demande individuelle fermee garde ses mots dans le suivi de la famille ;
--   * une classe : rien ne change.
-- S'installe apres 20261226370800. Aucune table, aucune ligne, aucun droit ne change.

DO $garde$
DECLARE
  v_x record;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('public.creer_cours_individuel_depuis_demande(uuid,uuid,bigint,text,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'avis individuels : 20261226370800 d''abord, rien n''est installe';
  END IF;
  FOR v_x IN SELECT * FROM (VALUES
    ('private.notifier_classe(uuid,text,uuid,timestamp with time zone,uuid[],uuid[],boolean)', '422172208fb624303c89e4989523e219'),
    ('private.suivi_attente_notifier_enseignant()', 'a4503cd51bd5f9a149e9d21665bf2dd6'),
    ('public.courriel_depuis_notification()', '50fcc127e5d1a1962228cca7ab0dbf13'),
    ('public.creer_cours_individuel_depuis_demande(uuid,uuid,bigint,text,text,uuid)', '538f9736ee5d82ac08deda593d8ef028'),
    ('public.formats_cours_foyer()', '64e7f0c82050de6cb48ea663da7b5112')
  ) AS t(f, attendu) LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_x.f);
    IF v_md5 IS DISTINCT FROM v_x.attendu THEN
      RAISE EXCEPTION 'avis individuels : % n''est pas celle attendue (%), rien n''est installe', v_x.f, coalesce(v_md5, 'absente');
    END IF;
  END LOOP;
END
$garde$;

CREATE OR REPLACE FUNCTION private.notifier_classe(p_groupe_id uuid, p_evenement text, p_session uuid DEFAULT NULL::uuid, p_instant timestamp with time zone DEFAULT NULL::timestamp with time zone, p_eleves uuid[] DEFAULT NULL::uuid[], p_enseignants uuid[] DEFAULT NULL::uuid[], p_sans_enseignant boolean DEFAULT false)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_groupe public.groupes%ROWTYPE;
  v_equivalents text[];
  v_prochaine timestamptz;
  v_n integer;
  -- H27 (19/12/2026).
  v_motif jsonb;
BEGIN
  IF p_groupe_id IS NULL OR p_evenement IS NULL THEN
    RETURN 0;
  END IF;
  SELECT * INTO v_groupe FROM public.groupes g WHERE g.id = p_groupe_id;

  -- Un cours individuel a deja un enseignant quand il est cree : l'avis de l'enseignant affecte le dit, avec le bon mot.
  IF p_evenement = 'classe_creee' AND v_groupe.format = 'individuel' AND v_groupe.teacher_id IS NOT NULL THEN
    RETURN 0;
  END IF;

  -- Les evenements d'un chemin plus ancien qui disent deja le meme fait.
  v_equivalents := CASE p_evenement
    WHEN 'classe_creee'       THEN ARRAY['classe_validee', 'classe_changee']
    WHEN 'eleve_inscrit'      THEN ARRAY['classe_creee', 'classe_validee', 'classe_changee']
    WHEN 'eleve_retire'       THEN ARRAY['classe_changee', 'classe_supprimee']
    WHEN 'creneau_change'     THEN ARRAY['classe_creee', 'classe_validee']
    WHEN 'seance_annulee'     THEN ARRAY['classe_supprimee', 'classe_changee']
    WHEN 'enseignante_absente' THEN ARRAY['remplacement_propose']
    WHEN 'classe_supprimee'   THEN ARRAY['classe_changee']
    ELSE ARRAY[]::text[]
  END;
  -- « Tout est pret » (ou « votre cours individuel est pret ») le dit deja a la famille.
  IF p_evenement = 'enseignant_affecte' AND v_groupe.format = 'individuel' THEN
    v_equivalents := ARRAY['classe_validee', 'tout_est_pret'];
  END IF;

  -- COURRIELS-UX : une classe creee, ou un eleve qui la rejoint, se dit avec
  -- sa prochaine seance prevue (les declencheurs sont differes : les seances
  -- materialisees dans la meme transaction sont deja la).
  IF p_instant IS NULL AND p_evenement IN ('classe_creee', 'eleve_inscrit') THEN
    SELECT pg_catalog.min(s.started_at) INTO v_prochaine
      FROM public.sessions s
     WHERE s.groupe_id = p_groupe_id
       AND s.deleted_at IS NULL
       AND s.status = 'planned'
       AND s.started_at > pg_catalog.now();
  END IF;

  -- H27 (19/12/2026, H26 6) : une seance annulee dit pourquoi, la regle des ecrans (private.seance_motif_annulation).
  IF p_evenement = 'seance_annulee' AND p_session IS NOT NULL THEN
    v_motif := private.seance_motif_annulation(p_session);
  END IF;

  WITH eleves AS (
    SELECT gm.student_id
      FROM public.groupe_membres gm
     WHERE gm.groupe_id = p_groupe_id
       AND p_eleves IS NULL
       AND (gm.left_at IS NULL
            -- Une classe fermee : ses membres sortent dans la meme
            -- transaction (cloturer_groupe) ; ils sont prevenus.
            OR (p_evenement = 'classe_supprimee' AND gm.left_at >= pg_catalog.now()))
    UNION
    SELECT e FROM pg_catalog.unnest(coalesce(p_eleves, ARRAY[]::uuid[])) AS e
  ),
  personnes AS (
    -- L'eleve lui-meme.
    SELECT p.id AS destinataire, p.household_id AS foyer, 'soi'::text AS portee,
           h.timezone AS fuseau, 1 AS rang, p.first_name AS prenom
      FROM eleves e
      JOIN public.profiles p ON p.id = e.student_id AND p.deleted_at IS NULL
      LEFT JOIN public.households h ON h.id = p.household_id
    UNION ALL
    -- Les tuteurs de son foyer.
    SELECT t.id, p.household_id, 'foyer', h.timezone, 2, p.first_name
      FROM eleves e
      JOIN public.profiles p ON p.id = e.student_id AND p.deleted_at IS NULL
      JOIN public.households h ON h.id = p.household_id AND h.deleted_at IS NULL
      JOIN public.profiles t ON t.deleted_at IS NULL
                            AND t.role = 'guardian'
                            AND (t.id = h.primary_guardian_id OR t.household_id = h.id)
     WHERE t.id <> e.student_id
    UNION ALL
    -- L'enseignante de la classe, et celles donnees (l'ancienne).
    SELECT x.id, NULL::uuid, 'classe', coalesce(tp.timezone_iana, v_groupe.timezone_iana), 3, NULL::text
      FROM (SELECT v_groupe.teacher_id AS id
            UNION
            SELECT e FROM pg_catalog.unnest(coalesce(p_enseignants, ARRAY[]::uuid[])) AS e) x
      JOIN public.profiles p ON p.id = x.id AND p.deleted_at IS NULL
      LEFT JOIN public.teacher_profiles tp ON tp.profile_id = x.id
     WHERE NOT p_sans_enseignant
  ),
  destinataires AS (
    -- Une personne, une ligne : l'eleve avant le tuteur avant l'enseignante.
    SELECT DISTINCT ON (destinataire) destinataire, foyer, portee, fuseau
      FROM personnes
     ORDER BY destinataire, rang
  ),
  -- COURRIELS-UX : les prenoms des eleves concernes, pour un tuteur seulement.
  prenoms AS (
    SELECT x.destinataire,
           pg_catalog.jsonb_agg(DISTINCT x.prenom ORDER BY x.prenom) AS eleves
      FROM personnes x
      JOIN destinataires d ON d.destinataire = x.destinataire AND d.portee = x.portee
     WHERE x.portee = 'foyer' AND x.prenom IS NOT NULL AND pg_catalog.btrim(x.prenom) <> ''
     GROUP BY x.destinataire
  )
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  SELECT d.destinataire, d.foyer, p_evenement,
         pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'groupe_id', p_groupe_id,
           'session_id', p_session,
           'portee', d.portee,
           'debut_local', CASE WHEN p_instant IS NULL THEN NULL
                               ELSE pg_catalog.to_char(
                                 p_instant AT TIME ZONE coalesce(d.fuseau, v_groupe.timezone_iana, 'UTC'),
                                 'YYYY-MM-DD"T"HH24:MI:SS') END,
           'prochaine_local', CASE WHEN v_prochaine IS NULL THEN NULL
                                   ELSE pg_catalog.to_char(
                                     v_prochaine AT TIME ZONE coalesce(d.fuseau, v_groupe.timezone_iana, 'UTC'),
                                     'YYYY-MM-DD"T"HH24:MI:SS') END,
           'fuseau', CASE WHEN p_instant IS NULL AND v_prochaine IS NULL THEN NULL
                          ELSE coalesce(d.fuseau, v_groupe.timezone_iana, 'UTC') END,
           'classe', nullif(pg_catalog.btrim(v_groupe.libelle), ''),
           'format', CASE WHEN v_groupe.format = 'individuel' THEN v_groupe.format END,
           'eleves', pr.eleves,
           'motif_annulation_code', v_motif ->> 'code',
           'motif_annulation', v_motif ->> 'motif')),
         CASE d.portee
           WHEN 'soi' THEN '/eleve'
           WHEN 'foyer' THEN
             CASE
               -- CL-SANS-PROF (20261210208000) : une classe sans enseignant n'a pas encore de page pour la famille
               -- (mes_groupes_famille_v) ; son accueil la montre.
               WHEN p_evenement IN ('eleve_retire', 'classe_supprimee') OR v_groupe.teacher_id IS NULL THEN '/tuteur'
               WHEN p_session IS NOT NULL THEN '/tuteur/classes/' || p_groupe_id::text || '/planning'
               ELSE '/tuteur/classes/' || p_groupe_id::text
             END
           ELSE
             CASE WHEN p_session IS NOT NULL THEN '/enseignant/journee'
                  ELSE '/enseignant/classes' END
         END
    FROM destinataires d
    LEFT JOIN prenoms pr ON pr.destinataire = d.destinataire
   WHERE NOT coalesce(p_evenement = 'enseignant_change'
                           AND d.portee = 'classe'
                           AND d.destinataire = v_groupe.teacher_id, false)
     AND NOT EXISTS (
     SELECT 1 FROM public.notifications n
      WHERE n.destinataire = d.destinataire
        AND n.cree_le = pg_catalog.now()
        AND (n.evenement = p_evenement OR n.evenement = ANY (v_equivalents))
        AND (n.params ->> 'groupe_id' IS NULL OR n.params ->> 'groupe_id' = p_groupe_id::text)
        AND (p_session IS NULL
             OR n.params ->> 'session_id' IS NULL
             OR n.params ->> 'session_id' = p_session::text)
   );
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
END;
$function$;

CREATE OR REPLACE FUNCTION private.suivi_attente_notifier_enseignant()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_g public.groupes%ROWTYPE;
  v_fuseau text;
  v_premier timestamptz;
  v_eleves integer;
  v_tranche text;
  v_prenom text;
  v_creneau jsonb;
BEGIN
  IF NEW.teacher_id IS NULL OR NEW.teacher_id IS NOT DISTINCT FROM OLD.teacher_id THEN
    RETURN NULL;
  END IF;
  -- L'etat final de la classe : fermee ou reprise avant la validation, rien.
  SELECT * INTO v_g FROM public.groupes g WHERE g.id = NEW.id;
  IF NOT FOUND OR v_g.teacher_id IS DISTINCT FROM NEW.teacher_id
     OR v_g.ended_at IS NOT NULL OR v_g.etat <> 'active' THEN
    RETURN NULL;
  END IF;
  SELECT coalesce(tp.timezone_iana, v_g.timezone_iana) INTO v_fuseau
    FROM public.teacher_profiles tp WHERE tp.profile_id = v_g.teacher_id;
  v_fuseau := coalesce(v_fuseau, v_g.timezone_iana, 'UTC');
  SELECT min(s.started_at) INTO v_premier
    FROM public.sessions s
   WHERE s.groupe_id = v_g.id AND s.deleted_at IS NULL AND s.started_at > pg_catalog.now();
  SELECT count(*)::integer INTO v_eleves
    FROM public.groupe_membres gm
   WHERE gm.groupe_id = v_g.id AND gm.left_at IS NULL;
  -- La tranche d'age : celles des eleves presents, dans l'ordre de la table.
  SELECT pg_catalog.string_agg(x.nom_humain, ', ' ORDER BY x.ordre) INTO v_tranche
    FROM (
      SELECT DISTINCT ca.nom_humain, ca.ordre
        FROM public.groupe_membres gm
        JOIN public.student_profiles sp ON sp.profile_id = gm.student_id
        JOIN public.cohortes_age ca ON ca.code = sp.cohorte
       WHERE gm.groupe_id = v_g.id AND gm.left_at IS NULL
    ) x;

  -- Un cours individuel : avec qui, quels jours et a quelle heure chez l'enseignant (ses seances des 14 premiers jours).
  IF v_g.format = 'individuel' THEN
    SELECT pg_catalog.min(nullif(pg_catalog.btrim(p.first_name), '')) INTO v_prenom
      FROM public.groupe_membres gm JOIN public.profiles p ON p.id = gm.student_id
     WHERE gm.groupe_id = v_g.id AND gm.left_at IS NULL AND v_eleves = 1;
    SELECT CASE WHEN count(*) > 0 THEN pg_catalog.jsonb_build_object(
             'jours', pg_catalog.jsonb_agg(extract(isodow FROM x.local)::int ORDER BY extract(isodow FROM x.local)),
             'heures_locales', pg_catalog.jsonb_agg(extract(hour FROM x.local)::int ORDER BY extract(isodow FROM x.local)),
             'minutes_locales', pg_catalog.jsonb_agg(extract(minute FROM x.local)::int ORDER BY extract(isodow FROM x.local))) END
      INTO v_creneau
      FROM (
        SELECT DISTINCT ON (extract(isodow FROM s.started_at AT TIME ZONE v_fuseau)) s.started_at AT TIME ZONE v_fuseau AS local
          FROM public.sessions s
         WHERE s.groupe_id = v_g.id AND s.deleted_at IS NULL AND s.status = 'planned'
           AND s.started_at >= v_premier AND s.started_at < v_premier + interval '14 days'
         ORDER BY extract(isodow FROM s.started_at AT TIME ZONE v_fuseau), s.started_at
      ) x;
  END IF;

  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  SELECT p.id, NULL, 'enseignant_affecte',
         pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'groupe_id', v_g.id,
           'portee', 'classe',
           'classe', v_g.libelle,
           'fuseau', v_fuseau,
           'eleves_n', v_eleves,
           'public', v_g.type_public,
           'tranche', v_tranche,
           'format', CASE WHEN v_g.format = 'individuel' THEN v_g.format END,
           'eleve_prenom', v_prenom,
           'creneau', v_creneau,
           'debut_local', CASE WHEN v_premier IS NULL THEN NULL
                               ELSE pg_catalog.to_char(v_premier AT TIME ZONE v_fuseau,
                                                       'YYYY-MM-DD"T"HH24:MI:SS') END)),
         '/enseignant/classes'
    FROM public.profiles p
   WHERE p.id = v_g.teacher_id AND p.deleted_at IS NULL
     AND NOT EXISTS (
       SELECT 1 FROM public.notifications n
        WHERE n.destinataire = p.id
          AND n.evenement = 'enseignant_affecte'
          AND n.cree_le = pg_catalog.now()
          AND n.params ->> 'groupe_id' = v_g.id::text);
  RETURN NULL;
END;
$function$;

CREATE OR REPLACE FUNCTION public.courriel_depuis_notification()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  -- Pilote, 24/12/2026 : un nouveau cours individuel se dit a l'enseignant dans l'application et sur son telephone.
  IF NEW.evenement = 'enseignant_affecte' AND NEW.params ->> 'portee' = 'classe'
     AND NEW.params ->> 'format' = 'individuel' THEN
    RETURN NULL;
  END IF;
  -- COURRIELS-COMPLETS (11/12/2026) : jamais par courriel, quelle que soit la ligne de l'interrupteur.
  IF NEW.evenement IN ('signalement_eleve_recu', 'signalement_depose', 'contact_masque', 'fuite_signalee',
                       'message_academie_eleve', 'annonce_direction') THEN
    RETURN NULL;
  END IF;
  -- DECISION-NOTIFICATIONS-COURRIEL (01/11/2026) : application seulement.
  -- H15 (18/12/2026) : sauf le repli d'une personne dont le push ne marche pas ; la porte des courriels decide.
  -- H17 (18/12/2026) : ou le repli d'une seule portee (« modele:portee » dans le reglage), le remplacant retenu.
  IF NOT private.notification_avec_courriel(NEW.evenement, NEW.params ->> 'portee')
     AND NOT private.courriel_repli_sans_push(NEW.evenement, NEW.destinataire)
     AND NOT (nullif(NEW.params ->> 'portee', '') IS NOT NULL
              AND private.courriel_repli_sans_push(NEW.evenement || ':' || (NEW.params ->> 'portee'),
                                                   NEW.destinataire)) THEN
    RETURN NULL;
  END IF;
  PERFORM public.courriel_enfiler(
    CASE
      WHEN NEW.evenement IN ('paiement_relance', 'acces_suspendu_paiement', 'acces_retabli_paiement',
                             'paiement_recu', 'remboursement_effectue', 'litige_ouvert', 'litige_clos',
                             'paiement_echoue', 'remboursement_demande', 'remboursement_echec')
        THEN 'facturation'
      WHEN NEW.evenement IN ('demande_recue', 'classe_validee', 'demande_close', 'demande_presentation',
                             'demande_horaire_recue', 'demande_prise_en_charge', 'creneau_contre_propose',
                             'creneau_personnalise_demande', 'places_disponibles', 'creneaux_nouvelles_demandes',
                             'creneaux_classe_peut_ouvrir', 'creneaux_demande_attend', 'creneaux_resume_matin',
                             'creneaux_reponse_famille', 'creneaux_demande_annulee')
        THEN 'inscription'
      WHEN NEW.evenement IN ('message_candidat_recu', 'candidature_enseignant_a_examiner', 'entretien_annule',
                             'bienvenue_equipe', 'piece_identite_deposee')
        THEN 'recrutement'
      WHEN NEW.evenement IN ('compte_corrige', 'enfant_ajoute', 'eleve_depart_enregistre', 'capacites_changees',
                             'dossier_attribue', 'suppression_compte_demandee', 'versement_coordonnees_a_valider',
                             'versement_coordonnees_validees')
        THEN 'compte'
      ELSE 'classes' END,
    NEW.evenement,
    public.courriel_adresse_profil(NEW.destinataire),
    NEW.destinataire,
    NEW.params || pg_catalog.jsonb_build_object('destination', NEW.destination),
    'notification:' || NEW.id::text);
  RETURN NULL;
END;
$function$;

CREATE OR REPLACE FUNCTION public.creer_cours_individuel_depuis_demande(p_demande uuid, p_enseignant uuid, p_prix_mineur bigint, p_libelle text, p_motif text, p_cle uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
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
  -- Un seul avis a la famille : « tout est pret », qui nomme l'eleve et part aussi par courriel ; s'il ne peut pas partir
  -- (aucune seance a venir), « votre cours individuel est pret ».
  IF private.suivi_attente_notifier_pret(v_classe) = 0 THEN
  PERFORM private.ge_notifier_personne(h.primary_guardian_id, 'classe_validee',
            pg_catalog.jsonb_build_object('groupe_id', v_classe, 'demande_id', p_demande, 'format', 'individuel'),
            CASE WHEN (SELECT r.role::text FROM public.profiles r WHERE r.id = h.primary_guardian_id) = 'student'
              THEN '/eleve' ELSE '/tuteur/classes/' || v_classe::text END,
            'cy_classe:' || p_demande::text)
     FROM public.households h WHERE h.id = v_foyer AND h.primary_guardian_id IS NOT NULL;
  END IF;

  RETURN private.ge_conclure(v_g, p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(v_classe), 'demande', p_demande,
             'enseignant', p_enseignant, 'prix_mineur', v_prix),
           'demande', p_demande, v_foyer, v_o ->> 'motif',
           pg_catalog.jsonb_build_object('classe', v_classe, 'enseignant', p_enseignant, 'prix_mineur', v_prix));
END;
$function$;

CREATE OR REPLACE FUNCTION public.formats_cours_foyer()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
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
             -- Les demandes individuelles fermees : leur suivi garde les mots du cours individuel.
             'demandes_fermees', coalesce((SELECT pg_catalog.jsonb_agg(f.id ORDER BY f.created_at DESC, f.id)
                FROM public.demandes_horaires_famille f
               WHERE f.eleve_id = p.id AND f.format = 'individuel' AND f.etat IN ('refusee', 'retiree')), '[]'::jsonb),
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
