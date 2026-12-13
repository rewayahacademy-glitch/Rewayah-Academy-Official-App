// FLUIDITE-REACTIVITE (lot 2, ligne 53 de la carte des consequences,
// 13/12/2026 ; CONTRAT-COMPORTEMENT §3 : « tous les compteurs et toutes les
// listes qui le montrent changent avec lui ») : apres un geste de la gestion
// des eleves (placer, creer une classe depuis des demandes, transferer,
// corriger, prendre en charge, pause...), les listes Eleves, Familles,
// Classes, Demandes, Arrivees, le dossier de l'eleve, le dossier de la classe
// et les compteurs de la barre se relisent ensemble.
//
// UN seul endroit : la liste [lecturesApresGeste]. Les ecrans n'y recopient
// rien. Les gestes qui passent par `appelerGeste` (et les quelques
// adaptateurs qui ne passent pas par lui) emettent [signalerGeste] ; le
// relais [relaisGestesProvider], monte par `RewayahApp`, appelle
// [apresGeste]. Une lecture qu'aucun ecran ne regarde n'est pas relue
// (Riverpod la marque seulement a relire) : le cout d'un geste reste celui
// des listes affichees.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../../features/admin_demandes_creneaux/demande_entiere.dart'
    show demandeEntiereProvider;
import '../../features/admin_eleves/eleves_page.dart'
    show elevesPremierePageProvider;
import '../../features/admin_familles/familles_donnees.dart'
    show familleProvider, famillesChoixProvider;
import '../../features/admin_familles/familles_page.dart'
    show famillesPremierePageProvider;
import '../../features/admin_inscriptions/etat_inscriptions.dart'
    show dossierInscriptionProvider, pageArriveesProvider;
import '../../features/admin_personnes/dossier/fournisseurs_dossier.dart'
    show conseilsEleveProvider, dossierEleveProvider, familleDossierProvider;
import '../admin/fiche_eleve_direction.dart' show ficheEleveDirectionProvider;
import '../admin/port_classes_admin.dart' show pageClassesAdminProvider;
import '../admin/service_groupes.dart'
    show groupesProvider, membresGroupeProvider;
import '../admin/service_plan_classe.dart' show placementsAFaireProvider;
import '../calendrier/port_calendrier.dart'
    show filePausesProvider, lecturePausesProvider;
import 'dossier_classe.dart' show dossierClasseProvider;
import 'lecture_classes.dart' show horairesClassesProvider, listeClassesProvider;
import 'port_compteurs.dart'
    show compteursGestionProvider, nombreNomsAVerifierProvider;
import 'port_demandes_creneaux.dart'
    show
        demandesCreneauxProvider,
        groupesCreneauxProvider,
        nombreDemandesCreneauxATraiterProvider;
import 'port_vitrine_direction.dart' show fileChoixClasseProvider;
import 'signal_gestes.dart';

/// Ce qu'un geste de la gestion des eleves peut changer : **toute nouvelle
/// liste ou tout nouveau compteur de la direction qui montre un eleve, une
/// famille, une classe ou une demande s'ajoute ICI**, et nulle part ailleurs.
final List<ProviderOrFamily> lecturesApresGeste = <ProviderOrFamily>[
  // La barre laterale : ses pastilles.
  compteursGestionProvider,
  nombreNomsAVerifierProvider,
  nombreDemandesCreneauxATraiterProvider,
  // Eleves, Familles, Arrivees : les listes et leurs dossiers.
  elevesPremierePageProvider,
  dossierEleveProvider,
  ficheEleveDirectionProvider,
  conseilsEleveProvider,
  famillesPremierePageProvider,
  famillesChoixProvider,
  familleProvider,
  familleDossierProvider,
  pageArriveesProvider,
  dossierInscriptionProvider,
  // Classes : la liste, les horaires, le dossier d'une classe, ses membres,
  // les placements a faire.
  groupesProvider,
  pageClassesAdminProvider,
  listeClassesProvider,
  horairesClassesProvider,
  dossierClasseProvider,
  membresGroupeProvider,
  placementsAFaireProvider,
  // Demandes de creneaux et choix de classe de la vitrine.
  demandesCreneauxProvider,
  groupesCreneauxProvider,
  demandeEntiereProvider,
  fileChoixClasseProvider,
  // Pauses.
  filePausesProvider,
  lecturePausesProvider,
];

/// Relit tout ce qu'un geste peut avoir change. [invalider] est
/// `ref.invalidate`, d'un `Ref` comme d'un `WidgetRef`.
void apresGeste(void Function(ProviderOrFamily) invalider) {
  for (final ProviderOrFamily p in lecturesApresGeste) {
    invalider(p);
  }
}

/// Le relais : a chaque [signalerGeste], [apresGeste]. **Monte par
/// `RewayahApp` seulement**, comme la veille de fraicheur.
final Provider<void> relaisGestesProvider = Provider<void>((Ref ref) {
  void relire() => apresGeste(ref.invalidate);
  gestesAboutis.addListener(relire);
  ref.onDispose(() => gestesAboutis.removeListener(relire));
});
