-- GE-SOCLE (suite, 29/11/2026) : les notifications de la gestion des eleves.
-- CONTRAT-V1 1.8 (7 evenements) et 4.4 (adresses des pages nouvelles).
--
-- `public.notifications` porte deux CHECK fermes (notifications_evenement_check, notifications_destination_check) :
-- les 7 evenements nouveaux et les adresses des pages nouvelles y etaient refuses. Cette migration RECRIT les deux
-- CHECK en AJOUTANT SEULEMENT : chaque valeur et chaque expression regulière installees (definition lue en production
-- le 29/11/2026) sont reprises mot pour mot. Le postflight prouve que la nouvelle definition est un sur-ensemble
-- strict (chaque ancienne valeur y est encore).
--
-- Evenements ajoutes : compte_corrige, enfant_ajoute, eleve_depart_enregistre, dossier_attribue,
--   capacites_changees, contact_masque, fuite_signalee (CONTRAT-V1 1.8) ; depart_enregistre_equipe,
--   paiement_en_retard, signalement_depose (table du routage, 3.5).
-- Destinations ajoutees : /admin, /admin/inscriptions, /admin/eleves, /admin/familles, /admin/equipe,
--   /admin/equipe/signalements-contact ; /admin/inscriptions/<reference>, /admin/eleves/<uuid>,
--   /admin/familles/<uuid>, /admin/equipe/collaborateurs/<uuid>.
--
-- Forme : ALTER ... DROP CONSTRAINT, ADD CONSTRAINT ... NOT VALID, puis VALIDATE CONSTRAINT. Le seul mot
-- d'effacement admis est celui de la reecriture d'un CHECK ; aucune donnee n'est touchee.
-- Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.capacites_catalogue') IS NULL THEN
    RAISE EXCEPTION 'GE-NOTIFS : le socle (20261210115000_ge_socle.sql) doit etre installe d''abord';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                    AND c.conname = 'notifications_evenement_check')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                     WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                       AND c.conname = 'notifications_destination_check') THEN
    RAISE EXCEPTION 'GE-NOTIFS : les deux CHECK attendus de public.notifications manquent';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
              WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                AND c.conname IN ('notifications_evenement_check', 'notifications_destination_check')
                AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%compte_corrige%') THEN
    RAISE EXCEPTION 'GE-NOTIFS : deja installee';
  END IF;
END
$preflight$;

ALTER TABLE public.notifications
  DROP CONSTRAINT notifications_evenement_check,
  ADD CONSTRAINT notifications_evenement_check CHECK (evenement = ANY (ARRAY[
    'demande_recue', 'classe_validee', 'enseignant_affecte', 'demande_close', 'remplacement_propose',
    'remplacement_pris', 'demande_presentation', 'controle_mission_attribuee', 'controle_mission_non_controlee',
    'classe_changee', 'paiement_relance', 'acces_suspendu_paiement', 'acces_retabli_paiement', 'classe_creee',
    'enseignant_change', 'eleve_inscrit', 'eleve_retire', 'creneau_change', 'seance_annulee', 'seance_deplacee',
    'enseignante_absente', 'classe_supprimee', 'remplacement_avertissement', 'remplacement_pre_alerte',
    'remplacement_inutile', 'titulaire_en_retard', 'remplacant_arrive', 'paiement_recu', 'seance_terminee',
    'remboursement_effectue', 'litige_ouvert', 'litige_clos', 'seance_reportee', 'message_academie_eleve',
    'admission_recue', 'candidature_enseignant_a_examiner', 'demande_horaire_recue', 'creneau_personnalise_demande',
    'piece_identite_deposee', 'signalement_eleve_recu', 'suppression_compte_demandee',
    'remplacement_personne_en_salle', 'paiement_echoue', 'versement_coordonnees_a_valider',
    'versement_coordonnees_validees', 'remboursement_demande', 'remboursement_echec', 'cahier_en_retard',
    'bienvenue_equipe', 'entretien_reserve', 'entretien_rappel', 'entretien_tenu', 'entretien_a_replanifier',
    'retenu_entretien', 'pause_repondue', 'fermeture_annoncee', 'fermeture_levee', 'fermeture_conflit',
    'tout_est_pret', 'message_candidat_recu', 'annonce_direction', 'entretien_annule',
    -- GE-NOTIFS (29/11/2026) : les 7 evenements de la gestion des eleves (CONTRAT-V1 1.8).
    'compte_corrige', 'enfant_ajoute', 'eleve_depart_enregistre', 'dossier_attribue', 'capacites_changees',
    'contact_masque', 'fuite_signalee',
    -- Evenements du routage (CONTRAT-V1 3.5) : emis par les lots, ou prevus pour la vague 2.
    'depart_enregistre_equipe', 'paiement_en_retard', 'signalement_depose'
  ]::text[])) NOT VALID;

