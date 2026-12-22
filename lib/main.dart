import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Riverpod 3 a sorti `Override` de l'export principal.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/accessibilite/accueil_accessibilite_supabase.dart';
import 'core/accessibilite/age_eleve.dart';
import 'core/accessibilite/age_eleve_supabase.dart';
import 'core/accessibilite/demande_presentation_supabase.dart';
import 'core/accessibilite/port_accueil_accessibilite.dart';
import 'core/accessibilite/port_reponse_presentation.dart';
import 'core/accessibilite/reponse_presentation_supabase.dart';
import 'core/admin/bibliotheque_admin_supabase.dart';
import 'core/admin/chiffres_academie_supabase.dart';
import 'core/admin/classes_admin_supabase.dart';
import 'core/admin/fiche_eleve_direction.dart';
import 'core/admin/fiche_eleve_direction_supabase.dart';
import 'core/admin/fondateurs_supabase.dart';
import 'core/admin/fusion_classes_supabase.dart';
import 'core/admin/incidents_seances_supabase.dart';
import 'core/admin/pilotage_supabase.dart';
import 'core/admin/planning_direction_supabase.dart';
import 'core/admin/port_bibliotheque_admin.dart';
import 'core/admin/port_chiffres_academie.dart';
import 'core/admin/port_classes_admin.dart';
import 'core/admin/port_fondateurs.dart';
import 'core/admin/port_fusion_classes.dart';
import 'core/admin/port_incidents_seances.dart';
import 'core/admin/port_pilotage.dart';
import 'core/admin/port_planning_direction.dart';
import 'core/admin/port_remplacements_direction.dart';
import 'core/admin/port_seances_reportees.dart';
import 'core/admin/remplacements_direction_supabase.dart';
import 'core/admin/seances_reportees_supabase.dart';
import 'core/admin/whatsapp_direction.dart';
import 'core/agent/amorce_agent.dart';
import 'core/agent/session_agent.dart';
import 'core/alertes/alertes_supabase.dart';
import 'core/alertes/port_alertes.dart';
import 'core/apprendre/programme_publie.dart';
import 'core/apprendre/programme_publie_supabase.dart';
import 'core/attente_classe/attente_supabase.dart';
import 'core/attente_classe/modele_attente.dart';
import 'core/auth/agent_utilisateur.dart';
import 'core/auth/anti_robot.dart';
import 'core/auth/anti_robot_supabase.dart';
import 'core/auth/navigateur_integre.dart';
import 'core/calendrier/calendrier_supabase.dart';
import 'core/calendrier/pauses_supabase.dart';
import 'core/calendrier/port_calendrier.dart';
import 'core/candidature/attentes_recrutement.dart';
import 'core/candidature/attentes_recrutement_supabase.dart';
import 'core/candidature/autres_competences_supabase.dart';
import 'core/candidature/candidatures_direction_supabase.dart';
import 'core/candidature/commentaires_guide_supabase.dart';
import 'core/candidature/compte_rendu_entretien.dart';
import 'core/candidature/creneaux_direction.dart';
import 'core/candidature/entretien_candidat.dart';
import 'core/candidature/entretiens_a_faire.dart';
import 'core/candidature/entretiens_direction_supabase.dart';
import 'core/candidature/entretiens_temps_reel.dart';
import 'core/candidature/import_candidatures_supabase.dart';
import 'core/candidature/inscription_candidat_supabase.dart';
import 'core/candidature/interactions_guide_supabase.dart';
import 'core/candidature/invitations_personnelles_supabase.dart';
import 'core/candidature/lecture_guide_supabase.dart';
import 'core/candidature/lettre_supabase.dart';
import 'core/candidature/ma_candidature_supabase.dart';
import 'core/candidature/nom_latin_supabase.dart';
import 'core/candidature/photo_dossier_candidat.dart';
import 'core/candidature/piece_candidature.dart';
import 'core/candidature/port_accord_publication.dart';
import 'core/candidature/port_autres_competences.dart';
import 'core/candidature/port_candidatures_direction.dart';
import 'core/candidature/port_entretiens_direction.dart';
import 'core/candidature/port_import_candidatures.dart';
import 'core/candidature/port_inscription_candidat.dart';
import 'core/candidature/port_invitations_personnelles.dart';
import 'core/candidature/port_ma_candidature.dart';
import 'core/candidature/port_nom_latin.dart';
import 'core/candidature/port_prevenir_candidats.dart';
import 'core/candidature/prevenir_candidats_supabase.dart';
import 'core/candidature/texte_cadre.dart';
import 'core/capacites/accents_profils_supabase.dart';
import 'core/capacites/acces_supabase.dart';
import 'core/capacites/autres_revenus_supabase.dart';
import 'core/capacites/avis_supabase.dart';
import 'core/capacites/capacite_indisponible.dart';
import 'core/capacites/classes_foyer_supabase.dart';
import 'core/capacites/coordonnees_versement_supabase.dart';
import 'core/capacites/courriels_supabase.dart';
import 'core/capacites/dette_famille_supabase.dart';
import 'core/capacites/enseignants_classe_supabase.dart';
import 'core/capacites/examens_paie_supabase.dart';
import 'core/capacites/identite_titulaire_supabase.dart';
import 'core/capacites/langues_communication_supabase.dart';
import 'core/capacites/mes_donnees_supabase.dart';
import 'core/capacites/mes_finances_supabase.dart';
import 'core/capacites/obligations_payables_supabase.dart';
import 'core/capacites/paiements_foyer_supabase.dart';
import 'core/capacites/paiements_saisis_supabase.dart';
import 'core/capacites/partage_pedagogique_supabase.dart';
import 'core/capacites/politiques_commerciales_supabase.dart';
import 'core/capacites/port_accents_profils.dart';
import 'core/capacites/port_acces_foyer.dart';
import 'core/capacites/port_autres_revenus.dart';
import 'core/capacites/port_avis.dart';
import 'core/capacites/port_classes_foyer.dart';
import 'core/capacites/port_coordonnees_versement.dart';
import 'core/capacites/port_courriels.dart';
import 'core/capacites/port_dette_famille.dart';
import 'core/capacites/port_enseignants_classe.dart';
import 'core/capacites/port_examens_paie.dart';
import 'core/capacites/port_identite_titulaire.dart';
import 'core/capacites/port_langues_communication.dart';
import 'core/capacites/port_mes_donnees.dart';
import 'core/capacites/port_mes_finances.dart';
import 'core/capacites/port_obligations_payables.dart';
import 'core/capacites/port_paiements_foyer.dart';
import 'core/capacites/port_paiements_saisis.dart';
import 'core/capacites/port_partage_pedagogique.dart'
    show portPartagePedagogiqueProvider;
import 'core/capacites/port_politique_famille.dart';
import 'core/capacites/port_politiques_commerciales.dart';
import 'core/capacites/port_profil_eleve_titulaire.dart';
import 'core/capacites/port_progression_famille.dart';
import 'core/capacites/port_recharge_foyer.dart';
import 'core/capacites/port_reglages_paie.dart';
import 'core/capacites/port_remboursements_direction.dart';
import 'core/capacites/port_retraits_comptes.dart';
import 'core/capacites/port_revenus_enseignant.dart';
import 'core/capacites/port_securite_compte.dart';
import 'core/capacites/port_series_tresorerie.dart';
import 'core/capacites/port_support.dart';
import 'core/capacites/port_suppressions_admin.dart';
import 'core/capacites/port_tarifs_particuliers.dart';
import 'core/capacites/port_validations_finance.dart';
import 'core/capacites/port_versements_paie.dart';
import 'core/capacites/profil_eleve_titulaire_supabase.dart';
import 'core/capacites/progression_famille_supabase.dart';
import 'core/capacites/recharge_foyer_supabase.dart';
import 'core/capacites/reglages_paie_supabase.dart';
import 'core/capacites/remboursements_direction_supabase.dart';
import 'core/capacites/retraits_comptes_supabase.dart';
import 'core/capacites/revenus_enseignant_supabase.dart';
import 'core/capacites/revue_dossiers_depuis_validation.dart';
import 'core/capacites/securite_compte_supabase.dart';
import 'core/capacites/series_tresorerie_supabase.dart';
import 'core/capacites/support_supabase.dart';
import 'core/capacites/suppressions_admin_supabase.dart';
import 'core/capacites/tarifs_particuliers_supabase.dart';
import 'core/capacites/validations_finance_supabase.dart';
import 'core/capacites/versements_paie_supabase.dart';
import 'core/communications/capacites_communication.dart';
import 'core/communications/capacites_communication_supabase.dart';
import 'core/communications/communications_supabase.dart';
import 'core/communications/libelles_communication_slang.dart';
import 'core/communications/ma_candidature_fil.dart';
import 'core/communications/veille_messages.dart';
import 'core/communications/veille_messages_supabase.dart';
import 'core/communications/visibilite_onglet.dart';
import 'core/config/ecran_configuration_absente.dart';
import 'core/config/env.dart';
import 'core/controle/port_tirage_controle.dart';
import 'core/controle/port_tirage_controle_supabase.dart';
import 'core/documents/carte_membre.dart';
import 'core/documents/carte_membre_supabase.dart';
import 'core/documents/documents_attestes.dart';
import 'core/documents/documents_attestes_supabase.dart';
import 'core/documents/liste_imprimee.dart';
import 'core/documents/liste_imprimee_supabase.dart';
import 'core/dossier/port_acces_pieces_kyc.dart';
import 'core/dossier/port_acces_pieces_kyc_supabase.dart';
import 'core/dossier/service_validation.dart';
import 'core/dossier/whatsapp_famille.dart';
import 'core/enseignant/absence_remplacement.dart';
import 'core/enseignant/absences_periode_supabase.dart';
import 'core/enseignant/port_absences_periode.dart';
import 'core/enseignant/port_remplacements.dart';
import 'core/enseignant/remplacements_supabase.dart';
import 'core/enseignants/enseignants_supabase.dart' show EnseignantsSupabase;
import 'core/enseignants/port_enseignants.dart' show portEnseignantsProvider;
import 'core/equipe/equipe_supabase.dart';
import 'core/equipe/inscription_associe_supabase.dart';
import 'core/equipe/port_equipe.dart';
import 'core/equipe/port_inscription_associe.dart';
import 'core/finance/page_paiement.dart';
import 'core/foyer/port_reprises_admin.dart';
import 'core/foyer/reprises_admin_supabase.dart';
import 'core/fraicheur/port_veille.dart';
import 'core/fraicheur/veille_supabase.dart';
import 'core/gestion_eleves/capacites_direction.dart';
import 'core/gestion_eleves/capacites_direction_supabase.dart';
import 'core/gestion_eleves/contacts_masques_supabase.dart';
import 'core/gestion_eleves/corrections_dossier.dart';
import 'core/gestion_eleves/equipe_direction_supabase.dart';
import 'core/gestion_eleves/port_contacts_masques.dart';
import 'core/gestion_eleves/port_equipe_direction.dart';
import 'core/i18n/strings.g.dart';
import 'core/identite/matricule_supabase.dart';
import 'core/identite/nom_propre.dart';
import 'core/identite/nom_propre_supabase.dart';
import 'core/identite/port_matricule.dart';
import 'core/import_inscriptions/import_inscriptions_supabase.dart';
import 'core/import_inscriptions/port_import_inscriptions.dart';
import 'core/import_inscriptions/port_reclamation_preinscription.dart';
import 'core/import_inscriptions/reclamation_preinscription_supabase.dart';
import 'core/livres/prechargement_livres.dart';
import 'core/mesure/entonnoir.dart';
import 'core/mesure/entonnoir_lecture.dart';
import 'core/mouvement/retour_navigateur.dart';
import 'core/navigation/retour_ferme_feuille.dart';
import 'core/nouveautes/nouveautes.dart';
import 'core/observabilite/garde_erreurs.dart';
import 'core/observabilite/journal_dev.dart';
import 'core/observabilite/supervision.dart';
import 'core/offres/demandes_suivi_supabase.dart';
import 'core/offres/frise_demandes_supabase.dart';
import 'core/offres/garantie_demande_supabase.dart';
import 'core/offres/offres_admin_supabase.dart';
import 'core/offres/page_regroupements.dart';
import 'core/offres/port_frise_demande.dart';
import 'core/offres/port_garantie_demande.dart';
import 'core/offres/port_offres_admin.dart';
import 'core/offres/port_regroupements_admin.dart';
import 'core/offres/port_suivi_demandes.dart';
import 'core/offres/port_vitrine.dart';
import 'core/offres/regroupements_c11bis_supabase.dart';
import 'core/offres/regroupements_pages_supabase.dart';
import 'core/offres/vitrine_supabase.dart';
import 'core/partage_offre/genre_partageur_supabase.dart';
import 'core/partage_offre/port_genre_partageur.dart';
import 'core/pause_seance/pause_seance_supabase.dart';
import 'core/pause_seance/port_pause_seance.dart';
import 'core/photos/photo_personne.dart';
import 'core/photos/photos_supabase.dart';
import 'core/point_seance/point_seance_supabase.dart';
import 'core/point_seance/port_point_seance.dart';
import 'core/preferences/preferences_compte.dart' show portThemeCompteProvider;
import 'core/preferences/preferences_locales.dart'
    show appliquerPreferenceLangue, langueMemoriseeAuDemarrage;
