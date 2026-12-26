import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/planning/service_planning.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_groupe/port_groupes.dart';
import '../../core/tc_observation/port_historique_observations.dart';
import 'filtres_historique.dart';

// Les lectures de l'Historique du tuteur. Aucune n'invente : une classe qui ne
// se nomme pas reste « Classe non disponible », un enseignant sans titre connu
// garde son prenom seul.

/// Les classes COURANTES du foyer, par identifiant (`mes_groupes_famille_v`).
/// Vide si la lecture echoue : la classe est un complement de la ligne.
final Provider<Map<String, GroupSummaryVM>> classesCourantesProvider =
    Provider<Map<String, GroupSummaryVM>>((Ref ref) {
      final AsyncValue<List<GroupSummaryVM>> v = ref.watch(mesGroupesProvider);
      if (!v.hasValue || v.hasError) {
        return const <String, GroupSummaryVM>{};
      }
      return <String, GroupSummaryVM>{
        for (final GroupSummaryVM g in v.requireValue) g.groupeId: g,
      };
    });

/// Le nom de la classe [groupeId], ou « Classe non disponible ».
String nomClasse(String? groupeId, Map<String, GroupSummaryVM> classes) {
  final GroupSummaryVM? g = groupeId == null ? null : classes[groupeId];
  return g?.libelle ?? t.historique.classeInconnue;
}

/// L'enseignant d'une seance : « Sayyida Amina » quand la classe courante
/// nomme ce meme enseignant ou qu'un remplacant l'a donnee, sinon le prenom tel
/// que la seance le porte.
String enseignantAffiche(Seance seance, GroupSummaryVM? classe) {
  final EnseignantVM? e = classe?.enseignant;
  if (e != null && e.enseignantId == seance.enseignantId) {
    return LibellesGroupe.enseignantNomme(e);
  }
  return switch (seance.remplacant) {
    null => seance.enseignantPrenom,
    final EnseignantVM r => LibellesGroupe.enseignantNomme(r),
  };
}

/// Le prenom d'un profil eleve du foyer, ou « Eleve ».
String prenomEleve(String? eleveId, List<ProfilEleveFoyer> profils) {
  for (final ProfilEleveFoyer p in profils) {
    if (p.eleveId == eleveId) {
      return p.prenom;
    }
  }
  return t.historique.observations.eleveInconnu;
}

/// Les filtres du segment Observations, en memoire de session : ils survivent
/// a l'ouverture d'un detail, au changement d'onglet et d'enfant, jamais au
/// redemarrage (rien sur le disque d'un appareil partage). Seule la classe ne
/// suit pas un autre enfant : celle de l'un n'est pas celle de l'autre.
class FiltresObservations
    extends Notifier<FiltresHistorique<StatutObservation>> {
  @override
  FiltresHistorique<StatutObservation> build() {
    ref.listen<String?>(
      eleveSelectionneProvider.select(
        (AsyncValue<ProfilEleveFoyer?> e) => e.value?.eleveId,
      ),
      (String? _, String? _) => state = state.avecClasse(null),
    );
    return const FiltresHistorique<StatutObservation>();
  }

  /// Pose de nouveaux filtres.
  void poser(FiltresHistorique<StatutObservation> filtres) => state = filtres;
}

/// Les filtres du segment Observations.
final NotifierProvider<
  FiltresObservations,
  FiltresHistorique<StatutObservation>
>
filtresObservationsProvider =
    NotifierProvider<FiltresObservations, FiltresHistorique<StatutObservation>>(
      FiltresObservations.new,
    );

/// Une page de seances observees par la personne connectee (port K4). Oubliee
/// des qu'elle n'est plus montree : une visite faite entre-temps se voit.
final FutureProviderFamily<
  PageObservations,
  ({DemandeObservations demande, String? curseur})
>
pageObservationsProvider = FutureProvider.autoDispose
    .family<PageObservations, ({DemandeObservations demande, String? curseur})>(
      (Ref ref, ({DemandeObservations demande, String? curseur}) cle) => ref
          .watch(portHistoriqueObservationsProvider)
          .page(cle.demande, curseur: cle.curseur),
    );

/// Les visites d'une seance pour un eleve (port K4).
final FutureProviderFamily<ObservationsSeance?, (String, String?)>
detailObservationsProvider =
    FutureProvider.family<ObservationsSeance?, (String, String?)>(
      (Ref ref, (String, String?) cle) => ref
          .watch(portHistoriqueObservationsProvider)
          .detail(seanceId: cle.$1, enfantId: cle.$2),
    );
