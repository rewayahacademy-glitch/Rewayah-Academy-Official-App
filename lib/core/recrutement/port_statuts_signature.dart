/// Ce que l'administration voit de la signature d'un dossier.
///
/// Ce port separe, cle par l'identifiant de dossier de la revue, evite de
/// toucher un port existant sans ligne « accepte ».
///
/// Les statuts sont calcules par le serveur : jamais compares cote client a une
/// constante de version.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Le statut d'une signature.
sealed class StatutSignature {
  const StatutSignature();
}

/// Signe a la version courante.
final class SigneVersionCourante extends StatutSignature {
  /// Cree le statut.
  const SigneVersionCourante();
}

/// Signe, mais a une ancienne version.
final class SigneAncienneVersion extends StatutSignature {
  /// Cree le statut.
  const SigneAncienneVersion(this.versionSignee);

  /// La version que la personne a signee.
  final String versionSignee;
}

/// Jamais signe.
final class NonSigne extends StatutSignature {
  /// Cree le statut.
  const NonSigne();
}

/// Les deux statuts d'un dossier.
@immutable
class StatutsSignature {
  /// Cree les statuts.
  const StatutsSignature({required this.contrat, required this.accuse});

  /// Le contrat enseignant.
  final StatutSignature contrat;

  /// L'accuse (enregistrement et visite de controle).
  final StatutSignature accuse;

  /// Vrai quand les deux sont a la version courante.
  bool get complets =>
      contrat is SigneVersionCourante && accuse is SigneVersionCourante;
}

/// Ce qui manque quand l'activation est refusee.
enum ManqueSignature { contrat, accuse }

/// Levee par la decision `valider` quand le contrat ou l'accuse n'est pas a la
/// version courante (course : les statuts lus avant la decision ont change).
/// Les adaptateurs de `PortRevueDossiers` la levent ; la revue la dit en
/// clair.
class ContratNonSigneVersionCourante implements Exception {
  /// Cree l'erreur.
  const ContratNonSigneVersionCourante(this.manque);

  /// Le ou les documents en defaut.
  final List<ManqueSignature> manque;
}

/// Le port.
abstract interface class PortStatutsSignature {
  /// Les statuts du dossier [dossierId] (celui de la revue), ou `null` quand
  /// le dossier n'a ni contrat ni accuse a signer (le serveur le sait ; l'ecran
  /// ne devine rien a partir d'un role).
  Future<StatutsSignature?> pour(String dossierId);
}

/// Le port : absent avant le branchement serveur. Absent, la revue n'affiche
/// pas la carte et ne bloque rien de plus : le serveur reste la barriere.
final Provider<PortStatutsSignature?> portStatutsSignatureProvider =
    Provider<PortStatutsSignature?>((Ref _) => null);

/// Les statuts d'un dossier, `null` quand le port est absent.
final FutureProviderFamily<StatutsSignature?, String>
statutsSignatureDossierProvider =
    FutureProvider.family<StatutsSignature?, String>((
      Ref ref,
      String dossierId,
    ) {
      final PortStatutsSignature? port = ref.watch(
        portStatutsSignatureProvider,
      );
      return port == null
          ? Future<StatutsSignature?>.value()
          : port.pour(dossierId);
    }, retry: (int _, Object _) => null);
