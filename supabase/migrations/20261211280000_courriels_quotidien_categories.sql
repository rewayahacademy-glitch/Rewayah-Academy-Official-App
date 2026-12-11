-- COURRIELS-COMPLETS (directeur, 11/12/2026 : « tu n'as pas touche les e-mails du quotidien (alerte de remplacement,
-- et tout ce qui touche la classe). En fait tu dois faire tout ce qui ne change pas et n'a pas besoin d'une traduction
-- a la volee, alors elargis ta liste. »)
--
-- Constat (inventaire du 11/12/2026, base rejouee depuis toutes les migrations du depot) : aucune notification ne
-- porte de texte francais compose par le serveur. `public.notifications` n'a ni titre ni corps : un evenement et des
-- `params`. Le pont vers la file (`public.courriel_depuis_notification`) envoie la CLE de l'evenement comme modele et
-- les `params` comme donnees ; le texte est ecrit a la main, par langue, dans `_shared/courriel/`. Les 35 evenements
-- qui n'avaient pas encore de modele en ont un (`modeles_quotidien.ts`) ; ils restent « application seulement »
-- tant que l'interrupteur `private.notification_courriel` ne dit pas le contraire (decision du 01/11/2026, inchangee).
--
-- Ce fichier remplace `public.courriel_depuis_notification` (CREATE OR REPLACE), pour deux choses seulement :
--   1. La categorie des evenements nouveaux (elle choisit l'expediteur, la raison du pied et la desinscription) :
--      facturation : paiement_echoue, remboursement_demande, remboursement_echec ;
--      inscription : demandes de creneaux (demande_horaire_recue, demande_prise_en_charge, creneau_contre_propose,
--                    creneau_personnalise_demande, places_disponibles, creneaux_*) ;
--      recrutement : candidature_enseignant_a_examiner, entretien_annule, bienvenue_equipe, piece_identite_deposee ;
--      compte      : compte_corrige, enfant_ajoute, eleve_depart_enregistre, capacites_changees, dossier_attribue,
--                    suppression_compte_demandee, versement_coordonnees_a_valider, versement_coordonnees_validees
--                    (comme `private.versement_courriel`) ;
--      classes     : tout le reste, comme avant (ancre « ELSE 'classes' END » gardee une seule fois).
--   2. Une liste fermee d'evenements qui ne partent JAMAIS par courriel, quelle que soit la ligne de l'interrupteur :
--      signalement_eleve_recu, signalement_depose, contact_masque, fuite_signalee (securite d'un enfant, contacts
--      masques : « Pour la securite d'un enfant, aucun e-mail, jamais », `modeles_fr.ts`) ; message_academie_eleve et
--      annonce_direction (un texte ecrit par une personne ; l'annonce part deja par `message_libre`, telle qu'ecrite).
--      Aucun de ces six n'a de modele : sans cette garde, une ligne ouverte par erreur ferait un courriel en echec.
--
-- Corps de base : la definition en place apres 20261125850000_messagerie_push_direction.sql (relue dans une base
-- rejouee), recopiee a l'identique hors les deux points ci-dessus.
--
-- Mots d'effacement : 0. Sans BEGIN ni COMMIT de premier niveau (apply_migration en fait une transaction).
-- Rejouable (CREATE OR REPLACE).


DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.courriel_depuis_notification()') IS NULL
     OR pg_catalog.to_regprocedure('private.notification_avec_courriel(text,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'COURRIELS-COMPLETS : la file des courriels (20261023120000, 20261103700000) n''est pas installee';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION public.courriel_depuis_notification()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  -- COURRIELS-COMPLETS (11/12/2026) : jamais par courriel, quelle que soit la ligne de l'interrupteur.
  IF NEW.evenement IN ('signalement_eleve_recu', 'signalement_depose', 'contact_masque', 'fuite_signalee',
                       'message_academie_eleve', 'annonce_direction') THEN
    RETURN NULL;
  END IF;
  -- DECISION-NOTIFICATIONS-COURRIEL (01/11/2026) : application seulement.
  IF NOT private.notification_avec_courriel(NEW.evenement, NEW.params ->> 'portee') THEN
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

-- CREATE OR REPLACE garde les droits ; on les referme quand meme (fonction de declencheur, jamais appelee par un client).
ALTER FUNCTION public.courriel_depuis_notification() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.courriel_depuis_notification() FROM PUBLIC;
DO $droits$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION public.courriel_depuis_notification() FROM %I', v_role);
    END IF;
  END LOOP;
END
$droits$;

DO $postflight$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.courriel_depuis_notification()'::regprocedure);
BEGIN
  IF (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, 'ELSE ''classes'' END', '')))
       / pg_catalog.length('ELSE ''classes'' END') <> 1 THEN
    RAISE EXCEPTION 'COURRIELS-COMPLETS : l''ancre « ELSE ''classes'' END » doit rester unique';
  END IF;
  IF pg_catalog.strpos(v_def, 'private.notification_avec_courriel(NEW.evenement') = 0 THEN
    RAISE EXCEPTION 'COURRIELS-COMPLETS : l''interrupteur n''est plus lu';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.notifications'::regclass AND t.tgname = 'courriel_notification'
                    AND t.tgfoid = 'public.courriel_depuis_notification()'::regprocedure) THEN
    RAISE EXCEPTION 'COURRIELS-COMPLETS : le declencheur courriel_notification n''appelle plus la fonction';
  END IF;
  IF has_function_privilege('authenticated', 'public.courriel_depuis_notification()', 'EXECUTE')
     OR has_function_privilege('anon', 'public.courriel_depuis_notification()', 'EXECUTE') THEN
    RAISE EXCEPTION 'COURRIELS-COMPLETS : courriel_depuis_notification ouverte au client';
  END IF;
END
$postflight$;

