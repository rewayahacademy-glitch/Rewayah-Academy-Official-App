import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/_dev/galerie/compte_galerie.dart';
import '../../features/_dev/galerie/galerie_page.dart';
import '../../features/absences_periode/absences_periode_page.dart';
import '../../features/accueil_adulte/accueil_adulte_page.dart'
    show capaciteAccueilAdulteProvider;
import '../../features/accueil_adulte/routes_accueil_adulte.dart';
import '../../features/accueil_eleve/accueil_eleve_selon_presentation.dart';
import '../../features/accueil_eleve/mon_espace_accessibilite.dart';
import '../../features/accueil_famille/accueil_famille_relie.dart';
import '../../features/accueil_famille/ancre_horloge_serveur.dart'
    show HorlogeServeurPartagee;
import '../../features/accueil_inscrits/accueil_inscrits_page.dart';
import '../../features/admin_acces_agents/acces_agents_page.dart'
    deferred as d_acces_agents_page;
import '../../features/admin_avis/avis_page.dart' deferred as d_avis_page;
import '../../features/admin_candidature/candidature_page.dart'
    deferred as d_candidature_page;
import '../../features/admin_candidature/creneaux_entretien_page.dart'
    deferred as d_creneaux_entretien_page;
import '../../features/admin_candidatures/candidatures_page.dart'
    deferred as d_candidatures_page;
import '../../features/admin_candidatures/travail_praxis_page.dart'
    deferred as d_travail_praxis_page;
import '../../features/admin_chiffres/chiffres_academie_page.dart'
    deferred as d_chiffres_page;
import '../../features/admin_classes/classes_page.dart'
    deferred as d_classes_page;
import '../../features/admin_classes/projection_classes.dart'
    deferred as d_classes_projection;
import '../../features/admin_comptes/comptes_page.dart'
    deferred as d_comptes_page;
import '../../features/admin_configuration_politique_kyc/politique_revue_kyc_page.dart'
    deferred as d_politique_revue_kyc_page;
import '../../features/admin_configuration_protection_enfants/protection_enfants_page.dart'
    deferred as d_protection_enfants_page;
import '../../features/admin_courriels/courriels_page.dart'
    deferred as d_courriels_page;
import '../../features/admin_demandes_creneaux/demandes_creneaux_page.dart'
    deferred as d_demandes_creneaux_page;
import '../../features/admin_demandes_creneaux/routes_demandes_creneaux.dart';
import '../../features/admin_dossiers/dossiers_page.dart'
    deferred as d_dossiers_page;
import '../../features/admin_eleves/eleves_page.dart' deferred as d_eleves_page;
import '../../features/admin_enseignants/enseignants_page.dart'
    deferred as d_enseignants_page;
import '../../features/admin_equipe_direction/collaborateur_page.dart'
    deferred as d_collaborateur_page;
import '../../features/admin_equipe_direction/contacts_masques_page.dart'
    deferred as d_contacts_masques_page;
import '../../features/admin_equipe_direction/equipe_direction_page.dart'
    deferred as d_equipe_direction_page;
import '../../features/admin_familles/famille_page.dart'
    deferred as d_famille_page;
import '../../features/admin_familles/familles_page.dart'
    deferred as d_familles_page;
import '../../features/admin_finance/finance_page.dart'
    deferred as d_finance_page;
import '../../features/admin_groupes/groupes_page.dart'
    deferred as d_groupes_page;
import '../../features/admin_guide/commentaires_guide_page.dart';
import '../../features/admin_import_formulaires/routes_candidats_flux.dart';
import '../../features/admin_import_inscriptions/import_inscriptions_page.dart'
    deferred as d_import_inscriptions_page;
import '../../features/admin_inscriptions/dossier_inscription_page.dart'
    deferred as d_dossier_inscription_page;
import '../../features/admin_inscriptions/inscriptions_page.dart'
    deferred as d_inscriptions_page;
import '../../features/admin_invitations/invitations_page.dart'
    deferred as d_invitations_page;
import '../../features/admin_journal/incidents_page.dart'
    deferred as d_incidents_page;
import '../../features/admin_journal/journal_page.dart'
    deferred as d_journal_page;
import '../../features/admin_liens/liens_page.dart' deferred as d_liens_page;
import '../../features/admin_observations/observations_admin_page.dart'
    deferred as d_observations_admin_page;
import '../../features/admin_offres/admin_offres_page.dart'
    deferred as d_admin_offres_page;
import '../../features/admin_offres/nouvelle_offre_page.dart'
    deferred as d_nouvelle_offre_page;
import '../../features/admin_pedagogie_bibliotheque/attribution/attribution_page.dart'
    deferred as d_attribution_page;
import '../../features/admin_pedagogie_bibliotheque/catalogue/catalogue_page.dart'
    deferred as d_catalogue_page;
import '../../features/admin_pedagogie_bibliotheque/fiche/fiche_page.dart'
    deferred as d_fiche_page;
import '../../features/admin_pedagogie_bibliotheque/import/import_page.dart'
    deferred as d_import_page;
import '../../features/admin_pedagogie_bibliotheque/publication/publication_page.dart'
    deferred as d_publication_page;
import '../../features/admin_pedagogie_calendrier/calendrier_page.dart'
    deferred as d_calendrier_page;
import '../../features/admin_pedagogie_diagnostics/diagnostics_page.dart'
    deferred as d_diagnostics_page;
import '../../features/admin_pedagogie_evaluations/evaluations_page.dart'
    deferred as d_evaluations_page;
import '../../features/admin_pedagogie_programmes/programmes_page.dart'
    deferred as d_programmes_page;
import '../../features/admin_pedagogie_progression/progression_page.dart'
    deferred as d_progression_page;
import '../../features/admin_pedagogie_qualite/qualite_page.dart'
    deferred as d_qualite_page;
import '../../features/admin_personnes/fiche_eleve_direction_page.dart'
    deferred as d_fiche_eleve_direction_page;
import '../../features/admin_planning/planning_page.dart'
    deferred as d_planning_page;
import '../../features/admin_reglages/modeles_whatsapp_page.dart'
    deferred as d_modeles_whatsapp_page;
import '../../features/admin_reglages/reglages_page.dart'
    deferred as d_reglages_page;
import '../../features/admin_reglages/rubrique_reglages_page.dart'
    deferred as d_rubrique_reglages_page;
import '../../features/admin_reprises/reprises_page.dart'
    deferred as d_reprises_page;
import '../../features/admin_suppressions/suppressions_page.dart'
    deferred as d_suppressions_page;
import '../../features/admin_tableau/tableau_de_bord_page.dart'
    deferred as d_tableau_de_bord_page;
import '../../features/admin_tirage/tirage_page.dart' deferred as d_tirage_page;
import '../../features/agent_entree/agent_entree_page.dart';
import '../../features/alertes/alertes_page.dart';
import '../../features/alertes/bandeau_alerte_urgente.dart';
import '../../features/appareils/ajouter_enfant_page.dart'
    deferred as d_ajouter_enfant_page;
import '../../features/appareils/appairage_page.dart'
    deferred as d_appairage_page;
import '../../features/appareils/appareils_eleve_page.dart';
import '../../features/appareils/appareils_page.dart';
import '../../features/apprendre/routes_apprendre.dart';
import '../../features/attente_classe/entree_demandes_attente.dart';
import '../../features/attente_classe/me_presenter_page.dart';
import '../../features/attente_classe/presentation_familles_page.dart';
import '../../features/attente_classe/suivi_attente_page.dart';
import '../../features/avis_public/avis_public_page.dart'
    deferred as d_avis_public_page;
import '../../features/bienvenue_enseignant/bienvenue_page.dart';
import '../../features/candidature/cadre_religieux_page.dart';
import '../../features/candidature/candidature_page.dart'
    deferred as d_ma_candidature_page;
import '../../features/candidature/entretien_candidat_page.dart';
import '../../features/candidature/lettre/lettre_candidats_page.dart'
    deferred as d_lettre_candidats_page
    show LettreCandidatsPage;
import '../../features/carte_membre/carte_membre_page.dart'
    deferred as d_carte_membre_page;
import '../../features/classe_tuteur/classe_tuteur_page.dart';
import '../../features/classe_tuteur/progression_classe_page.dart';
import '../../features/classe_tuteur/ressources_classe_page.dart';
import '../../features/classe_tuteur/travail_classe_page.dart'
    deferred as d_travail_classe_page;
import '../../features/com_annonces/administration_communications_page.dart'
    deferred as d_administration_communications_page;
import '../../features/com_annonces/publier_annonce_classe_page.dart'
    deferred as d_publier_annonce_classe_page;
import '../../features/com_communaute/communaute_page.dart'
    deferred as d_communaute_page;
import '../../features/com_messages/messages_admin.dart'
    deferred as d_messages_admin;
import '../../features/com_messages/messages_page.dart'
    deferred as d_messages_page;
import '../../features/com_messages/non_lus_messages.dart';
import '../../features/comptable/aujourdhui/aujourdhui_page.dart'
    deferred as d_aujourdhui_page;
import '../../features/comptable/beneficiaires/beneficiaires_page.dart'
    deferred as d_beneficiaires_page;
import '../../features/comptable/beneficiaires/fil_profil_paiement_page.dart'
    deferred as d_fil_profil_paiement_page;
import '../../features/comptable/beneficiaires/profil_paiement_page.dart'
    deferred as d_profil_paiement_page;
import '../../features/comptable/contractuels/contractuels_page.dart'
    deferred as d_contractuels_page;
import '../../features/comptable/contractuels/nouvelle_obligation_page.dart'
    deferred as d_nouvelle_obligation_page;
import '../../features/comptable/contractuels/obligation_contractuel_page.dart'
    deferred as d_obligation_contractuel_page;
import '../../features/comptable/encaissements/detail_encaissement_page.dart'
    deferred as d_detail_encaissement_page;
import '../../features/comptable/encaissements/encaissements_page.dart'
    deferred as d_encaissements_page;
import '../../features/comptable/encaissements/rapprochement_page.dart'
    deferred as d_rapprochement_page;
import '../../features/comptable/graphiques/rapports_page.dart'
    deferred as d_rapports_page;
import '../../features/comptable/paiements/detail_paiement_page.dart'
    deferred as d_detail_paiement_page;
import '../../features/comptable/paiements/paiements_page.dart'
    deferred as d_paiements_page;
import '../../features/comptable/paiements_familles/paiements_familles_page.dart'
    deferred as d_paiements_familles_page;
import '../../features/comptable/tresorerie/tresorerie_page.dart'
    deferred as d_tresorerie_page;
import '../../features/compte/acces_page.dart';
import '../../features/compte/aide_page.dart';
import '../../features/compte/compte_page.dart';
import '../../features/compte/compte_tuteur_page.dart';
import '../../features/compte/double_verification_page.dart';
import '../../features/compte/espaces_compte.dart';
import '../../features/compte/informations_page.dart';
import '../../features/compte/mes_donnees_page.dart';
import '../../features/compte/paiements_page.dart';
import '../../features/compte/securite_page.dart';
import '../../features/connexion/accueil_invite.dart';
import '../../features/connexion/connexion_page.dart';
import '../../features/connexion/invitation_foyer_ouverte.dart';
import '../../features/connexion/ordre_entree.dart';
import '../../features/connexion/recuperation_page.dart';
import '../../features/consentements/consentement_observation_page.dart';
import '../../features/contrats/contrat_page.dart' deferred as d_contrat_page;
import '../../features/contrats/contrats_direction_page.dart'
    deferred as d_contrats_direction_page;
import '../../features/controleur/compte_rendu_controle.dart'
    show choixObservationDepuis;
import '../../features/controleur/compte_rendu_controle_page.dart';
import '../../features/controleur/controle_page.dart';
import '../../features/controleur/echanges_controleur_page.dart'
    deferred as d_echanges_controleur_page;
import '../../features/controleur/garde_controle.dart';
import '../../features/controleur/historique_controleur_page.dart'
    deferred as d_historique_controleur_page;
import '../../features/controleur/observation_controle_page.dart';
import '../../features/creneaux/creneaux_page.dart' deferred as d_creneaux_page;
import '../../features/demo/communications/demo_communications_page.dart';
import '../../features/demo/demo_accessibilite_page.dart';
import '../../features/demo/demo_adulte_page.dart';
import '../../features/demo/demo_classe_page.dart';
import '../../features/demo/demo_comptable_page.dart';
import '../../features/demo/demo_controleur_page.dart';
import '../../features/demo/demo_enseignant_page.dart';
import '../../features/demo/demo_finance_page.dart';
import '../../features/demo/demo_salle_page.dart';
import '../../features/dossier/accords_page.dart';
import '../../features/dossier/attente_page.dart';
import '../../features/dossier/depot_piece_page.dart';
import '../../features/dossier/signature_page.dart';
import '../../features/eleve_connexion/eleve_connexion_page.dart';
import '../../features/eleve_connexion/saisie_code_page.dart';
import '../../features/eleve_connexion/scanner_page.dart';
import '../../features/enseignant_classes/mes_classes_page.dart';
import '../../features/fiche_groupe/fiche_groupe_page.dart'
    deferred as d_fiche_groupe_page;
import '../../features/fiche_partage/fiche_partage_page.dart'
    deferred as d_fiche_partage_page;
import '../../features/foyer/creer_mon_profil_page.dart';
import '../../features/foyer/fiche/acces_page.dart';
import '../../features/foyer/fiche/camera_page.dart';
import '../../features/foyer/fiche/couleur_page.dart';
import '../../features/foyer/fiche/finances_page.dart';
import '../../features/foyer/fiche/informations_page.dart';
import '../../features/foyer/fiche/inscription_page.dart';
import '../../features/foyer/fiche/interface_page.dart';
import '../../features/foyer/fiche/mouvements_page.dart';
import '../../features/foyer/fiche_eleve_page.dart';
import '../../features/foyer/foyer_page.dart';
import '../../features/foyer/nos_prix_page.dart';
import '../../features/foyer/recharge_selon_espace.dart';
import '../../features/foyer/routes_n2_foyer_adulte.dart';
import '../../features/inscription/associe_page.dart';
import '../../features/inscription/etapes/genre_etape.dart';
import '../../features/inscription/etapes/identite_etape.dart';
import '../../features/inscription/etapes/recapitulatif_etape.dart';
import '../../features/inscription/etapes/telephone_etape.dart';
import '../../features/inscription/etapes/usage_etape.dart';
import '../../features/inscription/inscription_page.dart';
import '../../features/inscription/invitation_en_cours.dart'
    show retenirInvitationDepuisAdresse;
import '../../features/inscription/questionnaire/questionnaire_inscription.dart'
    show questionnaireInscriptionProvider;
import '../../features/inscription/questionnaire/questionnaire_page.dart';
import '../../features/installer/installer_page.dart';
import '../../features/journal_sorties/accord_sorties_page.dart';
import '../../features/journee/journee_page.dart';
import '../../features/juridique/juridique_pages.dart';
import '../../features/juridique/textes_juridiques.dart';
import '../../features/mfa_controleur/mfa_controleur_page.dart';
import '../../features/nos_enseignants/routes_nos_enseignants.dart';
import '../../features/notifications/halo_salle.dart';
import '../../features/notifications/non_lues.dart';
import '../../features/notifications/notifications_page.dart';
import '../../features/paiements_recus/recevoir_paiements_page.dart'
    deferred as d_recevoir_paiements_page;
import '../../features/parcours_offres/parcours_offres_page.dart'
    deferred as d_parcours_offres_page;
import '../../features/partage_offre/partage_offre_page.dart'
    deferred as d_partage_offre_page;
import '../../features/pause_famille/pause_page.dart';
import '../../features/point_seance/point_seance_page.dart'
    deferred as d_point_seance_page;
import '../../features/presentation_tuteur/demandes_presentation_page.dart';
import '../../features/priere_serveur/lieux_priere_page.dart'
    deferred as d_lieux_priere_page;
import '../../features/priere_serveur/priere_enseignant_page.dart'
    deferred as d_priere_enseignant_page;
import '../../features/profil_enseignant/profil_enseignant_page.dart'
    deferred as d_profil_enseignant_page;
import '../../features/recherche/entree_recherche.dart';
import '../../features/recherche/page_recherche.dart'
    deferred as d_page_recherche;
import '../../features/recrutement/invitation_candidat_page.dart';
import '../../features/remplacements/remplacements_page.dart'
    deferred as d_remplacements_page;
import '../../features/revenus_enseignant/revenus_enseignant_page.dart'
    deferred as d_revenus_enseignant_page;
import '../../features/revue_groupe/revue_groupe_page.dart'
    deferred as d_revue_groupe_page;
import '../../features/salle/salle_page.dart' deferred as d_salle_page;
import '../../features/salle_seance/portee_outils_salle.dart';
import '../../features/semaine/semaine_page.dart' deferred as d_semaine_page;
import '../../features/studio/a_faire_page.dart' deferred as d_studio_a_faire;
import '../../features/studio/ressources_page.dart'
    deferred as d_studio_ressources;
import '../../features/studio/suivi_studio_page.dart'
    deferred as d_studio_suivi;
import '../../features/studio/tache_page.dart' deferred as d_studio_tache;
import '../../features/suivi_demandes/changement_classe_page.dart';
import '../../features/suivi_eleve/suivi_eleve_page.dart';
import '../../features/suivi_foyer/detail_observations_page.dart';
import '../../features/suivi_foyer/detail_seance_page.dart';
import '../../features/suivi_foyer/observations_page.dart';
import '../../features/suivi_foyer/suivi_foyer_page.dart';
import '../../features/talents/talents_page.dart' deferred as d_talents_page;
import '../../features/tc_catalogue/routes_tc_b.dart';
import '../../features/tc_mes_groupes/routes_tc_a.dart';
import '../../features/tc_mushaf/mushaf_page.dart' deferred as d_mushaf_page;
import '../../features/tc_mushaf/routes_tc_c.dart';
import '../../features/tc_observation_ui/routes_tc_g.dart';
import '../../features/ville/ville_page.dart';
import '../accessibilite/mode_accessibilite.dart';
import '../admin/admin_domaine.dart';
import '../admin/port_classes_admin.dart' as classes_admin show ClasseListee;
import '../admin/reglages/reglage.dart';
import '../admin/sous_liens_coquille.dart';
import '../admission/port_admissions_direction.dart'
    show DemandeAdmissionAOuvrir, PopulationAdmission;
import '../alertes/port_alertes.dart';
import '../appairage/adresse_appareil.dart';
import '../auth/retour_application.dart';
import '../candidature/modeles_candidatures_direction.dart'
    show LigneCandidature;
import '../capacites/port_delegation_finance.dart'
    show reserveDelegationOuverteProvider;
import '../capacites/port_finance_direction.dart'
    show vueGlobaleFinanceOuverteProvider;
import '../communications/moderation.dart' show moderationOuverteProvider;
import '../config/env.dart';
import '../domain/enums.dart';
import '../dossier/resignature_contrat.dart';
import '../foyer/selection_eleve.dart' show selectionEleveProvider;
import '../fraicheur/avis_ephemere.dart';
import '../fraicheur/relecture_page.dart';
import '../gestion_eleves/capacites_direction.dart';
import '../gestion_eleves/capacites_effectives.dart';
import '../gestion_eleves/garde_capacite.dart';
import '../gestion_eleves/port_arrivees.dart' show VueArrivees;
import '../gestion_eleves/port_compteurs.dart';
import '../gestion_eleves/port_demandes_creneaux.dart'
    show nombreDemandesCreneauxATraiterProvider;
import '../gestion_eleves/porte_bureau.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../import_inscriptions/accueil_inscrits.dart';
import '../lieu/lieu.dart';
import '../magasin/portes_magasin.dart';
import '../magasin/version_magasin.dart';
import '../mouvement/feuilletage.dart' show PageAuDoigt;
import '../mouvement/transitions.dart';
import '../navigation/retour_ferme_feuille.dart'
    show ChangementDEspace, RetourFermeFeuille, revenirA, vousEtesDans;
import '../recherche/controleur_recherche.dart';
import '../recherche/modeles_recherche.dart';
import '../session/atterrissage_adulte.dart';
import '../session/deconnexion.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../tc_groupe/group_home_vm.dart' show RoleEspaceGroupe;
import '../theme/app_gabarit.dart';
import '../theme/app_palette.dart' show TeinteEspace;
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import '../theme/theme_espace.dart';
import '../widgets/admin_shell.dart';
import '../widgets/bandeau_attention.dart';
import '../widgets/bascule_theme.dart';
import '../widgets/entete_page.dart';
import '../widgets/etat_systeme.dart';
import '../widgets/halo_compte.dart';
import '../widgets/nav_shell.dart';
import '../widgets/page_shell.dart';
import '../widgets/selection_si_visible.dart';
import '../widgets/status_pill.dart' show TonEtat;
import 'billet_salle.dart';
import 'etat_routeur_sur.dart' show adresseRouteurSur;
import 'etats_routeur.dart';
import 'fil_ariane.dart';
import 'go_route_sure.dart';
import 'page_differee.dart';
import 'page_etat.dart';
import 'redirection.dart';
import 'retour_bureau.dart';
import 'routes.dart';
import 'routes_gestion_eleves.dart';

/// Tous les morceaux differes de l'application.
List<MorceauDiffere> get morceauxDifferesApplication => <MorceauDiffere>[
  ...morceauxDifferesRouteur,
  ...morceauxDifferesTcB,
  ...morceauxDifferesTcC,
  ...morceauxDifferesTcG,
  ...morceauxDifferesCandidatsFlux,
  ...morceauxDifferesApprendre,
  ...morceauxDifferesAccueilAdulte,
  ...morceauxDifferesDemandesCreneaux,
];

/// Ce que chaque role peut ouvrir, hors direction : le reste ne se telecharge
/// pas chez lui. Un ecran oublie ici s'ouvre quand meme, charge a sa premiere
/// visite.
const Map<AppRole, Set<String>> _morceauxDuRole = <AppRole, Set<String>>{
  AppRole.guardian: <String>{
    'd_salle_page',
    'd_messages_page',
    'd_carte_membre_page',
    'd_contrat_page',
    'd_parcours_offres_page',
    'd_ajouter_enfant_page',
    'd_appairage_page',
    'd_travail_classe_page',
    'd_semaine_page',
    'routes_tc_c.d_mushaf_page',
  },
  AppRole.student: <String>{
    'd_salle_page',
    'd_espace_apprendre_page',
    'd_mushaf_page',
    'd_messages_page',
    'd_carte_membre_page',
    'd_contrat_page',
    'routes_accueil_adulte.d_parcours_offres_page',
    'routes_accueil_adulte.d_historique_seances_adulte_page',
    'routes_accueil_adulte.d_travail_classe_page',
    'routes_accueil_adulte.d_semaine_page',
    'routes_tc_c.d_mushaf_page',
  },
  AppRole.teacher: <String>{
    'd_salle_page',
    'd_point_seance_page',
    'd_fiche_groupe_page',
    'd_messages_page',
    'd_remplacements_page',
    'd_revenus_enseignant_page',
    'd_profil_enseignant_page',
    'd_priere_enseignant_page',
    'd_revue_groupe_page',
    'd_publier_annonce_classe_page',
    'd_communaute_page',
    'd_creneaux_page',
    'd_semaine_page',
    'd_recevoir_paiements_page',
    'd_carte_membre_page',
    'd_contrat_page',
    'd_ma_candidature_page',
    'd_lettre_candidats_page',
    'd_talents_page',
    'd_partage_offre_page',
    'routes_tc_c.d_mushaf_page',
  },
  AppRole.controller: <String>{
    'd_salle_page',
    'd_echanges_controleur_page',
    'd_historique_controleur_page',
    'd_recevoir_paiements_page',
    'd_carte_membre_page',
    'routes_tc_g.d_entree_observation_page',
  },
  AppRole.accountant: <String>{
    'd_aujourdhui_page',
    'd_paiements_page',
    'd_detail_paiement_page',
    'd_encaissements_page',
    'd_detail_encaissement_page',
    'd_rapprochement_page',
    'd_paiements_familles_page',
    'd_beneficiaires_page',
    'd_profil_paiement_page',
    'd_fil_profil_paiement_page',
    'd_contractuels_page',
    'd_obligation_contractuel_page',
    'd_nouvelle_obligation_page',
    'd_tresorerie_page',
    'd_rapports_page',
    'd_page_recherche',
    'd_recevoir_paiements_page',
    'd_carte_membre_page',
  },
  AppRole.associe: <String>{
    'd_candidatures_page',
    'd_candidature_page',
    'd_creneaux_entretien_page',
    'd_carte_membre_page',
  },
};

/// Les morceaux charges en silence apres l'ouverture : ceux que le role
/// [role] peut ouvrir. La direction les ouvre tous ; sans session, aucun.
List<MorceauDiffere> morceauxAPrecharger(AppRole? role) {
  if (role == null) return const <MorceauDiffere>[];
  final Set<String>? cles = _morceauxDuRole[role];
  if (cles == null) return morceauxDifferesApplication;
  final Map<String, MorceauDiffere> tous = <String, MorceauDiffere>{
    for (final MorceauDiffere m in morceauxDifferesApplication) m.$1: m,
  };
  // Dans l'ordre de l'usage : la salle d'abord.
  return <MorceauDiffere>[for (final String c in cles) ?tous[c]];
}

/// Les cles nommees par role, pour verifier qu'aucune n'est perimee.
@visibleForTesting
Iterable<String> get clesDesMorceauxParRole =>
    _morceauxDuRole.values.expand((Set<String> c) => c);