import 'core/preferences/theme_compte_supabase.dart';
import 'core/presence/retard_en_direct.dart' show portRetardEnDirectProvider;
import 'core/presence/retard_en_direct_supabase.dart';
import 'core/recherche/port_recherche.dart';
import 'core/recrutement/invitations_comptable_supabase.dart';
import 'core/recrutement/invitations_enseignant_supabase.dart';
import 'core/recrutement/port_invitations_comptable.dart';
import 'core/recrutement/port_invitations_enseignant.dart';
import 'core/recrutement/port_signature_contrat.dart';
import 'core/recrutement/port_statuts_signature.dart';
import 'core/recrutement/port_statuts_signature_supabase.dart';
import 'core/salle_attente/port_salle_attente.dart';
import 'core/salle_attente/salle_attente_supabase.dart';
import 'core/session/client_http_garde.dart';
import 'core/session/port_capacite_eleve.dart';
import 'core/session/port_capacite_eleve_supabase.dart';
import 'core/session/retour_auth.dart';
import 'core/session/session_controleur.dart';
import 'core/session/session_state.dart';
import 'core/session/source_session.dart' show terminerSessionRefusee;
import 'core/session/source_session_agent.dart';
import 'core/source_inscription/source_inscription.dart'
    show capturerSourceInscription;
import 'core/suivi/ma_progression.dart';
import 'core/suivi/ma_progression_supabase.dart';
import 'core/suivi/messages_academie_supabase.dart';
import 'core/suivi/port_messages_academie.dart';
import 'core/suivi/port_suivi_pedagogique.dart';
import 'core/suivi/suivi_pedagogique_supabase.dart';
import 'core/tc_bibliotheque/catalogue_supabase.dart';
import 'core/tc_bibliotheque/donnees_catalogue.dart';
import 'core/tc_bibliotheque/etapes_programme.dart';
import 'core/tc_bibliotheque/etapes_programme_supabase.dart';
import 'core/tc_bibliotheque/versions_supabase.dart';
import 'core/tc_bibliotheque/vignettes_ressource.dart';
import 'core/tc_bibliotheque/vignettes_supabase.dart';
import 'core/tc_etat_partage/etat_partage_supabase.dart';
import 'core/tc_etat_partage/providers_tc_etat_partage.dart';
import 'core/tc_observation/historique_observations_admin_supabase.dart';
import 'core/tc_observation/historique_observations_supabase.dart';
import 'core/tc_observation/port_historique_observations.dart';
import 'core/tc_outils/annotations_supabase.dart';
import 'core/tc_outils/assignations_supabase.dart';
import 'core/tc_outils/port_annotations.dart';
import 'core/tc_outils/port_assignations.dart';
import 'core/tc_parcours/contenu_seance_supabase.dart';
import 'core/tc_parcours/feedback_supabase.dart';
import 'core/tc_parcours/port_feedback.dart';
import 'core/tc_parcours/port_signalement.dart';
import 'core/tc_parcours/port_travail_a_venir.dart';
import 'core/tc_parcours/signalement_supabase.dart';
import 'core/tc_telechargement/telechargement_supabase.dart';
import 'core/theme/app_delais.dart';
import 'core/video/releve_qualite.dart';
import 'core/video/releve_qualite_supabase.dart';
import 'core/vivant/entree/signal_lancement.dart';
import 'core/vus/vus_compte.dart' show VusSupabase, portVusProvider;
import 'features/_dev/playground/playground_racine.dart';
import 'features/accueil_adulte/espace_adulte_supabase.dart';
import 'features/accueil_adulte/port_espace_adulte.dart';
import 'features/admin_guide/port_commentaires_guide.dart';
import 'features/admin_invitations/familles_importees.dart';
import 'features/admin_invitations/familles_importees_supabase.dart';
import 'features/bienvenue_enseignant/prerequis_enseignant_supabase.dart';
import 'features/candidature/lettre/port_interactions_guide.dart';
import 'features/candidature/lettre/port_lecture_guide.dart';
import 'features/candidature/lettre/port_lettre.dart';
import 'features/com_annonces/annonces_direction_supabase.dart';
import 'features/com_annonces/annonces_supabase.dart';
import 'features/com_annonces/port_annonces.dart';
import 'features/com_annonces/port_annonces_direction.dart';
import 'features/com_annonces/port_regles_audience.dart';
import 'features/com_annonces/regles_audience_supabase.dart';
import 'features/com_messages/fonctions_images_messages.dart';
import 'features/com_messages/messages_metier_supabase.dart';
import 'features/com_messages/port_messages_metier.dart';
import 'features/connexion/accueil_invite.dart' show portAccueilInviteProvider;
import 'features/connexion/accueil_invite_supabase.dart';
import 'features/controleur/compte_rendu_controle.dart';
import 'features/controleur/compte_rendu_controle_supabase.dart';
import 'features/controleur/echanges_controleur.dart';
import 'features/controleur/echanges_controleur_supabase.dart';
import 'features/controleur/historique_controleur.dart';
import 'features/controleur/historique_controleur_supabase.dart';
import 'features/controleur/mission_controle.dart';
import 'features/controleur/mission_controle_supabase.dart';
import 'features/controleur/observation_controle.dart';
import 'features/demo/dossiers_demo.dart';
import 'features/demo/mode_demonstration.dart';
import 'features/demo/racine_demonstrable.dart';
import 'features/demo/repere_demonstration.dart';
import 'features/enseignant_classes/details_classes_supabase.dart';
import 'features/enseignant_classes/mes_classes_page.dart'
    show DetailClasse, detailsClassesProvider;
import 'features/fiche_groupe/etape_eleve.dart';
import 'features/fiche_groupe/etape_eleve_supabase.dart';
import 'features/fiche_groupe/observations_eleve.dart';
import 'features/fiche_groupe/observations_eleve_supabase.dart';
import 'features/fiche_groupe/preparation_seance.dart'
    show portProjectionsElevesProvider;
import 'features/fiche_groupe/projection_eleves_supabase.dart';
import 'features/fiche_groupe/sourates_classe.dart';
import 'features/fiche_groupe/sourates_classe_supabase.dart';
import 'features/foyer/invitation_conjoint.dart';
import 'features/foyer/invitation_conjoint_supabase.dart';
import 'features/foyer/invitation_envoyee.dart';
import 'features/foyer/recharge_selon_espace.dart' show resultatApresPaiement;
import 'features/foyer/reponse_invitation_supabase.dart';
import 'features/foyer/reprise_foyer_supabase.dart';
import 'features/foyer/role_foyer.dart';
import 'features/foyer/role_foyer_supabase.dart';
import 'features/inscription/brouillon_persistant.dart';
import 'features/inscription/brouillon_serveur.dart';
import 'features/inscription/questionnaire/memoire_appareil.dart';
import 'features/nos_enseignants/nos_enseignants_supabase.dart';
import 'features/nos_enseignants/port_nos_enseignants.dart';
import 'features/profil_enseignant/photo_publique.dart';
import 'features/recherche/domaines/familles_eleves/port_resolution_ra.dart';
import 'features/recherche/domaines/familles_eleves/resolution_ra_supabase.dart';
import 'features/recherche/moteurs_production.dart';
import 'features/salle/camarades_salle.dart';
import 'features/salle/camarades_salle_supabase.dart';
import 'features/salle/position_reprise.dart';
import 'features/salle/position_reprise_supabase.dart';
import 'features/salle/reprise_support.dart';
import 'features/salle/reprise_support_supabase.dart';
import 'racine_reelle.dart';

