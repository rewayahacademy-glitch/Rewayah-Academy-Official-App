// La lecture de `tarifs_publics()` pour les tests, au format du serveur.
// Valeurs de test ; l'application ne les ecrit jamais en dur.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/finance/tarifs_publics.dart';

/// Un port qui rend une politique `courante` avec ses deux prix (en unites
/// mineures).
class TarifsFaux implements PortTarifsPublics {
  /// Cree le port.
  const TarifsFaux({this.enfant = 5500, this.adulte = 6500});

  /// Le prix mensuel d'un enfant, en cents.
  final int enfant;

  /// Le prix mensuel d'un adulte, en cents.
  final int adulte;

  @override
  Future<bool> coursIndividuelOuvert() async => false;

  @override
  Future<Object?> lire() async => <String, Object?>{
    'courante': <String, Object?>{
      'devise': 'USD',
      'tarifEnfantMineur': enfant,
      'tarifAdulteMineur': adulte,
    },
  };
}

/// La surcharge a poser dans le `ProviderScope` d'un test.
Override surchargeTarifs([PortTarifsPublics port = const TarifsFaux()]) =>
    portTarifsPublicsProvider.overrideWithValue(port);
