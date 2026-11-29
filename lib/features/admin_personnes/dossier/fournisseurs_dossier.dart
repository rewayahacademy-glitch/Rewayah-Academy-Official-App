// V1-E-ELEVES-FAMILLES-B : les lectures du dossier de l'eleve (DECISION du
// directeur du 28/11/2026, DECISIONS F5 et C7). Chaque lecture est
// independante : le dossier d'un eleve reste lisible, avec sa fiche, meme si
// la phase, le placement ou les signalements ne sont pas disponibles.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/page_curseur.dart';
import '../../../core/gestion_eleves/port_conseils.dart';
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

/// La premiere page des classes conseillees pour un eleve, dans l'ordre du
/// serveur.
final conseilsEleveProvider = FutureProvider.autoDispose
    .family<PageCurseur<Conseil>, String>(
      (Ref ref, String eleveId) =>
          ref.watch(portConseilsProvider).classesConseillees(eleve: eleveId),
    );

/// Les signalements ouverts d'un eleve, par son matricule.
final signalementsEleveProvider = FutureProvider.autoDispose
    .family<List<SignalementEleve>, String>(
      (Ref ref, String matricule) =>
          ref.watch(portSignalementsEleveProvider).ouverts(matricule),
    );