/// Les surcharges de l'application reelle (jamais le mode demonstration) :
/// le port des classes du foyer bascule sur l'adaptateur Supabase des que le
/// client est initialise (constat C-INT-1, `demandes/c.md`). Un provider
/// partage ne doit pas dependre implicitement d'un service reseau pour son
/// comportement par defaut ; ce branchement se fait ici et nulle part
/// ailleurs.
/// BIBLIOTHEQUE-UNE : la version courante d'un document et son fichier decrit
/// sont lus ensemble, et l'ouverture lit ce que la version a decrit : une seule
/// instance de chaque, partagee par les surcharges ci-dessous.
final VersionsSupabase _versionsBibliotheque = VersionsSupabase(
  Supabase.instance.client,
);
final TelechargementSupabase _ouvertureBibliotheque = TelechargementSupabase(
  Supabase.instance.client,
  _versionsBibliotheque,
);

List<Override> _surchargesAppReelle() => <Override>[
  // Defaut 1.8 : le brouillon de l'inscription se garde sur l'appareil le
  // temps de l'inscription (un rechargement ne perd plus le prenom).
  persistanceBrouillonProvider.overrideWithValue(true),
  // R-03 : les reponses de l'inscription gardees aussi cote serveur.
  portBrouillonServeurProvider.overrideWithValue(
    BrouillonServeurSupabase(Supabase.instance.client),
  ),
  // NOS-ENSEIGNANTS (03/12/2026) : la page des enseignants lue au serveur.
  portNosEnseignantsProvider.overrideWithValue(
    NosEnseignantsSupabase(Supabase.instance.client),
  ),
  portEquipeProvider.overrideWithValue(
    EquipeSupabase(Supabase.instance.client),
  ),
  portContactsMasquesProvider.overrideWithValue(
    ContactsMasquesSupabase(Supabase.instance.client),
  ),
  portEquipeDirectionProvider.overrideWithValue(
    EquipeDirectionSupabase(Supabase.instance.client),
  ),
  portInscriptionAssocieProvider.overrideWithValue(
    InscriptionAssocieSupabase(Supabase.instance.client),
  ),
  // ANTI-ROBOT (03/11/2026) : la cle PUBLIQUE du controle Turnstile, lue sans
  // compte (migration 20261109000000) ; reglage vide : aucun controle.
  portCleTurnstileProvider.overrideWithValue(
    CleTurnstileSupabase(Supabase.instance.client),
  ),
  portClassesFoyerProvider.overrideWithValue(
    ClassesFoyerSupabase(Supabase.instance.client),
  ),
  // Ecrans de l'eleve adulte (Accueil, Ma classe, historique), migration
  // 20261102700000 : la porte est serveur (`ma_capacite_eleve()`).
  portEspaceAdulteProvider.overrideWithValue(
    EspaceAdulteSupabase(Supabase.instance.client),
  ),
  // Fraicheur (27/10/2026) : la veille Realtime des classes et des seances.
  portVeilleProvider.overrideWithValue(
    VeilleSupabase(Supabase.instance.client),
  ),
  // MESSAGERIE-TEMPS-REEL (14/11/2026) : la veille Realtime des messages
  // (`com_signaux`), sur un canal a part de la fraicheur.
  portVeilleMessagesProvider.overrideWithValue(
    VeilleMessagesSupabase(Supabase.instance.client),
  ),
  // PERSONNES-PERF (20/11/2026) : onglet cache, la veille des messages espace
  // ses relectures de repli ; au retour, elle relit tout de suite.
  portVisibiliteProvider.overrideWithValue(const VisibiliteFlutter()),
  surchargeRevueDossiersProduction,
  // Direction : chaque port d'administration lit et ecrit par les RPC de
  // STAGING, avec le jeton de la session (le serveur reste la barriere).
  portIncidentsSeancesProvider.overrideWithValue(
    IncidentsSeancesSupabase(Supabase.instance.client),
  ),
  portPlanningDirectionProvider.overrideWithValue(
    PlanningDirectionSupabase(Supabase.instance.client),
  ),
  // Remplacements de la direction (R12) : designation d'un remplacant depuis
  // le planning, et bilan de la semaine par titulaire et par classe.
  portRemplacementsDirectionProvider.overrideWithValue(
    RemplacementsDirectionSupabase(Supabase.instance.client),
  ),
  // SNT (03/11/2026) : les seances reportees et la nouvelle date que la
  // direction fixe (RPC lister_seances_reportees, fixer_nouvelle_date_seance).
  // FICHE-ELEVE-DIRECTION (22/11/2026) : la fiche d'un eleve lue par la
  // direction (RPC fiche_eleve_direction, migration 20261201010000).
  portFicheEleveDirectionProvider.overrideWithValue(
    FicheEleveDirectionSupabase(Supabase.instance.client),
  ),
  // WHATSAPP-FAMILLE (23/11/2026) : le numero WhatsApp d'une famille, lu par
  // la direction (RPC whatsapp_famille_direction).
  portWhatsappDirectionProvider.overrideWithValue(
    WhatsappDirectionSupabase(Supabase.instance.client),
  ),
  portWhatsappFamilleProvider.overrideWithValue(
    WhatsappFamilleSupabase(Supabase.instance.client),
  ),
  // WHATSAPP-MODELES (15/12/2026) : les modeles WhatsApp et le contact note.
  portModelesWhatsappProvider.overrideWithValue(
    ModelesWhatsappSupabase(Supabase.instance.client),
  ),
  // LOT 5A (14/12/2026) : les corrections du dossier (photo, langue de
  // cours, etape du programme publie), migration 20261214500000.
  portCorrectionsDossierProvider.overrideWithValue(
    CorrectionsDossierSupabase(Supabase.instance.client),
  ),
  // MANQUES-GESTES (14/12/2026) : « Relancer la famille », migration
  // 20261214600000.
  portRelanceFamilleProvider.overrideWithValue(
    RelanceFamilleSupabase(Supabase.instance.client),
  ),
  portSeancesReporteesProvider.overrideWithValue(
    SeancesReporteesSupabase(Supabase.instance.client),
  ),
  // CALENDRIER-ET-PAUSES (12/11/2026) : le calendrier de l'ecole saisi par la
  // direction, et la pause d'un mois (RPC calendrier_ecole_*, pause_*,
  // pauses_*, migration 20261123910000).
  portCalendrierDirectionProvider.overrideWithValue(
    CalendrierDirectionSupabase(Supabase.instance.client),
  ),
  portPausesProvider.overrideWithValue(
    PausesSupabase(Supabase.instance.client),
  ),
  // V2-e (04/11/2026) : la coche fondateur du personnel, tenue par la
  // direction dans les Comptes (RPC fondateurs_personnel, poser_fondateur).
  portFondateursProvider.overrideWithValue(
    FondateursSupabase(Supabase.instance.client),
  ),
  // D1-ter (03/11/2026) : les messages de l'academie transmis a la famille
  // (vue concern_famille_v, lecture seule).
  portMessagesAcademieProvider.overrideWithValue(
    MessagesAcademieSupabase(Supabase.instance.client),
  ),
  // MA-PROGRESSION-ECRAN (12/11/2026) : ou en est l'eleve sur le programme,
  // d'un seul appel (`ma_progression`, migrations 20261123830000 et
  // 20261123905000, qui lit `etape_eleve_lecture` et `sourates_eleve`).
  portMaProgressionProvider.overrideWithValue(
    MaProgressionSupabase(Supabase.instance.client),
  ),
  // PROGRAMME-PUBLIE (14/11/2026) : le programme de l'academie, lisible meme
  // sans etape propre (`programme_publie`, migration 20261125610000).
  portProgrammePublieProvider.overrideWithValue(
    ProgrammePublieSupabase(Supabase.instance.client),
  ),
  // SOCLE-PROGRAMME (12/11/2026) : la meme etape, lue par l'enseignant
  // (`etape_eleve_lecture`) ; l'eleve et sa famille passent par `ma_progression`.
  portSuiviPedagogiqueProvider.overrideWithValue(
    SuiviPedagogiqueSupabase(Supabase.instance.client),
  ),
  // POINT-DE-SEANCE (11/12/2026) : le point de fin de seance et l'historique
  // des seances (migration 20261211294000).
  portPointSeanceProvider.overrideWithValue(
    PointSeanceSupabase(Supabase.instance.client),
  ),
  // Le reglage de la direction (heures de revision, repetitions estimees),
  // dans la feuille du contenu d'une etape.
  portReglagesProgressionProvider.overrideWithValue(
    ReglagesProgressionSupabase(Supabase.instance.client),
  ),
  portReprisesAdminProvider.overrideWithValue(
    ReprisesAdminSupabase(Supabase.instance.client),
  ),
  // IMM-ACCUEIL-FRONT : l'import des inscriptions actuelles (RPC de la
  // direction ; le serveur reste la barriere).
  portImportInscriptionsProvider.overrideWithValue(
    ImportInscriptionsSupabase(Supabase.instance.client),
  ),
  // CANDIDATS-FLUX (06/11/2026, porte de la PR 50) : l'import des formulaires
  // de candidature (super administrateur en double verification) et « Prevenir
  // par e-mail » (direction) ; le serveur reste la barriere.
  portImportCandidaturesProvider.overrideWithValue(
    ImportCandidaturesSupabase(Supabase.instance.client),
  ),
  portPrevenirCandidatsProvider.overrideWithValue(
    PrevenirCandidatsSupabase(Supabase.instance.client),
  ),
  // INVITATIONS-PERSONNELLES (lot 7, 07/11/2026) : les codes personnels des
  // candidats importes ; avant la migration 20261120000000, la feuille dit
  // que la fonction n'est pas encore branchee.
  portInvitationsPersonnellesProvider.overrideWithValue(
    InvitationsPersonnellesSupabase(Supabase.instance.client),
  ),
  portRegroupementsAdminProvider.overrideWithValue(
    RegroupementsC11bisSupabase(Supabase.instance.client),
  ),
  // L2-05 : les offres vitrine (creer, publier, retirer) par les RPC de 0043.
  portOffresAdminProvider.overrideWithValue(
    OffresAdminSupabase(Supabase.instance.client),
  ),
  // Liste paginee des regroupements (fonction Edge `regroupements-pages`).
  portRegroupementsPagesProvider.overrideWithValue(
    RegroupementsPagesSupabase(Supabase.instance.client),
  ),
  // Bibliotheque d'administration (CAP-29) : lectures, revue des droits,
  // depot R2 et ecritures (brouillon, mise a jour de la fiche, controle,
  // publication, attribution, retrait).
  portBibliothequeAdminProvider.overrideWithValue(
    BibliothequeAdminSupabase(Supabase.instance.client),
  ),
  // Bibliotheque du lecteur (N4, migration 20261108200000) : le catalogue,
  // les recents et la reprise lus au serveur, qui rejoue la regle de lecture
  // de `library_resource` et l'acces paye ; les supports d'une classe par
  // `ressources_du_groupe`. Remplace le catalogue local vide.
  portCatalogueProvider.overrideWithValue(
    CatalogueSupabase(Supabase.instance.client),
  ),
  // BIBLIOTHEQUE-UNE : les fils morts de la fiche d'un document. La version
  // publiee courante (`bibliotheque_version_lecteur`), puis l'URL de lecture
  // signee par la fonction Edge `bibliotheque-lecture` apres controle du droit ;
  // les octets d'une image ou d'une copie passent par la meme URL. Sans ces
  // trois lignes, la fiche d'un document ne trouvait aucune version.
  portVersionsRessourceProvider.overrideWithValue(_versionsBibliotheque),
  portTelechargementProvider.overrideWithValue(_ouvertureBibliotheque),
  lecteurArtefactProvider.overrideWithValue(_ouvertureBibliotheque),
  // BIBLIOTHEQUE-UNE : les vignettes deposees, URL signee par le serveur.
  portVignettesProvider.overrideWithValue(
    VignettesSupabase(Supabase.instance.client),
  ),
  // BIBLIOTHEQUE-UNE (D3) : les etapes du programme publie, que la direction
  // coche au lieu de taper un code (liste vide tant que rien n'est publie).
  portEtapesProgrammeProvider.overrideWithValue(
    EtapesProgrammeSupabase(Supabase.instance.client),
  ),
  // RECHERCHE-LIVRAISON (directeur, 08/11/2026) : la recherche est servie en
  // production. Les moteurs lisent les ports reels (classes, Bibliotheque,
  // remplacements, roster, mission de controle) ; sans cette ligne, aucun
  // domaine n'est servi et la loupe reste masquee.
  moteursRechercheProvider.overrideWith(moteursRechercheProduction),
  // RECH-D2 : un matricule exact (`RA-26-4817`) se resout au serveur, quota
  // et perimetre compris ; un eleve seulement. Sans cette ligne, la resolution
  // rend « indisponible » (RECHERCHE-LIVRAISON, D2).
  portResolutionRaProvider.overrideWithValue(
    ResolutionRaSupabase(Supabase.instance.client),
  ),
  // Une seule photo par personne, la meme partout (PHOTOS-2a) : la regle de
  // qui voit quoi est au serveur (`photos_personnes`, 20261107300000).
  portPhotosProvider.overrideWithValue(
    PhotosSupabase(Supabase.instance.client),
  ),
  // L'enseignant envoie sa photo publique (PHOTOS-2a), qui remplace l'envoi
  // non branche de photo_publique.dart.
  envoiPhotoPubliqueProvider.overrideWith(
    (Ref ref) => EnvoiPhotoPubliqueServeur(
      port: ref.watch(portPhotosProvider),
      moi: () => ref.read(sessionProvider).profileId,
      // PHOTOS-A : la photo partout, et la case photo de l'accueil
      // enseignant, relues apres l'envoi.
      relire: (String id) => ref
        ..invalidate(photoPersonneProvider(id))
        ..invalidate(prerequisEnseignantServeurProvider),
    ),
  ),
  // CAND-PHOTO : le candidat envoie sa photo (poser_photo_candidat), et
  // donne ou retire son accord de publication.
  envoiPhotoCandidatProvider.overrideWith(
    (Ref ref) => EnvoiPhotoPubliqueServeur(
      port: ref.watch(portPhotosProvider),
      moi: () => ref.read(sessionProvider).profileId,
      relire: (String id) => ref.invalidate(photoPersonneProvider(id)),
      candidat: true,
    ),
  ),
  portAccordPublicationProvider.overrideWithValue(
    AccordPublicationSupabase(Supabase.instance.client),
  ),
  // Classes de la direction (CONTRATS-MANQUANTS) : liste paginee et
  // numerotee (R16, R17), fusion et transfert (R9, R10), pilotage par
  // horaire (R19), enseignants proposables a la creation (CLASSE-FORM-1).
  portClassesAdminProvider.overrideWithValue(
    ClassesAdminSupabase(Supabase.instance.client),
  ),
  portFusionClassesProvider.overrideWithValue(
    FusionClassesSupabase(Supabase.instance.client),
  ),
  portPilotageProvider.overrideWithValue(
    PilotageSupabase(Supabase.instance.client),
  ),
  // INSCRIPTION-MESURE : l'entonnoir de l'inscription, ecrit sans donnee
  // personnelle (visite au hasard gardee sur l'appareil) et lu par la direction.
  portEntonnoirProvider.overrideWithValue(
    EntonnoirServeur(
      appel: (String f, Map<String, dynamic> p) =>
          Supabase.instance.client.rpc<Object?>(f, params: p),
      lire: lireMemoireAppareil,
      ecrire: ecrireMemoireAppareil,
      integre: () => estNavigateurIntegre(agentUtilisateur()),
      langue: () => LocaleSettings.currentLocale.languageCode,
    ),
  ),
  portEntonnoirInscriptionProvider.overrideWithValue(
    EntonnoirInscriptionSupabase(Supabase.instance.client),
  ),
  // CHIFFRES-ACADEMIE : la vitrine en chiffres, une lecture par minute.
  portChiffresAcademieProvider.overrideWithValue(
    ChiffresAcademieSupabase(Supabase.instance.client),
  ),
  portEnseignantsClasseProvider.overrideWithValue(
    EnseignantsClasseSupabase(Supabase.instance.client),
  ),
  // Recrutement : invitation d'un enseignant par la direction et
  // verification du code par le candidat (C-13, C-14).
  portInvitationsEnseignantProvider.overrideWithValue(
    InvitationsEnseignantSupabase(Supabase.instance.client),
  ),
  portVerificationInvitationProvider.overrideWithValue(
    VerificationInvitationSupabase(Supabase.instance.client),
  ),
  // I1 (02/11/2026) : l'invitation des familles importees, sur geste de la
  // direction (migration 20261105300000).
  portFamillesImporteesProvider.overrideWithValue(
    FamillesImporteesSupabase(Supabase.instance.client),
  ),
  // Invitation d'un comptable par la direction (BF1-03, 20261017160200) :
  // ports branches, ecrans d'emission et d'inscription a venir.
  portInvitationsComptableProvider.overrideWithValue(
    InvitationsComptableSupabase(Supabase.instance.client),
  ),
  portVerificationInvitationComptableProvider.overrideWithValue(
    VerificationInvitationComptableSupabase(Supabase.instance.client),
  ),
  portInscriptionComptableProvider.overrideWithValue(
    InscriptionComptableSupabase(Supabase.instance.client),
  ),
  // CAND-04 : l'inscription du candidat enseignant, par le lien public du site
  // (sans code, quand le serveur l'ouvre) ou par un code d'invitation.
  portInscriptionCandidatProvider.overrideWithValue(
    InscriptionCandidatSupabase(Supabase.instance.client),
  ),
  // CAND-NOM-LATIN : le nom en lettres latines du candidat, confirme par lui.
  portNomLatinProvider.overrideWithValue(
    NomLatinSupabase(Supabase.instance.client),
  ),
  // LETTRE-SERVEUR : la lettre aux candidats enseignants, rendue par le
  // serveur a qui a le droit de la lire (`lire_lettre_candidats`).
  portLettreProvider.overrideWithValue(
    LettreSupabase(Supabase.instance.client),
  ),
  // C4 CANDIDATS (03/12/2026) : « Lu » / « Pas encore lu » du guide, pose
  // par le serveur (`guide_lecture_etat`, `marquer_guide_lu`).
  portLectureGuideProvider.overrideWithValue(
    LectureGuideSupabase(Supabase.instance.client),
  ),
  // GUIDE-AVIS (21/11/2026) : les « J'aime » et « Pas clair » du guide, servis
  // par le serveur (`lire_interactions_guide`, `donner_avis_guide`).
  portInteractionsProvider.overrideWithValue(
    InteractionsGuideSupabase(Supabase.instance.client),
  ),
  // GUIDE-COMMENTAIRES (21/11/2026) : la page de la direction.
  portCommentairesGuideProvider.overrideWithValue(
    CommentairesGuideSupabase(Supabase.instance.client),
  ),
  portTirageControleProvider.overrideWithValue(
    PortTirageControleSupabase(Supabase.instance.client),
  ),
  // Famille : la frise des demandes et la reponse aux demandes de
  // presentation, bornees au foyer de la session par le serveur.
  portFriseDemandesProvider.overrideWithValue(
    FriseDemandesSupabase(Supabase.instance.client),
  ),
  portReponsePresentationProvider.overrideWithValue(
    ReponsePresentationSupabase(Supabase.instance.client),
  ),
  portSuiviDemandesProvider.overrideWithValue(
    DemandesSuiviSupabase(Supabase.instance.client),
  ),
  // VT-PAIEMENT : le premier mois paye des l'envoi d'une demande de creneau.
  portGarantieDemandeProvider.overrideWithValue(
    GarantieDemandeSupabase(Supabase.instance.client),
  ),
  // VT-F : « Choisir la classe », la vitrine des classes pour la famille.
  portVitrineProvider.overrideWithValue(
    VitrineSupabase(Supabase.instance.client),
  ),
  // SUIVI-ATTENTE (12/11/2026) : le suivi de l'attente de la classe, cinq
  // etapes, et le reglage de l'enseignant (ce que les familles voient de lui).
  portSuiviAttenteProvider.overrideWithValue(
    AttenteSupabase(Supabase.instance.client),
  ),
  portPresentationEnseignantProvider.overrideWithValue(
    PresentationEnseignantSupabase(Supabase.instance.client),
  ),
  // Travail a preparer d'une Classe (learning_assignment, RLS 0061) : ecriture
  // enseignante du dock et lecture de la famille.
  portAssignationsProvider.overrideWithValue(
    AssignationsSupabase(Supabase.instance.client),
  ),
  assignationsFamilleProvider.overrideWithValue(
    AssignationsSupabase(Supabase.instance.client),
  ),
  // Dossiers et recrutement : verdict d'acces aux pieces KYC, statuts des
  // signatures et signature du contrat enseignant versionne (F70).
  portAccesPiecesKycProvider.overrideWithValue(
    PortAccesPiecesKycSupabase(Supabase.instance.client),
  ),
  portStatutsSignatureProvider.overrideWithValue(
    StatutsSignatureSupabase(Supabase.instance.client),
  ),
  portSignatureContratProvider.overrideWithValue(
    SignatureContratSupabase(Supabase.instance.client),
  ),
  // CAND-01 : le questionnaire de la Salle d'examen, son brouillon, l'envoi et
  // le retrait de la candidature. Tant que le lot serveur n'est pas verse, les
  // lectures rendent « capacite indisponible » et l'ecran le dit.
  portMaCandidatureProvider.overrideWithValue(
    MaCandidatureSupabase(Supabase.instance.client),
  ),
  // CAND-07 : « Vos autres talents » (autres competences du candidat, apres
  // l'envoi de sa candidature) et le catalogue des competences que lit la
  // direction. Tant que le lot serveur n'est pas verse, la tuile du portail
  // n'est pas rendue et la page dit que l'etape n'est pas encore ouverte.
  portAutresCompetencesProvider.overrideWithValue(
    AutresCompetencesSupabase(Supabase.instance.client),
  ),
  portCatalogueCompetencesProvider.overrideWithValue(
    CatalogueCompetencesSupabase(Supabase.instance.client),
  ),
  // ADM-20 : la file des candidatures de la direction (capacites et liste
  // paginee au serveur). Sans lot serveur, l'ecran dit « Disponible au
  // branchement serveur ».
  portCandidaturesDirectionProvider.overrideWithValue(
    CandidaturesDirectionSupabase(Supabase.instance.client),
  ),
  // VISION-RECRUTEMENT (14/11/2026, migration 20261126500000) : qui attend
  // quoi, au-dessus de la file. Sans migration, la carte ne s'affiche pas.
  portAttentesRecrutementProvider.overrideWithValue(
    AttentesRecrutementSupabase(Supabase.instance.client),
  ),
  // PHOTO-CANDIDATURE-FIGEE (07/11/2026, migration 20261121300000) : la photo
  // envoyee avec la candidature, lue par la direction.
  portPhotoDossierProvider.overrideWithValue(
    PhotoDossierSupabase(Supabase.instance.client),
  ),
  // V2-a : les entretiens de la direction (ADM-21, bloc Entretien), sur les
  // RPC de V1-a et V1-a-bis.
  portEntretiensDirectionProvider.overrideWithValue(
    EntretiensDirectionSupabase(Supabase.instance.client),
  ),
  // SALLE-2-ENTRETIEN (07/11/2026) : le compte rendu de qui mene l'entretien.
  portCompteRenduEntretienProvider.overrideWithValue(
    CompteRenduEntretienSupabase(Supabase.instance.client),
  ),
  // SALLE-2-ENTRETIEN : les creneaux d'entretien de la direction (V1-b).
  portCreneauxDirectionProvider.overrideWithValue(
    CreneauxDirectionSupabase(Supabase.instance.client),
  ),
  // OF-E0 (29/11/2026) : la liste « Entretiens a faire en premier » (lecture
  // serveur `entretiens_a_faire`, OF-S1).
  portEntretiensAFaireProvider.overrideWithValue(
    EntretiensAFaireSupabase(Supabase.instance.client),
  ),
  // SALLE2-ENTRETIEN (14/11/2026) : le signal temps reel des entretiens
  // (canal `entretiens`, migration 20261125820000) et les entretiens du jour.
  sourceSignalEntretiensProvider.overrideWithValue(
    signalEntretiensSupabase(Supabase.instance.client),
  ),
  lireEntretiensProvider.overrideWithValue(
    lireEntretiensSupabase(Supabase.instance.client),
  ),
  // SALLE2-FICHE (14/11/2026) : la piece d'une candidature, decidee sur la
  // fiche (migration 20261125900000).
  lirePieceCandidatureProvider.overrideWithValue(
    lirePieceCandidatureSupabase(Supabase.instance.client),
  ),
  // PIECE-SUR-LA-FICHE (16/11/2026) : valider ou refuser la piece sur la
  // fiche, par `decider_dossier` (le serveur reste la barriere).
  deciderPieceProvider.overrideWithValue(
    ServiceValidationSupabase(Supabase.instance.client).decider,
  ),
  // Ports a defaut « indisponible » (ou en memoire) dont l'adaptateur
  // serveur existe : compte, tresorerie, observations, controleur, support
  // et etat partage de la classe.
  portIdentiteTitulaireProvider.overrideWithValue(
    IdentiteTitulaireSupabase(
      Supabase.instance.client,
      motDePassePossible: Env.authParMotDePasseActive,
    ),
  ),
  // H12 (18/12/2026) : changer d'adresse de connexion et fermer les sessions
  // des autres appareils, par le service d'authentification.
  portSecuriteCompteProvider.overrideWithValue(
    SecuriteCompteSupabase(Supabase.instance.client),
  ),
  // NOM-PROPRE (INCIDENT-CANDIDATS, 14/11/2026) : le nom a corriger.
  portNomPropreProvider.overrideWithValue(
    NomPropreSupabase(Supabase.instance.client),
  ),
  portMatriculeProvider.overrideWithValue(
    MatriculeSupabase(Supabase.instance.client),
  ),
  portCarteMembreProvider.overrideWithValue(
    CarteMembreSupabase(Supabase.instance.client),
  ),
  // DOCUMENTS-ATTESTES (22/12/2026) : les engagements signes et le certificat
  // d'inscription (migration 20261222800000).
  portDocumentsAttestesProvider.overrideWithValue(
    DocumentsAttestesSupabase(Supabase.instance.client),
  ),
  // LISTES-IMPRIMEES (22/12/2026) : la trace d'une impression, et les moyens de
  // joindre (`preparer_liste`, migration 20261222700000).
  portListeImprimeeProvider.overrideWithValue(
    ListeImprimeeSupabase(Supabase.instance.client),
  ),
  // CAND-06 : le genre du titulaire, lu sur son profil pour choisir la variante
  // de la carte a partager (directeur, 22/10/2026). Jamais devine.
  portGenrePartageurProvider.overrideWithValue(
    GenrePartageurSupabase(Supabase.instance.client),
  ),
  // Mes donnees : copie JSON et demande de suppression du compte
  // (CPT-SUPPR-EXPORT, migration 20261018150000).
  portMesDonneesProvider.overrideWithValue(
    MesDonneesSupabase(Supabase.instance.client),
  ),
  // Les demandes de suppression de compte, cote direction (meme migration).
  portSuppressionsAdminProvider.overrideWithValue(
    SuppressionsAdminSupabase(Supabase.instance.client),
  ),
  // Les retraits de comptes : la direction retire et restaure, le tuteur
  // supprime le profil d'un enfant (SUPPRIMER, migrations 20261108600000 et
  // 20261108900000).
  portRetraitsComptesProvider.overrideWithValue(
    RetraitsComptesSupabase(Supabase.instance.client),
  ),
  // Les avis des familles : formulaire public et moderation de la direction.
  portAvisProvider.overrideWithValue(AvisSupabase(Supabase.instance.client)),
  // Les e-mails sortants : envoi manuel et suivi de la file (direction).
  portCourrielsProvider.overrideWithValue(
    CourrielsSupabase(Supabase.instance.client),
  ),
  // La langue des e-mails et des messages de chaque personne (COURRIELS-2).
  portLanguesCommunicationProvider.overrideWithValue(
    LanguesCommunicationSupabase(Supabase.instance.client),
  ),
  // Le theme porte par le compte (PREFERENCES-PAR-COMPTE, migration
  // 20261123200000) ; la langue du compte est la langue ci-dessus.
  portThemeCompteProvider.overrideWithValue(
    ThemeCompteSupabase(Supabase.instance.client),
  ),
  // Ce que le compte a deja vu, cote serveur (VU-UNE-FOIS, #541) : un bandeau
  // ferme ne revient jamais, sur aucun appareil.
  portVusProvider.overrideWithValue(VusSupabase(Supabase.instance.client)),
  // LP-2 : la liste des enseignants (lister_enseignants, LP-1).
  portEnseignantsProvider.overrideWithValue(
    EnseignantsSupabase(Supabase.instance.client),
  ),
  portSeriesTresorerieProvider.overrideWithValue(
    SeriesTresorerieSupabase(Supabase.instance.client),
  ),
  // Finance hors administration (BF1, migrations 20261017160000 et
  // 20261017160100) : revenus de l'enseignant connecte, finances de l'eleve
  // adulte sur son profil, finance et paiements du foyer pour le titulaire.
  // La recharge reste indisponible : aucun prestataire de paiement reel.
  portRevenusEnseignantProvider.overrideWithValue(
    RevenusEnseignantSupabase(Supabase.instance.client),
  ),
  // REVENUS-VERITE point 5 (migration 20261110210000) : l'aide Internet, les
  // primes et les missions attribuees par la direction.
  portAutresRevenusProvider.overrideWithValue(
    AutresRevenusSupabase(Supabase.instance.client),
  ),
  // REGLAGES-PAIE (migration 20261211297000) : le minimum de versement des
  // remplacements, lu et fixe par la direction sur la paie des enseignants.
  portReglagesPaieProvider.overrideWithValue(
    ReglagesPaieSupabase(Supabase.instance.client),
  ),
  // H13 (migration 20261218600100) : la contestation d'un cours par
  // l'enseignant, la retenue d'un cours signale et la decision de la
  // direction.
  portExamensPaieProvider.overrideWithValue(
    ExamensPaieSupabase(Supabase.instance.client),
  ),
  portMesFinancesProvider.overrideWithValue(
    MesFinancesSupabase(Supabase.instance.client),
  ),
  // PAIEMENT-FAMILLE-ACCES (D7, migration 20261203100000) : la dette de la
  // famille, lue par `ma_dette_famille()`.
  portDetteFamilleProvider.overrideWithValue(
    DetteFamilleSupabase(Supabase.instance.client),
  ),
  portPaiementsFoyerProvider.overrideWithValue(
    PaiementsFoyerSupabase(Supabase.instance.client),
  ),
  // Acces des eleves (FAC-F-01, migration 20261018170000) : suspension pour
  // paiement le jour fixe par la politique ; l'enfant n'en lit jamais la cause.
  portAccesFoyerProvider.overrideWithValue(
    AccesFoyerSupabase(Supabase.instance.client),
  ),
  portMonAccesProvider.overrideWithValue(
    MonAccesSupabase(Supabase.instance.client),
  ),
  // Politique commerciale versionnee (FAC-A-01, migration 20261017170000) :
  // lecture par la direction et la comptabilite, publication par la
  // direction en double verification.
  portPolitiquesCommercialesProvider.overrideWithValue(
    PolitiquesCommercialesSupabase(Supabase.instance.client),
  ),
  // Ce qu'une famille lit de la politique (TRANSPARENCE, migration
  // 20261031100000) : tarifs publics, essai, remises, moyens de paiement et
  // repartition en pourcentages ; ni paie, ni marge, ni budget.
  portPolitiqueFamilleProvider.overrideWithValue(
    PolitiqueFamilleSupabase(Supabase.instance.client),
  ),
  // Saisie des paiements recus (FAC-C-01, migration 20261017172000) : la
  // direction et la comptabilite, attribues a un eleve.
  // Recharge des familles payee chez Stripe (FI-BR-06, migration
  // 20261018100000, fonctions `recharge-payer` et `stripe-webhook`) : le
  // chemin par defaut ; la saisie a la main reste un recours.
  portRechargeFoyerProvider.overrideWithValue(
    RechargeFoyerSupabase(
      Supabase.instance.client,
      // H19-F (S1-02) : payee depuis l'espace de l'eleve adulte, la
      // recharge y ramene (la route courante est dans le `#`).
      adresseRetour: () => adresseApplication(
        resultatApresPaiement(
          Uri.base.fragment,
          RechargeFoyerSupabase.marqueCommande,
        ),
      ),
      ouvrirPage: ouvrirPagePaiement,
    ),
  ),
  portPaiementsSaisisProvider.overrideWithValue(
    PaiementsSaisisSupabase(Supabase.instance.client),
  ),
  // GESTION-ELEVES, socle Dart : les capacites de la direction lues sur
  // `public.mes_capacites()` (aucun ecran ne les lit encore).
  portCapacitesDirectionProvider.overrideWithValue(
    CapacitesDirectionSupabase(Supabase.instance.client),
  ),
  // FINANCE-ENSEIGNANT (06/11/2026, migration 20261110700000) : paie par
  // fichier Wise ; l'enseignant saisit ses coordonnees, la direction exporte.
  portCoordonneesVersementProvider.overrideWithValue(
    CoordonneesVersementSupabase(Supabase.instance.client),
  ),
  // FINANCE-ENSEIGNANT (06/11/2026, migration 20261110710000) : la direction
  // note un versement fait ; l'enseignant le voit dans « Versements recus ».
  portVersementsPaieProvider.overrideWithValue(
    VersementsPaieSupabase(Supabase.instance.client),
  ),
  // Lot (A), 02/11/2026 : acces offerts et prix speciaux, saisis par la
  // direction (migrations 20261104800000 et 20261104900000).
  portTarifsParticuliersProvider.overrideWithValue(
    TarifsParticuliersSupabase(Supabase.instance.client),
  ),
  // « Rembourser » de la direction (FN-115c, migration 20261105100000 et
  // fonction Edge remboursement-stripe) : montant propose et plafond arretes
  // par le serveur.
  portRemboursementsDirectionProvider.overrideWithValue(
    RemboursementsDirectionSupabase(Supabase.instance.client),
  ),
  // Paie des enseignants par mois (B2.5, migration 20261102200000) : lecture
  // seule, direction et comptabilite ; montants arretes par le serveur.
  portObligationsPayablesProvider.overrideWithValue(
    ObligationsPayablesSupabase(Supabase.instance.client),
  ),
  // Validations de la direction (FAC-D-01, migration 20261018090000) : un
  // paiement saisi par la comptabilite est credite apres validation.
  portValidationsFinanceProvider.overrideWithValue(
    ValidationsFinanceSupabase(Supabase.instance.client),
  ),
  // N3, S2 : la pause programmee de la classe (LIVE-PAUSE-01), sur les cinq
  // fonctions `pause_*` de `20261012061517_x2_22_pause_seance.sql`.
  portPauseSeanceProvider.overrideWithValue(
    PauseSeanceSupabase(Supabase.instance.client),
  ),
  // ELV-2-BIS : l'etat d'attente de la salle (eleve, tuteur qui observe), sur
  // `salle_etat_attente` de `20261220400000_elv2_salle_attente.sql`.
  portSalleAttenteProvider.overrideWithValue(
    SalleAttenteSupabase(Supabase.instance.client),
  ),
  portHistoriqueObservationsProvider.overrideWithValue(
    HistoriqueObservationsSupabase(() => Supabase.instance.client),
  ),
  portHistoriqueObservationsAdminProvider.overrideWithValue(
    HistoriqueObservationsAdminSupabase(() => Supabase.instance.client),
  ),
  portEchangesProvider.overrideWithValue(
    EchangesControleurSupabase(Supabase.instance.client),
  ),
  portHistoriqueProvider.overrideWithValue(
    HistoriqueControleurSupabase(Supabase.instance.client),
  ),
  // N3, D3 : la mission du controleur et l'envoi de son compte rendu
  // (migration 20261107800000).
  portMissionControleProvider.overrideWithValue(
    MissionControleSupabase(Supabase.instance.client),
  ),
  envoiCompteRenduProvider.overrideWithValue(
    EnvoiCompteRenduSupabase(Supabase.instance.client),
  ),
  // Le roster de la visite (CTR-03A) : prenom et initiale, par seance.
  rosterControleProvider.overrideWith(
    (Ref _, String seanceId) =>
        rosterVisiteSupabase(Supabase.instance.client, seanceId),
  ),
  // Le releve automatique de la visite (CTR-03) : celui du rapport que le
  // serveur cree a la fin de la seance (`controleur_lister_rapports`). Avant
  // la fin, aucun rapport : l'ecran dit que le releve n'est pas encore recu.
  faitsVisiteProvider.overrideWith((Ref ref, String seanceId) async {
    final List<RapportControle> rapports = await ref
        .watch(portHistoriqueProvider)
        .rapports();
    for (final RapportControle r in rapports) {
      if (r.seanceId == seanceId) return r.faits;
    }
    return null;
  }),
  portSupportProvider.overrideWithValue(
    SupportSupabase(Supabase.instance.client),
  ),
  portEtatPartagePersistantProvider.overrideWithValue(
    EtatPartageSupabase(Supabase.instance.client),
  ),
  // ABSENCE-PERIODE (11/12/2026) : l'absence annoncee avec une date de depart
  // et une date de retour (migration 20261211295000), et sa lecture par la
  // direction.
  portAbsencesPeriodeProvider.overrideWithValue(
    AbsencesPeriodeSupabase(Supabase.instance.client),
  ),
  portAbsencesDirectionProvider.overrideWithValue(
    AbsencesDirectionSupabase(Supabase.instance.client),
  ),
  // Enseignant : absence sur une seance et prise d'un remplacement (B-09).
  declarationAbsenceProvider.overrideWithValue(
    DeclarationAbsenceSupabase(Supabase.instance.client),
  ),
  // H25 : avant le geste, le titulaire lit si un eleve peut entrer.
  lectureSansEleveProvider.overrideWithValue(
    LectureSansEleveSupabase(Supabase.instance.client),
  ),
  reponseRemplacementProvider.overrideWithValue(
    ReponseRemplacementSupabase(Supabase.instance.client),
  ),
  // Mes classes (MES-CLASSES-ETAPE) : l'etape du programme de chaque Classe,
  // lue sur le serveur ; en attente ou en panne, la liste reste sans etape.
  detailsClassesProvider.overrideWith(
    (Ref ref) =>
        ref.watch(detailsClassesServeurProvider).value ??
        const <String, DetailClasse>{},
  ),
  // LUMIERE-RETARD : les eleves pas encore entres dans une seance en direct,
  // au-dela du seuil du serveur (`retard_en_direct`) ; sans lecture, aucune lumiere.
  portRetardEnDirectProvider.overrideWithValue(
    RetardEnDirectSupabase(Supabase.instance.client),
  ),
  // Tableau commun des remplacements (REMPL-1), filtre par le serveur.
  portRemplacementsProvider.overrideWithValue(
    RemplacementsSupabase(Supabase.instance.client),
  ),
  // A3 : « Je suis pret » pendant la pre-alerte (meme adaptateur).
  portPretRemplacementProvider.overrideWithValue(
    RemplacementsSupabase(Supabase.instance.client),
  ),
  // Prerequis de l'enseignant (ENS-01), calcules par le serveur.
  surchargePrerequisEnseignant(),
  // RESEAU-PREUVE (11/11/2026) : le releve de qualite de connexion, ecrit au
  // serveur par l'appareil de chaque participant (sa ligne seulement).
  portReleveQualiteProvider.overrideWithValue(
    ReleveQualiteSupabase(Supabase.instance.client),
  ),
  // CAHIER-C1 (06/11/2026) : la position de reprise d'une Classe, tenue par
  // le serveur (derniere page presentee dans la salle).
  portPositionRepriseProvider.overrideWithValue(
    PositionRepriseSupabase(Supabase.instance.client),
  ),
  // PARTAGE-GENERIQUE (11/11/2026) : la page de reprise des supports autres
  // que le Coran. Sans la migration 20261123700000, le serveur repond que la
  // fonction n'existe pas : rien n'est retenu, une phrase le dit.
  portRepriseSupportProvider.overrideWithValue(
    RepriseSupportSupabase(Supabase.instance.client),
  ),
  // CAMARADES (directeur, 12/11/2026) : le prenom des camarades de la
  // Classe, pour tout eleve en salle. Sans la migration 20261124300000,
  // l'ancienne lecture de l'eleve adulte prend le relais, sans erreur.
  portCamaradesSalleProvider.overrideWithValue(
    CamaradesSalleSupabase(Supabase.instance.client),
  ),
  // CAHIER-C2 (06/11/2026) : l'etape du programme de chaque eleve d'une
  // Classe, choisie et datee par le serveur (version publiee seulement).
  portEtapesElevesProvider.overrideWithValue(
    EtapesElevesSupabase(Supabase.instance.client),
  ),
  // SOURATES (11/11/2026, option A) : les 17 sourates des bases de chaque
  // eleve d'une Classe et celles deja validees, pour le cahier.
  portSouratesClasseProvider.overrideWithValue(
    SouratesClasseSupabase(Supabase.instance.client),
  ),
  // ACCUEIL-INVITE (09/11/2026) : l'accueil unique des personnes invitees,
  // devant l'inscription (`mon_invitation_accueil`,
  // `accepter_invitation_nouveau_compte`, `refuser_invitation_sans_compte`).
  portAccueilInviteProvider.overrideWithValue(
    AccueilInviteSupabase(Supabase.instance.client),
  ),
  // PROJECTION-ELEVES (08/11/2026) : la page de reprise et le travail en
  // cours de chaque eleve, pour son enseignant titulaire
  // (`groupe_roster_enseignant`, migration 0033).
  portProjectionsElevesProvider.overrideWithValue(
    ProjectionsElevesSupabase(Supabase.instance.client),
  ),
  // Tolere n° 1 et 18 (08/11/2026) : la demande de presentation standard du
  // mineur a son tuteur (`demander_presentation_standard`, migration 0080).
  portDemandePresentationProvider.overrideWithValue(
    DemandePresentationSupabase(Supabase.instance.client),
  ),
  // NON-BRANCHE-LIVRAISON 1 (08/11/2026) : ce que le cahier note pour chaque
  // eleve (points a renforcer, pret pour le petit bilan), lu par
  // `observations_classe` (CAHIER-C3).
  portObservationsClasseProvider.overrideWithValue(
    ObservationsClasseSupabase(Supabase.instance.client),
  ),
  // Famille et titulaire : progression d'un eleve, profil eleve du
  // titulaire, invitation du second adulte, capacite « eleve autonome ».
  portProgressionFamilleProvider.overrideWithValue(
    ProgressionFamilleSupabase(Supabase.instance.client),
  ),
  // Partage pedagogique (PED-APRES-BACK, migration 20261018190000) : la
  // famille ne lit que ce que la direction a laisse partager pour sa classe ;
  // la direction regle, publie et revoque. La demonstration reste derriere
  // `PLAYGROUND` (`portPartagePedagogiqueSelon`), qui n'emploie pas cette liste.
  portPartagePedagogiqueProvider.overrideWithValue(
    PartagePedagogiqueSupabase(Supabase.instance.client),
  ),
  portProfilEleveTitulaireProvider.overrideWithValue(
    ProfilEleveTitulaireSupabase(Supabase.instance.client),
  ),
  // COULEUR-PROFIL (22 i, migration 20261110500000) : la couleur d'un profil,
  // choisie par le tuteur pour son foyer ou par l'adulte pour le sien.
  portAccentsProfilsProvider.overrideWithValue(
    AccentsProfilsSupabase(Supabase.instance.client),
  ),
  portInvitationConjointProvider.overrideWithValue(
    InvitationConjointSupabase(Supabase.instance.client),
  ),
  // INVITATION-SECOND-ADULTE (07/11/2026, migration 20261111000000) :
  // l'invitation en attente du titulaire, lue et renvoyee.
  portInvitationEnvoyeeProvider.overrideWithValue(
    InvitationEnvoyeeSupabase(Supabase.instance.client),
  ),
  // N2 (03/11/2026) : le second adulte du foyer. L'invitation recue
  // (`mon_invitation_en_cours`, `repondre_invitation_conjoint`, 0053), la
  // reprise du foyer (`etat_reprise_foyer`, `deposer_reprise_foyer`,
  // `refuser_reprise_foyer`, 0098/0099) et le role dans le foyer
  // (`mon_role_foyer`, 20261106700000), qui decide des lignes du Foyer.
  portReponseInvitationProvider.overrideWithValue(
    ReponseInvitationSupabase(Supabase.instance.client),
  ),
  invitationRecueProvider.overrideWith(
    (Ref _) => ReponseInvitationSupabase(Supabase.instance.client).lire(),
  ),
  portRepriseFoyerProvider.overrideWithValue(
    RepriseFoyerSupabase(Supabase.instance.client),
  ),
  repriseFoyerProvider.overrideWith(
    (Ref _) async => etatRepriseDepuis(
      await RepriseFoyerSupabase(Supabase.instance.client).lireBrut(),
    ),
  ),
  demandeRepriseRecueProvider.overrideWith((Ref _) async {
    final DemandeRepriseRecue? demande = demandeRepriseDepuis(
      await RepriseFoyerSupabase(Supabase.instance.client).lireBrut(),
    );
    // Aucune demande n'attend le titulaire : la page le dit indisponible ;
    // la carte du Foyer, qui y mene, n'est alors pas posee.
    if (demande == null) {
      throw const CapaciteIndisponible('reprise_a_traiter');
    }
    return demande;
  }),
  roleFoyerProvider.overrideWith(
    (Ref _) => lireRoleFoyer(Supabase.instance.client),
  ),
  portCapaciteEleveProvider.overrideWithValue(
    PortCapaciteEleveSupabase(Supabase.instance.client),
  ),
  // IMM-ACCUEIL-FRONT : une famille deja inscrite par la direction est
  // reconnue apres la preuve de son adresse (reclamer_preinscription_apres_preuve).
  portReclamationPreinscriptionProvider.overrideWithValue(
    ReclamationPreinscriptionSupabase(Supabase.instance.client),
  ),
  // Salle et parcours : annotations persistantes, retour de comprehension et
  // signalements, sous RLS et RPC bornees au groupe.
  portAnnotationsProvider.overrideWithValue(
    AnnotationsSupabase(Supabase.instance.client),
  ),
  portFeedbackProvider.overrideWithValue(
    FeedbackSupabase(Supabase.instance.client),
  ),
  portSignalementProvider.overrideWithValue(
    SignalementSupabase(Supabase.instance.client),
  ),
  // Travail a venir de la classe (« Avant le prochain cours ») : assignations
  // ouvertes et reprise.
  portTravailAVenirProvider.overrideWithValue(
    travailAVenirSupabase(Supabase.instance.client),
  ),
  // Accueil de l'eleve en Mode Accessibilite (RACCORDEMENT-1016) : prenom,
  // Classe et prochaine seance reelle (`prochaine_seance_groupe`, puis
  // `horloge_seance`), travail a venir de la Classe.
  portAccueilAccessibiliteProvider.overrideWithValue(
    AccueilAccessibiliteSupabase(
      Supabase.instance.client,
      travail: travailAVenirSupabase(Supabase.instance.client),
    ),
  ),
  // Salle (11/11/2026) : l'age de l'eleve devant l'ecran, lu sur son type
  // (`student_profiles.student_type`), pour tutoyer un enfant dans la salle.
  portLectureAgeEleveProvider.overrideWithValue(
    LectureAgeEleveSupabase(Supabase.instance.client),
  ),
  // Communications (COM-BACK-1) : Messages metier et annonces de Classe sur
  // les RPC `com_*`, nommes dans la langue courante.
  portMessagesMetierProvider.overrideWithValue(
    MessagesMetierSupabase(
      appelRpcSupabase(Supabase.instance.client),
      libelles: const LibellesCommunicationSlang(),
      fonctions: appelFonctionSupabase(Supabase.instance.client),
      // C3 (revue du 04/12, point 4) : une image deja confirmee est envoyee.
      etatImageDuMessage: etatImageDuMessageSupabase(Supabase.instance.client),
      lireDepot: depotImageSupabase(Supabase.instance.client),
      // PE-D1 : un envoi refuse faute de session demande de se reconnecter.
      sessionOuverte: () =>
          Supabase.instance.client.auth.currentSession != null,
      // C3 PHOTOS DU CHAT : les images gardees sont celles de ce compte.
      utilisateur: () => Supabase.instance.client.auth.currentUser?.id,
    ),
  ),
  // MESSAGES-CANDIDAT (CAND-Q06) : l'identifiant de ma candidature, pour
  // ouvrir le fil du candidat avec la direction.
  lireMaCandidatureIdProvider.overrideWithValue(
    lireMaCandidatureIdSupabase(appelRpcSupabase(Supabase.instance.client)),
  ),
  portAnnoncesProvider.overrideWithValue(
    AnnoncesSupabase(
      appelRpcSupabase(Supabase.instance.client),
      libelles: const LibellesCommunicationSlang(),
    ),
  ),
  // ANNONCES-SIMPLES (14/11/2026) : les publics de la direction et le fil
  // d'annonces de la personne. Relu quand la personne connectee change.
  portAnnoncesDirectionProvider.overrideWith((Ref ref) {
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    return AnnoncesDirectionSupabase(
      appelRpcSupabase(Supabase.instance.client),
    );
  }), // N1 (02/11/2026) : capacites Communications (ecrire, publier,
  // programmer), regles de portee des annonces et alertes de la direction
  // sur les signalements des enseignants. Relues quand la personne connectee
  // change : une capacite appartient a un compte, pas a l'appareil.
  portCapacitesCommunicationsProvider.overrideWith((Ref ref) {
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    return CapacitesCommunicationsSupabase(
      appelRpcSupabase(Supabase.instance.client),
    );
  }),
  portReglesAudienceProvider.overrideWith((Ref ref) {
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    return ReglesAudienceSupabase(appelRpcSupabase(Supabase.instance.client));
  }),
  // SALLE-2-ENTRETIEN (07/11/2026) : l'entretien du candidat (V1-b).
  portEntretienCandidatProvider.overrideWithValue(
    EntretienCandidatSupabase(Supabase.instance.client),
  ),
  // CADRE-ECRAN (07/11/2026) : le texte publie du cadre religieux.
  portTexteCadreProvider.overrideWithValue(
    TexteCadreSupabase(Supabase.instance.client),
  ),
  portAlertesProvider.overrideWith((Ref ref) {
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    return AlertesSupabase(appelRpcSupabase(Supabase.instance.client));
  }),
  // NOUVEAUTES (07/11/2026) : relues quand la personne connectee change ou
  // quand son compte devient valide (le serveur ne signale rien avant).
  portNouveautesProvider.overrideWith((Ref ref) {
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    ref.watch(sessionProvider.select((SessionState s) => s.accountStatus));
    return NouveautesSupabase(Supabase.instance.client);
  }),
];

