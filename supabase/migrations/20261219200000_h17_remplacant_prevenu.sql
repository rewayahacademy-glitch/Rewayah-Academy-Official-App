-- H17 REMPLACANT PREVENU (verification independante « Remplacement et notifications, de bout en bout », 18/12/2026).
-- Directeur : « Assure-toi que les notifs marchent, les push, etc. Car une grande promesse est construite autour...
-- Comme les remplacements pour etre sur que l'eleve ne manque jamais ses cours. »
-- Constat et preuves : docs/current/HARMONISATION-2026-12-17/H17-VERIF-REMPLACEMENT.md.
--
-- Deux defauts du circuit du remplacement, prouves en production (30 jours) et sur un Postgres nu :
--   F1. Le remplacant retenu n'etait jamais prevenu que la seance lui etait confiee quand le serveur decidait : a
--       l'echeance de la pre-alerte (etape c de private.remplacement_auto_passer, le remplacant « pret » devient
--       l'enseignant de la seance) ni a la fin de la fenetre de priorite (private.remplacement_fenetres_passer). Le
--       declencheur des enseignants l'excluait expressement de « remplacement_pris » ; l'ecran lui avait dit « Restez
--       disponible ». En production, les 2 remplacements pris en 30 jours n'ont jamais vu le remplacant entrer.
--   F2. A la meme echeance, l'absence automatique (origine « auto ») part a toute l'equipe comme une proposition
--       (« remplacement_propose » : push, cloche et, depuis H15, courriel de repli) alors que la seance est deja
--       confiee, dans la meme transaction : une fausse alerte (27/11 en production : 7 courriels « Un remplacement vous
--       est propose » pour une seance deja prise).
--
-- Ce qui change, et rien d'autre :
--   1. public.remplacements_seance_notifier_enseignants (corps de production du 18/12, md5 de prosrc verifie, recopie
--      puis complete) : plus de proposition a l'equipe pour une absence d'origine « auto » ; le remplacant (pris ou
--      designe par la direction) recoit sa propre notification « remplacement_pris », portee « remplacant_maintenant »
--      (la seance a commence : le push dit d'entrer dans la salle) ou « remplacant », destination /enseignant/journee,
--      sauf quand il a decide lui-meme dans son propre appel ; l'equipe garde la phrase generale, sans lui.
--   2. Repli par courriel du remplacant sans push (regle 8 du CLAUDE.md, interet evident de l'eleve ; amende la
--      decision du pilote du 18/12 « remplacement_pris sans repli », prise parce qu'il « n'attend aucun geste » : pour
--      le remplacant, il en attend un, entrer dans la salle) : le reglage courriels.repli_sans_push accepte une ligne
--      « modele:portee » ; public.courriel_enfiler et public.courriel_depuis_notification (corps de production du 18/12,
--      md5 verifies) la lisent. Deux lignes ajoutees : « remplacement_pris:remplacant_maintenant » et
--      « remplacement_pris:remplacant ». L'equipe, qui recoit « remplacement_pris » sans portee, n'a toujours aucun
--      courriel. Toutes les regles H15 valent : un par personne et par alerte, enseignant actif seulement, plafond
--      notifications.seuil_diffusion.
-- Les fonctions du remplacement (remplacement_auto_passer, fenetres, choix), du push, de la paie et des diffusions ne
-- sont pas touchees.
--
-- Mots d'effacement : DROP 0, DELETE 0, TRUNCATE 0. Un UPDATE d'une table de reglage (public.app_config, cle
-- courriels.repli_sans_push) ; aucune donnee de personne.
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : H15 installee ; les trois corps remplaces sont ceux de la production du 18/12/2026 (md5 de prosrc), ou
--    deja ceux de ce lot.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.courriel_repli_sans_push(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.push_marche(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.remplacant_eligible_sans_genre(uuid,uuid)') IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'courriels.repli_sans_push'
                     AND pg_catalog.jsonb_typeof(value) = 'array') THEN
    RAISE EXCEPTION 'H17 : H15 (20261218500000) n''est pas installee';
  END IF;
  FOR v_attendu IN
    SELECT x.f, x.avant, x.apres
      FROM (VALUES
        ('public.remplacements_seance_notifier_enseignants()',
         'b8989a9375a966fbf7c726110bf85974', '26b4dd2affe2d6f856f8d905f64894af'),
        ('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)',
         '79739103feb96b64253492d5f61ef9ce', '4a9c5defff9d2c589d02f05994e9fb0c'),
        ('public.courriel_depuis_notification()',
         '25420281609459d03c3454b62d335d82', '50fcc127e5d1a1962228cca7ab0dbf13')
      ) AS x(f, avant, apres)
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_attendu.avant, v_attendu.apres) THEN
      RAISE EXCEPTION 'H17 preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_attendu.f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Reglage (jamais en dur dans le code) : le repli par courriel du seul remplacant retenu.
-- ---------------------------------------------------------------------------------------------------------------------
UPDATE public.app_config
   SET value = value || '["remplacement_pris:remplacant_maintenant"]'::jsonb, updated_at = pg_catalog.now()
 WHERE key = 'courriels.repli_sans_push'
   AND pg_catalog.jsonb_typeof(value) = 'array'
   AND NOT value ? 'remplacement_pris:remplacant_maintenant';
UPDATE public.app_config
   SET value = value || '["remplacement_pris:remplacant"]'::jsonb, updated_at = pg_catalog.now()
 WHERE key = 'courriels.repli_sans_push'
   AND pg_catalog.jsonb_typeof(value) = 'array'
   AND NOT value ? 'remplacement_pris:remplacant';

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Le declencheur des enseignants (F1, F2).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.remplacements_seance_notifier_enseignants()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_evenement text;
  v_portee text;
BEGIN
  IF NEW.evenement = 'absence_declaree' THEN
    -- H17 (18/12/2026) : une absence posee par le serveur (origine « auto », etape c de
    -- private.remplacement_auto_passer) est suivie, dans la meme transaction, du remplacement pris par l'enseignant
    -- pret. La proposer a l'equipe (« J'accepte ») serait une fausse alerte pour une seance deja confiee : push, cloche
    -- et, depuis H15, courriel de repli a chaque enseignant sans push. Seule l'absence declaree par une personne
    -- (origine « manuelle ») ouvre la proposition.
    IF NEW.origine = 'auto' THEN
      RETURN NEW;
    END IF;
    v_evenement := 'remplacement_propose';
  ELSE
    v_evenement := 'remplacement_pris';
  END IF;
  INSERT INTO public.notifications (destinataire, evenement, params, destination)
  SELECT p.id, v_evenement,
         pg_catalog.jsonb_build_object('session_id', NEW.session_id),
         '/enseignant/journee/remplacements'
    FROM public.profiles p
    JOIN public.teacher_profiles tp ON tp.profile_id = p.id
   WHERE p.role = 'teacher'
     AND p.id <> NEW.enseignant_titulaire_id
     -- H17 : le remplacant (pris ou designe par la direction) a sa propre notification, ci-dessous ; jamais la phrase
     -- generale de l'equipe.
     AND (NEW.enseignant_remplacant_id IS NULL OR p.id <> NEW.enseignant_remplacant_id)
     AND p.account_status = 'active'
     AND p.deleted_at IS NULL
     AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
     AND tp.deleted_at IS NULL
     AND tp.kyc_status = 'approved'
     AND private.remplacant_eligible_sans_genre(NEW.session_id, p.id);
  -- H17 (18/12/2026) : le remplacant apprend que la seance lui est confiee. Avant ce lot, personne ne le lui disait
  -- quand le serveur decidait (echeance de la pre-alerte, fin de la fenetre de priorite) : l'ecran lui avait dit
  -- « Restez disponible ». Portee « remplacant_maintenant » si la seance a commence (le push dit d'entrer dans la salle),
  -- « remplacant » sinon. Rien quand il a decide lui-meme dans son propre appel : son ecran le lui dit deja.
  IF NEW.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
     AND NEW.enseignant_remplacant_id IS NOT NULL
     AND auth.uid() IS DISTINCT FROM NEW.enseignant_remplacant_id THEN
    SELECT CASE WHEN s.started_at <= pg_catalog.now() THEN 'remplacant_maintenant' ELSE 'remplacant' END
      INTO v_portee
      FROM public.sessions s
     WHERE s.id = NEW.session_id;
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES (NEW.enseignant_remplacant_id, 'remplacement_pris',
            pg_catalog.jsonb_build_object('session_id', NEW.session_id,
                                          'portee', coalesce(v_portee, 'remplacant')),
            '/enseignant/journee');
  END IF;
  RETURN NEW;
END;
$function$;

COMMENT ON FUNCTION public.remplacements_seance_notifier_enseignants() IS
  'Declencheur AFTER INSERT de public.remplacements_seance. Absence declaree par une personne : remplacement_propose a l''equipe eligible. Absence d''origine auto (etape c de private.remplacement_auto_passer, toujours suivie du remplacement pris) : rien (H17, F2). Remplacement pris ou designe : remplacement_pris a l''equipe sans le remplacant, et au remplacant sa propre notification (portee remplacant_maintenant ou remplacant, destination /enseignant/journee), sauf s''il a decide dans son propre appel (H17, F1).';

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. La porte des courriels lit une ligne « modele:portee » du reglage de repli.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.courriel_enfiler(p_categorie text, p_modele text, p_adresse text, p_profil uuid, p_donnees jsonb, p_cle text, p_origine text DEFAULT 'auto'::text, p_auteur uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_adresse text := pg_catalog.lower(pg_catalog.btrim(p_adresse));
  v_cat public.courriel_categories%ROWTYPE;
  v_donnees jsonb := coalesce(p_donnees, '{}'::jsonb);
  v_jeton text;
  v_prenom text;
  v_id uuid;
  v_role text;
  -- H15 (18/12/2026).
  v_repli boolean;
  v_existant uuid;
  v_session text;
  v_cycle text;
BEGIN
  -- H15 (18/12/2026) : une alerte de remplacement ou un incident de seance, pour une personne dont le push ne marche
  -- pas, part par courriel (private.courriel_repli_sans_push, reglage courriels.repli_sans_push).
  v_repli := private.courriel_repli_sans_push(p_modele, p_profil)
  -- H17 (18/12/2026) : ou la ligne du reglage qui ne vise qu'une portee (« modele:portee »), lue dans les donnees : le
  -- remplacant retenu, et lui seul parmi les destinataires de remplacement_pris, recoit « la seance vous est confiee »
  -- par courriel quand son push ne marche pas.
             OR (nullif(v_donnees ->> 'portee', '') IS NOT NULL
                 AND private.courriel_repli_sans_push(p_modele || ':' || (v_donnees ->> 'portee'), p_profil));

  -- H3 (17/12/2026) : la porte unique. Un modele « jamais de courriel » ne cree aucune ligne, d'ou qu'il vienne,
  -- sauf repli (H15). L'incident de la direction est toujours pose dans l'application.
  IF p_modele = ANY (private.app_config_liste('courriels.modeles_jamais')) THEN
    PERFORM private.courriel_refuse_vers_application(p_modele, p_profil, v_donnees);
    IF NOT v_repli THEN
      RETURN NULL;
    END IF;
  END IF;

  SELECT * INTO v_cat FROM public.courriel_categories WHERE code = p_categorie;
  IF NOT FOUND OR NOT v_cat.active OR v_adresse IS NULL OR v_adresse = '' THEN
    RETURN NULL;
  END IF;

  IF p_profil IS NOT NULL THEN
    -- Un mineur n'est jamais destinataire d'un courriel, quel que soit le modele
    -- (SUIVI-ATTENTE, 13/11/2026) : son tuteur est prevenu par la portee « foyer ».
    IF private.com_est_mineur(p_profil) THEN
      RETURN NULL;
    END IF;
    -- Un compte enfant a une adresse technique : on ne lui ecrit jamais.
    IF EXISTS (SELECT 1 FROM auth.users u
                WHERE u.id = p_profil AND u.raw_app_meta_data ? 'child_of') THEN
      RETURN NULL;
    END IF;
    SELECT p.first_name, p.role::text INTO v_prenom, v_role FROM public.profiles p WHERE p.id = p_profil;
    IF v_prenom IS NOT NULL AND NOT v_donnees ? 'prenom' THEN
      v_donnees := v_donnees || pg_catalog.jsonb_build_object('prenom', v_prenom);
    END IF;
  END IF;

  -- H3, DIR-3 : la direction recoit au plus un courriel automatique par 24 h et par adresse ; l'urgent est en push.
  -- Les categories compte, facturation et direction (securite, argent, message ecrit par une personne) et les rappels
  -- d'entretien (entretien_*, a l'heure pres) ne sont pas vises. H15 : le repli non plus (l'urgent n'a pas de push).
  IF p_origine = 'auto' AND v_role IN ('admin', 'controller', 'accountant') AND NOT v_repli
     AND p_categorie IN ('classes', 'recrutement', 'inscription', 'nouvelles')
     AND p_modele NOT LIKE 'entretien\_%'
     AND EXISTS (SELECT 1 FROM public.courriels_sortants s
                  WHERE s.destinataire_adresse = v_adresse
                    AND s.cree_le > pg_catalog.now() - interval '24 hours'
                    AND s.origine = 'auto' AND s.statut <> 'echec'
                    AND s.modele NOT LIKE 'entretien\_%'
                    AND s.categorie IN ('classes', 'recrutement', 'inscription', 'nouvelles')) THEN
    RETURN NULL;
  END IF;

  -- H3, NOT-2 : un modele d'information n'ecrit qu'un courriel par adresse et par 24 h.
  IF p_origine = 'auto' AND NOT v_repli AND p_modele = ANY (private.app_config_liste('courriels.modeles_une_par_jour'))
     AND EXISTS (SELECT 1 FROM public.courriels_sortants s
                  WHERE s.destinataire_adresse = v_adresse
                    AND s.cree_le > pg_catalog.now() - interval '24 hours'
                    AND s.statut <> 'echec'
                    AND s.modele = ANY (private.app_config_liste('courriels.modeles_une_par_jour'))) THEN
    RETURN NULL;
  END IF;

  -- H15 : un courriel de repli par personne et par alerte (meme modele, meme seance, meme cycle) ; quand la meme alerte
  -- arrive par un second chemin (la notification, puis l'appel direct qui porte la classe), elle complete la ligne en
  -- attente. Au plus notifications.seuil_diffusion courriels de repli par alerte (arbitrage du 17/12 : une diffusion a
  -- plus de 50 personnes n'envoie jamais un courriel par personne).
  IF v_repli THEN
    v_session := v_donnees ->> 'session_id';
    v_cycle := v_donnees ->> 'cycle';
    SELECT s.id INTO v_existant
      FROM public.courriels_sortants s
     WHERE s.destinataire_profil = p_profil AND s.modele = p_modele AND s.donnees ? 'repli'
       AND s.cree_le > pg_catalog.now() - interval '24 hours'
       AND (s.donnees ->> 'session_id') IS NOT DISTINCT FROM v_session
       AND (s.donnees ->> 'cycle') IS NOT DISTINCT FROM v_cycle
     ORDER BY s.cree_le DESC
     LIMIT 1;
    IF v_existant IS NOT NULL THEN
      UPDATE public.courriels_sortants s
         SET donnees = s.donnees || v_donnees
       WHERE s.id = v_existant AND s.statut = 'en_attente';
      RETURN v_existant;
    END IF;
    IF (SELECT pg_catalog.count(*) FROM public.courriels_sortants s
         WHERE s.modele = p_modele AND s.donnees ? 'repli'
           AND s.cree_le > pg_catalog.now() - interval '24 hours'
           AND (s.donnees ->> 'session_id') IS NOT DISTINCT FROM v_session
           AND (s.donnees ->> 'cycle') IS NOT DISTINCT FROM v_cycle)
       >= public.app_config_int('notifications.seuil_diffusion', 50) THEN
      RETURN NULL;
    END IF;
    v_donnees := v_donnees || pg_catalog.jsonb_build_object('repli', true);
  END IF;

  IF NOT v_cat.essentielle THEN
    IF EXISTS (SELECT 1 FROM public.courriel_desinscriptions d
                WHERE d.adresse = v_adresse AND d.categorie = p_categorie) THEN
      RETURN NULL;
    END IF;
    v_jeton := pg_catalog.translate(
                 pg_catalog.encode(extensions.gen_random_bytes(24), 'base64'), '+/=', '-_');
    INSERT INTO public.courriel_jetons_desinscription (empreinte, adresse, categorie)
    VALUES (extensions.digest(v_jeton, 'sha256'), v_adresse, p_categorie);
    v_donnees := v_donnees || pg_catalog.jsonb_build_object('jeton_desinscription', v_jeton);
  END IF;

  INSERT INTO public.courriels_sortants
    (categorie, modele, destinataire_adresse, destinataire_profil, donnees, origine, cree_par, cle_idempotence)
  VALUES (p_categorie, p_modele, v_adresse, p_profil, v_donnees, p_origine, p_auteur, p_cle)
  ON CONFLICT (cle_idempotence) DO NOTHING
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.courriel_depuis_notification()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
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

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Postflight : droits inchanges, declencheurs en place, reglage pose.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)',
                             'public.courriel_depuis_notification()',
                             'public.remplacements_seance_notifier_enseignants()'] LOOP
    IF has_function_privilege('anon', v_f, 'EXECUTE') OR has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H17 : % ouverte au client', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_f) AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'H17 : % sans search_path vide', v_f;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = 'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)'::regprocedure
                    AND p.prosecdef)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                     WHERE p.oid = 'public.courriel_depuis_notification()'::regprocedure AND p.prosecdef) THEN
    RAISE EXCEPTION 'H17 : la porte des courriels a perdu SECURITY DEFINER';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.remplacements_seance'::regclass
                    AND t.tgname = 'remplacements_seance_notifications'
                    AND t.tgfoid = 'public.remplacements_seance_notifier_enseignants()'::regprocedure)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                     WHERE t.tgrelid = 'public.notifications'::regclass AND t.tgname = 'courriel_notification'
                       AND t.tgfoid = 'public.courriel_depuis_notification()'::regprocedure) THEN
    RAISE EXCEPTION 'H17 : un declencheur n''appelle plus sa fonction';
  END IF;
  IF NOT ('remplacement_pris:remplacant_maintenant' = ANY (private.app_config_liste('courriels.repli_sans_push')))
     OR NOT ('remplacement_pris:remplacant' = ANY (private.app_config_liste('courriels.repli_sans_push')))
     OR 'remplacement_pris' = ANY (private.app_config_liste('courriels.repli_sans_push'))
     OR NOT ('remplacement_pris' = ANY (private.app_config_liste('courriels.modeles_jamais'))) THEN
    RAISE EXCEPTION 'H17 : reglage de repli absent, ou ouvert a toute l''equipe';
  END IF;
END
$postflight$;