ALTER TABLE public.notifications
  DROP CONSTRAINT notifications_destination_check,
  ADD CONSTRAINT notifications_destination_check CHECK (
    destination = ANY (ARRAY[
      '/tuteur/demandes', '/enseignant/journee/remplacements', '/controleur', '/admin/securite-audit/tirages',
      '/tuteur/foyer/recharge', '/eleve', '/tuteur', '/enseignant/classes', '/enseignant/journee',
      '/admin/operations/planning', '/admin/finance', '/tuteur/suivi', '/eleve/suivi',
      '/admin/personnes/candidatures', '/admin/personnes/demandes', '/admin/operations/demandes',
      '/admin/personnes/dossiers', '/admin/alertes', '/admin/personnes/suppressions', '/admin/finance/paiements',
      '/comptable/tresorerie/paiements-familles', '/comptable/paiements/beneficiaires', '/compte/paiements-recus',
      '/attente/entretien',
      -- GE-NOTIFS (29/11/2026) : les pages de la gestion des eleves (CONTRAT-V1 4.4).
      '/admin', '/admin/inscriptions', '/admin/eleves', '/admin/familles', '/admin/equipe',
      '/admin/equipe/signalements-contact'
    ]::text[])
    OR destination ~ '^/tuteur/classes/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}(/planning)?$'
    OR destination ~ '^/admin/operations/communications/messages(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})?$'
    -- GE-NOTIFS : une demande (sa reference), un eleve, une famille, un collaborateur.
    OR destination ~ '^/admin/inscriptions/[A-Za-z0-9_-]{1,64}$'
    OR destination ~ '^/admin/(eleves|familles)/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    OR destination ~ '^/admin/equipe/collaborateurs/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  ) NOT VALID;

ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_destination_check;

DO $postflight$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
  v_de text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_destination_check');
  v_x text;
BEGIN
  IF NOT (SELECT bool_and(c.convalidated) FROM pg_catalog.pg_constraint c
           WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
             AND c.conname IN ('notifications_evenement_check', 'notifications_destination_check')) THEN
    RAISE EXCEPTION 'GE-NOTIFS : une contrainte n''est pas validee';
  END IF;
  -- Sur-ensemble strict : chaque ancienne valeur (lue en production le 29/11/2026) reste dans la definition.
  FOREACH v_x IN ARRAY ARRAY[
    'demande_recue', 'classe_validee', 'enseignant_affecte', 'demande_close', 'remplacement_propose',
    'remplacement_pris', 'demande_presentation', 'controle_mission_attribuee', 'controle_mission_non_controlee',
    'classe_changee', 'paiement_relance', 'acces_suspendu_paiement', 'acces_retabli_paiement', 'classe_creee',
    'enseignant_change', 'eleve_inscrit', 'eleve_retire', 'creneau_change', 'seance_annulee', 'seance_deplacee',
    'enseignante_absente', 'classe_supprimee', 'remplacement_avertissement', 'remplacement_pre_alerte',
    'remplacement_inutile', 'titulaire_en_retard', 'remplacant_arrive', 'paiement_recu', 'seance_terminee',
    'remboursement_effectue', 'litige_ouvert', 'litige_clos', 'seance_reportee', 'message_academie_eleve',
    'admission_recue', 'candidature_enseignant_a_examiner', 'demande_horaire_recue', 'creneau_personnalise_demande',
    'piece_identite_deposee', 'signalement_eleve_recu', 'suppression_compte_demandee',
    'remplacement_personne_en_salle', 'paiement_echoue', 'versement_coordonnees_a_valider',
    'versement_coordonnees_validees', 'remboursement_demande', 'remboursement_echec', 'cahier_en_retard',
    'bienvenue_equipe', 'entretien_reserve', 'entretien_rappel', 'entretien_tenu', 'entretien_a_replanifier',
    'retenu_entretien', 'pause_repondue', 'fermeture_annoncee', 'fermeture_levee', 'fermeture_conflit',
    'tout_est_pret', 'message_candidat_recu', 'annonce_direction', 'entretien_annule',
    'compte_corrige', 'enfant_ajoute', 'eleve_depart_enregistre', 'dossier_attribue', 'capacites_changees',
    'contact_masque', 'fuite_signalee',
    -- Evenements du routage (CONTRAT-V1 3.5) : emis par les lots, ou prevus pour la vague 2.
    'depart_enregistre_equipe', 'paiement_en_retard', 'signalement_depose'
  ] LOOP
    IF pg_catalog.strpos(v_ev, '''' || v_x || '''') = 0 THEN
      RAISE EXCEPTION 'GE-NOTIFS : evenement % absent de la contrainte', v_x;
    END IF;
  END LOOP;
  FOREACH v_x IN ARRAY ARRAY[
    '/tuteur/demandes', '/enseignant/journee/remplacements', '/controleur', '/admin/securite-audit/tirages',
    '/tuteur/foyer/recharge', '/eleve', '/tuteur', '/enseignant/classes', '/enseignant/journee',
    '/admin/operations/planning', '/admin/finance', '/tuteur/suivi', '/eleve/suivi',
    '/admin/personnes/candidatures', '/admin/personnes/demandes', '/admin/operations/demandes',
    '/admin/personnes/dossiers', '/admin/alertes', '/admin/personnes/suppressions', '/admin/finance/paiements',
    '/comptable/tresorerie/paiements-familles', '/comptable/paiements/beneficiaires', '/compte/paiements-recus',
    '/attente/entretien',
    '/admin', '/admin/inscriptions', '/admin/eleves', '/admin/familles', '/admin/equipe',
    '/admin/equipe/signalements-contact',
    '^/tuteur/classes/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}(/planning)?$',
    '^/admin/operations/communications/messages(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})?$'
  ] LOOP
    IF pg_catalog.strpos(v_de, '''' || v_x || '''') = 0 THEN
      RAISE EXCEPTION 'GE-NOTIFS : destination % absente de la contrainte', v_x;
    END IF;
  END LOOP;
END
$postflight$;
