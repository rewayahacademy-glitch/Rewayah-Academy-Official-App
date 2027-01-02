// Chaque lecture est independante : le dossier d'un eleve reste lisible, avec
// sa fiche, meme si la phase, le placement ou les signalements ne sont pas
// disponibles.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/port_eleves.dart';
import '../../../core/gestion_eleves/signalements_eleve.dart';

/// Le dossier d'un eleve (`dossier_eleve`) : phase, signaux, famille, depart,
/// journal. Nul si l'eleve n'existe pas ; en erreur si la lecture echoue.
final dossierEleveProvider = FutureProvider.autoDispose
    .family<DossierEleve?, String>(
      (Ref ref, String eleveId) =>
          ref.watch(portElevesProvider).dossier(eleveId),
    );

/// L'arbre de la famille (`lire_famille`) : les freres et soeurs, la demande.
final familleDossierProvider = FutureProvider.autoDispose
    .family<Famille?, String>(
      (Ref ref, String foyerId) =>
          ref.watch(portFamillesProvider).lire(foyerId),
    );

/// Les signalements ouverts d'un eleve, par son matricule.
final signalementsEleveProvider = FutureProvider.autoDispose
    .family<List<SignalementEleve>, String>(
      (Ref ref, String matricule) =>
          ref.watch(portSignalementsEleveProvider).ouverts(matricule),
    );