/// Point d'entree unique de l'application.
///
/// Une seule cible, toutes les plateformes : Windows, Android, iOS et Web. Le
/// Web est ouvert a tous les roles (ADR-008), il n'y a donc aucune branche de
/// demarrage par plateforme.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // RETOUR-FERME-FEUILLE : avant `runApp`, donc avant l'observateur du
  // routeur : le retour du navigateur ferme d'abord la feuille ouverte.
  RetourFermeFeuille.installer();

  // TRANSITIONS, regle 9 : sur le web, un retour demande par le navigateur se
  // distingue de la fleche de l'application (hors web, rien n'est ecoute).
  RetourNavigateur.ecouter();

  // REF-SUIVI (22/11/2026) : le `ref` du lien d'une organisation est garde
  // avant tout redirigement du routeur.
  capturerSourceInscription();

  // Une erreur d'affichage donne une carte « Reessayer », jamais un rectangle
  // gris. La supervision s'enchaine a ces gestionnaires ; elle demarre tout de
  // suite sans retarder le premier ecran.
  installerGardeErreurs();
  unawaited(
    Supervision.demarrer().catchError((Object erreur) {
      journalDev('Supervision indisponible : ${erreur.runtimeType}');
    }),
  );

  // Jamais `LocaleSettings.useDeviceLocale()` : une langue systeme mal formee
  // (« en-US@posix ») y levait et arretait l'application (CLAVIER-ENTREE-1).
  // Lot 22 a : la langue choisie dans les Reglages (stockage du navigateur)
  // est appliquee avant le premier ecran, sans passer par une autre ; a
  // defaut, celle de l'appareil.
  await appliquerPreferenceLangue(langueMemoriseeAuDemarrage());

  // La configuration est injectee a la compilation, jamais versionnee.
  // Sans elle, on echoue tot, en clair, et EN RELEASE AUSSI : un `assert` seul
  // ne tient pas cette promesse, il disparait de la version compilee et laisse
  // l'application demarrer pour mourir plus loin sur un ecran gris.
  if (!Env.configuree) {
    _lancer(const EcranConfigurationAbsente());
    return;
  }

  // L'observation par un agent IA (ADR-025) se decide ICI et nulle part
  // ailleurs : l'identite sous laquelle le client parle a la base est une
  // decision d'amorcage. Un ecran ne peut pas la prendre apres coup, puisque le
  // client est deja construit quand le premier ecran s'affiche.
  final String? jetonAgent = jetonAgentDeLUrl();
  if (jetonAgent != null) {
    await _demarrerObservation(jetonAgent);
    return;
  }

  await _initialiserSupabase();

  // Demonstration tuteur (P2-07) : `?demo=tuteur`, jamais en production.
  if (Env.demoCompilee && demoTuteurActiveIci) {
    final ({EtatRevueDemo dossiers, String titulaire})? titulaireDemo =
        dossierTitulaireDemoPour(Uri.base);
    _lancer(
      ProviderScope(
        overrides: surchargesDemoTuteur(
          dossiers: titulaireDemo?.dossiers,
          titulaire: titulaireDemo?.titulaire,
        ),
        child: TranslationProvider(
          child: RewayahApp(
            builder: (BuildContext context, Widget? child) =>
                RepereDemonstration(child: child),
          ),
        ),
      ),
    );
    return;
  }

  // Demonstration admin (AD-4) : `?demo=admin`, meme garde et meme repere.
  // Aucun adaptateur serveur des ports de revue n'est branche (K-28).
  if (Env.demoCompilee && demoAdminActiveIci) {
    _lancer(
      ProviderScope(
        overrides: surchargesDemoAdmin(
          etat: etatRevueDemoPour(Uri.base),
          avecAlertes: true,
          arriveeAlerte: dureeArriveeAlerteDemo,
        ),
        child: TranslationProvider(
          child: RewayahApp(
            builder: (BuildContext context, Widget? child) =>
                RepereDemonstration(child: child),
          ),
        ),
      ),
    );
    return;
  }

  if (Env.playgroundActif) {
    _lancer(
      ProviderScope(
        child: TranslationProvider(child: const PlaygroundRacine()),
      ),
    );
    return;
  }

  // En production, la racine reelle seule (lot DEMO-PROD, 04/11/2026) :
  // `Env.demoCompilee` est une constante, la branche de la demonstration
  // n'est pas compilee. Hors production, la racine porte l'entree « Essayer
  // la demonstration » (P2-07).
  _lancer(
    Env.demoCompilee
        ? RacineDemonstrable(surchargesReelles: _surchargesAppReelle())
        : RacineReelle(surcharges: _surchargesAppReelle()),
  );
  // Lot LIVRES-1 : les polices du Coran se chargent a la demande et se
  // prechargent avant une seance prevue, jamais avant le premier ecran
  // (`lib/core/livres/`). La police arabe d'interface, seulement quand
  // l'arabe est applique (`polices_differees.dart`).
  WidgetsBinding.instance.addPostFrameCallback(
    (Duration _) => signalerPremierEcran(),
  );
}

