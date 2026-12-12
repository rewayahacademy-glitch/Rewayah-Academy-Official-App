// BARRE-FLUIDE-ONGLETS : capture 390 de la barre du tuteur, vraies polices.
// Saute sans CAPTURE_DIR (la CI ne l'execute jamais).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

import '../capture/outil_capture.dart';
import '../support/harnais.dart';

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('capture', skip: sautSansCapture, () {
    testWidgets('barre du tuteur a 390', (WidgetTester tester) async {
      fixerVueCapture(
        tester,
        const Size(390, 844),
        3,
        zoneSure: const EdgeInsets.only(top: 47, bottom: 34),
      );
      await tester.pumpWidget(
        hoteCapture(
          NavShell(
            destinations: destinationsPour(
              role: AppRole.guardian,
              mode: InterfaceMode.standard,
            ),
            indexActif: 0,
            onAller: (_) {},
            child: const Scaffold(body: SizedBox.expand()),
          ),
          surcharges: <Override>[sansPersonneConnectee()],
        ),
      );
      await stabiliser(tester);
      await capturer(tester, 'barre-tuteur-390');
    });
  });
}