/// Les ecrans charges a la demande par ce routeur, pour les precharger d'un
/// coup (`test/flutter_test_config.dart`).
final List<MorceauDiffere> morceauxDifferesRouteur = <MorceauDiffere>[
  ('d_acces_agents_page', d_acces_agents_page.loadLibrary),
  ('d_admin_offres_page', d_admin_offres_page.loadLibrary),
  ('d_nouvelle_offre_page', d_nouvelle_offre_page.loadLibrary),
  ('d_inscriptions_page', d_inscriptions_page.loadLibrary),
  ('d_dossier_inscription_page', d_dossier_inscription_page.loadLibrary),
  (
    'd_administration_communications_page',
    d_administration_communications_page.loadLibrary,
  ),
  ('d_attribution_page', d_attribution_page.loadLibrary),
  ('d_aujourdhui_page', d_aujourdhui_page.loadLibrary),
  ('d_avis_page', d_avis_page.loadLibrary),
  ('d_liens_page', d_liens_page.loadLibrary),
  ('d_carte_membre_page', d_carte_membre_page.loadLibrary),
  ('d_contrat_page', d_contrat_page.loadLibrary),
  ('d_contrats_direction_page', d_contrats_direction_page.loadLibrary),
  ('d_beneficiaires_page', d_beneficiaires_page.loadLibrary),
  ('d_candidature_page', d_candidature_page.loadLibrary),
  ('d_creneaux_entretien_page', d_creneaux_entretien_page.loadLibrary),
  ('d_calendrier_page', d_calendrier_page.loadLibrary),
  ('d_candidatures_page', d_candidatures_page.loadLibrary),
  ('d_travail_praxis_page', d_travail_praxis_page.loadLibrary),
  ('d_enseignants_page', d_enseignants_page.loadLibrary),
  ('d_fiche_eleve_direction_page', d_fiche_eleve_direction_page.loadLibrary),
  ('d_fiche_partage_page', d_fiche_partage_page.loadLibrary),
  ('d_eleves_page', d_eleves_page.loadLibrary),
  ('d_familles_page', d_familles_page.loadLibrary),
  ('d_famille_page', d_famille_page.loadLibrary),
  ('d_catalogue_page', d_catalogue_page.loadLibrary),
  ('d_chiffres_page', d_chiffres_page.loadLibrary),
  ('d_communaute_page', d_communaute_page.loadLibrary),
  ('d_comptes_page', d_comptes_page.loadLibrary),
  ('d_contractuels_page', d_contractuels_page.loadLibrary),
  ('d_courriels_page', d_courriels_page.loadLibrary),
  ('d_demandes_creneaux_page', d_demandes_creneaux_page.loadLibrary),
  ('d_detail_encaissement_page', d_detail_encaissement_page.loadLibrary),
  ('d_detail_paiement_page', d_detail_paiement_page.loadLibrary),
  ('d_diagnostics_page', d_diagnostics_page.loadLibrary),
  ('d_dossiers_page', d_dossiers_page.loadLibrary),
  ('d_encaissements_page', d_encaissements_page.loadLibrary),
  ('d_equipe_direction_page', d_equipe_direction_page.loadLibrary),
  ('d_collaborateur_page', d_collaborateur_page.loadLibrary),
  ('d_contacts_masques_page', d_contacts_masques_page.loadLibrary),
  ('d_evaluations_page', d_evaluations_page.loadLibrary),
  ('d_fiche_page', d_fiche_page.loadLibrary),
  ('d_fil_profil_paiement_page', d_fil_profil_paiement_page.loadLibrary),
  ('d_finance_page', d_finance_page.loadLibrary),
  ('d_groupes_page', d_groupes_page.loadLibrary),
  ('d_import_inscriptions_page', d_import_inscriptions_page.loadLibrary),
  ('d_import_page', d_import_page.loadLibrary),
  ('d_incidents_page', d_incidents_page.loadLibrary),
  ('d_invitations_page', d_invitations_page.loadLibrary),
  ('d_journal_page', d_journal_page.loadLibrary),
  ('d_messages_admin', d_messages_admin.loadLibrary),
  ('d_messages_page', d_messages_page.loadLibrary),
  ('d_travail_classe_page', d_travail_classe_page.loadLibrary),
  ('d_mushaf_page', d_mushaf_page.loadLibrary),
  ('d_nouvelle_obligation_page', d_nouvelle_obligation_page.loadLibrary),
  ('d_obligation_contractuel_page', d_obligation_contractuel_page.loadLibrary),
  ('d_observations_admin_page', d_observations_admin_page.loadLibrary),
  ('d_page_recherche', d_page_recherche.loadLibrary),
  ('d_paiements_familles_page', d_paiements_familles_page.loadLibrary),
  ('d_paiements_page', d_paiements_page.loadLibrary),
  ('d_classes_page', d_classes_page.loadLibrary),
  ('d_classes_projection', d_classes_projection.loadLibrary),
  ('d_planning_page', d_planning_page.loadLibrary),
  ('d_modeles_whatsapp_page', d_modeles_whatsapp_page.loadLibrary),
  ('d_reglages_page', d_reglages_page.loadLibrary),
  ('d_rubrique_reglages_page', d_rubrique_reglages_page.loadLibrary),
  ('d_politique_revue_kyc_page', d_politique_revue_kyc_page.loadLibrary),
  ('d_profil_paiement_page', d_profil_paiement_page.loadLibrary),
  ('d_programmes_page', d_programmes_page.loadLibrary),
  ('d_progression_page', d_progression_page.loadLibrary),
  ('d_protection_enfants_page', d_protection_enfants_page.loadLibrary),
  ('d_publication_page', d_publication_page.loadLibrary),
  ('d_publier_annonce_classe_page', d_publier_annonce_classe_page.loadLibrary),
  ('d_qualite_page', d_qualite_page.loadLibrary),
  ('d_rapports_page', d_rapports_page.loadLibrary),
  ('d_rapprochement_page', d_rapprochement_page.loadLibrary),
  ('d_lieux_priere_page', d_lieux_priere_page.loadLibrary),
  ('d_priere_enseignant_page', d_priere_enseignant_page.loadLibrary),
  ('d_reprises_page', d_reprises_page.loadLibrary),
  ('d_salle_page', d_salle_page.loadLibrary),
  ('d_suppressions_page', d_suppressions_page.loadLibrary),
  ('d_tableau_de_bord_page', d_tableau_de_bord_page.loadLibrary),
  ('d_tirage_page', d_tirage_page.loadLibrary),
  ('d_tresorerie_page', d_tresorerie_page.loadLibrary),
  ('d_point_seance_page', d_point_seance_page.loadLibrary),
  ('d_fiche_groupe_page', d_fiche_groupe_page.loadLibrary),
  ('d_studio_a_faire', d_studio_a_faire.loadLibrary),
  ('d_studio_tache', d_studio_tache.loadLibrary),
  ('d_studio_ressources', d_studio_ressources.loadLibrary),
  ('d_studio_suivi', d_studio_suivi.loadLibrary),
  ('d_revue_groupe_page', d_revue_groupe_page.loadLibrary),
  ('d_partage_offre_page', d_partage_offre_page.loadLibrary),
  ('d_lettre_candidats_page', d_lettre_candidats_page.loadLibrary),
  ('d_talents_page', d_talents_page.loadLibrary),
  ('d_ma_candidature_page', d_ma_candidature_page.loadLibrary),
  ('d_echanges_controleur_page', d_echanges_controleur_page.loadLibrary),
  ('d_historique_controleur_page', d_historique_controleur_page.loadLibrary),
  ('d_parcours_offres_page', d_parcours_offres_page.loadLibrary),
  ('d_profil_enseignant_page', d_profil_enseignant_page.loadLibrary),
  ('d_revenus_enseignant_page', d_revenus_enseignant_page.loadLibrary),
  ('d_appairage_page', d_appairage_page.loadLibrary),
  ('d_ajouter_enfant_page', d_ajouter_enfant_page.loadLibrary),
  ('d_recevoir_paiements_page', d_recevoir_paiements_page.loadLibrary),
  ('d_creneaux_page', d_creneaux_page.loadLibrary),
  ('d_semaine_page', d_semaine_page.loadLibrary),
  ('d_avis_public_page', d_avis_public_page.loadLibrary),
  ('d_remplacements_page', d_remplacements_page.loadLibrary),
];

