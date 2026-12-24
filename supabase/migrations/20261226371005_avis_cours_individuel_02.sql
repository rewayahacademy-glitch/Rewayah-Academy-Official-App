DO $m$ DECLARE t text := $charge$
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
$charge$; BEGIN IF pg_catalog.md5(t) <> '88a7aa045567a394fd9abbe03bfb6678' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.suivi_attente_notifier_enseignant()')) IS DISTINCT FROM '3ef11e4c641097a563d7f34f1cdd9986' THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.formats_cours_foyer()')) = '9000ab6024312334788240b8749bf71f' THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
