// ONGLETS-FAMILLE (11/12/2026) : la barre de la famille est Accueil, Messages,
// Suivi, Compte ; le Foyer n'y est plus (branche cachee, rangee dans Compte).

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

void main() {
  test('la barre du tuteur : Accueil, Messages, Suivi, Compte', () {
    final List<Destination> d = destinationsPour(
      role: AppRole.guardian,
      mode: InterfaceMode.standard,
    );
    expect(d.map((Destination x) => x.chemin).toList(), <String>[
      Routes.tuteurAccueil,
      Routes.tuteurMessages,
      Routes.tuteurSuivi,
      Routes.tuteurCompte,
    ]);
    expect(d.where((Destination x) => x.chemin == Routes.tuteurFoyer), isEmpty);
    expect(d.last.compte, isTrue);
  });
}
