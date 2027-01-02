// L'interrupteur du placement direct : sans branchement serveur, il dit
// pourquoi et ne rend aucune commande ; branche, il porte l'avertissement.
// 1280, 390, texte x2, arabe (RTL) : aucun debordement.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_vitrine_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_configuration_fonctionnalites/ligne_placement_direct.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/aucun_mot_coupe.dart';
import '../../support/demo/vitrine_direction_demo.dart';

Future<void> _monter(
  WidgetTester tester,
  Widget enfant, {
  required VitrineDirectionFausse port,
  double largeur = 390,
  double hauteur = 3000,
  double echelle = 1,
  TextDirection direction = TextDirection.ltr,
  bool attendre = true,
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portVitrineDirectionProvider.overrideWithValue(port),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext contexte, Widget? app) => Directionality(
            textDirection: direction,
            child: MediaQuery(
              data: MediaQuery.of(contexte)
                  .copyWith(textScaler: TextScaler.linear(echelle)),
              child: app!,
            ),
          ),
          home: Scaffold(body: SingleChildScrollView(child: enfant)),
        ),
      ),
    ),
  );
  if (attendre) await _laisser(tester);
}

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('L\'interrupteur du placement direct', () {
    testWidgets('non branche : une phrase vraie, aucune commande', (
      tester,
    ) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse();
      await _monter(tester, const LignePlacementDirect(), port: port);
      expect(
        find.textContaining('Pas encore branché sur le serveur'),
        findsOneWidget,
      );
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Éteint'), findsOneWidget);
      expect(port.reglages_, isEmpty);
    });

    testWidgets('branche : l\'avertissement et un vrai interrupteur', (
      tester,
    ) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(branche: true);
      await _monter(tester, const LignePlacementDirect(), port: port);
      expect(find.textContaining('placée sans votre accord'), findsOneWidget);
      expect(find.byKey(LignePlacementDirect.cleInterrupteur), findsOneWidget);
      await tester.tap(find.byKey(LignePlacementDirect.cleInterrupteur));
      await _laisser(tester);
      expect(port.reglages_, <bool>[true]);
    });

    for (final (String nom, double largeur, double echelle, TextDirection dir)
        in <(String, double, double, TextDirection)>[
          ('1280', 1280, 1, TextDirection.ltr),
          ('390, texte x2', 390, 2, TextDirection.ltr),
          ('arabe, 390, texte x2', 390, 2, TextDirection.rtl),
        ]) {
      testWidgets('largeurs : $nom', (tester) async {
        await _monter(
          tester,
          const LignePlacementDirect(),
          port: VitrineDirectionFausse(),
          largeur: largeur,
          echelle: echelle,
          direction: dir,
        );
        expect(tester.takeException(), isNull);
        verifierEcranSansMotCoupe(tester);
      });
    }
  });
}
