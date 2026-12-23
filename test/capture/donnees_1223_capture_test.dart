// Captures de Conservation des donnees avec l'effacement automatique, eteint
// puis allume, a 390, 1280 et 1440, en francais et en arabe. Sautees sans
// CAPTURE_DIR. Aucune donnee de personne.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_configuration_conservation_donnees/conservation_donnees_page.dart';

import 'outil_capture.dart';

class _Config implements ServiceConfiguration {
  _Config({required this.actif});

  final bool actif;

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async => <ValeurConfig>[
    for (final String c in cles)
      ValeurConfig(
        cle: c,
        valeur: switch (c) {
          'recording_retention_days' => 30,
          'kyc_retention_days' => 90,
          'compte.suppression_delai_jours' => 14,
          _ => actif,
        },
      ),
  ];

  @override
  Future<void> ecrire(String cle, Object valeur) async {}
}

void main() {
  group('Capture : DONNEES-1223', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (String, Size, AppLocale, bool) cas
        in <(String, Size, AppLocale, bool)>[
          ('390_fr_eteint', const Size(390, 844), AppLocale.fr, false),
          ('390_ar_allume', const Size(390, 844), AppLocale.ar, true),
          ('1280_fr_eteint', const Size(1280, 800), AppLocale.fr, false),
          ('1440_fr_allume', const Size(1440, 900), AppLocale.fr, true),
        ]) {
      testWidgets(cas.$1, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$3));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        fixerVueCapture(tester, cas.$2, 1);
        await tester.pumpWidget(
          hoteCapture(
            const ConservationDonneesPage(),
            surcharges: <Override>[
              serviceConfigurationProvider.overrideWithValue(
                _Config(actif: cas.$4),
              ),
              etatEffacementProvider.overrideWith(
                (_) async => (dus: 23, attenteTropLongue: 0),
              ),
              peutReglerPolitiqueKycProvider.overrideWithValue(false),
            ],
          ),
        );
        await stabiliser(tester);
        expect(
          find.text(t.admin.conservationDonnees.effacement),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, cas.$1)}');
      });
    }
  });
}