/// Initialise Supabase sans jamais retenir l'ouverture plus de
/// [AppDelais.demarrageMax].
///
/// Au retour d'un lien de connexion, `initialize` attend l'echange du code
/// avec le serveur : sur un reseau lent, l'application restait sur l'ecran
/// d'ouverture sans fin. Le client, lui, est pret des le debut de l'appel ;
/// passe le delai, l'application s'ouvre et la session arrive ensuite par
/// `onAuthStateChange`, ou la connexion se refait.
Future<void> _initialiserSupabase() async {
  try {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
      // L1-SESSION (P0-A) : seul un vrai retour PKCE est echange ; le code
      // d'une invitation, dans le fragment, ne l'est plus.
      authOptions: const FlutterAuthClientOptions(
        detectSessionInUriPredicate: estRetourAuthentification,
      ),
      // LG-9 (22/12/2026) : sans delai, un envoi sur un reseau faible gardait
      // son bouton en attente sans fin.
      postgrestOptions: const PostgrestClientOptions(
        requestTimeout: AppDelais.envoiMax,
      ),
      // Une session finie cote serveur ramene a « Se connecter » (prod du
      // 01/11/2026 : 401 en boucle, ecran sans issue).
      httpClient: ClientHttpGarde(
        http.Client(),
        surJetonRefuse: terminerSessionRefusee,
      ),
    ).timeout(AppDelais.demarrageMax);
  } on TimeoutException {
    journalDev('Supabase.initialize depasse le delai du demarrage.');
  }
}