/// Le routeur de l'application.
///
/// **Un seul routeur, pour toutes les plateformes**, puisque le Web est ouvert
/// a tous les roles. Aucune branche de navigation par plateforme, aucune
/// arborescence dupliquee entre le mode enfant et le mode standard.
///
/// `tool/verifier_jetons.dart` echoue si un second fichier du depot construit
/// un `GoRouter`.
final Provider<GoRouter> routeurProvider = Provider<GoRouter>((Ref ref) {
  final _RafraichisseurRoutage rafraichisseur = _RafraichisseurRoutage();

  ref.listen<SessionState>(sessionProvider, (SessionState? _, SessionState s) {
    retenirCompteSiSession(ref, s);
    rafraichisseur.declencher();
  });
  ref.onDispose(rafraichisseur.dispose);

  ref.listen<bool>(capaciteAccueilAdulteProvider, (bool? _, bool _) {
    rafraichisseur.declencher();
  });

  // Differe : la lecture peut etre lancee pendant une construction (une page
  // qui lit les capacites), et le routeur ne se notifie pas pendant qu'on
  // construit.
  ref.listen<CapacitesDirection?>(capacitesBureauProvider, (
    CapacitesDirection? _,
    CapacitesDirection? _,
  ) {
    unawaited(Future<void>.microtask(rafraichisseur.declencher));
  });
  ref.listen<bool>(capacitesBureauEnLectureProvider, (bool? _, bool _) {
    unawaited(Future<void>.microtask(rafraichisseur.declencher));
  });

  ref.listen<bool>(atterrissageAdulteProvider, (bool? _, bool _) {
    rafraichisseur.declencher();
  });

  // L'accueil des inscrits se decide apres la reclamation ; le routeur se
  // reveille quand il change.
  ref.listen<bool>(accueilInscritsEnAttenteProvider, (bool? _, bool _) {
    rafraichisseur.declencher();
  });

  // Q-2 = a : la nouvelle signature du contrat enseignant se lit apres la
  // session (acceptations) ; le routeur se reveille quand elle change.
  ref.listen<bool>(resignatureContratEnseignantProvider, (bool? _, bool _) {
    rafraichisseur.declencher();
  });

  // L'etape de la ville se decide apres la session (lecture serveur) ; le
  // routeur se reveille quand elle change.
  ref.listen<bool>(villeAFournirProvider, (bool? _, bool _) {
    rafraichisseur.declencher();
  });

  // Lu une fois, a la construction du routeur : un role ne change pas sans
  // reconnexion, qui recree ce provider. `routesTcA` n'en a besoin que pour
  // distinguer l'affichage eleve/tuteur au sein de l'Espace Groupe -- la
  // redirection, elle, s'appuie sur le role frais lu a chaque decision.
  final RoleEspaceGroupe sessionRole = _roleEspaceGroupePour(
    ref.read(sessionProvider).role,
  );

  // Le code d'un lien d'invitation est retenu des l'ouverture de l'application,
  // avant toute redirection (une session deja ouverte, un retour a la connexion
  // simple) : la creation du compte le retrouve, la fonction
  // `invitation-compte` est appelee avec lui.
  retenirInvitationDepuisAdresse(Uri.base);

  // Le retour du navigateur lit ce que ce routeur montre : l'adresse, la surface
  // posee sur la page, et le dernier contexte ou il est passe
  // (`RetourFermeFeuille`).
  GoRouter? cree;
  void noter() {
    final GoRouter? r = cree;
    if (r != null) {
      RetourFermeFeuille.noterAdresse(
        r.routerDelegate.currentConfiguration.uri,
      );
    }
  }

  RetourFermeFeuille.routeur = () => cree;
  RetourFermeFeuille.enfantChoisi = () => ref.read(selectionEleveProvider);
  RetourFermeFeuille.personne = () => ref.read(sessionProvider).profileId;
  // H19-E (regle 2 du compte rendu H19E-ESPACES) : un changement d'espace
  // s'annonce ici, une fois pour tous les ecrans : l'avis du haut dit ou
  // l'on est et porte « Revenir a ... », qui ramene a la derniere page de
  // l'espace quitte. Apres le cadre : on ne change pas un etat pendant qu'on
  // construit.
  bool vivant = true;
  RetourFermeFeuille.annoncer = (ChangementDEspace c) {
    final String? message = vousEtesDans(c.ici);
    final String? revenir = revenirA(c.autre);
    if (message == null || revenir == null) return;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final GoRouter? r = cree;
      if (!vivant || r == null) return;
      ref
          .read(avisEphemereProvider.notifier)
          .reussite(
            message,
            libelleAnnuler: revenir,
            onAnnuler: () => r.go(c.vers.toString()),
          );
    });
    WidgetsBinding.instance.scheduleFrame();
  };
  ref.onDispose(() {
    vivant = false;
    cree?.routerDelegate.removeListener(noter);
    RetourFermeFeuille.oublier();
  });

  final GoRouter routeur = GoRouter(
    initialLocation: Routes.racine,
    refreshListenable: rafraichisseur,
    redirect: (BuildContext _, GoRouterState etat) {
      // Le retour d'une connexion ouverte dans le navigateur (Google, lien du
      // courriel) : jamais une page introuvable.
      final String? retour = cheminDuRetourApplication(etat.uri);
      if (retour != null) return retour;
      // Le telephone ouvre `https://app…/#/chemin` : le chemin est dans le
      // fragment, que le navigateur, lui, lit tout seul.
      final String? lien = cheminDuLienMagasin(etat.uri);
      if (lien != null) return lien;
      final SessionState session = ref.read(sessionProvider);
      final String? renvoi = deciderRedirection(
        session: session,
        cheminDemande: etat.matchedLocation,
        // Apres un rechargement, la reprise de l'onglet.
        billet: billetDe(etat.extra, chemin: etat.matchedLocation),
        maintenant: DateTime.now(),
        // Aucune route ne correspond : la page introuvable, pas un renvoi
        // silencieux (mandat Tuteur V1 section 8).
        routeConnue: etat.error == null,
        cheminComplet: etat.uri.toString(),
        retour: etat.uri.queryParameters['retour'],
        resignatureContrat: ref.read(resignatureContratEnseignantProvider),
        atterrissageAdulte: ref.read(atterrissageAdulteProvider),
        accueilInscrits: ref.read(accueilInscritsEnAttenteProvider),
        villeAFournir: ref.read(villeAFournirProvider),
        capacitesBureau: ref.read(capacitesBureauProvider),
        capacitesBureauEnLecture: ref.read(capacitesBureauEnLectureProvider),
        // H19-E (famille S1-01) : le Compte ouvert depuis l'espace eleve de
        // l'adulte y reste ; il ne rejoint pas le Compte de la famille.
        espaceEleveOuvert: RetourFermeFeuille.contexteRetenu == Routes.eleve,
        appareilEleve: appareilDEleveIci(),
        espaceEleveDemande: espaceEleveDemandeIci(),
      );
      // Un renvoi du routeur d'un espace a un autre (l'eleve adulte renvoye de
      // l'accueil de la famille a son espace, une page refusee) n'est pas un
      // geste de la personne : il ne s'annonce pas.
      RetourFermeFeuille.noterRenvoi(demande: etat.uri, vers: renvoi);
      return renvoi;
    },
    // Un chemin qu'aucune route ne sert : une page d'etat dans la charte, qui
    // ramene a l'accueil ou a la connexion selon la session. Jamais l'ecran
    // anglais de go_router ni l'exception brute.
    errorBuilder: (BuildContext _, GoRouterState _) => const PageIntrouvable(),
    routes: <RouteBase>[
      // L'ecran neutre du demarrage, le temps de resoudre la session.
      GoRouteSure(
        path: Routes.racine,
        builder: (BuildContext _, GoRouterState _) => const EcranDemarrage(),
      ),
      // Les etats transverses qui sont des pages : l'acces refuse (ouvert a
      // tout compte actif) et le hors ligne du demarrage (la seule page d'une
      // session dont le profil n'a pas pu etre lu).
      GoRouteSure(
        path: Routes.accesRefuse,
        builder: (BuildContext _, GoRouterState _) => const PageAccesRefuse(),
      ),
      GoRouteSure(
        path: Routes.horsLigne,
        builder: (BuildContext _, GoRouterState _) => const PageHorsLigne(),
      ),
      // Le lien d'une invitation de foyer ouvert par un compte deja connecte
      // (rien n'est consomme).
      GoRouteSure(
        path: Routes.invitationFoyer,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleSecondaire(
          avecRaccourciRecherche: false,
          child: InvitationFoyerOuvertePage(
            code: etat.uri.queryParameters['code'] ?? '',
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.connexion,
        // Sans compte connu sur l'appareil, ni lien recu, ni contexte dans
        // l'adresse, le questionnaire d'abord.
        redirect: (BuildContext _, GoRouterState etat) {
          // L'adulte qui ouvre un autre de ses appareils « pour ses cours ».
          retenirEspaceEleveDepuisAdresse(etat.uri);
          return redirectionCreationCompte(
                etat.uri,
                questionnaireComplet: ref
                    .read(questionnaireInscriptionProvider)
                    .complet,
              ) ??
              redirectionVisiteurNouveau(
                etat.uri,
                compteConnu: ref.read(compteConnuProvider),
                lienRecu: ref.read(lienRecuProvider),
                appareilEleve: appareilDEleveIci(),
              );
        },
        builder: (BuildContext _, GoRouterState etat) =>
            porteCauseDeRetour(etat.uri)
            // Une page neuve : la cause se lit a l'ouverture.
            ? ConnexionPage(
                key: ValueKey<String>('retour-${etat.uri.query}'),
                mode: modeDepuisAdresse(etat.uri),
                urlRetour: etat.uri,
              )
            : ConnexionPage(mode: modeDepuisAdresse(etat.uri)),
      ),
      GoRouteSure(
        path: Routes.commencer,
        builder: (BuildContext _, GoRouterState etat) =>
            QuestionnairePage(code: etat.uri.queryParameters['etape']),
      ),
      GoRouteSure(
        path: Routes.connexionEleve,
        builder: (BuildContext _, GoRouterState _) =>
            const EleveConnexionPage(),
      ),
      // Le sous-arbre public de la connexion (contrainte R3) : l'appareil de
      // l'eleve (scanner, saisie du code) et la recuperation d'acces n'ont,
      // par construction, aucune session. Aucun code ni jeton dans l'URL (R7).
      GoRouteSure(
        path: Routes.connexionEleveScanner,
        builder: (BuildContext _, GoRouterState _) => const ScannerPage(),
      ),
      GoRouteSure(
        path: Routes.connexionEleveCode,
        builder: (BuildContext _, GoRouterState etat) {
          // La reference du QR (jamais le code) ; un autre QR, une autre page.
          final String? reference = AdresseAppareil.reference(etat.uri);
          return SaisieCodePage(
            key: ValueKey<String?>(reference),
            reference: reference,
          );
        },
      ),
      GoRouteSure(
        path: Routes.connexionRecuperation,
        builder: (BuildContext _, GoRouterState etat) => RecuperationPage(
          courrielInitial: etat.extra is String ? etat.extra! as String : null,
        ),
      ),
      // Plus de pages de presentation avant la connexion. L'ancienne adresse,
      // encore dans des signets et des PWA installees, mene a la connexion.
      GoRouteSure(
        path: Routes.bienvenue,
        redirect: (BuildContext _, GoRouterState _) => Routes.connexion,
      ),
      GoRouteSure(
        path: Routes.inscription,
        // Une adresse invitee (foyer, equipe, candidat) est d'abord accueillie
        // ; sans invitation, l'inscription habituelle, inchangee.
        builder: (BuildContext _, GoRouterState _) =>
            const PorteAccueilInvite(enfant: InscriptionPage()),
      ),
      // Les quatre etapes de l'inscription, sous la porte `inscription` (R4).
      GoRouteSure(
        path: Routes.inscriptionUsage,
        builder: (BuildContext _, GoRouterState _) => const UsageEtape(),
      ),
      GoRouteSure(
        path: Routes.inscriptionInvitation,
        builder: (BuildContext _, GoRouterState etat) => InvitationCandidatPage(
          codeInitial: etat.uri.queryParameters['code'],
          candidature: etat.uri.queryParameters['candidature'] == '1',
        ),
      ),
      GoRouteSure(
        path: Routes.inscriptionInvitationComptable,
        builder: (BuildContext _, GoRouterState etat) => InvitationCandidatPage(
          codeInitial: etat.uri.queryParameters['code'],
          comptable: true,
        ),
      ),
      // Sous la porte `inscription`.
      GoRouteSure(
        path: Routes.inscriptionAssocie,
        builder: (BuildContext _, GoRouterState etat) =>
            AssociePage(codeInitial: etat.uri.queryParameters['code']),
      ),
      GoRouteSure(
        path: Routes.inscriptionIdentite,
        builder: (BuildContext _, GoRouterState _) => const IdentiteEtape(),
      ),
      GoRouteSure(
        path: Routes.inscriptionGenre,
        builder: (BuildContext _, GoRouterState _) => const GenreEtape(),
      ),
      // Le telephone du candidat enseignant.
      GoRouteSure(
        path: Routes.inscriptionTelephone,
        builder: (BuildContext _, GoRouterState _) => const TelephoneEtape(),
      ),
      GoRouteSure(
        path: Routes.inscriptionRecapitulatif,
        builder: (BuildContext _, GoRouterState _) =>
            const RecapitulatifEtape(),
      ),
      // Publique, puisqu'un porteur de jeton n'a par definition aucune session
      // ; elle n'ouvre rien par elle-meme, l'observation se decide dans
      // `main()`.
      GoRouteSure(
        path: Routes.agentEntree,
        builder: (BuildContext _, GoRouterState _) => const AgentEntreePage(),
      ),
      // Les textes juridiques : lisibles sans connexion et connecte
      // (`Routes.juridique`, `deciderRedirection`). Un texte inconnu ramene a
      // la liste.
      GoRouteSure(
        path: Routes.juridique,
        builder: (BuildContext _, GoRouterState _) => const JuridiquePage(),
        routes: <RouteBase>[
          GoRouteSure(
            path: ':texte',
            redirect: (BuildContext _, GoRouterState etat) =>
                TexteJuridique.depuisSlug(etat.pathParameters['texte'] ?? '') ==
                    null
                ? Routes.juridique
                : null,
            builder: (BuildContext _, GoRouterState etat) => TexteJuridiquePage(
              texte: TexteJuridique.depuisSlug(
                etat.pathParameters['texte'] ?? '',
              )!,
            ),
          ),
        ],
      ),
      // Le formulaire d'avis, atteint avec le lien que la direction remet
      // (`Routes.avis`, `deciderRedirection`). Sans connexion.
      GoRouteSure(
        path: '${Routes.avis}/:jeton',
        builder: (BuildContext _, GoRouterState etat) => PageDifferee(
          cle: 'd_avis_public_page',
          charger: d_avis_public_page.loadLibrary,
          construire: () => d_avis_public_page.AvisPublicPage(
            jeton: etat.pathParameters['jeton'] ?? '',
          ),
        ),
      ),
      // Installer l'application sur l'ecran d'accueil, atteinte avec le lien
      // d'un courriel ou de l'application (`Routes.installer`,
      // `deciderRedirection`). Sans connexion.
      GoRouteSure(
        path: Routes.installer,
        builder: (BuildContext _, GoRouterState _) => const InstallerPage(),
      ),
      // La lettre aux candidats enseignants, ouverte a toute personne connectee
      // par un lien partage (`Routes.lecture`).
      GoRouteSure(
        path: Routes.lettreEnseignants,
        builder: (BuildContext _, GoRouterState _) => _LecturePartagee(
          child: PageDifferee(
            cle: 'd_lettre_candidats_page',
            charger: d_lettre_candidats_page.loadLibrary,
            construire: () => d_lettre_candidats_page.LettreCandidatsPage(),
          ),
        ),
      ),
      // Le portail d'attente et ses pages. Le sous-arbre entier est ouvert a
      // un compte en attente, la racine seule ne suffirait pas.
      GoRouteSure(
        path: Routes.attente,
        builder: (BuildContext _, GoRouterState _) => const AttentePage(),
      ),
      // Une seule page des accords. Les deux anciennes adresses, l'accuse et le
      // contrat, y menent ; le parametre `pour` (eleve adulte) est garde.
      GoRouteSure(
        path: Routes.attenteAccords,
        builder: (BuildContext _, GoRouterState _) => const AccordsPage(),
      ),
      GoRouteSure(
        path: Routes.attenteAccuse,
        redirect: (BuildContext _, GoRouterState etat) =>
            versLesAccords(etat.uri),
      ),
      GoRouteSure(
        path: Routes.attenteContrat,
        redirect: (BuildContext _, GoRouterState etat) =>
            versLesAccords(etat.uri),
      ),
      GoRouteSure(
        path: Routes.attentePiece,
        builder: (BuildContext _, GoRouterState _) => const DepotPiecePage(),
      ),
      // Le questionnaire de la Salle d'examen. Declaree meme sans le lot
      // serveur : une adresse tapee montre la phrase de capacite indisponible,
      // jamais une page vide.
      GoRouteSure(
        path: Routes.attenteCandidature,
        builder: (BuildContext _, GoRouterState _) => PageDifferee(
          cle: 'd_ma_candidature_page',
          charger: d_ma_candidature_page.loadLibrary,
          construire: () => d_ma_candidature_page.CandidaturePage(),
        ),
      ),
      // Le cadre religieux et pedagogique. Declaree meme sans texte publie : la
      // page dit alors qu'il n'est pas encore publie.
      GoRouteSure(
        path: Routes.attenteCadre,
        builder: (BuildContext _, GoRouterState _) =>
            const CadreReligieuxPage(),
      ),
      // Declaree meme sans lien d'offre : une adresse tapee montre la phrase de
      // capacite indisponible.
      GoRouteSure(
        path: Routes.attentePartage,
        builder: (BuildContext _, GoRouterState _) => PageDifferee(
          cle: 'd_partage_offre_page',
          charger: d_partage_offre_page.loadLibrary,
          construire: () => d_partage_offre_page.PartageOffrePage(),
        ),
      ),
      // Declaree meme sans le lot serveur : une adresse tapee montre la phrase
      // de capacite indisponible.
      GoRouteSure(
        path: Routes.attenteTalents,
        builder: (BuildContext _, GoRouterState _) => PageDifferee(
          cle: 'd_talents_page',
          charger: d_talents_page.loadLibrary,
          construire: () => d_talents_page.TalentsPage(),
        ),
      ),
      // Declaree meme sans le serveur : la page dit alors la capacite
      // indisponible.
      GoRouteSure(
        path: Routes.attenteEntretien,
        builder: (BuildContext _, GoRouterState _) =>
            const EntretienCandidatPage(),
      ),

      // Les messages du candidat avec la direction, sous /attente (ouvert au
      // compte en attente). Le serveur ne lui rend que le fil de SA
      // candidature.
      GoRouteSure(
        path: Routes.attenteMessages,
        builder: (BuildContext _, GoRouterState _) => PageDifferee(
          cle: 'd_messages_page',
          charger: d_messages_page.loadLibrary,
          construire: () =>
              d_messages_page.MessagesPage(cheminRetour: Routes.attente),
        ),
        routes: <RouteBase>[
          GoRouteSure(
            path: ':filId',
            builder: (BuildContext _, GoRouterState etat) => PageDifferee(
              cle: 'd_messages_page',
              charger: d_messages_page.loadLibrary,
              construire: () => d_messages_page.MessagesPage(
                filId: _parametre(etat, 'filId'),
                cheminRetour: Routes.attenteMessages,
              ),
            ),
          ),
        ],
      ),

      // Compte. Cet espace est partage par les roles actifs, mais ses
      // capacites restent celles projetees par la session et le serveur.
      //
      // Le chrome du role l'entoure, **role lu dans la session** : c'est ici
      // que vit « Se deconnecter », donc l'ecran que tout role finit par
      // ouvrir, et il se rendait sans aucune navigation. On y entrait par le
      // pied du tiroir et on n'en ressortait qu'avec le bouton precedent du
      // navigateur.
      GoRouteSure(
        path: Routes.compte,
        // Tolere n° 18 : en Mode Accessibilite, « Mon espace » de l'Interface
        // guidee (demande de presentation standard du mineur).
        builder: (BuildContext _, GoRouterState _) =>
            const _CoquilleSecondaire(child: _CompteSelonMode()),
      ),
      // La recherche transversale, une seule route pour tous les espaces.
      // L'espace et le domaine d'ouverture sont des parametres d'interface ; le
      // texte cherche n'est jamais dans l'adresse.
      GoRouteSure(
        path: Routes.recherche,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleSecondaire(
          avecRaccourciRecherche: false,
          child: PageDifferee(
            cle: 'd_page_recherche',
            charger: d_page_recherche.loadLibrary,
            construire: () => d_page_recherche.PageRecherche(
              espaceDemande: etat.uri.queryParameters['espace'],
              domaineDemande: etat.uri.queryParameters['domaine'],
            ),
          ),
        ),
      ),
      GoRouteSure(
        // PROFILS P2 : la page « Profil » n'existe plus, le Compte la remplace.
        path: Routes.compteProfil,
        redirect: (BuildContext _, GoRouterState _) => Routes.compte,
      ),
      // Les preferences locales vivent dans le Compte ; l'ancienne page,
      // qu'aucune ligne n'ouvrait, y revient.
      GoRouteSure(
        path: Routes.compteReglages,
        redirect: (BuildContext _, GoRouterState _) => Routes.compte,
      ),
      // Les informations personnelles et la connexion du titulaire, pages
      // communes au tuteur et a l'enseignant, depuis le Compte commun.
      GoRouteSure(
        path: Routes.compteInformations,
        builder: (BuildContext contexte, GoRouterState _) =>
            _CoquilleSecondaire(
              child: InformationsComptePage(
                onRetour: () => retourBureau(contexte, repli: Routes.compte),
              ),
            ),
      ),
      GoRouteSure(
        path: Routes.compteConnexion,
        builder: (BuildContext contexte, GoRouterState _) =>
            _CoquilleSecondaire(
              child: SecuriteComptePage(
                onRetour: () => retourBureau(contexte, repli: Routes.compte),
              ),
            ),
      ),
      GoRouteSure(
        path: Routes.compteSecurite,
        builder: (BuildContext _, GoRouterState _) =>
            const _CoquilleSecondaire(child: DoubleVerificationPage()),
      ),
      GoRouteSure(
        path: Routes.compteCarte,
        builder: (BuildContext contexte, GoRouterState _) =>
            _CoquilleSecondaire(
              child: _carteMembre(
                () => retourBureau(contexte, repli: Routes.compte),
              ),
            ),
      ),
      GoRouteSure(
        path: Routes.compteContrat,
        builder: (BuildContext contexte, GoRouterState _) =>
            _CoquilleSecondaire(
              child: _monContrat(
                () => retourBureau(contexte, repli: Routes.compte),
              ),
            ),
      ),
      GoRouteSure(
        path: Routes.compteMesDonnees,
        builder: (BuildContext _, GoRouterState _) =>
            const _CoquilleSecondaire(child: MesDonneesPage()),
      ),
      // L'accord de l'eleve adulte au journal des sorties.
      GoRouteSure(
        path: Routes.compteSorties,
        builder: (BuildContext context, GoRouterState _) => _CoquilleSecondaire(
          child: AccordSortiesPage(
            onRetour: () => retourBureau(context, repli: Routes.compte),
          ),
        ),
      ),
      // La page des enseignants, pour l'eleve et la direction (le tuteur l'a
      // sous `/tuteur/compte`).
      ...routesNosEnseignants(
        chemin: RoutesNosEnseignants.liste,
        cheminAbsolu: RoutesNosEnseignants.liste,
        retour: Routes.compte,
        habiller: (Widget page) => _CoquilleSecondaire(child: page),
      ),
      GoRouteSure(
        path: Routes.compteProfils,
        redirect: (BuildContext _, GoRouterState _) => Routes.compte,
      ),
      GoRouteSure(
        path: '${Routes.compteProfils}/:profilId',
        redirect: (BuildContext _, GoRouterState _) => Routes.compte,
      ),
      // « Recevoir mes paiements » : la surface personnelle de tout
      // beneficiaire avec compte, dans la coquille de son role. Le beneficiaire
      // seul y modifie ses coordonnees.
      GoRouteSure(
        path: Routes.comptePaiementsRecus,
        builder: (BuildContext _, GoRouterState _) => _CoquilleSecondaire(
          child: PageDifferee(
            cle: 'd_recevoir_paiements_page',
            charger: d_recevoir_paiements_page.loadLibrary,
            construire: () => d_recevoir_paiements_page.RecevoirPaiementsPage(),
          ),
        ),
      ),

      // Eleve. Meme arborescence en mode enfant et en mode standard : c'est ce
      // que chaque ecran AFFICHE qui change, jamais la structure. Quatre
      // destinations dans les deux presentations (Accueil, Ma classe, Coran,
      // Mon espace) ; les branches suivent l'ordre de `destinationsPour`
      // (Accueil, Ma classe = `/eleve/suivi`, Coran), Mon espace (`/compte`)
      // n'a pas de branche. Aucun chemin ne change.
      StatefulShellRoute.indexedStack(
        builder:
            (BuildContext _, GoRouterState etat, StatefulNavigationShell n) =>
                SelectionSiVisible(
                  child: _CoquilleNavigation(
                    role: AppRole.student,
                    navigationShell: n,
                    chemin: etat.uri.path,
                    depuis: etat.uri.queryParameters['depuis'],
                  ),
                ),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.eleve,
                // L'Accueil adulte quand la capacite est servie, jamais d'apres
                // le role.
                redirect: (BuildContext _, GoRouterState _) =>
                    redirectionAccueilEleve(
                      capaciteAccueilAdulte: ref.read(
                        capaciteAccueilAdulteProvider,
                      ),
                    ),
                // DASH-MA-PROD : sinon, l'Accueil du Mode Accessibilite quand
                // la presentation de l'eleve l'est, `ELV-02` sinon.
                builder: (BuildContext _, GoRouterState _) =>
                    const AccueilEleveSelonPresentation(),
              ),
              // Les notifications de l'eleve adulte, dans la branche Accueil ;
              // la cloche de la coquille y mene. Le mineur n'en a pas (Q5) :
              // son adresse le ramene a l'accueil.
              GoRouteSure(
                path: Routes.eleveNotifications,
                redirect: (BuildContext _, GoRouterState _) {
                  final SessionState session = ref.read(sessionProvider);
                  return session.eleveAutonome || session.eleveAdulteInconnu
                      ? null
                      : Routes.eleve;
                },
                builder: (BuildContext contexte, GoRouterState _) =>
                    NotificationsPage(
                      // La page d'ou l'on a ouvert la cloche.
                      onRetour: () =>
                          retourBureau(contexte, repli: Routes.eleve),
                    ),
              ),
              // Le suivi de l'attente, version simple, de l'eleve mineur dans
              // son espace (sa propre route, sans le redirect de l'Accueil).
              GoRouteSure(
                path: '${Routes.eleveAttente}/:demandeId',
                builder: (BuildContext _, GoRouterState etat) =>
                    SuiviAttentePage(
                      demandeId: _parametre(etat, 'demandeId'),
                      chemins: CheminsAttente.enfant,
                    ),
              ),
              ...routesAccueilAdulte(),
            ],
          ),
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.eleveSuivi,
                builder: (BuildContext _, GoRouterState _) =>
                    const SuiviElevePage(),
                routes: <RouteBase>[
                  // La demande de pause de l'eleve adulte ; un enfant en est
                  // renvoye au Suivi.
                  GoRouteSure(
                    path: 'pause',
                    redirect: (BuildContext _, GoRouterState _) =>
                        ref.read(sessionProvider).barreEleveAdulte
                        ? null
                        : Routes.eleveSuivi,
                    builder: (BuildContext _, GoRouterState _) =>
                        const PausePage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <GoRoute>[
              // L'espace a trois onglets, premiere route de la branche donc
              // destination de la barre ; le Coran s'ouvre depuis la carte «
              // Coran » de sa Bibliotheque.
              ...routesApprendre(),
              GoRouteSure(
                path: Routes.eleveCoran,
                // Pointe sur le nouveau moteur Mushaf : arbitrage entérine au
                // plan d'integration section 3.1 point 1, « la destination
                // /eleve/coran existante pointe sur le nouveau moteur ».
                // `sessionId` reste nul : hors classe.
                builder: (BuildContext _, GoRouterState _) => PageDifferee(
                  cle: 'd_mushaf_page',
                  charger: d_mushaf_page.loadLibrary,
                  // Route de l'eleve : ses phrases suivent son registre.
                  construire: () => d_mushaf_page.MushafPage(pourEleve: true),
                ),
              ),
              // N2 (E1) : Ma classe de l'eleve adulte, sous Apprendre. Apres le
              // Coran : la premiere route d'une branche est sa destination.
              ...routesN2Apprendre(),
            ],
          ),
        ],
      ),

      // La page d'aide existante (contrat K6, port neutre tant qu'aucun canal
      // n'est publie), dans la coquille de l'eleve pour en ressortir ; le
      // retour ramene a l'Accueil.
      GoRouteSure(
        path: Routes.eleveAide,
        builder: (BuildContext contexte, GoRouterState _) =>
            _CoquilleSecondaire(
              // Ouverte depuis le Compte, le retour y ramene ; sinon l'Accueil.
              // H19-G : le retour commun (la page fermee ne se rouvre pas).
              child: AideComptePage(
                onRetour: () => retourBureau(contexte, repli: Routes.eleve),
              ),
            ),
      ),

      // Les alias du tuteur (arbre du mandat, mapping des routes sections 3
      // et 4) : des redirections, jamais une seconde page. Declares AVANT la
      // coquille, ils passent en premier ; la garde de role s'applique avant
      // eux, un autre role n'y entre donc pas.
      GoRouteSure(
        path: Routes.tuteurAccueilAlias,
        redirect: (BuildContext _, GoRouterState _) => Routes.tuteurAccueil,
      ),
      GoRouteSure(
        path: Routes.tuteurHistoriqueAlias,
        redirect: (BuildContext _, GoRouterState _) => Routes.tuteurSuivi,
      ),
      GoRouteSure(
        path: '${Routes.tuteurHistoriqueAlias}/observations',
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.tuteurSuiviObservations,
      ),
      GoRouteSure(
        path: Routes.tuteurAjouterEnfantAncien,
        redirect: (BuildContext _, GoRouterState etat) => Uri(
          path: Routes.tuteurAjouterEnfant,
          queryParameters: etat.uri.queryParameters.isEmpty
              ? null
              : etat.uri.queryParameters,
        ).toString(),
      ),
      // Les reglages par eleve vivent dans la fiche : l'ancienne page ferait un
      // second endroit pour la meme fonction (mapping C6, demande B-4). Son
      // adresse mene au Foyer.
      GoRouteSure(
        path: Routes.tuteurReglages,
        redirect: (BuildContext _, GoRouterState _) => Routes.tuteurFoyer,
      ),
      GoRouteSure(
        path: '${Routes.tuteurFoyer}/:eleveId/appareils/connexion',
        redirect: (BuildContext _, GoRouterState etat) =>
            Routes.appairerPour(_parametre(etat, 'eleveId')),
      ),
      // Alias de route, propriete du lot C-obs (integration, m8) :
      //
      // L'observation se rejoint par la seance, pas par la classe
      // (`/tc/observation/:seanceId`) : tant que la classe ne sait pas
      // resoudre la seance en cours (lots C et C-obs), cette adresse ramene a
      // la classe. **La classe deleguee (`EspaceGroupePage`) ne porte encore
      // aucun bloc d'observation** : le lot C-obs l'y pose et fait de cet
      // alias une vraie entree (ligne 31 de l'arbre ; revue phase 0, routes
      // D8).
      GoRouteSure(
        path: '${Routes.tuteurClasses}/:classeId/observer',
        redirect: (BuildContext _, GoRouterState etat) => Routes.classePour(
          _parametre(etat, 'classeId'),
          eleveId: etat.uri.queryParameters['eleve'],
        ),
      ),

      // Tuteur. Cinq branches, quatre destinations : Accueil, Messages, Suivi,
      // Compte, plus le Foyer, branche cachee rangee dans Compte. Une sous-page
      // vit dans la branche de sa destination : la barre reste visible, la
      // destination parente reste active, et le retour systeme revient en
      // arriere au lieu de fermer l'application (contrainte R6). Un segment
      // statique est toujours declare avant son frere dynamique (R5). Aucun
      // secret dans un chemin ni un parametre (R7) : des identifiants, que la
      // RLS borne.
      StatefulShellRoute.indexedStack(
        builder:
            (BuildContext _, GoRouterState etat, StatefulNavigationShell n) =>
                SelectionSiVisible(
                  child: _CoquilleNavigation(
                    role: AppRole.guardian,
                    navigationShell: n,
                    chemin: etat.uri.path,
                    depuis: etat.uri.queryParameters['depuis'],
                  ),
                ),
        branches: <StatefulShellBranch>[
          // Accueil : notifications, choix d'une classe, classe et ses pages.
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.tuteurAccueil,
                pageBuilder: glissee(
                  (GoRouterState _) => const AccueilFamilleRelie(),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: 'inscription-reprise',
                    pageBuilder: glissee(
                      (GoRouterState _) => const AccueilInscritsPage(),
                    ),
                  ),
                  GoRouteSure(
                    path: 'notifications',
                    pageBuilder: glissee(
                      (GoRouterState _) => const NotificationsPage(),
                    ),
                  ),
                  // « La semaine » : tous les enfants du foyer.
                  GoRouteSure(
                    path: 'semaine',
                    pageBuilder: glissee(
                      (GoRouterState _) => PageDifferee(
                        cle: 'd_semaine_page',
                        charger: d_semaine_page.loadLibrary,
                        construire: () => d_semaine_page.SemainePage(
                          pour: d_semaine_page.PourQui.famille,
                        ),
                      ),
                    ),
                  ),
                  // Le suivi de l'attente de la classe d'un enfant.
                  GoRouteSure(
                    path: 'attente/:demandeId',
                    pageBuilder: glissee(
                      (GoRouterState etat) => SuiviAttentePage(
                        demandeId: _parametre(etat, 'demandeId'),
                        chemins: CheminsAttente.tuteur,
                      ),
                    ),
                  ),
                  GoRouteSure(
                    path: 'presentation',
                    pageBuilder: glissee(
                      (GoRouterState _) => const DemandesPresentationPage(),
                    ),
                  ),
                  GoRouteSure(
                    path: 'demandes',
                    pageBuilder: glissee(
                      // Un seul suivi en cours, l'adresse des notifications
                      // ouvre le suivi ; sinon la liste.
                      (GoRouterState etat) => EntreeDemandesAttente(
                        // Le detail d'une demande empile cette page sous lui :
                        // seule l'adresse de la liste elle-meme redirige.
                        redirige: etat.uri.path == Routes.tuteurDemandes,
                      ),
                    ),
                    routes: <RouteBase>[
                      GoRouteSure(
                        path: ':demandeId',
                        pageBuilder: glissee(
                          // Un seul ecran de suivi ; l'ancienne frise reste le
                          // repli sans port.
                          (GoRouterState etat) => DetailDemandeEntree(
                            demandeId: _parametre(etat, 'demandeId'),
                            attente: CheminsAttente.tuteur,
                          ),
                        ),
                      ),
                      // Le resultat d'une fusion ou d'un transfert, adresse que
                      // le rechargement garde.
                      GoRouteSure(
                        path: ':demandeId/changement',
                        pageBuilder: glissee(
                          (GoRouterState etat) => ChangementClassePage(
                            demandeId: _parametre(etat, 'demandeId'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRouteSure(
                    path: 'classes/:classeId',
                    pageBuilder: glissee(
                      (GoRouterState etat) => ClasseTuteurPage(
                        classeId: _parametre(etat, 'classeId'),
                        eleveId: _eleve(etat),
                      ),
                    ),
                    routes: <RouteBase>[
                      // Le planning par classe est devenu « La semaine » de
                      // tous les enfants (02/01/2027) : les notifications deja
                      // envoyees gardent cette adresse.
                      GoRouteSure(
                        path: Routes.segmentPlanning,
                        redirect: (BuildContext _, GoRouterState _) =>
                            Routes.tuteurSemaine,
                      ),
                      GoRouteSure(
                        path: 'travail',
                        pageBuilder: glissee(
                          (GoRouterState etat) => PageDifferee(
                            cle: 'd_travail_classe_page',
                            charger: d_travail_classe_page.loadLibrary,
                            construire: () =>
                                d_travail_classe_page.TravailClassePage(
                                  classeId: _parametre(etat, 'classeId'),
                                  eleveId: _eleve(etat),
                                ),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'ressources',
                        pageBuilder: glissee(
                          (GoRouterState etat) => RessourcesClassePage(
                            classeId: _parametre(etat, 'classeId'),
                            eleveId: _eleve(etat),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'progression',
                        pageBuilder: glissee(
                          (GoRouterState etat) => ProgressionClassePage(
                            classeId: _parametre(etat, 'classeId'),
                            eleveId: _eleve(etat),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // Messages : branche de plein droit.
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.tuteurMessages,
                pageBuilder: glissee(
                  (GoRouterState _) => PageDifferee(
                    cle: 'd_messages_page',
                    charger: d_messages_page.loadLibrary,
                    construire: () => d_messages_page.MessagesPage(
                      cheminRetour: Routes.tuteurAccueil,
                    ),
                  ),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: ':filId',
                    pageBuilder: glissee(
                      (GoRouterState etat) => PageDifferee(
                        cle: 'd_messages_page',
                        charger: d_messages_page.loadLibrary,
                        construire: () => d_messages_page.MessagesPage(
                          filId: _parametre(etat, 'filId'),
                          cheminRetour: Routes.tuteurMessages,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Historique : seances et observations, puis le detail d'une seance
          // (deuxieme racine de la branche).
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.tuteurSuivi,
                pageBuilder: glissee(
                  (GoRouterState _) => const SuiviFoyerPage(),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: 'observations',
                    pageBuilder: glissee(
                      (GoRouterState _) => const ObservationsPage(),
                    ),
                  ),
                  // La demande de pause pour l'enfant choisi (?eleve=).
                  GoRouteSure(
                    path: 'pause',
                    pageBuilder: glissee(
                      (GoRouterState etat) =>
                          PausePage(eleveId: etat.uri.queryParameters['eleve']),
                    ),
                  ),
                ],
              ),
              GoRouteSure(
                path: '${Routes.tuteurSeances}/:seanceId',
                pageBuilder: glissee(
                  (GoRouterState etat) =>
                      DetailSeancePage(seanceId: _parametre(etat, 'seanceId')),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: 'observations',
                    pageBuilder: glissee(
                      (GoRouterState etat) => DetailObservationsPage(
                        seanceId: _parametre(etat, 'seanceId'),
                        eleveId: _eleve(etat),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Compte.
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.tuteurCompte,
                pageBuilder: glissee(
                  (GoRouterState _) => const CompteTuteurPage(),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: 'informations',
                    pageBuilder: glissee(
                      (GoRouterState _) => const InformationsComptePage(),
                    ),
                  ),
                  GoRouteSure(
                    path: 'securite',
                    pageBuilder: glissee(
                      (GoRouterState _) => const SecuriteComptePage(),
                    ),
                  ),
                  GoRouteSure(
                    path: 'acces',
                    pageBuilder: glissee(
                      (GoRouterState _) => const AccesComptePage(),
                    ),
                  ),
                  // Plus aucune ligne du Compte n'y mene ; la page reste routee
                  // car PaiementsComptePage porte aussi les parcours du foyer
                  // de l'adulte (demonstration et tests FI).
                  GoRouteSure(
                    path: 'paiements',
                    // « Recharger » ouvre LA recharge du Foyer : jamais un
                    // second centre de paiement.
                    pageBuilder: glissee(
                      (GoRouterState _) => Builder(
                        builder: (BuildContext context) => PaiementsComptePage(
                          // `?depuis=compte` : l'abandon revient ici.
                          onRecharger: () =>
                              GoRouter.of(context)
                                  .go(Routes.rechargeDepuisCompte),
                        ),
                      ),
                    ),
                  ),
                  GoRouteSure(
                    path: 'informations-legales',
                    redirect: (BuildContext _, GoRouterState _) =>
                        Routes.tuteurCompte,
                  ),
                  // PROFILS P2 : les preferences sont dans le Compte ; les
                  // anciennes adresses y reviennent.
                  GoRouteSure(
                    path: 'preferences',
                    redirect: (BuildContext _, GoRouterState _) =>
                        Routes.tuteurCompte,
                    routes: <RouteBase>[
                      GoRouteSure(
                        path: 'apparence',
                        redirect: (BuildContext _, GoRouterState _) =>
                            Routes.tuteurCompte,
                      ),
                    ],
                  ),
                  // L'aide du Compte est la ligne du canal (« Aide et contact
                  // »), lue sur place ; cette page la repetait sans qu'aucune
                  // ligne ne l'ouvre. L'adresse revient au Compte.
                  GoRouteSure(
                    path: 'aide',
                    redirect: (BuildContext _, GoRouterState _) =>
                        Routes.tuteurCompte,
                  ),
                  GoRouteSure(
                    path: 'consentements',
                    pageBuilder: glissee(
                      (GoRouterState _) => const ConsentementObservationPage(),
                    ),
                  ),
                  // L'accord du journal des sorties, par enfant.
                  GoRouteSure(
                    path: 'sorties',
                    pageBuilder: glissee(
                      (GoRouterState _) => const AccordSortiesPage(),
                    ),
                  ),
                  ...routesNosEnseignants(
                    chemin: RoutesNosEnseignants.segment,
                    cheminAbsolu: RoutesNosEnseignants.listeTuteur,
                    retour: Routes.tuteurCompte,
                  ),
                  GoRouteSure(
                    path: 'carte',
                    pageBuilder: glissee(
                      (GoRouterState _) => Builder(
                        builder: (BuildContext context) => _carteMembre(
                          () =>
                              retourBureau(context, repli: Routes.tuteurCompte),
                        ),
                      ),
                    ),
                  ),
                  GoRouteSure(
                    path: 'contrat',
                    pageBuilder: glissee(
                      (GoRouterState _) => Builder(
                        builder: (BuildContext context) => _monContrat(
                          () =>
                              retourBureau(context, repli: Routes.tuteurCompte),
                        ),
                      ),
                    ),
                  ),
                  GoRouteSure(
                    path: 'mes-donnees',
                    pageBuilder: glissee(
                      (GoRouterState _) => Builder(
                        builder: (BuildContext context) => MesDonneesPage(
                          onRetour: () =>
                              retourBureau(context, repli: Routes.tuteurCompte),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Foyer : branche CACHEE de la barre, rangee dans Compte, dont le
          // cercle reste allume. Ajout de profil, appareils, emetteur QR,
          // fiche, parcours (C7). Derniere branche : son rang (4) depasse la
          // liste des destinations de la barre (quatre).
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.tuteurFoyer,
                pageBuilder: glissee((GoRouterState _) => const FoyerPage()),
                routes: <RouteBase>[
                  // N2 (FA1 a FA3) : le second adulte du foyer.
                  ...routesN2Foyer(),
                  GoRouteSure(
                    path: 'ajouter',
                    // `?pour=moi` : le profil eleve du titulaire lui-meme
                    // (N2, FA5 : creer_profil_eleve_titulaire, 0052).
                    pageBuilder: glissee(
                      (GoRouterState etat) =>
                          etat.uri.queryParameters['pour'] == 'moi'
                          ? const CreerMonProfilPage()
                          : PageDifferee(
                              cle: 'd_ajouter_enfant_page',
                              charger: d_ajouter_enfant_page.loadLibrary,
                              construire: () =>
                                  d_ajouter_enfant_page.AjouterEnfantPage(
                                    depuisAccueilInscrits:
                                        etat.extra is AjoutDepuisAccueilInscrits
                                        ? etat.extra!
                                              as AjoutDepuisAccueilInscrits
                                        : null,
                                  ),
                            ),
                    ),
                  ),
                  GoRouteSure(
                    path: 'appareils',
                    pageBuilder: glissee(
                      (GoRouterState _) => const AppareilsPage(),
                    ),
                  ),
                  // TRANSPARENCE : avant `:eleveId`.
                  GoRouteSure(
                    path: 'prix',
                    pageBuilder: glissee(
                      (GoRouterState _) => Builder(
                        builder: (BuildContext context) => NosPrixPage(
                          onRetour: () =>
                              retourBureau(context, repli: Routes.tuteurFoyer),
                        ),
                      ),
                    ),
                  ),
                  // H19-F (S1-02) : la recharge et son resultat, la meme
                  // page que dans l'espace de l'eleve adulte
                  // (`recharge_selon_espace.dart`) ; ici, l'espace de la
                  // famille.
                  GoRouteSure(
                    path: 'recharge',
                    pageBuilder: glissee(
                      (GoRouterState etat) => RechargeSelonEspace(
                        etat: etat,
                        espace: EspaceRecharge.famille,
                      ),
                    ),
                    routes: <RouteBase>[
                      // Le resultat et ses huit etats.
                      GoRouteSure(
                        path: 'result',
                        pageBuilder: glissee(
                          (GoRouterState etat) => ResultatRechargeSelonEspace(
                            etat: etat,
                            espace: EspaceRecharge.famille,
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRouteSure(
                    path: 'appairer/:eleveId',
                    pageBuilder: glissee(
                      (GoRouterState etat) => PageDifferee(
                        cle: 'd_appairage_page',
                        charger: d_appairage_page.loadLibrary,
                        construire: () => d_appairage_page.AppairagePage(
                          // Une page par eleve : apres Amina, celle de Yusuf
                          // repart de zero, jamais sur « Appareil connecte ».
                          key: ValueKey<String>(_parametre(etat, 'eleveId')),
                          eleveId: _parametre(etat, 'eleveId'),
                        ),
                      ),
                    ),
                  ),
                  GoRouteSure(
                    path: ':eleveId',
                    pageBuilder: glissee(
                      (GoRouterState etat) =>
                          FicheElevePage(eleveId: _parametre(etat, 'eleveId')),
                    ),
                    routes: <RouteBase>[
                      GoRouteSure(
                        path: 'informations',
                        pageBuilder: glissee(
                          (GoRouterState etat) => InformationsElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'inscription',
                        pageBuilder: glissee(
                          (GoRouterState etat) => InscriptionElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'interface',
                        pageBuilder: glissee(
                          (GoRouterState etat) => InterfaceElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'couleur',
                        pageBuilder: glissee(
                          (GoRouterState etat) => CouleurElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'carte',
                        pageBuilder: glissee((GoRouterState etat) {
                          final String eleveId = _parametre(etat, 'eleveId');
                          return Builder(
                            builder: (BuildContext context) => _carteMembre(
                              () => retourBureau(
                                context,
                                repli: Routes.ficheElevePour(eleveId),
                              ),
                              personneId: eleveId,
                            ),
                          );
                        }),
                      ),
                      GoRouteSure(
                        path: 'camera',
                        pageBuilder: glissee(
                          (GoRouterState etat) => CameraElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'acces',
                        pageBuilder: glissee(
                          (GoRouterState etat) => AccesElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'finances',
                        pageBuilder: glissee(
                          (GoRouterState etat) => FinancesElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'mouvements',
                        pageBuilder: glissee(
                          (GoRouterState etat) => MouvementsElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                      GoRouteSure(
                        path: 'appareils',
                        pageBuilder: glissee(
                          (GoRouterState etat) => AppareilsElevePage(
                            eleveId: _parametre(etat, 'eleveId'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // Le parcours de personnalisation et de choix d'horaire : une
              // tache focalisee de la branche Foyer.
              GoRouteSure(
                path: '${Routes.tuteurParcours}/:eleveId',
                pageBuilder: glissee(
                  (GoRouterState etat) => PageDifferee(
                    cle: 'd_parcours_offres_page',
                    charger: d_parcours_offres_page.loadLibrary,
                    construire: () => d_parcours_offres_page.ParcoursOffresPage(
                      eleveId: _parametre(etat, 'eleveId'),
                      // R-04 : un adulte qui s'inscrit lui-meme est tutoye.
                      soi:
                          ref.read(sessionProvider).profileId ==
                          _parametre(etat, 'eleveId'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),

      // Enseignant.
      StatefulShellRoute.indexedStack(
        builder:
            (BuildContext _, GoRouterState etat, StatefulNavigationShell n) =>
                SelectionSiVisible(
                  child: _CoquilleNavigation(
                    role: AppRole.teacher,
                    navigationShell: n,
                    chemin: etat.uri.path,
                    depuis: etat.uri.queryParameters['depuis'],
                  ),
                ),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.enseignantJournee,
                builder: (BuildContext _, GoRouterState _) =>
                    const JourneePage(),
                routes: <RouteBase>[
                  // « Voir tout » de « A terminer ».
                  GoRouteSure(
                    path: 'a-terminer',
                    builder: (BuildContext _, GoRouterState _) =>
                        const ListeATerminerPage(),
                  ),
                  // « Ma semaine » : ses cours et ses heures libres.
                  GoRouteSure(
                    path: 'semaine',
                    builder: (BuildContext _, GoRouterState _) => PageDifferee(
                      cle: 'd_semaine_page',
                      charger: d_semaine_page.loadLibrary,
                      construire: () => d_semaine_page.SemainePage(
                        pour: d_semaine_page.PourQui.enseignant,
                      ),
                    ),
                  ),
                  // L'ecran commun des remplacements, ou mene « Voir tout » des
                  // remplacements de la Journee.
                  GoRouteSure(
                    path: 'remplacements',
                    builder: (BuildContext _, GoRouterState _) => PageDifferee(
                      cle: 'd_remplacements_page',
                      charger: d_remplacements_page.loadLibrary,
                      construire: () =>
                          d_remplacements_page.RemplacementsPage(),
                    ),
                  ),
                  // Toutes les « Alertes utiles ».
                  GoRouteSure(
                    path: 'alertes',
                    builder: (BuildContext _, GoRouterState _) =>
                        const ListeAlertesPage(),
                  ),
                ],
              ),
              // Poses de la branche Aujourd'hui (aucune destination ajoutee,
              // E10) : les notifications de la cloche, la `NotificationsPage`
              // existante, et la Communaute enseignants, raccourci
              // d'Aujourd'hui (Q2).
              GoRouteSure(
                path: Routes.enseignantNotifications,
                builder: (BuildContext contexte, GoRouterState _) =>
                    NotificationsPage(
                      // La page d'ou l'on a ouvert la cloche ; sinon la
                      // Journee.
                      onRetour: () => retourBureau(
                        contexte,
                        repli: Routes.enseignantJournee,
                      ),
                    ),
              ),
              GoRouteSure(
                path: Routes.enseignantCommunaute,
                builder: (BuildContext _, GoRouterState _) => PageDifferee(
                  cle: 'd_communaute_page',
                  charger: d_communaute_page.loadLibrary,
                  construire: () => d_communaute_page.CommunautePage(),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: ':publicationId',
                    builder: (BuildContext _, GoRouterState etat) =>
                        PageDifferee(
                          cle: 'd_communaute_page',
                          charger: d_communaute_page.loadLibrary,
                          construire: () => d_communaute_page.CommunautePage(
                            publicationId: _parametre(etat, 'publicationId'),
                          ),
                        ),
                  ),
                ],
              ),
            ],
          ),
          // Classes, deuxieme branche (E10) : l'ordre des branches est celui
          // de `destinationsPour(AppRole.teacher)`.
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.enseignantClasses,
                builder: (BuildContext _, GoRouterState _) =>
                    const MesClassesPage(),
                routes: <RouteBase>[
                  // « Me presenter aux familles ».
                  GoRouteSure(
                    path: ':groupeId/presentation',
                    builder: (BuildContext _, GoRouterState etat) =>
                        MePresenterPage(groupeId: _parametre(etat, 'groupeId')),
                  ),
                ],
              ),
            ],
          ),
          // Messages, troisieme branche et troisieme destination de
          // l'enseignant.
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.enseignantMessages,
                builder: (BuildContext _, GoRouterState _) => PageDifferee(
                  cle: 'd_messages_page',
                  charger: d_messages_page.loadLibrary,
                  construire: () => d_messages_page.MessagesPage(),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: ':filId',
                    builder: (BuildContext _, GoRouterState etat) =>
                        PageDifferee(
                          cle: 'd_messages_page',
                          charger: d_messages_page.loadLibrary,
                          construire: () => d_messages_page.MessagesPage(
                            filId: _parametre(etat, 'filId'),
                            cheminRetour: Routes.enseignantMessages,
                          ),
                        ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.enseignantProfil,
                builder: (BuildContext _, GoRouterState _) => PageDifferee(
                  cle: 'd_profil_enseignant_page',
                  charger: d_profil_enseignant_page.loadLibrary,
                  construire: () =>
                      d_profil_enseignant_page.ProfilEnseignantPage(),
                ),
                // Les pages du titulaire du compte, communes au tuteur ; le
                // retour ramene au Compte de l'enseignant.
                routes: <RouteBase>[
                  // Ce que les familles voient de l'enseignant.
                  GoRouteSure(
                    path: 'presentation',
                    builder: (BuildContext _, GoRouterState _) =>
                        const PresentationFamillesPage(),
                  ),
                  GoRouteSure(
                    path: 'informations',
                    builder: (BuildContext contexte, GoRouterState _) =>
                        InformationsComptePage(
                          onRetour: () => retourBureau(
                            contexte,
                            repli: Routes.enseignantProfil,
                          ),
                        ),
                  ),
                  // « Mes absences », depuis le Compte.
                  GoRouteSure(
                    path: 'absences',
                    builder: (BuildContext _, GoRouterState _) =>
                        const AbsencesPeriodePage(),
                  ),
                  // « Mes heures de priere », depuis le Compte.
                  GoRouteSure(
                    path: 'priere',
                    builder: (BuildContext _, GoRouterState _) => PageDifferee(
                      cle: 'd_priere_enseignant_page',
                      charger: d_priere_enseignant_page.loadLibrary,
                      construire: () =>
                          d_priere_enseignant_page.PriereEnseignantPage(),
                    ),
                  ),
                  GoRouteSure(
                    path: 'securite',
                    builder: (BuildContext contexte, GoRouterState _) =>
                        SecuriteComptePage(
                          onRetour: () => retourBureau(
                            contexte,
                            repli: Routes.enseignantProfil,
                          ),
                        ),
                  ),
                  // Les details du Compte, en routes.
                  GoRouteSure(
                    path: 'identite',
                    builder: (BuildContext _, GoRouterState _) => PageDifferee(
                      cle: 'd_profil_enseignant_page',
                      charger: d_profil_enseignant_page.loadLibrary,
                      construire: () => d_profil_enseignant_page
                          .SousPageCompteEnseignant.identite(),
                    ),
                  ),
                  // Une seule page pour les contrats, commune a tous.
                  GoRouteSure(
                    path: 'contrats',
                    redirect: (BuildContext _, GoRouterState _) =>
                        Routes.compteContrat,
                  ),
                  GoRouteSure(
                    path: 'publication',
                    builder: (BuildContext _, GoRouterState _) => PageDifferee(
                      cle: 'd_profil_enseignant_page',
                      charger: d_profil_enseignant_page.loadLibrary,
                      construire: () => d_profil_enseignant_page
                          .SousPageCompteEnseignant.publication(),
                    ),
                  ),
                ],
              ),
              // Les disponibilites quittent la barre ; « Mes disponibilites »
              // s'ouvre depuis Compte, une pose de sa branche (meme adresse).
              GoRouteSure(
                path: Routes.enseignantCreneaux,
                builder: (BuildContext _, GoRouterState _) => PageDifferee(
                  cle: 'd_creneaux_page',
                  charger: d_creneaux_page.loadLibrary,
                  construire: () => d_creneaux_page.CreneauxPage(),
                ),
              ),
              // Mes revenus : une pose de la branche Profil, ou elle s'ouvre ;
              // la barre garde Profil actif. Ouverte depuis Aujourd'hui, le
              // retour y ramene.
              GoRouteSure(
                path: Routes.enseignantRevenus,
                builder: (BuildContext contexte, GoRouterState etat) =>
                    PageDifferee(
                      cle: 'd_revenus_enseignant_page',
                      charger: d_revenus_enseignant_page.loadLibrary,
                      construire: () =>
                          d_revenus_enseignant_page.RevenusEnseignantPage(
                            onRetour:
                                etat.uri.queryParameters['depuis'] ==
                                    Routes.origineJournee
                                ? () => retourBureau(
                                    contexte,
                                    repli: Routes.enseignantJournee,
                                  )
                                : null,
                          ),
                    ),
              ),
            ],
          ),
        ],
      ),

      // Les quatre poses de l'enseignant, HORS de la coquille et c'est le point
      // : la barre de l'enseignant en tient quatre destinations, et le cahier
      // est l'ecran de sortie de seance, sans barre qui offrirait de partir
      // ailleurs. Une pose s'atteint depuis un ecran puis se quitte.
      //
      // La forme des chemins est ecrite ici avec ses parametres, et calculee
      // ailleurs par `Routes.pointSeancePour`, `groupePour` et `revuePour` : les
      // deux doivent rester d'accord, et `test/router/redirection_test.dart`
      // mesure les deux cotes -- que chaque constructeur produise bien un
      // chemin sous `/enseignant`, et qu'un tuteur qui le demande reparte chez
      // lui.
      GoRouteSure(
        path: Routes.enseignantBienvenue,
        builder: (BuildContext _, GoRouterState _) =>
            const BienvenueEnseignantPage(),
      ),
      // Q-2 = a : la page du contrat, ouverte seulement quand l'enseignant
      // doit signer la nouvelle version (`deciderRedirection`).
      GoRouteSure(
        path: Routes.enseignantContrat,
        builder: (BuildContext _, GoRouterState _) => const ContratPage(),
      ),
      // La ville du tuteur et de l'enseignant.
      GoRouteSure(
        path: Routes.ville,
        builder: (BuildContext _, GoRouterState _) => const VillePage(),
      ),
      // Le point de fin de seance, ouvert depuis la fin de la salle et depuis «
      // A terminer ».
      GoRouteSure(
        path: '${Routes.enseignantSeance}/:seanceId/point',
        builder: (BuildContext _, GoRouterState etat) => _CoquilleSecondaire(
          chemin: etat.uri.path,
          child: PageDifferee(
            cle: 'd_point_seance_page',
            charger: d_point_seance_page.loadLibrary,
            construire: () => d_point_seance_page.PointSeancePage(
              seanceId: etat.pathParameters['seanceId'] ?? '',
            ),
          ),
        ),
      ),
      // L'adresse de l'ancien cahier : un lien ou un onglet garde mene au point.
      GoRouteSure(
        path: '${Routes.enseignantSeance}/:seanceId/cahier',
        redirect: (BuildContext _, GoRouterState etat) => etat.uri
            .replace(
              path: Routes.pointSeancePour(
                etat.pathParameters['seanceId'] ?? '',
              ),
            )
            .toString(),
      ),
      GoRouteSure(
        path: '${Routes.enseignantGroupe}/:groupeId',
        builder: (BuildContext _, GoRouterState etat) => _CoquilleSecondaire(
          chemin: etat.uri.path,
          child: PageDifferee(
            cle: 'd_fiche_groupe_page',
            charger: d_fiche_groupe_page.loadLibrary,
            construire: () => d_fiche_groupe_page.FicheGroupePage(
              groupeId: etat.pathParameters['groupeId'] ?? '',
              // Toute la ligne d'un eleve ouvre sa fiche.
              onOuvrirEleve: d_fiche_groupe_page.FicheGroupePage.ficheEleve,
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: '${Routes.enseignantGroupe}/:groupeId/revue',
        builder: (BuildContext _, GoRouterState etat) => _CoquilleSecondaire(
          chemin: etat.uri.path,
          child: PageDifferee(
            cle: 'd_revue_groupe_page',
            charger: d_revue_groupe_page.loadLibrary,
            construire: () => d_revue_groupe_page.RevueGroupePage(
              groupeId: etat.pathParameters['groupeId'] ?? '',
            ),
          ),
        ),
      ),
      // Publier une annonce de Classe.
      GoRouteSure(
        path: '${Routes.enseignantGroupe}/:groupeId/annonce',
        builder: (BuildContext _, GoRouterState etat) => _CoquilleSecondaire(
          chemin: etat.uri.path,
          child: PageDifferee(
            cle: 'd_publier_annonce_classe_page',
            charger: d_publier_annonce_classe_page.loadLibrary,
            construire: () =>
                d_publier_annonce_classe_page.PublierAnnonceClassePage(
                  groupeId: _parametre(etat, 'groupeId'),
                ),
          ),
        ),
      ),

      // Controleur : la seconde etape de connexion (TOTP, L1-10), hors de la
      // coquille : le routeur n'ouvre rien d'autre tant qu'elle est requise.
      GoRouteSure(
        path: Routes.mfaControleur,
        builder: (BuildContext _, GoRouterState _) => const MfaControleurPage(),
      ),

      // Controleur : quatre destinations, Controle, Historique, Echanges,
      // Compte (C13, document 08 du 27/09/2026, qui remplace « une seule
      // destination, sans barre »). Les trois premieres sont les branches,
      // dans l'ordre de `destinationsPour(AppRole.controller)` ; Compte est
      // `/compte`, partage, rejoint par `go`. `CTR-02`, la salle, vit hors de
      // l'arbre et sans barre (ADR-005).
      StatefulShellRoute.indexedStack(
        builder:
            (BuildContext _, GoRouterState etat, StatefulNavigationShell n) =>
                SelectionSiVisible(
                  child: _CoquilleNavigation(
                    role: AppRole.controller,
                    navigationShell: n,
                    chemin: etat.uri.path,
                    depuis: etat.uri.queryParameters['depuis'],
                  ),
                ),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.controleur,
                builder: (BuildContext _, GoRouterState _) =>
                    const ControleControleurPage(),
              ),
              // Les notifications de la cloche du controleur, la
              // `NotificationsPage` existante, pose de la branche Controle.
              GoRouteSure(
                path: Routes.controleurNotifications,
                builder: (BuildContext contexte, GoRouterState _) =>
                    NotificationsPage(
                      // La page d'ou l'on a ouvert la cloche.
                      onRetour: () =>
                          retourBureau(contexte, repli: Routes.controleur),
                    ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.controleurHistorique,
                builder: (BuildContext _, GoRouterState _) => PageDifferee(
                  cle: 'd_historique_controleur_page',
                  charger: d_historique_controleur_page.loadLibrary,
                  construire: () =>
                      d_historique_controleur_page.HistoriqueControleurPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.controleurEchanges,
                builder: (BuildContext _, GoRouterState etat) => PageDifferee(
                  cle: 'd_echanges_controleur_page',
                  charger: d_echanges_controleur_page.loadLibrary,
                  construire: () =>
                      d_echanges_controleur_page.EchangesControleurPage(
                        missionOuverte: etat.uri.queryParameters['mission'],
                      ),
                ),
              ),
            ],
          ),
        ],
      ),

      // Admin. Huit domaines, routes NESTED par domaine. Chaque route porte son
      // domaine explicitement, comme `_CoquilleSecondaire` portait deja son
      // role -- ni l'un ni l'autre ne devine depuis le chemin courant.
      // Direction n'a **aucune route ici** : l'audit interdit une page
      // construite pour un domaine sans fonction reelle (`AdminDomaine.chemin`
      // y est nul, `AdminShell` le rend inerte).
      GoRouteSure(
        path: Routes.admin,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.accueil,
          child: PageDifferee(
            cle: 'd_tableau_de_bord_page',
            charger: d_tableau_de_bord_page.loadLibrary,
            construire: () => d_tableau_de_bord_page.TableauDeBordPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminAlertes,
        builder: (BuildContext _, GoRouterState _) => const _CoquilleAdmin(
          domaine: AdminDomaine.accueil,
          sousPage: true,
          child: AlertesPage(),
        ),
      ),
      // La racine du domaine Operations n'est pas une page : elle renvoie a
      // sa fonction primaire, jamais une seconde implementation. Groupes en
      // est la fonction primaire depuis le pivot du 19 septembre 2026
      // (migration `0017`) : c'est le noyau du produit, l'Attribution et les
      // Demandes restent des fonctions secondaires atteignables depuis
      // l'Accueil.
      // V1-MENAGE : l'Espace de traitement n'existe plus ; la racine mene aux
      // Offres, premiere page d'Operations dans la barre.
      GoRouteSure(
        path: Routes.adminOperations,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminOperationsCommunications,
      ),
      // G3 bis : l'Espace de traitement n'etait qu'une file de renvoi vers les
      // dossiers et les demandes ; son ancienne adresse ouvre la page
      // Inscriptions (V1-MENAGE).
      GoRouteSure(
        path: Routes.adminOperationsTraitement,
        redirect: (BuildContext _, GoRouterState _) =>
            RoutesGestionEleves.inscriptions,
      ),
      // CL-E1 : les anciennes adresses des pages du domaine Classes redirigent
      // POUR TOUJOURS vers les nouvelles (`/admin/classes` et ses sous-pages) :
      // des notifications deja ecrites en base portent les anciennes adresses.
      // La requete est gardee ; `?etat=attente` (le tableau de pilotage)
      // devient la vue « Sans enseignant ».
      GoRouteSure(
        path: Routes.adminOperationsGroupesAncienne,
        redirect: (BuildContext _, GoRouterState etat) {
          final Map<String, String> q = <String, String>{
            ...etat.uri.queryParameters,
          };
          if (q.remove('etat') == 'attente') q['vue'] = 'sans_enseignant';
          return Uri(
            path: Routes.adminOperationsGroupes,
            queryParameters: q.isEmpty ? null : q,
          ).toString();
        },
      ),
      GoRouteSure(
        path: '${Routes.adminOperationsGroupesAncienne}/:groupeId',
        redirect: (BuildContext _, GoRouterState etat) =>
            Routes.adminOperationsGroupePour(etat.pathParameters['groupeId']!),
      ),
      // Puis CL-E2 : le pilotage par horaire est la vue « Par horaire » de la
      // page Classes.
      GoRouteSure(
        path: Routes.adminOperationsPilotage,
        redirect: (BuildContext _, GoRouterState _) =>
            '${Routes.adminOperationsGroupes}?vue=par_horaire',
      ),
      GoRouteSure(
        path: Routes.adminOperationsRegroupementsAncienne,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminOperationsDemandesCreneaux,
      ),
      GoRouteSure(
        path: Routes.adminOperationsOffresNouvelleAncienne,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminOperationsOffresNouvelle,
      ),
      GoRouteSure(
        path: Routes.adminOperationsOffresAncienne,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminOperationsOffres,
      ),
      GoRouteSure(
        path: Routes.adminOperationsPlanningAncienne,
        redirect: (BuildContext _, GoRouterState etat) => Uri(
          path: Routes.adminOperationsPlanning,
          queryParameters: etat.uri.queryParameters.isEmpty
              ? null
              : etat.uri.queryParameters,
        ).toString(),
      ),
      // La vitrine en chiffres, atteinte par le dernier sous-lien d'Operations
      // et par la recherche de la barre superieure.
      GoRouteSure(
        path: Routes.adminOperationsChiffres,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.operations,
          child: PageDifferee(
            cle: 'd_chiffres_page',
            charger: d_chiffres_page.loadLibrary,
            construire: () => d_chiffres_page.ChiffresAcademiePage(),
          ),
        ),
      ),
      // Les commentaires du guide de l'enseignant, lus et repondus par la
      // direction.
      GoRouteSure(
        path: Routes.adminOperationsGuide,
        builder: (BuildContext _, GoRouterState _) => const _CoquilleAdmin(
          domaine: AdminDomaine.operations,
          child: CommentairesGuidePage(),
        ),
      ),
      // Le planning de la semaine, atteint depuis l'Accueil.
      GoRouteSure(
        path: Routes.adminOperationsPlanning,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.classes,
          child: PageDifferee(
            cle: 'd_planning_page',
            charger: d_planning_page.loadLibrary,
            construire: () => d_planning_page.PlanningPage(),
          ),
        ),
      ),
      // CY-E1 : « Demandes de creneaux » remplace « Demandes et regles » ;
      // l'ancienne adresse y mene (une page par chose).
      GoRouteSure(
        path: Routes.adminOperationsDemandesCreneaux,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.classes,
          child: PageDifferee(
            cle: 'd_demandes_creneaux_page',
            charger: d_demandes_creneaux_page.loadLibrary,
            construire: () => d_demandes_creneaux_page.DemandesCreneauxPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminOperationsDemandes,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminOperationsDemandesCreneaux,
      ),
      // CY-E2 : une demande en entier (G8, une ligne).
      ...routesDemandesCreneaux(
        (Widget p) => _CoquilleAdmin(domaine: AdminDomaine.classes, child: p),
      ),
      // L'Administration des communications, sous Operations (QUESTIONS Q4),
      // jamais un neuvieme domaine. Trois onglets pairs
      // (`ongletsCommunications`) ; la racine renvoie au premier.
      GoRouteSure(
        path: Routes.adminOperationsCommunications,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminCommunicationsAnnonces,
      ),
      GoRouteSure(
        path: Routes.adminCommunicationsAnnonces,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.operations,
          child: PageDifferee(
            cle: 'd_administration_communications_page',
            charger: d_administration_communications_page.loadLibrary,
            construire: () =>
                d_administration_communications_page.AdministrationCommunicationsPage(
                  onglet: d_administration_communications_page
                      .OngletCommunications
                      .annonces,
                ),
          ),
        ),
      ),
      // Sans serveur de moderation, l'onglet n'existe pas.
      GoRouteSure(
        path: Routes.adminCommunicationsModeration,
        redirect: (BuildContext contexte, GoRouterState _) =>
            ProviderScope.containerOf(
              contexte,
              listen: false,
            ).read(moderationOuverteProvider)
            ? null
            : Routes.adminCommunicationsAnnonces,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.operations,
          child: PageDifferee(
            cle: 'd_administration_communications_page',
            charger: d_administration_communications_page.loadLibrary,
            construire: () =>
                d_administration_communications_page.AdministrationCommunicationsPage(
                  onglet: d_administration_communications_page
                      .OngletCommunications
                      .moderation,
                ),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminCommunicationsMessages,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.operations,
          child: PageDifferee(
            cle: 'd_messages_admin',
            charger: d_messages_admin.loadLibrary,
            construire: () => d_messages_admin.MessagesAdminPage(),
          ),
        ),
        routes: <RouteBase>[
          GoRouteSure(
            path: ':filId',
            builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
              domaine: AdminDomaine.operations,
              child: PageDifferee(
                cle: 'd_messages_admin',
                charger: d_messages_admin.loadLibrary,
                construire: () => d_messages_admin.MessagesAdminPage(
                  filId: _parametre(etat, 'filId'),
                ),
              ),
            ),
          ),
        ],
      ),
      // La cloche de l'en-tete admin ouvre la `NotificationsPage` existante,
      // transverse aux domaines (aucun domaine actif).
      GoRouteSure(
        path: Routes.adminNotifications,
        builder: (BuildContext contexte, GoRouterState _) => _CoquilleAdmin(
          domaine: null,
          notificationsOuvertes: true,
          // H19-G (direction S2-8) : la page d'ou l'on a ouvert la cloche ;
          // l'Accueil seulement apres un lien direct.
          child: NotificationsPage(
            onRetour: () => retourBureau(contexte, repli: Routes.admin),
          ),
        ),
      ),
      // Le Studio d'une personne invitee : a faire, une tache, les aides. La
      // direction qui tape cette adresse ouvre sa page de suivi.
      GoRouteSure(
        path: Routes.adminStudio,
        redirect: (BuildContext c, GoRouterState _) =>
            _estLaDirection(c) ? RoutesGestionEleves.studio : null,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: null,
          child: PageDifferee(
            cle: 'd_studio_a_faire',
            charger: d_studio_a_faire.loadLibrary,
            construire: () => d_studio_a_faire.AFairePage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminStudioRessources,
        redirect: (BuildContext c, GoRouterState _) =>
            _estLaDirection(c) ? RoutesGestionEleves.studio : null,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: null,
          child: PageDifferee(
            cle: 'd_studio_ressources',
            charger: d_studio_ressources.loadLibrary,
            construire: () => d_studio_ressources.RessourcesStudioPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminStudioTache,
        redirect: (BuildContext c, GoRouterState _) =>
            _estLaDirection(c) ? RoutesGestionEleves.studio : null,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: null,
          child: PageDifferee(
            cle: 'd_studio_tache',
            charger: d_studio_tache.loadLibrary,
            construire: () => d_studio_tache.TacheStudioPage(
              key: ValueKey<String>(etat.uri.path),
              reference: _parametre(etat, 'reference'),
            ),
          ),
        ),
      ),
      // CY-E1 : « A ouvrir » est fondue dans « Demandes de creneaux » (vue
      // Par creneau) ; son adresse y mene.
      GoRouteSure(
        path: Routes.adminOperationsRegroupements,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminOperationsDemandesCreneaux,
      ),
      // Les offres vitrine (creer, publier, retirer), atteintes depuis
      // l'Accueil comme les Classes a ouvrir.
      GoRouteSure(
        path: Routes.adminOperationsOffres,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.classes,
          child: PageDifferee(
            cle: 'd_admin_offres_page',
            charger: d_admin_offres_page.loadLibrary,
            construire: () => d_admin_offres_page.AdminOffresPage(),
          ),
        ),
      ),
      // TRANSITIONS : « Nouvelle offre », une page du routeur (descente du
      // catalogue, retour du navigateur), plus une page poussee a la main. Elle
      // rend `true` a la page des offres quand elle cree.
      GoRouteSure(
        path: Routes.adminOperationsOffresNouvelle,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.classes,
          child: PageDifferee(
            cle: 'd_nouvelle_offre_page',
            charger: d_nouvelle_offre_page.loadLibrary,
            construire: () => d_nouvelle_offre_page.NouvelleOffrePage(),
          ),
        ),
      ),
      // CL-E2 : la page Classes, premiere entree du domaine Classes. `?vue=`
      // choisit la vue (dont `par_horaire`), `?aff=` la presentation (liste ou
      // grille), `?q=` la recherche.
      GoRouteSure(
        path: Routes.adminOperationsGroupes,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.classes,
          child: PageDifferee(
            cle: 'd_classes_page',
            charger: d_classes_page.loadLibrary,
            construire: () => d_classes_page.ClassesPage(
              vueInitiale: etat.uri.queryParameters['vue'],
              presentationInitiale: etat.uri.queryParameters['aff'],
              rechercheInitiale: etat.uri.queryParameters['q'] ?? '',
            ),
          ),
        ),
      ),
      // CL-E2 : la projection sur grand ecran, une page sans coquille (ni barre
      // laterale ni barre du haut). Avant la fiche : « projection » n'est pas
      // l'identifiant d'une classe.
      GoRouteSure(
        path: Routes.adminClassesProjection,
        builder: (BuildContext _, GoRouterState _) => PageDifferee(
          cle: 'd_classes_projection',
          charger: d_classes_projection.loadLibrary,
          construire: () => d_classes_projection.ProjectionClassesPage(),
        ),
      ),
      // La fiche d'une classe, une page au-dessus de la liste, qui garde son
      // etat au retour. Declaree apres les pages statiques de
      // `/admin/classes/...` (a-ouvrir, seances, creneaux).
      GoRouteSure(
        path: Routes.adminOperationsGroupePourMotif,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.classes,
          child: PageDifferee(
            cle: 'd_groupes_page',
            charger: d_groupes_page.loadLibrary,
            construire: () => d_groupes_page.FicheClasseAdminPage(
              groupeId: etat.pathParameters['groupeId']!,
              classe: etat.extra is classes_admin.ClasseListee
                  ? etat.extra! as classes_admin.ClasseListee
                  : null,
            ),
          ),
        ),
      ),
      // Les liens de collecte et la moderation des avis, atteints depuis
      // l'Accueil comme les offres.
      GoRouteSure(
        path: Routes.adminOperationsAvis,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.operations,
          child: PageDifferee(
            cle: 'd_avis_page',
            charger: d_avis_page.loadLibrary,
            construire: () => d_avis_page.AvisAdminPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminOperationsLiens,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.operations,
          child: PageDifferee(
            cle: 'd_liens_page',
            charger: d_liens_page.loadLibrary,
            construire: () => d_liens_page.LiensPromotionPage(),
          ),
        ),
      ),
      // Ecrire un e-mail, suivre la file d'envoi et voir les adresses d'envoi,
      // atteints depuis l'Accueil comme les avis.
      GoRouteSure(
        path: Routes.adminOperationsCourriels,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.operations,
          child: PageDifferee(
            cle: 'd_courriels_page',
            charger: d_courriels_page.loadLibrary,
            construire: () => d_courriels_page.CourrielsAdminPage(),
          ),
        ),
      ),
      // La page Inscriptions et le dossier d'une demande, en page. Capacite
      // exigee : `inscriptions.voir`, sinon retour a `/admin`.
      GoRouteSure(
        path: RoutesGestionEleves.inscriptions,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.inscriptions,
          child: GardeCapacite(
            capacite: CapaciteDirection.inscriptionsVoir,
            child: PageDifferee(
              cle: 'd_inscriptions_page',
              charger: d_inscriptions_page.loadLibrary,
              construire: () => d_inscriptions_page.InscriptionsPage(
                vue: VueArrivees.depuis(etat.uri.queryParameters['vue']),
                recherche: etat.uri.queryParameters['q'] ?? '',
                type: switch (etat.uri.queryParameters['type']) {
                  'famille' => PopulationAdmission.famille,
                  'eleve_adulte' => PopulationAdmission.eleveAdulte,
                  _ => null,
                },
              ),
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: RoutesGestionEleves.inscription,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.inscriptions,
          sousPage: true,
          child: GardeCapacite(
            capacite: CapaciteDirection.inscriptionsVoir,
            child: PageDifferee(
              cle: 'd_dossier_inscription_page',
              charger: d_dossier_inscription_page.loadLibrary,
              construire: () =>
                  d_dossier_inscription_page.DossierInscriptionPage(
                    reference: etat.pathParameters['reference'] ?? '',
                    vue: VueArrivees.depuis(etat.uri.queryParameters['vue']),
                    recherche: etat.uri.queryParameters['q'] ?? '',
                  ),
            ),
          ),
        ),
      ),
      // Remplacee par « Inscriptions » (G3) : l'ancienne adresse redirige
      // (adresses des notifications deja envoyees comprises) ; la page est
      // supprimee (V1-MENAGE).
      GoRouteSure(
        path: Routes.adminPersonnesAdmissions,
        redirect: (BuildContext _, GoRouterState etat) {
          // L2 des listes : « Voir la demande » depuis Comptes passe la
          // demande a montrer en `extra` ; la recherche suit dans l'adresse.
          final Object? ouvrir = etat.extra;
          final Map<String, String> requete = <String, String>{
            'vue': VueArrivees.toutes.code,
            if (ouvrir is DemandeAdmissionAOuvrir) ...<String, String>{
              if (ouvrir.recherche.trim().isNotEmpty)
                'q': ouvrir.recherche.trim(),
              'type': ouvrir.population.valeurSql,
            },
          };
          return Uri(
            path: RoutesGestionEleves.inscriptions,
            queryParameters: requete,
          ).toString();
        },
      ),
      // Les demandes de suppression de compte.
      GoRouteSure(
        path: Routes.adminPersonnesSuppressions,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          child: PageDifferee(
            cle: 'd_suppressions_page',
            charger: d_suppressions_page.loadLibrary,
            construire: () => d_suppressions_page.SuppressionsPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPersonnesReprises,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          child: PageDifferee(
            cle: 'd_reprises_page',
            charger: d_reprises_page.loadLibrary,
            construire: () => d_reprises_page.ReprisesPage(),
          ),
        ),
      ),
      // L'import des inscriptions actuelles.
      GoRouteSure(
        path: Routes.adminPersonnesImport,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.inscriptions,
          child: PageDifferee(
            cle: 'd_import_inscriptions_page',
            charger: d_import_inscriptions_page.loadLibrary,
            construire: () =>
                d_import_inscriptions_page.ImportInscriptionsPage(),
          ),
        ),
      ),
      // La file des candidatures, au rang de l'ancien onglet Invitations.
      GoRouteSure(
        path: Routes.adminPersonnesCandidatures,
        builder: (BuildContext contexte, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_candidatures_page',
            charger: d_candidatures_page.loadLibrary,
            construire: () => d_candidatures_page.CandidaturesPage(
              // BE-LISTE : filtre, tri, page et recherche dans l'adresse.
              requete: etat.uri.queryParameters,
              ouvrirCandidature: (LigneCandidature ligne) =>
                  GoRouter.of(contexte).push<void>(
                    // BE-SUIVANT : le dossier recoit le filtre et le tri de la
                    // liste, pour passer au suivant dans la meme file.
                    Routes.adminPersonnesCandidaturePour(
                      ligne.reference,
                      fileDeLaListe: etat.uri.queryParameters,
                    ),
                    extra: ligne.id,
                  ),
            ),
          ),
        ),
      ),
      // La liste des enseignants, pour toute leur vie.
      GoRouteSure(
        path: Routes.adminPersonnesEnseignants,
        builder: (BuildContext contexte, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_enseignants_page',
            charger: d_enseignants_page.loadLibrary,
            construire: () => d_enseignants_page.EnseignantsPage(
              // H19-G (S3-1) : le dossier garde son origine dans l'adresse ;
              // apres un rechargement, son parent reste cette liste.
              ouvrirCandidature: (LigneCandidature ligne) =>
                  GoRouter.of(contexte).push<void>(
                    Routes.adminPersonnesCandidaturePour(
                      ligne.reference,
                      depuisEnseignants: true,
                    ),
                    extra: ligne.id,
                  ),
            ),
          ),
        ),
      ),
      ...routesCandidatsFlux(
        (Widget p) => _CoquilleAdmin(domaine: AdminDomaine.equipe, child: p),
      ),
      GoRouteSure(
        path: Routes.adminPersonnesCreneauxEntretien,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_creneaux_entretien_page',
            charger: d_creneaux_entretien_page.loadLibrary,
            construire: () => d_creneaux_entretien_page.CreneauxEntretienPage(),
          ),
        ),
      ),
      // Filtres dans l'adresse ; une ligne ouvre le dossier, empile : le retour
      // ramene ici, filtres gardes.
      GoRouteSure(
        path: Routes.adminPersonnesTravailPraxis,
        builder: (BuildContext contexte, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_travail_praxis_page',
            charger: d_travail_praxis_page.loadLibrary,
            construire: () => d_travail_praxis_page.TravailPraxisPage(
              requete: etat.uri.queryParameters,
              ouvrirDossier: (String reference) => GoRouter.of(contexte)
                  .push<void>(Routes.adminPersonnesCandidaturePour(reference)),
            ),
          ),
        ),
      ),
      // Une candidature ouverte par sa reference `CAND-…`.
      GoRouteSure(
        path: Routes.adminPersonnesCandidature,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_candidature_page',
            charger: d_candidature_page.loadLibrary,
            construire: () => d_candidature_page.CandidatureDirectionPage(
              reference: etat.pathParameters['reference'] ?? '',
              identifiant: etat.extra is String ? etat.extra as String : null,
              // BE-SUIVANT : la file d'ou l'on vient (filtre, tri).
              requete: etat.uri.queryParameters,
            ),
          ),
        ),
      ),
      // La fiche d'un eleve, lue par la direction. Chemin distinct de
      // `candidatures/:reference` (aucune collision) ; l'identifiant est une
      // demande, le serveur decide. L'ancienne adresse de la fiche renvoie vers
      // la nouvelle.
      GoRouteSure(
        path: Routes.adminPersonnesEleve,
        redirect: (BuildContext _, GoRouterState etat) =>
            RoutesGestionEleves.elevePour(etat.pathParameters['eleveId'] ?? ''),
      ),
      // Le dossier d'un eleve, lu par la direction : la page existante.
      GoRouteSure(
        path: RoutesGestionEleves.eleve,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          child: GardeCapacite(
            capacite: CapaciteDirection.elevesVoir,
            child: PageDifferee(
              cle: 'd_fiche_eleve_direction_page',
              charger: d_fiche_eleve_direction_page.loadLibrary,
              construire: () =>
                  d_fiche_eleve_direction_page.FicheEleveDirectionPage(
                    eleveId: etat.pathParameters['eleveId'] ?? '',
                  ),
            ),
          ),
        ),
      ),
      // La fiche d'un eleve a imprimer ou a partager, ouverte depuis son
      // dossier ; la page n'ecrit rien.
      GoRouteSure(
        path: RoutesGestionEleves.ficheEleve,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          child: GardeCapacite(
            capacite: CapaciteDirection.elevesVoir,
            child: PageDifferee(
              cle: 'd_fiche_partage_page',
              charger: d_fiche_partage_page.loadLibrary,
              construire: () => d_fiche_partage_page.FichePartagePage(
                eleveId: etat.pathParameters['eleveId'] ?? '',
              ),
            ),
          ),
        ),
      ),
      // La liste des eleves : `?vue=a_placer`, `demandes`, `en_pause`, `partis`...
      // (`sans_classe` reste lue) ; `?q=` la recherche ; `?volet=` un apercu.
      GoRouteSure(
        path: RoutesGestionEleves.eleves,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          child: GardeCapacite(
            capacite: CapaciteDirection.elevesVoir,
            child: PageDifferee(
              cle: 'd_eleves_page',
              charger: d_eleves_page.loadLibrary,
              construire: () => d_eleves_page.ElevesPage(
                vueInitiale: d_eleves_page.ElevesPage.vueDeAdresse(
                  etat.uri.queryParameters['vue'],
                ),
                rechercheInitiale: etat.uri.queryParameters['q'] ?? '',
                voletInitial: etat.uri.queryParameters['volet'],
              ),
            ),
          ),
        ),
      ),
      // La liste des familles, et la page d'une famille (l'arbre, F5).
      GoRouteSure(
        path: RoutesGestionEleves.familles,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          child: GardeCapacite(
            capacite: CapaciteDirection.elevesVoir,
            child: PageDifferee(
              cle: 'd_familles_page',
              charger: d_familles_page.loadLibrary,
              construire: () => d_familles_page.FamillesPage(
                signalInitial: etat.uri.queryParameters['signal'],
              ),
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: RoutesGestionEleves.famille,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          child: GardeCapacite(
            capacite: CapaciteDirection.elevesVoir,
            child: PageDifferee(
              cle: 'd_famille_page',
              charger: d_famille_page.loadLibrary,
              construire: () => d_famille_page.FamillePage(
                foyerId: etat.pathParameters['foyerId'] ?? '',
              ),
            ),
          ),
        ),
      ),
      // G3 bis : l'ancienne page Equipe est fondue dans l'Equipe de la
      // direction (missions de recrutement comprises) ; son adresse y mene.
      GoRouteSure(
        path: Routes.adminPersonnesEquipe,
        redirect: (BuildContext _, GoRouterState _) =>
            RoutesGestionEleves.equipe,
      ),
      // V1-E-EQUIPE : l'equipe de la direction et la page d'un collaborateur et
      // les contacts masques, sous le domaine « Equipe » de la barre.
      GoRouteSure(
        path: RoutesGestionEleves.equipe,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_equipe_direction_page',
            charger: d_equipe_direction_page.loadLibrary,
            construire: () => d_equipe_direction_page.EquipeDirectionPage(
              inviterAuDepart:
                  etat.uri.queryParameters[RoutesGestionEleves
                      .parametreInviter] ==
                  '1',
              rechercheInitiale: etat.uri.queryParameters['q'],
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: RoutesGestionEleves.studio,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_studio_suivi',
            charger: d_studio_suivi.loadLibrary,
            construire: () => d_studio_suivi.SuiviStudioPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: RoutesGestionEleves.collaborateur,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_collaborateur_page',
            charger: d_collaborateur_page.loadLibrary,
            construire: () => d_collaborateur_page.CollaborateurPage(
              profilId: etat.pathParameters['profilId'] ?? '',
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: RoutesGestionEleves.carteMembre,
        builder: (BuildContext contexte, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          child: _carteMembre(
            () => retourBureau(contexte, repli: Routes.admin),
            personneId: etat.pathParameters['profilId'] ?? '',
            onFiche: (String id) =>
                contexte.push(RoutesGestionEleves.fichePour(id)),
          ),
        ),
      ),
      GoRouteSure(
        path: RoutesGestionEleves.contactsMasques,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.equipe,
          child: PageDifferee(
            cle: 'd_contacts_masques_page',
            charger: d_contacts_masques_page.loadLibrary,
            construire: () => d_contacts_masques_page.ContactsMasquesPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPersonnesInvitations,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.inscriptions,
          child: PageDifferee(
            cle: 'd_invitations_page',
            charger: d_invitations_page.loadLibrary,
            construire: () => d_invitations_page.InvitationsPage(),
          ),
        ),
      ),
      // La page « Personnes » doublait Candidatures et Enseignants ; elle est
      // supprimee, son adresse ouvre l'Equipe (les anciens onglets Eleves et
      // Familles, leurs pages).
      GoRouteSure(
        path: Routes.adminPersonnes,
        redirect: (BuildContext _, GoRouterState etat) =>
            switch (etat.uri.queryParameters['onglet']) {
              'eleves' => RoutesGestionEleves.eleves,
              'familles' => RoutesGestionEleves.familles,
              _ => RoutesGestionEleves.equipe,
            },
      ),
      GoRouteSure(
        path: Routes.adminPersonnesDossiers,
        // Le dossier vise depuis l'Accueil passe par `extra`, jamais par
        // l'URL : un identifiant de personne n'a rien a faire dans un
        // historique de navigateur (spec l.1933).
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.inscriptions,
          child: PageDifferee(
            cle: 'd_dossiers_page',
            charger: d_dossiers_page.loadLibrary,
            construire: () => d_dossiers_page.DossiersPage(
              profilId: switch (etat.extra) {
                final String id => id,
                _ => null,
              },
            ),
          ),
        ),
      ),
      // Sans cet ecran, l'administration n'avait aucun moyen de voir une
      // personne inscrite qui n'a pas encore depose sa piece : c'est le defaut
      // mesure le 18 septembre 2026.
      GoRouteSure(
        path: Routes.adminPersonnesComptes,
        // G3 bis : les vues Eleves et Familles de Comptes ne sont plus ; les
        // anciennes adresses (`?vue=` et l'ancien `?role=`) ouvrent les pages
        // qui les remplacent.
        redirect: (BuildContext _, GoRouterState etat) {
          final Map<String, String> q = etat.uri.queryParameters;
          if (q['vue'] == 'eleves' || q['role'] == 'student') {
            return RoutesGestionEleves.eleves;
          }
          if (q['vue'] == 'familles' || q['role'] == 'guardian') {
            return RoutesGestionEleves.familles;
          }
          // L'ancienne adresse des acces echus sans vue ouvrait une liste de
          // comptes alors que la tuile du tableau compte des familles : elle
          // ouvre la page Familles sur le meme signal
          // (`Routes.adminPersonnesComptesEchus`). Les acces echus d'une vue
          // d'equipe (`?vue=enseignants&filtre=echus`) restent ici.
          if (q['filtre'] == 'echus' && q['vue'] == null) {
            return Routes.adminPersonnesComptesEchus;
          }
          return null;
        },
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.elevesFamilles,
          // `?filtre=echus` ouvre la page sur les acces echus.
          child: PageDifferee(
            cle: 'd_comptes_page',
            charger: d_comptes_page.loadLibrary,
            construire: () => d_comptes_page.ComptesPage(
              echusSeulement: etat.uri.queryParameters['filtre'] == 'echus',
              // LISTES (30/10) : vue, etat et tri dans l'adresse (retour
              // arriere, lien partage).
              requete: etat.uri.queryParameters,
            ),
          ),
        ),
      ),
      // Domaine Pedagogie : cinq fonctions pairs, jamais une secondaire
      // atteinte seulement depuis l'Accueil comme Operations/Personnes --
      // voir `SousNavigationDomaine`. Diagnostics est la fonction primaire,
      // meme pattern que Groupes pour Operations : la file la plus
      // actionnable du domaine.
      GoRouteSure(
        path: Routes.adminPedagogie,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminPedagogieDiagnostics,
      ),
      GoRouteSure(
        path: Routes.adminPedagogieDiagnostics,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_diagnostics_page',
            charger: d_diagnostics_page.loadLibrary,
            construire: () => d_diagnostics_page.DiagnosticsPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPedagogieProgression,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_progression_page',
            charger: d_progression_page.loadLibrary,
            construire: () => d_progression_page.ProgressionPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPedagogieEvaluations,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_evaluations_page',
            charger: d_evaluations_page.loadLibrary,
            construire: () => d_evaluations_page.EvaluationsPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPedagogieCalendrier,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_calendrier_page',
            charger: d_calendrier_page.loadLibrary,
            construire: () => d_calendrier_page.CalendrierPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPedagogieBibliotheque,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_catalogue_page',
            charger: d_catalogue_page.loadLibrary,
            construire: () => d_catalogue_page.CataloguePage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPedagogieBibliothequeNouveau,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_import_page',
            charger: d_import_page.loadLibrary,
            construire: () => d_import_page.ImportPage(
              supportId: etat.uri.queryParameters['support'],
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: '${Routes.adminPedagogieBibliotheque}/:supportId/publication',
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_publication_page',
            charger: d_publication_page.loadLibrary,
            construire: () => d_publication_page.PublicationPage(
              supportId: _parametre(etat, 'supportId'),
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: '${Routes.adminPedagogieBibliotheque}/:supportId/attribution',
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_attribution_page',
            charger: d_attribution_page.loadLibrary,
            construire: () => d_attribution_page.AttributionSupportPage(
              supportId: _parametre(etat, 'supportId'),
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: '${Routes.adminPedagogieBibliotheque}/:supportId',
        builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_fiche_page',
            charger: d_fiche_page.loadLibrary,
            construire: () => d_fiche_page.FichePage(
              supportId: _parametre(etat, 'supportId'),
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPedagogieProgrammes,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_programmes_page',
            charger: d_programmes_page.loadLibrary,
            construire: () => d_programmes_page.ProgrammesPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminPedagogieQualite,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.pedagogie,
          child: PageDifferee(
            cle: 'd_qualite_page',
            charger: d_qualite_page.loadLibrary,
            construire: () => d_qualite_page.QualitePage(),
          ),
        ),
      ),
      // Domaine Finance : la racine EST la Vue globale (route canonique « Vue
      // d'ensemble » du contrat metier), jamais une redirection ; Politiques
      // commerciales est son onglet pair (`ongletsFinance()`). Tant que la Vue
      // globale n'a pas de serveur, la racine tombe sur Politiques
      // commerciales, un onglet qui repond.
      GoRouteSure(
        path: Routes.adminFinance,
        redirect: (BuildContext contexte, GoRouterState _) =>
            ProviderScope.containerOf(
              contexte,
              listen: false,
            ).read(vueGlobaleFinanceOuverteProvider)
            ? null
            : Routes.adminFinancePolitiques,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.finance,
          child: PageDifferee(
            cle: 'd_finance_page',
            charger: d_finance_page.loadLibrary,
            construire: () => d_finance_page.FinancePage(
              onglet: d_finance_page.OngletFinance.vueGlobale,
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminFinancePolitiques,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.finance,
          child: PageDifferee(
            cle: 'd_finance_page',
            charger: d_finance_page.loadLibrary,
            construire: () => d_finance_page.FinancePage(
              onglet: d_finance_page.OngletFinance.politiques,
            ),
          ),
        ),
      ),
      // Reserve et delegation : le troisieme onglet du meme domaine, jamais un
      // second systeme Finance. Sans ses deux serveurs, l'onglet n'existe pas.
      GoRouteSure(
        path: Routes.adminFinanceReserveDelegation,
        redirect: (BuildContext contexte, GoRouterState _) =>
            ProviderScope.containerOf(
              contexte,
              listen: false,
            ).read(reserveDelegationOuverteProvider)
            ? null
            : Routes.adminFinancePolitiques,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.finance,
          child: PageDifferee(
            cle: 'd_finance_page',
            charger: d_finance_page.loadLibrary,
            construire: () => d_finance_page.FinancePage(
              onglet: d_finance_page.OngletFinance.reserveDelegation,
            ),
          ),
        ),
      ),
      // A valider : le quatrieme onglet du meme domaine.
      GoRouteSure(
        path: Routes.adminFinanceAValider,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.finance,
          child: PageDifferee(
            cle: 'd_finance_page',
            charger: d_finance_page.loadLibrary,
            construire: () => d_finance_page.FinancePage(
              onglet: d_finance_page.OngletFinance.aValider,
            ),
          ),
        ),
      ),
      // Paiements : le cinquieme onglet du meme domaine.
      GoRouteSure(
        path: Routes.adminFinancePaiements,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.finance,
          child: PageDifferee(
            cle: 'd_finance_page',
            charger: d_finance_page.loadLibrary,
            construire: () => d_finance_page.FinancePage(
              onglet: d_finance_page.OngletFinance.paiements,
            ),
          ),
        ),
      ),
      // Paie des enseignants : le sixieme onglet, et son detail, dans l'espace
      // de la direction, jamais sous `/comptable`.
      GoRouteSure(
        path: Routes.adminFinancePaie,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.finance,
          child: PageDifferee(
            cle: 'd_finance_page',
            charger: d_finance_page.loadLibrary,
            construire: () => d_finance_page.FinancePage(
              onglet: d_finance_page.OngletFinance.paie,
            ),
          ),
        ),
        routes: <RouteBase>[
          GoRouteSure(
            path: 'obligation/:obligationId',
            builder: (BuildContext _, GoRouterState etat) => _CoquilleAdmin(
              domaine: AdminDomaine.finance,
              child: PageDifferee(
                cle: 'd_detail_paiement_page',
                charger: d_detail_paiement_page.loadLibrary,
                construire: () =>
                    d_detail_paiement_page.DetailPaiementPage.direction(
                      obligationId: _parametre(etat, 'obligationId'),
                    ),
              ),
            ),
          ),
        ],
      ),
      // Les reglages : un accueil court, une page par rubrique, et les derniers
      // changements. Les anciennes pages (Regles, Fonctionnalites, Conservation
      // des donnees) y menent.
      GoRouteSure(
        path: Routes.adminConfiguration,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.configuration,
          child: PageDifferee(
            cle: 'd_reglages_page',
            charger: d_reglages_page.loadLibrary,
            construire: () => d_reglages_page.ReglagesPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminConfigurationRubriqueMotif,
        builder: (BuildContext contexte, GoRouterState etat) => _CoquilleAdmin(
          domaine: AdminDomaine.configuration,
          child: PageDifferee(
            cle: 'd_rubrique_reglages_page',
            charger: d_rubrique_reglages_page.loadLibrary,
            construire: () => d_rubrique_reglages_page.RubriqueReglagesPage(
              rubrique:
                  RubriqueReglages.values
                      .asNameMap()[etat.pathParameters['rubrique']] ??
                  RubriqueReglages.classes,
              onRetour: () =>
                  retourBureau(contexte, repli: Routes.adminConfiguration),
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminConfigurationChangements,
        builder: (BuildContext contexte, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.configuration,
          child: PageDifferee(
            cle: 'd_reglages_page',
            charger: d_reglages_page.loadLibrary,
            construire: () => d_reglages_page.ChangementsReglagesPage(
              onRetour: () =>
                  retourBureau(contexte, repli: Routes.adminConfiguration),
            ),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminConfigurationWhatsapp,
        builder: (BuildContext contexte, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.configuration,
          child: PageDifferee(
            cle: 'd_modeles_whatsapp_page',
            charger: d_modeles_whatsapp_page.loadLibrary,
            construire: () => d_modeles_whatsapp_page.ModelesWhatsappPage(
              onRetour: () => retourBureau(
                contexte,
                repli: Routes.reglagesRubrique(RubriqueReglages.messages.name),
              ),
            ),
          ),
        ),
      ),
      for (final (String ancienne, RubriqueReglages? rubrique)
          in const <(String, RubriqueReglages?)>[
            ('regles', null),
            ('fonctionnalites', RubriqueReglages.classes),
            ('conservation-donnees', RubriqueReglages.securite),
          ])
        GoRouteSure(
          path: '${Routes.adminConfiguration}/$ancienne',
          redirect: (BuildContext _, GoRouterState _) => rubrique == null
              ? Routes.adminConfiguration
              : Routes.reglagesRubrique(rubrique.name),
        ),
      // Les lieux de priere des enseignants, atteints depuis les reglages (la
      // direction pose le lieu, le serveur calcule).
      GoRouteSure(
        path: Routes.adminConfigurationPriere,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.configuration,
          child: PageDifferee(
            cle: 'd_lieux_priere_page',
            charger: d_lieux_priere_page.loadLibrary,
            construire: () => d_lieux_priere_page.LieuxPrierePage(),
          ),
        ),
      ),
      // Pas de redirect, la capacite arrive de facon asynchrone ; la garde est
      // dans la page (accesRefuse / indisponible).
      GoRouteSure(
        path: Routes.adminConfigurationPolitiqueRevueKyc,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.configuration,
          child: PageDifferee(
            cle: 'd_politique_revue_kyc_page',
            charger: d_politique_revue_kyc_page.loadLibrary,
            construire: () =>
                d_politique_revue_kyc_page.PolitiqueRevueKycPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminConfigurationProtectionEnfants,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.configuration,
          child: PageDifferee(
            cle: 'd_protection_enfants_page',
            charger: d_protection_enfants_page.loadLibrary,
            construire: () => d_protection_enfants_page.ProtectionEnfantsPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminConfigurationContrats,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.configuration,
          child: PageDifferee(
            cle: 'd_contrats_direction_page',
            charger: d_contrats_direction_page.loadLibrary,
            construire: () => d_contrats_direction_page.ContratsDirectionPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminSecuriteAudit,
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminSecuriteAuditJournal,
      ),
      GoRouteSure(
        path: Routes.adminSecuriteAuditJournal,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.securite,
          child: PageDifferee(
            cle: 'd_journal_page',
            charger: d_journal_page.loadLibrary,
            construire: () => d_journal_page.JournalPage(),
          ),
        ),
      ),
      // Les incidents des 24 dernieres heures, atteints par la tuile «
      // Incidents (24 h) » de l'Accueil.
      GoRouteSure(
        path: Routes.adminSecuriteAuditIncidents,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.securite,
          child: PageDifferee(
            cle: 'd_incidents_page',
            charger: d_incidents_page.loadLibrary,
            construire: () => d_incidents_page.IncidentsPage(),
          ),
        ),
      ),
      GoRouteSure(
        path: Routes.adminSecuriteAuditAccesAgents,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.securite,
          child: PageDifferee(
            cle: 'd_acces_agents_page',
            charger: d_acces_agents_page.loadLibrary,
            construire: () => d_acces_agents_page.AccesAgentsPage(),
          ),
        ),
      ),
      // L'historique des observations (complement observation du mandat
      // Tuteur V1, section 8), onglet pair du Journal (`ongletsSecurite()`).
      GoRouteSure(
        path: Routes.adminSecuriteAuditObservations,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.securite,
          child: PageDifferee(
            cle: 'd_observations_admin_page',
            charger: d_observations_admin_page.loadLibrary,
            construire: () => d_observations_admin_page.ObservationsAdminPage(),
          ),
        ),
      ),
      // Le tirage des controles, onglet pair du Journal et des observations
      // (`ongletsSecurite()`).
      GoRouteSure(
        path: Routes.adminSecuriteAuditTirages,
        builder: (BuildContext _, GoRouterState _) => _CoquilleAdmin(
          domaine: AdminDomaine.securite,
          child: PageDifferee(
            cle: 'd_tirage_page',
            charger: d_tirage_page.loadLibrary,
            construire: () => d_tirage_page.TiragePage(),
          ),
        ),
      ),

      // Anciennes routes plates : des redirections, jamais une seconde page.
      GoRouteSure(
        path: '/admin/tableau-de-bord',
        redirect: (BuildContext _, GoRouterState _) => Routes.admin,
      ),
      GoRouteSure(
        path: '/admin/dossiers',
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminPersonnesDossiers,
      ),
      GoRouteSure(
        path: '/admin/comptes',
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminPersonnesComptes,
      ),
      GoRouteSure(
        // L3-02 (A-06) : l'attribution individuelle est retiree, les anciens
        // liens menent a la creation des classes.
        path: '/admin/attribution',
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminOperationsDemandesCreneaux,
      ),
      GoRouteSure(
        path: '/admin/demandes',
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminOperationsDemandesCreneaux,
      ),
      GoRouteSure(
        path: '/admin/journal',
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminSecuriteAuditJournal,
      ),
      GoRouteSure(
        path: '/admin/acces-agents',
        redirect: (BuildContext _, GoRouterState _) =>
            Routes.adminSecuriteAuditAccesAgents,
      ),

      // Comptable : quatre destinations, Aujourd'hui, Paiements, Tresorerie,
      // Compte. Les trois premieres sont les branches, dans l'ordre de
      // `destinationsPour(AppRole.accountant)` ; Compte est `/compte`, partage,
      // rejoint par `go`. Le second niveau (A effectuer, Contractuels,
      // Beneficiaires ; Coffres, Encaissements, Rapprochement) est en onglets
      // DANS la page, et chaque page de detail est une route imbriquee de sa
      // branche. Les constructeurs ne recoivent que des chaines (identifiant,
      // filtre brut) : la page lit son port. Les pages « en preparation » sont
      // remplacees par les voies sans que ces routes changent.
      StatefulShellRoute.indexedStack(
        builder:
            (BuildContext _, GoRouterState etat, StatefulNavigationShell n) =>
                SelectionSiVisible(
                  child: _CoquilleNavigation(
                    role: AppRole.accountant,
                    navigationShell: n,
                    chemin: etat.uri.path,
                  ),
                ),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.comptable,
                // La version des magasins ne montre aucun montant : la
                // comptabilite se tient sur ordinateur.
                builder: (BuildContext _, GoRouterState etat) =>
                    VersionMagasin.active
                    ? Builder(
                        builder: (BuildContext context) => PageEtat(
                          nature: NatureEtat.indisponible,
                          titre: t.magasin.ordinateur.titre,
                          phrase: t.magasin.ordinateur.phrase,
                          libelleAction: t.comptable.nav.compte,
                          onAction: () => context.go(Routes.compte),
                        ),
                      )
                    : PageDifferee(
                        cle: 'd_aujourdhui_page',
                        charger: d_aujourdhui_page.loadLibrary,
                        construire: () =>
                            d_aujourdhui_page.AujourdhuiComptablePage(
                              vue:
                                  etat.uri.queryParameters[Routes
                                      .parametreVueComptable],
                            ),
                      ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.comptablePaiements,
                builder: (BuildContext _, GoRouterState etat) => PageDifferee(
                  cle: 'd_paiements_page',
                  charger: d_paiements_page.loadLibrary,
                  construire: () => d_paiements_page.PaiementsAEffectuerPage(
                    filtre: etat
                        .uri
                        .queryParameters[Routes.parametreFiltreComptable],
                    type:
                        etat.uri.queryParameters[Routes.parametreTypeComptable],
                    classe: etat
                        .uri
                        .queryParameters[Routes.parametreClasseComptable],
                  ),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: 'obligation/:obligationId',
                    builder: (BuildContext _, GoRouterState etat) =>
                        PageDifferee(
                          cle: 'd_detail_paiement_page',
                          charger: d_detail_paiement_page.loadLibrary,
                          construire: () =>
                              d_detail_paiement_page.DetailPaiementPage(
                                obligationId: _parametre(etat, 'obligationId'),
                              ),
                        ),
                  ),
                  GoRouteSure(
                    path: 'contractuels',
                    builder: (BuildContext _, GoRouterState etat) =>
                        PageDifferee(
                          cle: 'd_contractuels_page',
                          charger: d_contractuels_page.loadLibrary,
                          construire: () =>
                              d_contractuels_page.ContractuelsPage(
                                onglet: etat.uri.queryParameters['onglet'],
                              ),
                        ),
                    routes: <RouteBase>[
                      GoRouteSure(
                        path: 'nouvelle',
                        builder: (BuildContext _, GoRouterState _) => PageDifferee(
                          cle: 'd_nouvelle_obligation_page',
                          charger: d_nouvelle_obligation_page.loadLibrary,
                          construire: () =>
                              d_nouvelle_obligation_page.NouvelleObligationPage(),
                        ),
                      ),
                      GoRouteSure(
                        path: 'obligation/:obligationId',
                        builder: (BuildContext _, GoRouterState etat) =>
                            PageDifferee(
                              cle: 'd_obligation_contractuel_page',
                              charger:
                                  d_obligation_contractuel_page.loadLibrary,
                              construire: () =>
                                  d_obligation_contractuel_page.ObligationContractuelPage(
                                    obligationId: _parametre(
                                      etat,
                                      'obligationId',
                                    ),
                                  ),
                            ),
                      ),
                    ],
                  ),
                  GoRouteSure(
                    path: 'beneficiaires',
                    builder: (BuildContext _, GoRouterState etat) =>
                        PageDifferee(
                          cle: 'd_beneficiaires_page',
                          charger: d_beneficiaires_page.loadLibrary,
                          construire: () =>
                              d_beneficiaires_page.BeneficiairesPage(
                                filtre:
                                    etat.uri.queryParameters[Routes
                                        .parametreFiltreComptable],
                              ),
                        ),
                    routes: <RouteBase>[
                      GoRouteSure(
                        path: ':beneficiaireId',
                        builder: (BuildContext _, GoRouterState etat) =>
                            PageDifferee(
                              cle: 'd_profil_paiement_page',
                              charger: d_profil_paiement_page.loadLibrary,
                              construire: () =>
                                  d_profil_paiement_page.ProfilPaiementPage(
                                    beneficiaireId: _parametre(
                                      etat,
                                      'beneficiaireId',
                                    ),
                                  ),
                            ),
                        routes: <RouteBase>[
                          // Le fil « Profil de paiement », ouvert par «
                          // Relancer ».
                          GoRouteSure(
                            path: 'fil',
                            builder: (BuildContext _, GoRouterState etat) =>
                                PageDifferee(
                                  cle: 'd_fil_profil_paiement_page',
                                  charger:
                                      d_fil_profil_paiement_page.loadLibrary,
                                  construire: () =>
                                      d_fil_profil_paiement_page.FilProfilPaiementPage(
                                        beneficiaireId: _parametre(
                                          etat,
                                          'beneficiaireId',
                                        ),
                                      ),
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <GoRoute>[
              GoRouteSure(
                path: Routes.comptableTresorerie,
                builder: (BuildContext _, GoRouterState etat) => PageDifferee(
                  cle: 'd_tresorerie_page',
                  charger: d_tresorerie_page.loadLibrary,
                  construire: () => d_tresorerie_page.TresoreriePage(
                    action: etat
                        .uri
                        .queryParameters[Routes.parametreActionComptable],
                  ),
                ),
                routes: <RouteBase>[
                  GoRouteSure(
                    path: 'encaissements',
                    builder: (BuildContext _, GoRouterState etat) =>
                        PageDifferee(
                          cle: 'd_encaissements_page',
                          charger: d_encaissements_page.loadLibrary,
                          construire: () =>
                              d_encaissements_page.EncaissementsPage(
                                filtre:
                                    etat.uri.queryParameters[Routes
                                        .parametreFiltreComptable],
                              ),
                        ),
                    routes: <RouteBase>[
                      GoRouteSure(
                        path: ':encaissementId',
                        builder: (BuildContext _, GoRouterState etat) =>
                            PageDifferee(
                              cle: 'd_detail_encaissement_page',
                              charger: d_detail_encaissement_page.loadLibrary,
                              construire: () =>
                                  d_detail_encaissement_page.DetailEncaissementPage(
                                    encaissementId: _parametre(
                                      etat,
                                      'encaissementId',
                                    ),
                                  ),
                            ),
                      ),
                    ],
                  ),
                  GoRouteSure(
                    path: 'paiements-familles',
                    builder: (BuildContext _, GoRouterState _) => PageDifferee(
                      cle: 'd_paiements_familles_page',
                      charger: d_paiements_familles_page.loadLibrary,
                      construire: () =>
                          d_paiements_familles_page.PaiementsFamillesPage(),
                    ),
                  ),
                  GoRouteSure(
                    path: 'rapprochement',
                    builder: (BuildContext _, GoRouterState _) => PageDifferee(
                      cle: 'd_rapprochement_page',
                      charger: d_rapprochement_page.loadLibrary,
                      construire: () =>
                          d_rapprochement_page.RapprochementPage(),
                    ),
                  ),
                  GoRouteSure(
                    path: 'rapports',
                    builder: (BuildContext _, GoRouterState _) => PageDifferee(
                      cle: 'd_rapports_page',
                      charger: d_rapports_page.loadLibrary,
                      construire: () => d_rapports_page.RapportsPage(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // Teaching Core (plan d'integration, etape 7). Quatre lots, quatre
      // fonctions qui RETOURNENT des routes sans jamais construire de
      // `GoRouter` (decision D-04) : `routesTcA`, `routesTcB`, `routesTcC`,
      // `routesTcG`. Chaque chemin porte son autorisation de
      // role dans `redirection.dart` (`_teachingCoreAutorise`), sans quoi
      // `/tc/` serait inatteignable pour tous les roles.
      //
      // WEB-BUREAU (b), arbitrage du garde-cap du 06/11/2026 : ces pages
      // (Classes de l'eleve, Bibliotheque) s'affichent dans la coquille du
      // role, barre laterale comprise ; une page poussee depuis le Compte
      // n'est plus une impasse sur ordinateur.
      ShellRoute(
        builder: (BuildContext _, GoRouterState etat, Widget enfant) =>
            SelectionSiVisible(
              child: _CoquilleSecondaire(chemin: etat.uri.path, child: enfant),
            ),
        routes: <RouteBase>[
          ...routesTcA(role: sessionRole),
          ...routesTcB(),
          // Le lecteur du Coran de l'enseignant vit sous la coquille secondaire
          // (barre, retour), comme la Bibliotheque d'ou il part.
          ...routesTcC(),
        ],
      ),
      // Une seule salle, /salle : l'ancienne classe /tc/classe n'a plus de
      // route. L'entree d'observation porte la salle d'observation : exception
      // permanente de la definition, hors coquille comme `/salle`.
      ...routesTcG(),

      // Salle. Le billet passe par `extra`, jamais par l'URL.
      //
      // `deciderRedirection` a deja refuse l'entree sans billet presentable :
      // arriver ici avec `extra` vide est donc impossible par le routeur. Le
      // repli sur une seance vide existe quand meme, et il est sur -- le
      // backend refusera le jeton, et l'ecran affichera son impasse d'acces
      // plutot que de lever.
      GoRouteSure(
        path: Routes.salle,
        // Le retour du telephone ou du navigateur quitte l'ecran sans question,
        // et l'appel continue : la salle l'a confie a
        // `controleurSessionProvider`, la barre « Seance toujours en direct »
        // le montre ailleurs.
        builder: (BuildContext contexte, GoRouterState etat) {
          final BilletSalle? billet = billetDe(
            etat.extra,
            chemin: Routes.salle,
          );
          // Les outils d'ecriture, l'historique d'Annuler et la marque « non
          // partage » appartiennent a CETTE salle (`PorteeOutilsSalle`, TB-RC)
          // : une autre seance ne s'ouvre jamais avec Ecrire arme par la
          // precedente.
          final Widget salle = PorteeOutilsSalle(
            child: PageDifferee(
              cle: 'd_salle_page',
              charger: d_salle_page.loadLibrary,
              construire: () => d_salle_page.SallePage(
                seanceId: billet?.sessionId ?? '',
                preparation: billet?.preparation ?? false,
                groupeId: billet?.groupeId,
                eleveId: billet?.eleveId,
                interfaceGuidee: billet?.interfaceGuidee ?? false,
                retour: billet?.retour,
                tutoiement: billet?.tutoiement ?? false,
                // Jamais d'entree sans « Rejoindre ».
                verifierAvantEntree: true,
              ),
            ),
          );
          // L'enfant qui rejoint depuis l'appareil de son tuteur retrouve son
          // Interface guidee ; seul l'affichage change, jamais la route.
          if (billet?.eleveId == null || !billet!.interfaceGuidee) {
            return salle;
          }
          return Theme(
            data: AppTheme.pour(
              InterfaceMode.enfant,
              Theme.of(contexte).brightness,
            ),
            child: salle,
          );
        },
      ),

      // La sortie de la salle d'observation.
      GoRouteSure(
        path: Routes.controleurCompteRendu,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleSecondaire(
          chemin: etat.uri.path,
          child: GardeControle(
            // La visite par l'adresse (`?seance=`, revue CT-R B1).
            child: CompteRenduControlePage(
              seanceId: etat.uri.queryParameters['seance'],
            ),
          ),
        ),
      ),
      // L'observation structuree : « Ajouter une observation » ou « Signaler un
      // point important », porte par l'adresse (`?choix=`), pour survivre a un
      // rechargement.
      GoRouteSure(
        path: Routes.controleurObservation,
        builder: (BuildContext _, GoRouterState etat) => _CoquilleSecondaire(
          chemin: etat.uri.path,
          child: GardeControle(
            child: ObservationControlePage(
              seanceId: etat.uri.queryParameters['seance'],
              choix: choixObservationDepuis(
                etat.uri.queryParameters,
                etat.extra,
              ),
            ),
          ),
        ),
      ),

      // Galerie de developpement, absente des versions de production.
      if (Env.galerieActive)
        GoRouteSure(
          path: Routes.galerie,
          builder: (BuildContext _, GoRouterState _) => const GaleriePage(),
        ),
      if (Env.galerieActive)
        GoRouteSure(
          path: Routes.galerieCompte,
          builder: (BuildContext _, GoRouterState _) =>
              const CompteGaleriePage(),
        ),

      // La salle de seance en demonstration : aucune route en production.
      // Ni compilees en production (`Env.demoCompilee`, constante).
      if (Env.demoCompilee) ...<RouteBase>[
        ...routesDemoSalle(Env.environnement),
        ...routesDemoClasse(Env.environnement),
        ...routesDemoEnseignant(Env.environnement),
        ...routesDemoControleur(Env.environnement),
        ...routesDemoAccessibilite(Env.environnement),
        ...routesDemoAdulte(Env.environnement),
        ...routesDemoFinance(Env.environnement),
        ...routesDemoCommunications(Env.environnement),
        ...routesDemoComptable(Env.environnement),
      ],
    ],
  );
  cree = routeur;
  routeur.routerDelegate.addListener(noter);
  return routeur;
});

/// Un parametre de chemin, ou la chaine vide (jamais une exception : un
/// identifiant absent donne un ecran « introuvable », pas un plantage).
/// La carte de membre de [personneId], ou de la personne connectee : la meme page
/// depuis le Compte, la fiche d'un enfant et les dossiers de la direction. Son
/// dessin ne se charge qu'a l'ouverture.
Widget _carteMembre(
  VoidCallback retour, {
  String? personneId,
  ValueChanged<String>? onFiche,
}) => PageDifferee(
  cle: 'd_carte_membre_page',
  charger: d_carte_membre_page.loadLibrary,
  construire: () => d_carte_membre_page.CarteMembrePage(
    onRetour: retour,
    personneId: personneId,
    onFiche: onFiche,
  ),
);

/// « Mon contrat », la meme page depuis chaque Compte.
Widget _monContrat(VoidCallback retour) => PageDifferee(
  cle: 'd_contrat_page',
  charger: d_contrat_page.loadLibrary,
  construire: () => d_contrat_page.ContratPage(onRetour: retour),
);

String _parametre(GoRouterState etat, String nom) =>
    etat.pathParameters[nom] ?? '';

/// L'eleve concerne (`?eleve=`), s'il est donne. **Jamais une
/// autorisation** : la selection se replie sur un profil du foyer (contrat
/// K1), la RLS decide.
String? _eleve(GoRouterState etat) {
  final String? brut = etat.uri.queryParameters['eleve'];
  return brut == null || brut.isEmpty ? null : brut;
}

/// Reveille go_router quand la session change.
///
/// go_router attend un [Listenable] ; Riverpod fournit un flux d'etats. Ce pont
/// existe uniquement pour relier les deux, il ne porte aucune logique.
class _RafraichisseurRoutage extends ChangeNotifier {
  void declencher() => notifyListeners();
}

/// Les routes atteignables, exposees pour les tests d'arborescence.
@visibleForTesting
List<String> cheminsDeclares(GoRouter routeur) {
  final List<String> chemins = <String>[];
  void parcourir(List<RouteBase> routes, String prefixe) {
    for (final RouteBase route in routes) {
      if (route is GoRoute) {
        final String complet = route.path.startsWith('/')
            ? route.path
            : '$prefixe/${route.path}';
        chemins.add(complet);
        parcourir(route.routes, complet);
      } else if (route is ShellRouteBase) {
        // Les branches d'une coquille : leurs routes sont des routes de
        // premier niveau comme les autres.
        parcourir(route.routes, prefixe);
      }
    }
  }

  parcourir(routeur.configuration.routes, '');
  return chemins;
}

RoleEspaceGroupe _roleEspaceGroupePour(AppRole? role) => switch (role) {
  AppRole.guardian => RoleEspaceGroupe.tuteur,
  AppRole.teacher => RoleEspaceGroupe.enseignant,
  AppRole.admin => RoleEspaceGroupe.admin,
  AppRole.student ||
  AppRole.controller ||
  AppRole.accountant ||
  AppRole.associe ||
  null => RoleEspaceGroupe.eleve,
};

/// La coquille de navigation d'un role, autour des branches qui sont ses
/// destinations.
///
/// Le role est connu par construction de la route : chaque coquille est câblée
/// a un seul role. Depuis MA-2, l'eleve garde ses quatre destinations dans
/// les deux presentations, sur les memes branches (ADR-009).
/// Le chrome d'un role autour d'un ecran **hors** de sa barre.
///
/// `ADM-06`, `ADM-07` et `ADM-08` ne sont pas des destinations de premier
/// niveau, la barre etant plafonnee a quatre entrees (et gelee a trois pour
/// l'enseignant, `TEACHER_PARALLEL_BASELINE.md` §3.1), mais ils ont besoin de
/// son chrome pour qu'on puisse en **sortir**. Sans lui, on y entre et on n'en
/// revient qu'avec le bouton precedent du navigateur : c'est precisement le
/// reproche fait a l'interface le 18 septembre 2026, et `ADM-08` venait de le
/// reproduire le jour meme de sa creation.
///
/// **L'espace « Mon compte » est le meme cas, et il avait ete oublie** : c'est
/// l'ecran ou vit « Se deconnecter », donc celui que tout role finit par
/// ouvrir, et il se rendait sans le moindre chrome. On y arrivait par le pied
/// du tiroir et on n'en ressortait plus. Il est partage par tous les roles, le
/// role s'y lit donc toujours dans la session, jamais câble par la route.
///
/// Aucune destination n'est active ici : `indexActif` est nul, et le chrome
/// rend alors ses entrees sans en surligner aucune.
/// LETTRE-CANDIDATS : une page a lire par un lien partage. Un compte actif
/// la lit dans la coquille de son role (barre laterale, WEB-BUREAU B1) ; un
/// candidat en attente, sans coquille, comme ses autres pages d'attente.
class _LecturePartagee extends ConsumerWidget {
  const _LecturePartagee({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(sessionProvider).porte == PorteAcces.actif
      ? _CoquilleSecondaire(chemin: Routes.lettreEnseignants, child: child)
      : child;
}

/// Le chemin de la destination qui possede la page [chemin], quand ni le
/// prefixe de la destination ni le Compte ne le disent ; `null` : aucun.
@visibleForTesting
String? proprietaireDeLaPage(String chemin) {
  bool sous(String racine) => chemin == racine || chemin.startsWith('$racine/');
  if (sous(Routes.enseignantGroupe)) return Routes.enseignantClasses;
  if (sous(Routes.enseignantSeance)) return Routes.enseignantJournee;
  if (sous(Routes.tcGroupes)) return Routes.tuteurAccueil;
  return null;
}

/// La destination qui reste allumee quand la page [chemin] a ete ouverte depuis
/// un autre onglet ([depuis]) ; `null` : la regle habituelle (la branche de la
/// page). Mes revenus, rangee sous Profil, ouverte depuis Aujourd'hui
/// (`?depuis=journee`), garde Aujourd'hui allume.
@visibleForTesting
String? ongletDOrigine(String chemin, String? depuis) {
  if (chemin == Routes.enseignantRevenus && depuis == Routes.origineJournee) {
    return Routes.enseignantJournee;
  }
  return null;
}

class _CoquilleSecondaire extends ConsumerWidget {
  const _CoquilleSecondaire({
    required this.child,
    this.avecRaccourciRecherche = true,
    this.chemin,
  });

  final Widget child;

  /// Le chemin de la page, pour allumer la destination qui la contient
  /// (`/enseignant/journee/...` allume Aujourd'hui). Nul : le Compte, comme
  /// avant (les pages `/compte*`).
  final String? chemin;

  /// Faux sur la recherche elle-meme : Ctrl/Cmd + K n'y rouvre pas la page
  /// par-dessus elle-meme.
  final bool avecRaccourciRecherche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Les libelles des destinations viennent de `t.*`, lus a la construction ;
    // la coquille depend de la langue pour se reconstruire quand elle change
    // (barre laterale restee en francais en arabe).
    TranslationProvider.of(context);
    void aller(String chemin) => GoRouter.of(context).go(chemin);

    final SessionState session = ref.watch(sessionProvider);
    final AppRole? effectif = session.role;

    // Sans role connu, il n'y a pas de chrome a rendre : l'ecran se suffit.
    if (effectif == null) {
      return child;
    }

    // L'admin n'a plus de coquille `NavShell` depuis le lot IA-01 : « Mon
    // compte » reste transverse aux huit domaines
    // (`docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_IA_AUDIT.md`), donc aucun domaine n'y est actif.
    // Sans ce branchement, un admin qui ouvrait `/compte` retombait sur
    // `destinationsPour(role: AppRole.admin)`, videe par ce meme lot, et
    // perdait tout chrome -- exactement le defaut mesure le 18 septembre
    // 2026 sur ce meme ecran.
    if (effectif == AppRole.associe) {
      // BE-2b : le compte de l'associe garde le meme chrome restreint : un seul
      // domaine, une seule page, la sortie par le menu du compte. GESTION-ELEVES
      // (29/11/2026) : ses domaines se calculent par ses capacites ; sans elles
      // (lecture en echec ou vide), la coquille d'avant.
      final CapacitesDirection? capsAssocie = ref
          .watch(capacitesEffectivesProvider)
          .value;
      final List<AdminDomaine>? domainesAssocie = domainesDeLAssocie(
        capsAssocie,
      );
      final String racineAssocie = Routes.racinePour(AppRole.associe);
      return _RetourDeCoquille(
        aLaRacine: false,
        repli: racineAssocie,
        child: AdminShell(
          domaines:
              domainesAssocie ?? const <AdminDomaine>[AdminDomaine.equipe],
          domaineActif: null,
          onAller: aller,
          // H19-G (enseignant S2-6) : « Mon compte » s'empile.
          onCompte: () => _empiler(context, Routes.compte),
          onDeconnexion: () => unawaited(seDeconnecter(context, ref)),
          // Le retour commun (la page fermee ne se rouvre pas).
          onRetour: () => retourBureau(context, repli: racineAssocie),
          sousLiens: domainesAssocie != null
              ? sousLiensDeLAssocie(capsAssocie!, sousLiensAdmin())
              : <AdminDomaine, List<SousLien>>{
                  AdminDomaine.equipe: <SousLien>[
                    (
                      libelle: t.admin.candidatures.titre,
                      chemin: Routes.adminPersonnesCandidatures,
                    ),
                  ],
                },
          child: child,
        ),
      );
    }
    // Une page commune (le Compte, la recherche) ouverte depuis le bureau de la
    // direction par un enseignant ou un comptable y reste : la meme coquille,
    // le meme contexte ecrit. On n'en sort que par le selecteur du cercle
    // Compte, qui nomme l'espace cible.
    final CapacitesDirection? capsBureau = ref.watch(capacitesBureauProvider);
    if (capsBureau != null &&
        ref.watch(espacesCompteProvider.select((EspacesCompte e) => e.actif)) ==
            EspaceTravail.bureau) {
      if (_studioSeul(capsBureau)) return _CoquilleStudio(child: child);
      final String? premiere = premierePageBureau(capsBureau);
      return ThemeEspace(
        teinte: TeinteEspace.studio,
        child: MarqueContexte(
          espace: EspaceTravail.bureau,
          child: _RetourDeCoquille(
            aLaRacine: false,
            repli: premiere,
            child: AdminShell(
              domaines: domainesDuBureau(capsBureau),
              domaineActif: null,
              onAller: aller,
              // H19-G (enseignant S2-6) : « Mon compte » s'empile.
              onCompte: () => _empiler(context, Routes.compte),
              onDeconnexion: () => unawaited(seDeconnecter(context, ref)),
              onRetour: () => retourBureau(context, repli: premiere),
              sousLiens: sousLiensDuBureau(capsBureau, sousLiensAdmin()),
              cheminCourant: adresseRouteurSur(context)?.toString(),
              entreeEspace: entreeMonEspace(effectif),
              contexte: libelleEspace(EspaceTravail.bureau),
              child: child,
            ),
          ),
        ),
      );
    }
    if (effectif == AppRole.admin) {
      return _RetourDeCoquille(
        aLaRacine: false,
        repli: Routes.admin,
        child: AdminShell(
          onRechercheMetier:
              (ref
                      .watch(
                        rechercheServieProvider(EspaceRecherche.administration),
                      )
                      .value ??
                  false)
              ? () => _empiler(context, Routes.recherche)
              : null,
          domaines: domainesAdmin(voitDirection: session.peutVoirDirection),
          domaineActif: null,
          onAller: aller,
          // H19-G (enseignant S2-6) : « Mon compte » s'empile.
          onCompte: () => _empiler(context, Routes.compte),
          // La deconnexion dans le menu du compte, en haut a droite.
          onDeconnexion: () => unawaited(seDeconnecter(context, ref)),
          // Une page du compte empilee se retire ; sinon l'Accueil. Par le
          // retour commun (la page fermee ne se rouvre pas).
          onRetour: () => retourBureau(context, repli: Routes.admin),
          // H19-G (direction S2-8) : la page des notifications s'empile.
          onNotifications: () => _empiler(context, Routes.adminNotifications),
          child: child,
        ),
      );
    }

    // H19-E (famille S1-01) : l'adulte titulaire qui ouvre son Compte depuis
    // son espace eleve (« Profil ») y reste : la barre de l'eleve adulte, le
    // Profil allume. Jamais le Compte de la famille sans le dire.
    final bool espaceEleve =
        effectif == AppRole.guardian &&
        session.eleveAutonome &&
        RetourFermeFeuille.contexteRetenu == Routes.eleve;
    final List<Destination> destinations = espaceEleve
        ? destinationsPour(
            role: AppRole.student,
            mode: session.interfaceMode,
            eleveAdulte: true,
          )
        : destinationsPour(
            role: effectif,
            // Seul l'eleve a deux formes de destinations ; pour les autres
            // roles le mode ne change rien.
            mode: session.interfaceMode,
          );
    // Toutes les pages de cette coquille sont des pages `/compte*` : quand le
    // role porte le compte parmi ses destinations (l'eleve), c'est elle qui
    // est active, et la barre basse reste la pour en sortir.
    final int compte = destinations.indexWhere(
      (Destination d) => d.chemin == Routes.compte,
    );
    // Hors `/compte*`, la destination la plus longue qui prefixe le chemin ;
    // sinon le Compte du role pour la Bibliotheque ; sinon aucune.
    int actif = compte;
    final String? ici = chemin;
    if (ici != null) {
      actif = -1;
      int longueur = 0;
      for (int i = 0; i < destinations.length; i++) {
        final String d = destinations[i].chemin;
        if ((ici == d || ici.startsWith('$d/')) && d.length > longueur) {
          actif = i;
          longueur = d.length;
        }
      }
      // L'onglet allume est celui qui POSSEDE la page. Une page d'une classe
      // (`/enseignant/groupe/...`) appartient a Classes, une page d'une seance
      // (`/enseignant/seance/...`) a Aujourd'hui, les classes du foyer
      // (`/tc/groupes`) a l'Accueil : aucune ne laissait d'onglet allume, faute
      // de prefixe commun.
      if (actif == -1) {
        final String? proprietaire = proprietaireDeLaPage(ici);
        if (proprietaire != null) {
          actif = destinations.indexWhere(
            (Destination d) => d.chemin == proprietaire,
          );
        }
      }
      if (actif == -1 &&
          (ici.startsWith(Routes.compte) ||
              ici.startsWith(Routes.tcBibliotheque) ||
              ici.startsWith(Routes.tcMushaf))) {
        actif = destinations.indexWhere(
          (Destination d) =>
              d.chemin == Routes.compte ||
              d.chemin == Routes.tuteurCompte ||
              d.chemin == Routes.enseignantProfil,
        );
      }
    }

    // Sur cette coque secondaire (`/compte*`, `/recherche`), le raccourci
    // Ctrl/Cmd + K reste le meme que sur la coque du role, et pour la meme
    // capacite (jamais le role). Pas de seconde loupe : l'en-tete de ces pages
    // n'en porte pas, la route unique `/recherche` s'ouvre d'une touche.
    final EspaceRecherche? espaceRecherche = espaceRecherchePour(session);
    final bool rechercheServie =
        espaceRecherche != null &&
        (ref.watch(rechercheServieProvider(espaceRecherche)).value ?? false);
    final AppRole roleDuHalo = espaceEleve ? AppRole.student : effectif;
    final bool eleveAdulte =
        espaceEleve ||
        SessionState.barreEleveAdultePour(
          effectif,
          eleveAutonome: session.eleveAutonome,
        );
    // H19-G (enseignant S2-7) : les pages hors des onglets (le Compte, une
    // page d'une seance, la recherche) ont le meme retour que la coquille du
    // role : la touche retour du systeme et le glissement depuis le bord.
    return ThemeEspace(
      teinte: espaceEleve ? TeinteEspace.eleve : TeinteEspace.academie,
      child: _RetourDeCoquille(
        aLaRacine: false,
        child: RaccourciRecherche(
          actif: rechercheServie && avecRaccourciRecherche,
          // Le meme halo que sur les onglets : l'avis « La salle est ouverte »
          // se replie dans ce rond, sur un livre ou un jeu aussi.
          child: HaloVivant(
            source: _sourceSalle(roleDuHalo, eleveAdulte: eleveAdulte),
            notifications: _haloDeLaCloche(
              ref,
              eleveAdulte
                  ? Routes.eleveNotifications
                  : Routes.notificationsPour(roleDuHalo),
            ),
            construire: (BuildContext _, EtatHaloCompte? halo) => NavShell(
              halo: halo,
              onHaloTouche: (EtatHaloCompte h) => _haloTouche(ref, h),
              destinations: destinations,
              indexActif: actif == -1 ? null : actif,
              onAller: aller,
              secondaires: secondairesPour(role: effectif),
              onAllerSecondaire: aller,
              masquerBarreBasse: Routes.estTacheFocalisee(chemin ?? ''),
              // Rail a libelles hors tuteur, comme avant le chantier Tuteur V1.
              libellesDansLeRail: espaceEleve || effectif != AppRole.guardian,
              onDeconnexion: () => unawaited(seDeconnecter(context, ref)),
              entreeEspace: entreeBureauDeLaDirection(capsBureau),
              // Le contexte ecrit sous le nom, quand la personne en a plusieurs.
              contexte: contexteEcrit(ref),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Le halo tire de la cloche ; sans cloche (l'eleve mineur), aucune lecture.
EtatHaloCompte? _haloDeLaCloche(WidgetRef ref, String? cheminCloche) =>
    cheminCloche == null
    ? null
    : haloDepuisNotifications(
        ref.watch(notificationsTuteurProvider),
        cheminNotifications: cheminCloche,
        vues: ref.watch(nouveautesVuesProvider),
        luesAnticipees: ref.watch(lecturesAnticipeesProvider),
      );

/// Le calcul de « la salle est ouverte » de chaque role.
SourceSalle? _sourceSalle(AppRole role, {required bool eleveAdulte}) =>
    switch (role) {
      AppRole.guardian => SourceSalle.foyer,
      AppRole.teacher => SourceSalle.journee,
      AppRole.student when eleveAdulte => SourceSalle.adulte,
      AppRole.student => SourceSalle.eleve,
      _ => null,
    };

/// Toucher le cercle : « Nouveau » est vu et s'eteint ; Urgent reste.
void _haloTouche(WidgetRef ref, EtatHaloCompte h) {
  if (h.nature == NatureHalo.nouveau) {
    ref.read(nouveautesVuesProvider.notifier).marquer(h.idsNonLus);
  }
}

class _CoquilleNavigation extends ConsumerWidget {
  /// Cree la coquille d'un role.
  const _CoquilleNavigation({
    required this.role,
    required this.navigationShell,
    required this.chemin,
    this.depuis,
  });

  /// Le role dont cette coquille tient les destinations.
  final AppRole role;

  /// Les branches de la coquille, pilotées par `go_router`.
  final StatefulNavigationShell navigationShell;

  /// Le chemin courant : il dit si l'ecran est une tache focalisee.
  final String chemin;

  /// L'origine portee par l'adresse (`?depuis=`), qui peut garder allume
  /// l'onglet d'ou la page a ete ouverte ([ongletDOrigine]).
  final String? depuis;

  /// Le rang, dans [destinations], de l'onglet d'origine ([ongletDOrigine]) ;
  /// `null` : aucun.
  int? _indexDOrigine(List<Destination> destinations) {
    final String? origine = ongletDOrigine(chemin, depuis);
    if (origine == null) return null;
    final int rang = destinations.indexWhere(
      (Destination d) => d.chemin == origine,
    );
    return rang == -1 ? null : rang;
  }

  /// [destinations], l'onglet Messages portant le nombre de conversations non
  /// lues de la personne.
  static List<Destination> _avecMessagesNonLus(
    WidgetRef ref,
    List<Destination> destinations,
  ) {
    bool messages(Destination d) =>
        d.chemin == Routes.tuteurMessages ||
        d.chemin == Routes.enseignantMessages;
    if (!destinations.any(messages)) return destinations;
    final int nonLus = ref.watch(nonLusMessagesProvider).value ?? 0;
    if (nonLus == 0) return destinations;
    return <Destination>[
      for (final Destination d in destinations)
        messages(d)
            ? d.avecCompteur(
                nonLus,
                lu: t.com.socle.conversationsNonLues(n: nonLus),
              )
            : d,
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Les libelles des destinations viennent de `t.*`, lus a la construction ;
    // la coquille depend de la langue pour se reconstruire quand elle change
    // (barre laterale restee en francais en arabe).
    TranslationProvider.of(context);
    final InterfaceMode mode = ref.watch(
      sessionProvider.select((SessionState s) => s.interfaceMode),
    );
    // La barre du Mode Accessibilite montre moins de destinations, mais
    // l'arborescence est la meme. Les branches du routeur se lisent donc sur la
    // liste COMPLETE ; la barre ne recoit que les destinations essentielles, et
    // son index actif est recalcule dessus.
    final List<Destination> destinations = destinationsPour(
      role: role,
      mode: InterfaceMode.standard,
    );
    // L'eleve adulte (capacite « eleve autonome », jamais le role) voit sa
    // barre, Aujourd'hui, Apprendre, Suivi, Profil ; les branches restent
    // celles de [destinations], retrouvees par chemin.
    final bool eleveAdulte = SessionState.barreEleveAdultePour(
      role,
      eleveAutonome: ref.watch(
        sessionProvider.select((SessionState s) => s.eleveAutonome),
      ),
    );
    // Un message attend : son nombre se lit sur l'onglet Messages, partout,
    // comme chez le candidat et la direction. Sans onglet Messages, rien
    // n'est lu.
    final List<Destination> visibles = _avecMessagesNonLus(
      ref,
      destinationsPour(role: role, mode: mode, eleveAdulte: eleveAdulte),
    );
    // Sur la page des notifications, la cloche est la seule entree active. La
    // page vit sous une branche (la Journee, l'Accueil), mais la barre ne
    // surligne pas cet onglet : deux selections a la fois diraient deux
    // endroits. L'eleve adulte a sa cloche ; le mineur n'en a pas (Q5).
    final String? cheminCloche = eleveAdulte
        ? Routes.eleveNotifications
        : Routes.notificationsPour(role);
    final bool surNotifications = chemin == cheminCloche;
    // NAV-REFONTE 2a : le halo du cercle Compte, tire de la meme liste que la
    // cloche ; sans cloche (l'eleve mineur), aucune lecture, aucun halo.
    final EtatHaloCompte? haloCloche = _haloDeLaCloche(ref, cheminCloche);

    // NAV-REFONTE 2b : le halo vert de la salle ouverte s'ajoute, lu dans le
    // calcul unique du role ; un seul halo, Urgent puis salle puis Nouveau.
    final Widget coquille = HaloVivant(
      source: _sourceSalle(role, eleveAdulte: eleveAdulte),
      notifications: haloCloche,
      construire: (BuildContext _, EtatHaloCompte? halo) => NavShell(
        halo: halo,
        onDeconnexion: () => unawaited(seDeconnecter(context, ref)),
        // Toucher le cercle : « Nouveau » est vu et s'eteint ; Urgent reste.
        onHaloTouche: (EtatHaloCompte h) => _haloTouche(ref, h),
        destinations: visibles,
        indexActif: surNotifications
            ? null
            : indexDansBarre(
                visibles: visibles,
                completes: destinations,
                // La branche cachee du Foyer (rang apres la liste) allume le
                // Compte, ou elle est rangee.
                indexComplet:
                    _indexDOrigine(destinations) ??
                    (navigationShell.currentIndex < destinations.length
                        ? navigationShell.currentIndex
                        : role == AppRole.guardian
                        ? destinations.indexWhere(
                            (Destination d) => d.chemin == Routes.tuteurCompte,
                          )
                        : null),
              ),
        masquerBarreBasse:
            Routes.estConversationOuverte(chemin) ||
            Routes.estTacheFocalisee(chemin) ||
            Routes.estTacheFocaliseeComptable(chemin),
        // Le rail replie a icones seules est la maquette du tuteur ; l'eleve et
        // l'enseignant gardent leurs libelles visibles sur tablette, comme avant
        // le chantier (revue phase 0, jetons D2, routes D3).
        libellesDansLeRail: role != AppRole.guardian,
        onAller: (String destination) {
          final int index = destinations.indexWhere(
            (Destination d) => d.chemin == destination,
          );
          if (index == -1) {
            // C7-BUGS 3 : le halo du cercle Compte ouvre une adresse qui n'est
            // pas un onglet (les notifications, la destination d'une alerte).
            // Avant, ce `return` muet avalait « Lire » et « Ouvrir l'alerte ».
            GoRouter.of(context).go(destination);
            return;
          }
          // Une destination sans branche (le Compte de l'eleve, `/compte`) se
          // rejoint par `go` : `goBranch` sur un index absent violait
          // l'assertion de go_router puis lisait hors de la liste (C01, 3.3-6).
          if (index >= navigationShell.route.branches.length) {
            GoRouter.of(context).go(destination);
            return;
          }
          // Revenir sur un onglet relit ses donnees (au plus toutes les 10 s,
          // `intervalleRelectureAutomatique`).
          if (index != navigationShell.currentIndex) {
            RelecturePage.auRetourDe(context)?.call();
          }
          navigationShell.goBranch(
            index,
            // Retaper la destination courante la reprend a sa racine.
            //
            // L'onglet Foyer ouvre TOUJOURS la liste des profils. Sans cela,
            // `goBranch` rendait la derniere page de la branche, et le parcours
            // d'un profil (tache de la branche Foyer) revenait a la place de la
            // liste.
            //
            // Le Coran s'ouvre depuis la Bibliotheque, dans la meme branche ;
            // sans cela, toucher Apprendre depuis un autre onglet rendait la
            // derniere page de la branche (le lecteur du Coran) au lieu de
            // l'espace a trois onglets.
            initialLocation:
                index == navigationShell.currentIndex ||
                destination == Routes.eleveApprendre,
          );
        },
        secondaires: secondairesPour(role: role),
        entreeEspace: entreeBureauDeLaDirection(
          ref.watch(capacitesBureauProvider),
        ),
        // Le contexte ecrit sous le nom, quand la personne en a plusieurs.
        contexte: contexteEcrit(ref),
        // Les entrees secondaires sont des routes de premier niveau **hors** de
        // la coquille : elles se rejoignent par `go`, jamais par `goBranch`, qui
        // ne connait que les branches.
        onAllerSecondaire: (String destination) =>
            GoRouter.of(context).go(destination),
        // Fondu court entre les onglets du tuteur (P2-16) ; l'eleve et
        // l'enseignant gardent la bascule seche.
        child: role == AppRole.guardian
            ? FonduOnglet(
                index: navigationShell.currentIndex,
                child: navigationShell,
              )
            : navigationShell,
      ),
    );

    // Le retour du bureau ([retourBureau]) ; la touche retour du systeme ferme
    // d'abord ce qui est empile, sinon le parent logique, et l'Accueil du role
    // a la racine d'un onglet ; a l'Accueil, rien. Glisser du doigt depuis le
    // bord de debut fait la meme chose que la fleche. H19-G (famille S2-01 et
    // S2-16, enseignant S2-7) : pour tous les roles, l'eleve compris, et le
    // geste du bord appelle la fleche de la page affichee ([FlecheDePage]) :
    // exactement ce qu'elle fait.
    final String? accueilDuRole = ContexteFilAriane.de(context)?.accueil.chemin;
    Widget avecRetour(Widget enfant) => accueilDuRole == null
        ? enfant
        : _RetourDeCoquille(aLaRacine: chemin == accueilDuRole, child: enfant);

    // Une seule loupe par coque, quel que soit le role, rendue seulement si un
    // domaine de recherche est servi a l'espace de la personne (la capacite,
    // jamais le role) ; masquee sinon. Le meme espace porte le raccourci
    // Ctrl/Cmd + K.
    final EspaceRecherche? espaceRecherche = espaceRecherchePour(
      ref.watch(sessionProvider),
    );
    final bool rechercheServie =
        espaceRecherche != null &&
        (ref.watch(rechercheServieProvider(espaceRecherche)).value ?? false);

    if (role != AppRole.guardian) {
      // COM-F : la cloche des notifications, posee par la coquille du role
      // quand ce role en a une (`Routes.notificationsPour` : enseignant et
      // controleur ; l'eleve adulte depuis le lot B2 du 29/10 ; jamais
      // l'eleve mineur, reponse Q5 du directeur du 04/10, maintenue le 27/10
      // et le 29/10). Le point de non-lus vient de
      // `nonLuesProvider` (fiche du 27/10, ligne 12) ; sans source, pas de
      // point, comme le tuteur. Elle s'ajoute, en dernier, aux actions deja posees au-dessus
      // (le raccourci Espaces de CT-9), et se montre active sur sa page.
      // NAV-REFONTE etape 3 : le menu du compte a quitte l'en-tete (P1) pour
      // le pied du panneau.
      final Widget avecCloche = cheminCloche == null && !rechercheServie
          ? coquille
          : Builder(
              builder: (BuildContext contexte) => ActionsEnteteCoquille(
                actions: <Widget>[
                  ...ActionsEnteteCoquille.de(contexte),
                  if (rechercheServie) const LoupeRecherche(),
                  if (cheminCloche != null)
                    ClocheCoquille(
                      actif: surNotifications,
                      cheminPage: cheminCloche,
                    ),
                ],
                onRetour: ActionsEnteteCoquille.retourDe(contexte),
                child: coquille,
              ),
            );
      // CT-9 : le raccourci d'en-tete vers `Compte > Espaces`, seulement
      // quand le compte a plus d'un espace (jamais le tuteur, C6) ; l'espace
      // Controle est garde, refus generique si la capacite manque (C7).
      // H19-E (STU-3, decision du pilote du 18/12/2026 : « un seul geste pour
      // changer d'espace, au meme endroit partout, le cercle Compte ») : le
      // raccourci reste au seul controleur (CT-9) ; l'enseignant et le
      // comptable changent d'espace au cercle Compte (« Profil » au
      // telephone, le menu du Compte au pied du panneau), et leur coquille
      // ecrit le nom de l'espace ou ils sont.
      final Widget espace = RaccourciRecherche(
        actif: rechercheServie,
        child: role == AppRole.controller
            ? GardeControle(child: EnteteEspaces(child: avecRetour(avecCloche)))
            // La coquille de l'enseignant ou du comptable pose son contexte ;
            // une page commune s'ouvre ensuite dans celle-ci.
            : MarqueContexte(
                espace: switch (role) {
                  AppRole.teacher => EspaceTravail.enseignement,
                  AppRole.accountant => EspaceTravail.comptabilite,
                  _ => null,
                },
                child: avecRetour(avecCloche),
              ),
      );
      // Un adulte qui passe de sa famille a son espace eleve le voit a la
      // couleur (directeur, 22/12/2026).
      return ThemeEspace(
        teinte: eleveAdulte ? TeinteEspace.eleve : TeinteEspace.academie,
        child: espace,
      );
    }
    // Le tuteur porte, sur chaque page de sa coquille, la cloche des
    // notifications et, a partir de la tablette, la bascule clair / sombre
    // (manifeste visuel Tuteur V1 section 4.2). Le point de non-lus vient de
    // `nonLuesProvider` ; sans source de notifications, il n'y a pas de point.
    final bool large = AppGabarit.de(context).estLarge;
    return RaccourciRecherche(
      actif: rechercheServie,
      child: ActionsEnteteCoquille(
        actions: <Widget>[
          if (large) const BasculeTheme(),
          if (rechercheServie) const LoupeRecherche(),
          ClocheCoquille(
            actif: surNotifications,
            cheminPage: Routes.tuteurNotifications,
          ),
        ],
        // NAV-REFONTE 2b : un seul instant serveur pour toute la coquille du
        // tuteur ; l'Accueil, la Classe et le halo vert le lisent ensemble.
        child: HorlogeServeurPartagee(child: avecRetour(coquille)),
      ),
    );
  }
}

/// Ce qui lit le glissement du doigt depuis le bord de debut, qui vaut la
/// fleche retour (tous les roles), pour les tests.
const Key cleBordRetour = ValueKey<String>('coquille-bord-retour');

/// « Mon compte » et la loupe de l'en-tete descendent d'un niveau : ils
/// s'empilent, et le retour rend la page d'ou on les a ouverts. La page deja
/// ouverte ne s'empile pas sur elle-meme.
void _empiler(BuildContext context, String chemin) {
  final GoRouter routeur = GoRouter.of(context);
  if (cheminAffiche(routeur) == chemin) return;
  unawaited(routeur.push<void>(chemin));
}

/// Vitesse (px/s) au-dela de laquelle un glissement depuis le bord revient,
/// comme le geste d'une feuille.
const double _vitesseBordRetour = 700;

/// Le retour de toute coquille (la famille, l'eleve, l'enseignant, le
/// controleur, la direction, le bureau d'un collaborateur, les pages communes),
/// une seule fois.
///
/// - La touche retour du systeme ferme d'abord la boite posee au-dessus, puis
/// laisse le routeur retirer la page empilee ; sinon (lien direct,
/// rechargement, onglet) la fleche de la page affichee, ou le parent logique ;
/// a la racine du role, rien (le telephone quitte).
/// - Glisser du doigt depuis le bord de debut (a droite en arabe ; la PWA n'a
/// pas le geste du systeme) fait exactement ce que fait la fleche de la page
/// affichee ([FlecheDePage]) ; sans fleche, le retour commun, sauf a la racine.
/// Le geste est lu sans entrer dans l'arene des gestes : un carrousel ou une
/// liste horizontale garde le sien, et s'il a defile, ce n'etait pas un retour.
/// Un doigt qui mene la page d'un livre non plus ([PageAuDoigt]).
class _RetourDeCoquille extends StatefulWidget {
  const _RetourDeCoquille({
    required this.aLaRacine,
    required this.child,
    this.repli,
  });

  /// La page est la racine du role (l'Accueil, la premiere page d'un
  /// bureau) : aucun retour.
  final bool aLaRacine;

  /// Le parent que la coquille connait mieux que l'arbre des adresses.
  final String? repli;

  final Widget child;

  @override
  State<_RetourDeCoquille> createState() => _RetourDeCoquilleState();
}

class _RetourDeCoquilleState extends State<_RetourDeCoquille> {
  PointerDownEvent? _depart;
  bool _defile = false;

  /// Le geste du bord : la fleche de la page affichee, sinon le retour
  /// commun hors de la racine.
  void _reculer() {
    final VoidCallback? fleche = FlecheDePage.affichee();
    if (fleche != null) {
      fleche();
      return;
    }
    if (widget.aLaRacine) return;
    retourBureau(context, repli: widget.repli);
  }

  Future<bool> _toucheRetour() async {
    // Une boite posee au-dessus de la coquille (la fiche d'un eleve sur
    // ordinateur) se ferme d'abord, pas la page dessous.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      return Navigator.of(context).maybePop();
    }
    final GoRouter? routeur = GoRouter.maybeOf(context);
    // Une page empilee : le routeur la retire (ses `PopScope` decident).
    if (routeur == null || routeur.canPop()) return false;
    if (widget.aLaRacine) return false;
    _reculer();
    return true;
  }

  @override
  Widget build(BuildContext context) => BackButtonListener(
    onBackButtonPressed: _toucheRetour,
    child: NotificationListener<Notification>(
      onNotification: (Notification n) {
        if (n is PageAuDoigt ||
            n is ScrollUpdateNotification &&
                n.metrics.axis == Axis.horizontal &&
                n.dragDetails != null) {
          _defile = true;
        }
        return false;
      },
      child: Listener(
        key: cleBordRetour,
        onPointerDown: (PointerDownEvent e) {
          final bool rtl = Directionality.of(context) == TextDirection.rtl;
          final double largeur = MediaQuery.sizeOf(context).width;
          final bool auBord = rtl
              ? e.position.dx >= largeur - AppSpacing.xl
              : e.position.dx <= AppSpacing.xl;
          _depart = e.kind == PointerDeviceKind.touch && auBord ? e : null;
          _defile = false;
        },
        onPointerCancel: (PointerCancelEvent _) => _depart = null,
        onPointerUp: (PointerUpEvent e) {
          final PointerDownEvent? d = _depart;
          _depart = null;
          if (d == null || _defile) return;
          final double sens = Directionality.of(context) == TextDirection.rtl
              ? -1
              : 1;
          final Offset trajet = e.position - d.position;
          final double avance = trajet.dx * sens;
          final int ms = (e.timeStamp - d.timeStamp).inMilliseconds;
          final bool rapide = ms > 0 && avance * 1000 / ms > _vitesseBordRetour;
          if (avance > 0 &&
              avance > 2 * trajet.dy.abs() &&
              (avance >= AppSpacing.respiration ||
                  (rapide && avance >= AppSpacing.xxxl))) {
            _reculer();
          }
        },
        child: widget.child,
      ),
    ),
  );
}

/// La direction n'a pas de Studio a elle : elle suit celui des autres depuis
/// Equipe.
bool _estLaDirection(BuildContext contexte) =>
    ProviderScope.containerOf(
      contexte,
      listen: false,
    ).read(sessionProvider).role ==
    AppRole.admin;

/// La coquille du Studio : deux destinations et le compte, dans la teinte du
/// Studio. Une personne qui n'a qu'une mission y reste partout (le dossier
/// complet, son Compte) ; elle en sort par le menu du compte, qui nomme son
/// autre espace.
class _CoquilleStudio extends ConsumerWidget {
  const _CoquilleStudio({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    TranslationProvider.of(context);
    final String chemin = adresseRouteurSur(context)?.path ?? '';
    final bool aLaRacine = chemin == Routes.adminStudio;
    final bool ressources = chemin == Routes.adminStudioRessources;
    final bool compte =
        chemin == Routes.compte || chemin.startsWith('${Routes.compte}/');
    final List<Destination> destinations = <Destination>[
      Destination(
        libelle: t.studio.onglets.aFaire,
        icone: AppIcons.objectifs,
        chemin: Routes.adminStudio,
      ),
      Destination(
        libelle: t.studio.onglets.ressources,
        icone: AppIcons.livreOuvert,
        chemin: Routes.adminStudioRessources,
      ),
      Destination(
        libelle: t.nav.enseignant.compte,
        icone: AppIcons.profil,
        chemin: Routes.compte,
        compte: true,
      ),
    ];
    return ThemeEspace(
      teinte: TeinteEspace.studio,
      child: MarqueContexte(
        espace: EspaceTravail.bureau,
        child: _RetourDeCoquille(
          aLaRacine: aLaRacine,
          repli: Routes.adminStudio,
          child: NavShell(
            destinations: destinations,
            indexActif: compte ? 2 : (ressources ? 1 : 0),
            onAller: (String cible) => cible == Routes.compte
                ? _empiler(context, cible)
                : GoRouter.of(context).go(cible),
            libellesDansLeRail: true,
            masquerBarreBasse:
                chemin.startsWith('${Routes.adminStudio}/taches/') ||
                Routes.estConversationOuverte(chemin),
            onDeconnexion: () => unawaited(seDeconnecter(context, ref)),
            entreeEspace: entreeMonEspace(
              ref.watch(sessionProvider.select((SessionState s) => s.role)),
            ),
            contexte: libelleEspace(EspaceTravail.bureau),
            child: ActionsEnteteCoquille(
              actions: const <Widget>[],
              onRetour: aLaRacine || ressources
                  ? null
                  : () => retourBureau(context, repli: Routes.adminStudio),
              child: PagesOuvertesCoquille(
                chemins: const <String>{Routes.adminPersonnesCandidatures},
                child: _BureauRestreint(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Vrai quand la personne n'a qu'une mission : son bureau, c'est le Studio.
bool _studioSeul(CapacitesDirection? caps) =>
    caps != null && caps.missionCandidatures && caps.vide;

/// Le chrome du panneau admin, huit domaines.
///
/// Remplace `_CoquilleNavigation`/`_CoquilleSecondaire` pour le role admin :
/// `AdminShell` ne partage pas la limite de quatre destinations de `NavShell`,
/// l'operateur a tranche que le panneau grandira avec un RBAC a plusieurs
/// roles. Chaque route porte explicitement son domaine, exactement comme
/// `_CoquilleSecondaire` porte deja son role : ni l'un ni l'autre ne devine
/// depuis le chemin courant.
///
/// C'est le prix assume de la restructuration, pas un oubli.
class _CoquilleAdmin extends ConsumerWidget {
  const _CoquilleAdmin({
    required this.domaine,
    required this.child,
    this.sousPage = false,
    this.notificationsOuvertes = false,
  });

  /// Le domaine que revendique cette route ; nul pour une page transverse
  /// (les notifications), qui n'allume aucun domaine.
  final AdminDomaine? domaine;

  /// Vrai pour une page rangee sous l'Accueil (les alertes) : elle garde le
  /// retour vers l'Accueil.
  final bool sousPage;

  final Widget child;

  /// La page ouverte est celle des notifications : la cloche s'y montre
  /// active.
  final bool notificationsOuvertes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Les libelles des destinations viennent de `t.*`, lus a la construction ;
    // la coquille depend de la langue pour se reconstruire quand elle change
    // (barre laterale restee en francais en arabe).
    TranslationProvider.of(context);
    void aller(String chemin) => GoRouter.of(context).go(chemin);

    final bool voitDirection = ref.watch(
      sessionProvider.select((SessionState s) => s.peutVoirDirection),
    );
    // Les domaines se calculent depuis les capacites ; la barre allume le
    // domaine qui contient la page (les pages de l'ancien « Personnes » et les
    // classes d'« Operations » ont change de domaine sans changer d'adresse) et
    // montre les nombres « a faire ».
    final CapacitesDirection? capacites = ref
        .watch(capacitesEffectivesProvider)
        .value;
    final CompteursGestion? compteurs = ref
        .watch(compteursGestionProvider)
        .value;
    // CY-E1 : « Demandes de creneaux » a son compteur, lu au serveur
    // (`compteurs.a_traiter`), seulement pour qui voit les classes.
    final int? creneauxATraiter =
        (capacites?.a(CapaciteDirection.classesVoir) ?? false)
        ? ref.watch(nombreDemandesCreneauxATraiterProvider).value
        : null;
    int? compteSousLien(String cle) => cle == 'creneaux.aTraiter'
        ? creneauxATraiter
        : compteurs?.pourSousLien(cle);
    final bool associe = ref.watch(
      sessionProvider.select((SessionState s) => s.role == AppRole.associe),
    );
    final bool bureauExterne = ref.watch(
      sessionProvider.select(
        (SessionState s) =>
            s.role == AppRole.teacher || s.role == AppRole.accountant,
      ),
    );
    if (bureauExterne &&
        (_studioSeul(capacites) ||
            ((capacites?.missionCandidatures ?? false) &&
                Routes.estAuStudio(adresseRouteurSur(context)?.path ?? '')))) {
      return _CoquilleStudio(child: child);
    }
    final bool restreint = associe || bureauExterne;
    final AppRole? roleDuBureau = ref.watch(
      sessionProvider.select((SessionState s) => s.role),
    );
    // Un associe dont les capacites se lisent a ses domaines ; sinon la coquille
    // d'avant (une page, les candidatures).
    final List<AdminDomaine>? domainesAssocie = associe
        ? domainesDeLAssocie(capacites)
        : null;
    final bool ancienneCoquille = associe && domainesAssocie == null;

    // ALERTE-1 : la cloche n'existe que si la capacite « alertes » rend
    // quelque chose (jamais en production avant DASH-BR-03, Q5) ; son point
    // dit qu'une alerte urgente est ouverte. Jamais deduite du role.
    // H5-H6 (STU-1) : un collaborateur n'a ni la cloche ni les messages de la
    // direction ; leurs lectures (reservees a la direction) ne partent pas.
    final int? urgentes = restreint ? null : ref.watch(alertesUrgentesProvider);

    // Un message attend (candidat, ou toute conversation de la direction) :
    // l'acces aux Messages se pose dans l'en-tete avec son nombre, mis a jour
    // en direct ; rien sinon.
    final int messagesNonLus = restreint
        ? 0
        : ref.watch(nonLusMessagesProvider).value ?? 0;
    // La page affichee allume l'icone qui y mene.
    final String chemin = adresseRouteurSur(context)?.path ?? '';
    final bool surMessages = chemin.startsWith(
      Routes.adminCommunicationsMessages,
    );
    final bool surAlertes = chemin.startsWith(Routes.adminAlertes);
    // La premiere page d'un collaborateur est la racine de son bureau, comme
    // l'Accueil pour la direction : le retour n'y mene nulle part (le telephone
    // quitte, l'ordinateur ne fait rien). Avant, il menait a l'Accueil, qui
    // renvoyait a la meme page.
    final String? racineBureau = bureauExterne && capacites != null
        ? premierePageBureau(capacites)
        : null;
    final bool aLaRacine =
        (domaine == AdminDomaine.accueil && !sousPage) ||
        (racineBureau != null && chemin == racineBureau);

    // La loupe d'en-tete ouvre aussi la recherche metier, quand un domaine est
    // servi a l'espace administration.
    final bool rechercheServie =
        ref
            .watch(rechercheServieProvider(EspaceRecherche.administration))
            .value ??
        false;

    // La touche retour du systeme fait comme la fleche. Ce qui est le plus
    // proche se ferme d'abord (une boite, le detail d'une liste, une page
    // empilee : le navigateur et les `PopScope` des pages decident) ; seulement
    // quand rien ne s'est ferme (bas de la pile : lien direct, rechargement,
    // onglet), le parent logique au lieu de quitter. Sur l'Accueil, rien ne
    // change (au telephone, on quitte). Le meme retour que toute coquille
    // ([_RetourDeCoquille]) : la touche retour du systeme et le glissement
    // depuis le bord.
    return ThemeEspace(
      teinte: bureauExterne ? TeinteEspace.studio : TeinteEspace.academie,
      child: _RetourDeCoquille(
        aLaRacine: aLaRacine,
        child: RaccourciRecherche(
          actif: rechercheServie && !restreint,
          child: AdminShell(
            onRechercheMetier: rechercheServie && !restreint
                ? () => _empiler(context, Routes.recherche)
                : null,
            domaines: bureauExterne
                ? domainesDuBureau(capacites)
                : ancienneCoquille
                ? const <AdminDomaine>[AdminDomaine.equipe]
                : domainesAssocie ??
                      domainesAdmin(
                        voitDirection: voitDirection,
                        capacites: capacites,
                      ),
            domaineActif: domaine,
            compteursSousLiens: <String, int>{
              for (final MapEntry<String, String> e
                  in compteurDuSousLien().entries)
                if ((compteSousLien(e.value) ?? 0) > 0)
                  e.key: compteSousLien(e.value)!,
            },
            compteursDomaines: <AdminDomaine, int>{
              for (final AdminDomaine d in AdminDomaine.values)
                if (cleCompteurDuDomaine(d) case final String cle)
                  if ((compteurs?.pourSousLien(cle) ?? 0) > 0)
                    d: compteurs!.pourSousLien(cle)!,
            },
            onAller: aller,
            onCompte: () => _empiler(context, Routes.compte),
            // La deconnexion dans le menu du compte, en haut a droite.
            onDeconnexion: () => unawaited(seDeconnecter(context, ref)),
            // Le retour ramene d'ou l'on vient. Une page empilee est retiree (la
            // precedente revient avec son adresse, donc ses filtres) ; sinon
            // (lien direct, rechargement, onglet de la barre laterale) le parent
            // logique, et l'Accueil a la racine d'une rubrique. Aucun retour sur
            // l'Accueil.
            onRetour: aLaRacine ? null : () => retourBureau(context),
            cloche: urgentes == null || restreint
                ? null
                : ClocheNotifications(
                    // Une seule cloche dans l'en-tete, celle des notifications :
                    // les alertes ont leur propre icone.
                    icone: AppIcons.avertissement,
                    onPress: () => aller(Routes.adminAlertes),
                    actif: surAlertes,
                    nonLues: urgentes,
                    libelleSemantique: switch (urgentes) {
                      0 => t.alertes.cloche,
                      1 => t.alertes.clocheUneUrgente,
                      _ => t.alertes.clocheUrgentes(nombre: urgentes),
                    },
                  ),
            // L'icone des messages reste a sa place, compteur a zero compris ;
            // seul l'associe ne l'a pas.
            messages: restreint
                ? null
                : ClocheNotifications(
                    key: const ValueKey<String>('admin-messages-non-lus'),
                    icone: AppIcons.discussion,
                    onPress: () => aller(Routes.adminCommunicationsMessages),
                    actif: surMessages,
                    nonLues: messagesNonLus,
                    libelleSemantique: messagesNonLus == 0
                        ? t.com.messages.direct.icone
                        : messagesNonLus == 1
                        ? t.com.messages.direct.iconeUnNonLu
                        : t.com.messages.direct.iconeNonLus(
                            nombre: messagesNonLus,
                          ),
                  ),
            // Le bandeau d'alerte urgente, en tete de toute page ouverte, sauf
            // sous l'Accueil : le Centre de commande et la page des alertes
            // montrent deja l'alerte en tete (D7, une information une fois). Pose
            // seulement quand une alerte urgente est ouverte ; fige en haut par
            // la coquille, hors de la zone qui defile.
            bandeau:
                restreint ||
                    domaine == AdminDomaine.accueil ||
                    (urgentes ?? 0) == 0
                ? null
                : BandeauAlerteUrgente(
                    onOuvrir: () => aller(Routes.adminAlertes),
                  ),
            // La cloche mene a la `NotificationsPage` existante. Posee par la
            // route, sous le prefixe `/admin` que la garde reserve a l'admin : la
            // coquille ne lit aucun role.
            onNotifications: restreint
                ? null
                : () => aller(Routes.adminNotifications),
            notificationsActives: notificationsOuvertes,
            // La cloche ouvre le panneau ou la feuille.
            clocheNotifications: restreint
                ? null
                : ClocheCoquille(
                    actif: notificationsOuvertes,
                    cheminPage: Routes.adminNotifications,
                  ),
            // Les pages de chaque domaine dans le panneau (tablette et
            // ordinateur), avec les memes interrupteurs que les pages. La
            // politique KYC n'y est pas : savoir qui peut la regler demande de
            // lire la politique, et la coquille ne lit rien de plus sur chaque
            // page ; quand elle s'ouvre a quelqu'un, les pages de Configuration
            // gardent leur selecteur (le panneau ne porte pas toutes leurs
            // sections).
            sousLiens: bureauExterne
                ? (capacites == null
                      ? const <AdminDomaine, List<SousLien>>{}
                      : sousLiensDuBureau(capacites, sousLiensAdmin()))
                : domainesAssocie != null
                ? sousLiensDeLAssocie(capacites!, sousLiensAdmin())
                : ancienneCoquille
                ? <AdminDomaine, List<SousLien>>{
                    AdminDomaine.equipe: <SousLien>[
                      (
                        libelle: t.admin.candidatures.titre,
                        chemin: Routes.adminPersonnesCandidatures,
                      ),
                    ],
                  }
                : sousLiensAdmin(
                    vueGlobaleFinance: ref.watch(
                      vueGlobaleFinanceOuverteProvider,
                    ),
                    reserveDelegation: ref.watch(
                      reserveDelegationOuverteProvider,
                    ),
                  ),
            // Avec sa requete : « Sans classe » et « Eleves » partagent une
            // adresse, la vue les distingue (`sousLienCourant`).
            cheminCourant: adresseRouteurSur(context)?.toString(),
            // Au telephone, une conversation ouverte porte sa propre barre ; la
            // coquille s'efface.
            conversationOuverte: Routes.estConversationOuverte(
              adresseRouteurSur(context)?.path ?? '',
            ),
            // BE-2b : la coquille annonce aux pages celles qu'elle laisse ouvrir
            // (navigation par role, la barriere reste la RLS) ; une page ne lit
            // jamais le role.
            entreeEspace: bureauExterne ? entreeMonEspace(roleDuBureau) : null,
            // « Bureau de la direction », ecrit au cercle Compte et dans la barre
            // du telephone, pour un collaborateur.
            contexte: bureauExterne
                ? libelleEspace(EspaceTravail.bureau)
                : null,
            // Les sous-navigations d'un enseignant ou d'un comptable ne montrent
            // que les pages que ses droits ouvrent (une mission : les
            // Candidatures, et rien de plus).
            child: bureauExterne
                ? PagesOuvertesCoquille(
                    chemins: capacites == null
                        ? const <String>{}
                        : <String>{
                            for (final List<SousLien> liens
                                in sousLiensDuBureau(
                                  capacites,
                                  sousLiensAdmin(),
                                ).values)
                              for (final SousLien l in liens) l.chemin,
                          },
                    // Le bureau pose son contexte.
                    child: MarqueContexte(
                      espace: EspaceTravail.bureau,
                      child: _BureauRestreint(child: child),
                    ),
                  )
                : associe
                ? PagesOuvertesCoquille(
                    chemins: const <String>{Routes.adminPersonnesCandidatures},
                    child: child,
                  )
                : child,
          ),
        ),
      ),
    );
  }
}

/// V1-EQUIPE-INVITER-EXISTANT : pour un enseignant ou un comptable, une page de
/// la direction que ses capacites ne couvrent pas l'a renvoye ici ; la phrase le
/// dit, une fois, en tete de la premiere page qu'il peut ouvrir.
class _BureauRestreint extends ConsumerWidget {
  const _BureauRestreint({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool renvoye =
        adresseRouteurSur(context)?.queryParameters[parametreBureauRestreint] ==
        '1';
    if (!renvoye) return child;
    // Une personne qui n'a qu'une mission lit le mot de ce qu'on lui confie.
    final CapacitesDirection? caps = ref.watch(capacitesBureauProvider);
    final bool missionSeule =
        caps != null && caps.vide && caps.missionCandidatures;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: BandeauAttention(
            key: const ValueKey<String>('bureau-restreint'),
            titre: missionSeule
                ? t.compte.bureauHorsMissionsTitre
                : t.compte.bureauRestreintTitre,
            message: missionSeule
                ? t.compte.bureauHorsMissions
                : t.compte.bureauRestreint,
            ton: TonEtat.avertissement,
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// `/compte` : « Mon espace » de l'Interface guidee quand le Mode
/// Accessibilite est actif, sinon le Compte commun.
class _CompteSelonMode extends ConsumerWidget {
  const _CompteSelonMode();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      // Garde-cap, 08/11/2026 : seul le compte qui peut demander la
      // presentation standard (eleve mineur) voit « Mon espace » guide ;
      // tout autre compte en Interface guidee garde le Compte entier
      // (« Mes donnees », espaces, bascule du mode).
      ref.watch(modeAccessibiliteActifProvider) &&
          ref.watch(sessionProvider).peutDemanderPresentationStandard
      ? const MonEspaceAccessibiliteBranche()
      : const ComptePage();
}
