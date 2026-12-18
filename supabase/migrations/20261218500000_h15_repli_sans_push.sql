-- H15 REPLI SANS PUSH (harmonisation, 18/12/2026). Directeur : « Assure-toi que les notifs marchent, les push, etc. Car
-- une grande promesse est construite autour... Comme les remplacements pour etre sur que l'eleve ne manque jamais ses
-- cours. » Decision du pilote (regle 8, ligne H15 du registre des lots), qui amende l'arbitrage du 17/12 « les alertes
-- de remplacement ne partent plus par courriel » : le 18/12 le push n'atteint que 2 enseignants actifs sur 5 et aucun
-- iPhone. Chaine du geste : docs/current/HARMONISATION-2026-12-17/H15-COURRIELS-REPLI.md.
--
-- Ce qui change, et rien d'autre :
--   1. `private.push_marche(personne)` : la seule definition de « le push marche pour cette personne » (compte autorise,
--      au moins un abonnement actif vers un hote permis, dernier envoi pas en echec ; un abonnement neuf sans aucun envoi
--      compte comme qui marche).
--   2. `private.courriel_repli_sans_push(modele, personne)` : vrai pour un modele du reglage `courriels.repli_sans_push`,
--      adresse a un enseignant ou a une personne de la direction au compte actif (jamais un candidat `pending_kyc`, une
--      famille, un eleve), dont le push ne marche pas.
--   3. `public.courriel_enfiler` (corps de production du 18/12, md5 verifie, recopie puis complete) : la porte H3 des
--      modeles « jamais de courriel » laisse passer le repli ; un courriel de repli porte `repli: true` (le gabarit dit
--      pourquoi il arrive et donne le lien d'installation), echappe a DIR-3 et NOT-2 (qui supposaient le push), n'est
--      ecrit qu'une fois par personne et par alerte (modele, seance, cycle ; un second appel pour la meme alerte complete
--      la ligne en attente au lieu d'en ecrire une autre), et jamais plus de `notifications.seuil_diffusion` fois par
--      alerte. La desinscription reste lue comme avant (les modeles de repli sont de la categorie `classes`, essentielle).
--   4. `public.courriel_depuis_notification` (corps de production du 18/12, md5 verifie) : une notification « application
--      seulement » va quand meme a la file quand le repli s'applique a son destinataire ; la porte decide.
--   5. Reglages : `courriels.repli_sans_push` (liste des modeles) ; `remplacement_propose` (l'alerte « J'accepte » a toute
--      l'equipe) rejoint `courriels.modeles_jamais` : avant ce lot il partait par courriel a TOUS les enseignants, push ou
--      non, contre l'arbitrage du 17/12 ; il suit desormais la meme regle que les autres alertes de remplacement. La table
--      de decision `private.notification_courriel` est mise d'accord (comme H3 l'a fait pour la pre-alerte).
--      Decision du pilote (18/12, regle du 17/12 « pas de courriel pour le remplacement ») : `remplacement_pris` (« le
--      remplacement est attribue », a l'equipe, jamais au titulaire) rejoint aussi `courriels.modeles_jamais`, sans
--      repli : il ferme une offre et n'attend aucun geste ; l'application le dit a qui l'ouvre. Il partait aussi, avec
--      le meme texte d'enseignant, aux familles d'une seance pas encore commencee (aucun cas en 30 jours) : elles le
--      gardent dans la cloche et en push.
--   6. Deux index : les envois push d'une personne (lecture du dernier envoi), les lignes de repli de la file.
-- Les fonctions du remplacement (`remplacement_auto_passer`, etc.), du push et des diffusions ne sont pas touchees.
--
-- Mots d'effacement : DROP 0, DELETE 0, TRUNCATE 0. UPDATE de deux tables de reglage (public.app_config, cle
-- courriels.modeles_jamais ; private.notification_courriel, evenements remplacement_propose et remplacement_pris) ;
-- aucune donnee de personne.
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : H3 installee ; les deux corps remplaces sont ceux de la production du 18/12/2026 (md5 de prosrc), ou
--    deja ceux de ce lot.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.app_config_liste(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.courriel_refuse_vers_application(text,uuid,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.push_compte_autorise(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.push_hote_autorise(text)') IS NULL
     OR pg_catalog.to_regprocedure('public.app_config_int(text,integer)') IS NULL
     OR pg_catalog.to_regclass('public.push_sortants') IS NULL
     OR pg_catalog.to_regclass('public.abonnements_push') IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'courriels.modeles_jamais') THEN
    RAISE EXCEPTION 'H15 : H3 (20261217300000) ou la file des push (PUSH-1) n''est pas installee';
  END IF;
  FOR v_attendu IN
    SELECT x.f, x.avant, x.apres
      FROM (VALUES
        ('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)',
         'ef8966a599fac8e7630aacd4ab7f0fc6', '79739103feb96b64253492d5f61ef9ce'),
        ('public.courriel_depuis_notification()',
         'f6052046e1eea474f6db08be4f332aea', '25420281609459d03c3454b62d335d82')
      ) AS x(f, avant, apres)
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_attendu.avant, v_attendu.apres) THEN
      RAISE EXCEPTION 'H15 preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_attendu.f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Reglages (jamais en dur dans le code).
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES
  ('courriels.repli_sans_push', pg_catalog.to_jsonb(ARRAY[
     'remplacement_pre_alerte', 'remplacement_avertissement', 'remplacement_propose',
     'remplacement_personne_en_salle', 'enseignant_sorti_salle', 'seance_reportee_direction']::text[]))
ON CONFLICT (key) DO NOTHING;

-- L'alerte « J'accepte » a toute l'equipe suit la regle des alertes de remplacement : push et cloche, courriel en repli.
UPDATE public.app_config
   SET value = value || '["remplacement_propose"]'::jsonb, updated_at = pg_catalog.now()
 WHERE key = 'courriels.modeles_jamais'
   AND pg_catalog.jsonb_typeof(value) = 'array'
   AND NOT value ? 'remplacement_propose';
-- « Le remplacement est attribue » : push et cloche seulement (decision du pilote du 18/12), sans repli.
UPDATE public.app_config
   SET value = value || '["remplacement_pris"]'::jsonb, updated_at = pg_catalog.now()
 WHERE key = 'courriels.modeles_jamais'
   AND pg_catalog.jsonb_typeof(value) = 'array'
   AND NOT value ? 'remplacement_pris';

-- La table de decision dit la verite (meme geste que H3 pour la pre-alerte et l'avertissement).
UPDATE private.notification_courriel
   SET courriel = false
 WHERE evenement IN ('remplacement_propose', 'remplacement_pris') AND courriel;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Index.
-- ---------------------------------------------------------------------------------------------------------------------
-- Le dernier envoi push d'une personne (private.push_marche).
CREATE INDEX IF NOT EXISTS push_sortants_destinataire_recents
  ON public.push_sortants (destinataire, cree_le DESC);
-- Les lignes de repli d'une alerte (une par personne ; au plus le seuil de diffusion par alerte).
CREATE INDEX IF NOT EXISTS courriels_sortants_repli
  ON public.courriels_sortants (modele, cree_le DESC) WHERE donnees ? 'repli';

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Le push marche-t-il pour cette personne ? Une seule definition, reutilisable.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.push_marche(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p_profil IS NOT NULL
     AND private.push_compte_autorise(p_profil)
     AND EXISTS (SELECT 1 FROM public.abonnements_push a
                  WHERE a.profile_id = p_profil AND a.retire_le IS NULL
                    AND private.push_hote_autorise(a.endpoint))
     -- Le dernier envoi dont on connait l'issue : reussi, abandonne, ou en attente d'un nouvel essai apres une erreur.
     -- Aucun envoi encore : l'abonnement est presume marcher.
     AND coalesce((
       SELECT s.statut = 'envoye'
         FROM public.push_sortants s
        WHERE s.destinataire = p_profil
          AND (s.statut IN ('envoye', 'echec') OR s.derniere_erreur IS NOT NULL)
        ORDER BY s.cree_le DESC, s.id DESC
        LIMIT 1), true);
$function$;
COMMENT ON FUNCTION private.push_marche(uuid) IS
  'H15 (18/12/2026) : vrai quand le push atteint cette personne : compte autorise (private.push_compte_autorise), au moins un abonnement actif vers un hote permis, et dernier envoi connu pas en echec (un abonnement sans aucun envoi compte comme qui marche). Seule definition ; lue par private.courriel_repli_sans_push. Privee.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Le repli : ce modele, pour cette personne, part-il par courriel faute de push ?
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.courriel_repli_sans_push(p_modele text, p_profil uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF p_profil IS NULL OR p_modele IS NULL
     OR NOT (p_modele = ANY (private.app_config_liste('courriels.repli_sans_push'))) THEN
    RETURN false;
  END IF;
  -- Un enseignant ou une personne de la direction, au compte actif : jamais un candidat (pending_kyc), une famille, un
  -- eleve, un compte desactive ou expire.
  IF NOT EXISTS (SELECT 1 FROM public.profiles pr
                  WHERE pr.id = p_profil AND pr.role IN ('teacher', 'admin')
                    AND pr.account_status = 'active' AND pr.deleted_at IS NULL
                    AND (pr.access_until IS NULL OR pr.access_until > pg_catalog.now())) THEN
    RETURN false;
  END IF;
  RETURN NOT private.push_marche(p_profil);
END;
$function$;
COMMENT ON FUNCTION private.courriel_repli_sans_push(text, uuid) IS
  'H15 (18/12/2026) : vrai quand le modele est dans le reglage courriels.repli_sans_push, que la personne est un enseignant ou une personne de la direction au compte actif, et que son push ne marche pas (private.push_marche). Lue par public.courriel_enfiler et public.courriel_depuis_notification. Privee.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. La file des courriels : la porte H3, sauf repli.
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
  v_repli := private.courriel_repli_sans_push(p_modele, p_profil);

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

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. Le pont des notifications : « application seulement », sauf repli.
-- ---------------------------------------------------------------------------------------------------------------------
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
  IF NOT private.notification_avec_courriel(NEW.evenement, NEW.params ->> 'portee')
     AND NOT private.courriel_repli_sans_push(NEW.evenement, NEW.destinataire) THEN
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
-- 7. Droits : les fonctions nouvelles ne s'appellent que depuis le serveur ; les deux fonctions remplacees gardent les
--    leurs (CREATE OR REPLACE), refermees quand meme.
-- ---------------------------------------------------------------------------------------------------------------------
ALTER FUNCTION private.push_marche(uuid) OWNER TO postgres;
ALTER FUNCTION private.courriel_repli_sans_push(text, uuid) OWNER TO postgres;
ALTER FUNCTION public.courriel_enfiler(text, text, text, uuid, jsonb, text, text, uuid) OWNER TO postgres;
ALTER FUNCTION public.courriel_depuis_notification() OWNER TO postgres;
DO $droits$
DECLARE
  v_role text;
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.push_marche(uuid)', 'private.courriel_repli_sans_push(text, uuid)',
                             'public.courriel_enfiler(text, text, text, uuid, jsonb, text, text, uuid)',
                             'public.courriel_depuis_notification()'] LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
  END LOOP;
END
$droits$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. Postflight.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_pont text := pg_catalog.pg_get_functiondef('public.courriel_depuis_notification()'::regprocedure);
  v_porte text := pg_catalog.pg_get_functiondef(
    'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)'::regprocedure);
  v_f text;
BEGIN
  IF (pg_catalog.length(v_pont) - pg_catalog.length(pg_catalog.replace(v_pont, 'ELSE ''classes'' END', '')))
       / pg_catalog.length('ELSE ''classes'' END') <> 1
     OR pg_catalog.strpos(v_pont, 'private.notification_avec_courriel(NEW.evenement') = 0
     OR pg_catalog.strpos(v_pont, 'private.courriel_repli_sans_push(NEW.evenement, NEW.destinataire)') = 0 THEN
    RAISE EXCEPTION 'H15 : le pont des notifications n''a pas la forme attendue';
  END IF;
  IF pg_catalog.strpos(v_porte, 'private.app_config_liste(''courriels.modeles_jamais'')') = 0
     OR pg_catalog.strpos(v_porte, 'private.courriel_repli_sans_push(p_modele, p_profil)') = 0
     OR pg_catalog.strpos(v_porte, 'private.courriel_refuse_vers_application(p_modele, p_profil, v_donnees)') = 0 THEN
    RAISE EXCEPTION 'H15 : la porte des courriels n''a pas la forme attendue';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.notifications'::regclass AND t.tgname = 'courriel_notification'
                    AND t.tgfoid = 'public.courriel_depuis_notification()'::regprocedure) THEN
    RAISE EXCEPTION 'H15 : le declencheur courriel_notification n''appelle plus le pont';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['private.push_marche(uuid)', 'private.courriel_repli_sans_push(text,uuid)',
                             'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)',
                             'public.courriel_depuis_notification()'] LOOP
    IF has_function_privilege('anon', v_f, 'EXECUTE') OR has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H15 : % ouverte au client', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_f) AND p.prosecdef
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'H15 : % sans SECURITY DEFINER ou sans search_path vide', v_f;
    END IF;
  END LOOP;
  IF NOT ('remplacement_propose' = ANY (private.app_config_liste('courriels.modeles_jamais')))
     OR NOT ('remplacement_pris' = ANY (private.app_config_liste('courriels.modeles_jamais')))
     OR 'remplacement_pris' = ANY (private.app_config_liste('courriels.repli_sans_push'))
     OR NOT ('remplacement_pre_alerte' = ANY (private.app_config_liste('courriels.repli_sans_push'))) THEN
    RAISE EXCEPTION 'H15 : reglages absents';
  END IF;
END
$postflight$;
