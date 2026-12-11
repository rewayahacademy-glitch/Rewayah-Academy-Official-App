// Captures du lot C7-BUGS (directeur, PDF du 01/12/2026) : le halo « A lire »
// du profil (bug 3 : pastille, menu du pied) et l'ombre de la barre du bas
// (bug 5), a 390 x 844, 1280 x 800 et 1440 x 900, avec le VRAI NavShell et les
// vraies destinations de l'enseignant. `C7_PHASE` (avant, apres) prefixe les
// noms pour poser cote a cote le rendu d'avant et celui d'apres le correctif.
// Saute sans CAPTURE_DIR (test/capture/LISEZ-MOI.md).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../support/harnais.dart' show sansPersonneConnectee;
import 'outil_capture.dart';

final String _phase = Platform.environment['C7_PHASE'] ?? 'apres';

void main() {
  group('Capture : C7-BUGS 3 et 5', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1280, 800),
      const Size(1440, 900),
    ]) {
      for (final (bool menu, bool sombre) cas in <(bool, bool)>[
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ]) {
        final bool menu = cas.$1;
        final bool sombre = cas.$2;
        final String nom =
            'c7_${_phase}_halo_${taille.width.toInt()}'
            '_${sombre ? 'sombre' : 'clair'}${menu ? '_menu' : ''}';
        testWidgets(nom, (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          final List<Destination> destinations = destinationsPour(
            role: AppRole.teacher,
            mode: InterfaceMode.standard,
          );
          await tester.pumpWidget(
            hoteCapture(
              Builder(
                builder: (BuildContext contexte) => MediaQuery(
                  data: MediaQuery.of(contexte)
                      .copyWith(disableAnimations: true),
                  child: NavShell(
                    destinations: destinations,
                    indexActif: 0,
                    onAller: (_) {},
                    halo: EtatHaloCompte.nouveau(
                      nombre: 2,
                      chemin: Routes.enseignantNotifications,
                    ),
                    child: PageShell(
                      titre: destinations.first.libelle,
                      child: const SizedBox(height: 900),
                    ),
                  ),
                ),
              ),
              surcharges: <Override>[sansPersonneConnectee()],
              themeMode: sombre ? ThemeMode.dark : ThemeMode.light,
            ),
          );
          await tester.pumpAndSettle();
          if (menu) {
            final Finder pied = find.byKey(NavShell.piedCompteKey);
            await tester.tap(
              pied.evaluate().isNotEmpty
                  ? pied
                  : find.byKey(HaloCompte.pastilleKey),
            );
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, nom)}');
        });
      }
    }
  });
}
