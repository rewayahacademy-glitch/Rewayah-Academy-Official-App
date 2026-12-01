// L2-05 : les captures de l'administration des offres vitrine. Sautees sans
// CAPTURE_DIR (voir test/capture/LISEZ-MOI.md). Ecran isole, sans la coquille
// administrateur, avec le port de demonstration.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_vitrine_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offres_admin_demo.dart';
import 'package:rewayah_academy/core/offres/port_offres_admin.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/admin_offres/admin_offres_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/vitrine_direction_demo.dart';
import '../../support/tarifs_faux.dart';

Future<void> _prendre(
  WidgetTester tester, {
  required String nom,
  required double largeur,
  required double hauteur,
  bool arabe = false,
  bool sombre = false,
  bool vide = false,
  bool formulaire = false,
}) async {
  if (arabe) {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
  } else {
    LocaleSettings.setLocaleSync(AppLocale.fr);
  }
  addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  fixerVueCapture(tester, Size(largeur, hauteur), 1);
  masquerRubanDebug();
  await tester.pumpWidget(
    hoteCapture(
      const AdminOffresPage(),
      themeMode: sombre ? ThemeMode.dark : ThemeMode.light,
      surcharges: <Override>[
        portOffresAdminProvider.overrideWithValue(
          OffresAdminDemo(offres: vide ? <OffreAdmin>[] : null),
        ),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        portVitrineDirectionProvider.overrideWithValue(
          VitrineDirectionFausse(
            cartesProfil: vide ? const <Map<String, Object?>>[] : null,
          ),
        ),
        surchargeTarifs(),
      ],
    ),
  );
  await stabiliser(tester);
  if (formulaire) {
    await tester.tap(find.byKey(const ValueKey<String>('offres-nouvelle')));
    await stabiliser(tester);
  }
  debugPrint('PNG ${await capturer(tester, nom)}');
}

void main() {
  group('Capture : L2-05', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    testWidgets(
      'liste 390 clair',
      (WidgetTester t) => _prendre(
        t,
        nom: 'L2-05_offres_390_light',
        largeur: 390,
        hauteur: 1100,
      ),
    );
    testWidgets(
      'liste 1440 clair',
      (WidgetTester t) => _prendre(
        t,
        nom: 'L2-05_offres_1440_light',
        largeur: 1440,
        hauteur: 900,
      ),
    );
    testWidgets(
      'liste 1440 sombre',
      (WidgetTester t) => _prendre(
        t,
        nom: 'L2-05_offres_1440_dark',
        largeur: 1440,
        hauteur: 900,
        sombre: true,
      ),
    );
    testWidgets(
      'liste 390 arabe',
      (WidgetTester t) => _prendre(
        t,
        nom: 'L2-05_offres_390ar_light',
        largeur: 390,
        hauteur: 1100,
        arabe: true,
      ),
    );
    testWidgets(
      'formulaire 390 clair',
      (WidgetTester t) => _prendre(
        t,
        nom: 'L2-05_nouvelle_offre_390_light',
        largeur: 390,
        hauteur: 1800,
        formulaire: true,
      ),
    );
    testWidgets(
      'vide 390 clair',
      (WidgetTester t) => _prendre(
        t,
        nom: 'L2-05_offres_vide_390_light',
        largeur: 390,
        hauteur: 800,
        vide: true,
      ),
    );
  });

  // Captures R3 du lot VT-CARTES-E : la vitrine vue par la direction, 390 et
  // 1440, clair en francais, sombre en arabe.
  group('Capture : VT-CARTES-E', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (double, double, bool) v in <(double, double, bool)>[
      (390, 1600, false),
      (1440, 1000, false),
      (390, 1600, true),
      (1440, 1000, true),
    ]) {
      final String nom =
          'direction_${v.$3 ? 'ar_sombre' : 'fr_clair'}_${v.$1.toInt()}';
      testWidgets(
        nom,
        (WidgetTester t) => _prendre(
          t,
          nom: nom,
          largeur: v.$1,
          hauteur: v.$2,
          arabe: v.$3,
          sombre: v.$3,
        ),
      );
    }
  });
}
