// MUSHAF-L18-L20 : le lecteur du mushaf aux six tailles du lot (390 x 844,
// 844 x 390 telephone couche, 768 x 1024, 1024 x 768, 1280 x 800,
// 1440 x 900), clair et sombre, page 467 (fin d'Az-Zumar, debut de Ghafir,
// demi-hizb dans la marge). Plus : la feuille « Aller a » (trois onglets),
// la lecture agrandie, le menu du verset. Saute sans CAPTURE_DIR. Sortie de
// preuve : docs/current/captures/E2E/MUSHAF-L18-L20/.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` n'est pas exporte par l'entree principale de Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/preferences_mushaf.dart';

import '../support/corpus_coran_depot.dart';
import '../support/mushaf_15l.dart';
import '../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;
import 'outil_capture.dart';

/// Monte le lecteur entier, la table des sourates servie (corpus du depot).
Future<void> _monter(
  WidgetTester tester, {
  required Size taille,
  ThemeMode theme = ThemeMode.light,
  ModeRenduCoran mode = ModeRenduCoran.mushaf,
  int page = 467,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      const MushafPage(),
      surcharges: <Override>[
        ...surchargesMadina15(page: page, mode: mode),
        portNavigationCoranProvider.overrideWithValue(FauxNavigationCoran()),
        souratesProvider.overrideWith((Ref _) async => souratesDuCorpus()),
      ],
      themeMode: theme,
      interfaceMode: InterfaceMode.standard,
    ),
  );
  await stabiliser(tester);
  // La languette de reprise s'efface seule.
  await tester.pump(const Duration(seconds: 6));
  await stabiliser(tester);
}

ProviderContainer _conteneur(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MushafPage)));

const List<(String, Size)> _tailles = <(String, Size)>[
  ('390x844', Size(390, 844)),
  ('844x390', Size(844, 390)),
  ('768x1024', Size(768, 1024)),
  ('1024x768', Size(1024, 768)),
  ('1280x800', Size(1280, 800)),
  ('1440x900', Size(1440, 900)),
];

const List<(String, ThemeMode)> _themes = <(String, ThemeMode)>[
  ('clair', ThemeMode.light),
  ('sombre', ThemeMode.dark),
];

const String _prefixe = String.fromEnvironment(
  'PREFIXE',
  defaultValue: 'apres',
);

void main() {
  group('Capture : MUSHAF-L18-L20', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    setUp(masquerRubanDebug);

    for (final (String nomTaille, Size taille) in _tailles) {
      for (final (String nomTheme, ThemeMode theme) in _themes) {
        final String nom = '${_prefixe}_page467_${nomTaille}_$nomTheme';
        testWidgets(nom, (WidgetTester tester) async {
          await _monter(tester, taille: taille, theme: theme);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, nom)}');
        });
      }
    }

    for (final (String nomTaille, Size taille) in <(String, Size)>[
      ('390x844', const Size(390, 844)),
      ('1440x900', const Size(1440, 900)),
      ('768x1024', const Size(768, 1024)),
    ]) {
      final String nom = '${_prefixe}_agrandie_${nomTaille}_clair';
      testWidgets(nom, (WidgetTester tester) async {
        await _monter(
          tester,
          taille: taille,
          mode: ModeRenduCoran.versetAgrandi,
        );
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, nom)}');
      });
    }

    for (final (String nomTaille, Size taille) in <(String, Size)>[
      ('390x844', const Size(390, 844)),
      ('1440x900', const Size(1440, 900)),
    ]) {
      for (final (String nomTheme, ThemeMode theme) in _themes) {
        final String nom = '${_prefixe}_aller_a_${nomTaille}_$nomTheme';
        testWidgets(nom, (WidgetTester tester) async {
          await _monter(tester, taille: taille, theme: theme);
          await tester.tap(find.byKey(MushafPage.menuKey));
          await stabiliser(tester);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, nom)}');
        });
      }
    }

    for (final (String nomTaille, Size taille) in <(String, Size)>[
      ('390x844', const Size(390, 844)),
      ('1440x900', const Size(1440, 900)),
    ]) {
      testWidgets('${_prefixe}_aller_a_juz_$nomTaille', (WidgetTester t) async {
        await _monter(t, taille: taille);
        await t.tap(find.byKey(MushafPage.menuKey));
        await stabiliser(t);
        await t.tap(find.text('Juz').last);
        await stabiliser(t);
        expect(t.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(t, '${_prefixe}_aller_a_juz_$nomTaille')}',
        );
      });

      testWidgets('${_prefixe}_aller_a_signets_$nomTaille', (
        WidgetTester t,
      ) async {
        await _monter(t, taille: taille);
        final ControleurPreferencesMushaf marques = _conteneur(t)
            .read(preferencesMushafProvider.notifier);
        marques
          ..basculer(const MarquePageMushaf(page: 293))
          ..basculer(const MarquePageMushaf(page: 42, verset: '2:255'));
        await t.tap(find.byKey(MushafPage.marquePageKey));
        await stabiliser(t);
        await t.pump(const Duration(seconds: 4));
        await t.tap(find.byKey(MushafPage.menuKey));
        await stabiliser(t);
        await t.tap(find.text('Signets').last);
        await stabiliser(t);
        expect(t.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(t, '${_prefixe}_aller_a_signets_$nomTaille')}',
        );
      });

      for (final (String nomTheme, ThemeMode theme) in _themes) {
        final String nom = '${_prefixe}_menu_verset_${nomTaille}_$nomTheme';
        testWidgets(nom, (WidgetTester t) async {
          await _monter(t, taille: taille, theme: theme);
          // Un mot de la ligne 9 de la page 467 (40:5).
          final Finder mot = find
              .descendant(
                of: find.byKey(cleLigneMadina15(10)).first,
                matching: find.byType(MetaData),
              )
              .at(1);
          await t.tap(mot);
          await stabiliser(t);
          expect(t.takeException(), isNull);
          debugPrint('PNG ${await capturer(t, nom)}');
        });
      }
    }

    testWidgets('${_prefixe}_une_page_1440x900_clair', (WidgetTester t) async {
      await _monter(t, taille: const Size(1440, 900));
      _conteneur(t)
          .read(preferencesMushafProvider.notifier)
          .choisirAffichage(AffichagePagesMushaf.unePage);
      await stabiliser(t);
      expect(t.takeException(), isNull);
      debugPrint(
        'PNG ${await capturer(t, '${_prefixe}_une_page_1440x900_clair')}',
      );
    });

    testWidgets('${_prefixe}_page2_390x844_clair', (WidgetTester t) async {
      await _monter(t, taille: const Size(390, 844), page: 2);
      expect(t.takeException(), isNull);
      debugPrint('PNG ${await capturer(t, '${_prefixe}_page2_390x844_clair')}');
    });

    testWidgets('${_prefixe}_couche_defile_844x390_clair', (
      WidgetTester t,
    ) async {
      await _monter(t, taille: const Size(844, 390));
      await t.drag(find.byType(MushafPage), const Offset(0, -500));
      await stabiliser(t);
      expect(t.takeException(), isNull);
      debugPrint(
        'PNG ${await capturer(t, '${_prefixe}_couche_defile_844x390_clair')}',
      );
    });
  });
}
