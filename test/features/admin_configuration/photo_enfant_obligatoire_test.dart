// GESTION-ELEVES V1-S-PLACEMENT (29/11/2026) : l'interrupteur « Photo obligatoire pour placer un enfant » de
// Configuration > Fonctionnalites : allume par defaut (cle jamais lue), ecrit `false` puis `true`, trois langues.
// Captures R3 (sautees sans CAPTURE_DIR) :
//   CAPTURE_DIR=docs/current/captures/E2E/ge-placement flutter test \
//     test/features/admin_configuration/photo_enfant_obligatoire_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_configuration_fonctionnalites/fonctionnalites_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';

class _Config implements ServiceConfiguration {
  _Config(this.valeurs);

  final Map<String, Object?> valeurs;
  final List<(String, Object)> ecritures = <(String, Object)>[];

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async => <ValeurConfig>[
    for (final String c in cles)
      if (valeurs.containsKey(c)) ValeurConfig(cle: c, valeur: valeurs[c]),
  ];

  @override
  Future<void> ecrire(String cle, Object valeur) async {
    ecritures.add((cle, valeur));
    valeurs[cle] = valeur;
  }
}

const String _cle = 'placement.photo_enfant_obligatoire';

Future<void> _monter(
  WidgetTester tester,
  _Config config, {
  Size taille = const Size(390, 900),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const FonctionnalitesPage(),
      surcharges: <Override>[
        serviceConfigurationProvider.overrideWithValue(config),
        peutReglerPolitiqueKycProvider.overrideWithValue(false),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  testWidgets('cle jamais lue : allume ; un appui ecrit false puis true', (
    WidgetTester tester,
  ) async {
    final _Config config = _Config(<String, Object?>{});
    await _monter(tester, config);
    expect(find.text(t.admin.fonctionnalites.photoEnfant), findsOneWidget);
    expect(
      find.text('Photo obligatoire pour placer un enfant'),
      findsOneWidget,
    );
    final Finder interrupteur = find.byType(Switch).at(1);
    expect(tester.widget<Switch>(interrupteur).value, isTrue);
    await tester.tap(interrupteur);
    await tester.pumpAndSettle();
    expect(config.ecritures, <(String, Object)>[(_cle, false)]);
    expect(tester.widget<Switch>(find.byType(Switch).at(1)).value, isFalse);
    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();
    expect(config.ecritures.last, (_cle, true));
  });

  testWidgets('reglage eteint en base : l\'interrupteur est eteint', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Config(<String, Object?>{_cle: false}));
    expect(tester.widget<Switch>(find.byType(Switch).at(1)).value, isFalse);
  });

  testWidgets('« Classes et placement » : chaque reglage du serveur, sa phrase '
      'et ses bornes ; un serveur d\'avant n\'a pas la ligne', (
    WidgetTester tester,
  ) async {
    final _Config config = _Config(<String, Object?>{
      clePlacementAvis: true,
      clePlacementAttente: 30,
      clePlacementEcart: 240,
    });
    await _monter(tester, config, taille: const Size(390, 1800));
    final r = t.placer.reglages;
    expect(find.text(r.titre), findsOneWidget);
    expect(find.text(r.longue), findsOneWidget);
    expect(find.text(r.ecart), findsOneWidget);
    expect(find.text(r.journee), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('reglage-$clePlacementAvis')),
        matching: find.byType(Switch),
      ),
    );
    await tester.pumpAndSettle();
    expect(config.ecritures, <(String, Object)>[(clePlacementAvis, false)]);
  });

  group('captures R3', skip: sautSansCapture, () {
    for (final (AppLocale langue, double largeur) cas in <(AppLocale, double)>[
      (AppLocale.fr, 390),
      (AppLocale.fr, 1440),
      (AppLocale.ar, 390),
    ]) {
      testWidgets('${cas.$1.name} ${cas.$2.toInt()}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$1));
        await _monter(
          tester,
          _Config(<String, Object?>{
            _cle: true,
            clePlacementAvis: true,
            clePlacementAttente: 30,
            clePlacementJournee: 360,
            clePlacementEcart: 240,
          }),
          taille: Size(cas.$2, cas.$2 < 600 ? 1700 : 900),
        );
        await capturerVue(
          tester,
          'config_photo_obligatoire_${cas.$1.name}_${cas.$2.toInt()}',
        );
      });
    }
  });
}