/// Demarre l'application en session d'observation.
///
/// L'echange du jeton se fait AVANT `Supabase.initialize`, pour deux raisons.
/// La premiere : le client s'initialise avec le passe-vole `accessToken`, donc
/// il faut deja savoir que l'observation est possible. La seconde, plus
/// importante : un jeton refuse doit le rester **avant** que le moindre ecran
/// metier existe. Ouvrir l'application puis echouer a la premiere requete
/// afficherait une coquille vide au lieu d'un refus.
///
/// Quand la remise echoue, on demarre l'application **normalement**, sur
/// `AGT-00`, qui dit ce qui s'est passe. Pas d'ecran d'erreur separe : un agent
/// qui a un jeton valide sous la main doit pouvoir s'en servir tout de suite.
Future<void> _demarrerObservation(String jeton) async {
  final PorteurSessionAgent porteur = PorteurSessionAgent(
    jeton: jeton,
    url: Env.supabaseUrl,
    cleAnon: Env.supabaseAnonKey,
  );

  EchecAgent? echec;
  try {
    await porteur.ouvrir();
  } on ErreurAgent catch (e) {
    echec = e.cause;
  } on Object {
    echec = EchecAgent.serviceIndisponible;
  }

  if (echec != null) {
    await _initialiserSupabase();
    _lancer(
      ProviderScope(
        overrides: <Override>[
          echecAgentProvider.overrideWithValue(echec),
          ..._surchargesAppReelle(),
        ],
        child: TranslationProvider(child: const RewayahApp()),
      ),
    );
    return;
  }

  // `accessToken` remplace l'authentification gotrue : `client.auth` devient
  // inutilisable, et c'est exactement ce qu'on veut. Une session d'observation
  // ne se connecte pas, ne se deconnecte pas, et ne porte aucun jeton de
  // rafraichissement -- le porteur repasse par la base a chaque renouvellement.
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
    accessToken: porteur.jetonFrais,
  );

  _lancer(
    ProviderScope(
      overrides: <Override>[
        sourceSessionProvider.overrideWithValue(
          SourceSessionAgent(porteur, Supabase.instance.client),
        ),
        ..._surchargesAppReelle(),
      ],
      child: TranslationProvider(child: const RewayahApp()),
    ),
  );
}

/// `runApp`, apres avoir prevenu l'ouverture HTML que le demarrage est fini :
/// une erreur du code ne compte qu'a partir de la (`web/index.html`,
/// [signalerLancement]).
void _lancer(Widget app) {
  signalerLancement();
  runApp(app);
}
