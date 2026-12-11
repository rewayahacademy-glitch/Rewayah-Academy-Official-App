// FLUIDITE-0 (03/12/2026) : la page Accessibilite du Compte dit si le
// mouvement est reduit, et par quelle source (systeme, reduceMotion,
// preference locale). Rien n'est force : la preference de la personne garde
// sa valeur, et le reglage du systeme n'est pas contredit.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/mode_accessibilite.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/compte/compte_page.dart';
import 'package:rewayah_academy/features/compte/lignes_compte.dart';

import '../../support/harnais.dart';

class _Session extends SessionControleur {
  @override
  SessionState build() =>
      const SessionState(resolue: true, role: AppRole.student);
}

/// La feuille seule, sous le VRAI `ReglageMouvement`, comme dans
/// `RewayahApp` (`MaterialApp.builder`).
Future<ProviderContainer> _monter(
  WidgetTester tester, {
  bool systeme = false,
  bool reduceMotion = false,
  bool preference = false,
}) async {
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (systeme || reduceMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(
          disableAnimations: systeme,
          reduceMotion: reduceMotion,
        );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final ProviderContainer c = ProviderContainer(
    overrides: <Override>[
      stockagePreferencesProvider.overrideWithValue(
        StockagePreferencesMemoire(),
      ),
      sessionProvider.overrideWith(_Session.new),
    ],
  );
  addTearDown(c.dispose);
  if (preference) {
    c.read(preferencesLocalesProvider.notifier).animations(true);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          builder: (BuildContext context, Widget? child) =>
              ReglageMouvement(child: child!),
          home: const Scaffold(
            body: SingleChildScrollView(child: FeuilleAccessibiliteCompte()),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return c;
}

String _ligne(WidgetTester tester) {
  final Finder ligne = find.byKey(cleEtatMouvement);
  expect(ligne, findsOneWidget);
  final Iterable<Text> textes = tester.widgetList<Text>(
    find.descendant(of: ligne, matching: find.byType(Text)),
  );
  return textes.map((Text x) => x.data ?? '').join(' ');
}

void main() {
  group('regle pure', () {
    test('le systeme englobe reduceMotion (le web pose les deux)', () {
      expect(
        sourcesMouvementActives(
          systeme: true,
          reduceMotion: true,
          preference: false,
        ),
        <SourceMouvement>[SourceMouvement.systeme],
      );
    });

    test('chaque source se lit seule, la preference toujours a part', () {
      expect(
        sourcesMouvementActives(
          systeme: false,
          reduceMotion: true,
          preference: false,
        ),
        <SourceMouvement>[SourceMouvement.reduceMotion],
      );
      expect(
        sourcesMouvementActives(
          systeme: true,
          reduceMotion: false,
          preference: true,
        ),
        <SourceMouvement>[SourceMouvement.systeme, SourceMouvement.preference],
      );
      expect(
        sourcesMouvementActives(
          systeme: false,
          reduceMotion: false,
          preference: false,
        ),
        isEmpty,
      );
    });
  });

  group('ligne d etat dans Compte > Accessibilite', () {
    testWidgets('systeme (disableAnimations) : la ligne nomme le systeme', (
      WidgetTester tester,
    ) async {
      final ProviderContainer c = await _monter(tester, systeme: true);
      expect(_ligne(tester), t.compte.mouvementEtat.systeme);
      // Rien n'est force : la preference de la personne reste la sienne.
      expect(c.read(preferencesLocalesProvider).animationsReduites, isFalse);
      final Switch interrupteur = tester.widget<Switch>(
        find.byKey(FeuilleAccessibiliteCompte.animationsKey),
      );
      expect(interrupteur.value, isFalse);
      // Et le systeme reste obei : le mouvement est bien reduit dessous.
      expect(
        MediaQuery.disableAnimationsOf(
          tester.element(find.byKey(cleEtatMouvement)),
        ),
        isTrue,
      );
    });

    testWidgets('preference seule : la ligne nomme la preference', (
      WidgetTester tester,
    ) async {
      await _monter(tester, preference: true);
      expect(_ligne(tester), t.compte.mouvementEtat.preference);
    });

    testWidgets('reduceMotion seul (iOS) : la ligne le nomme', (
      WidgetTester tester,
    ) async {
      await _monter(tester, reduceMotion: true);
      expect(_ligne(tester), t.compte.mouvementEtat.reduceMotion);
    });

    testWidgets('systeme et reduceMotion ensemble (web) : une seule phrase', (
      WidgetTester tester,
    ) async {
      await _monter(tester, systeme: true, reduceMotion: true);
      expect(_ligne(tester), t.compte.mouvementEtat.systeme);
    });

    testWidgets('systeme et preference : une seule phrase, propre au cas', (
      WidgetTester tester,
    ) async {
      await _monter(tester, systeme: true, preference: true);
      expect(_ligne(tester), t.compte.mouvementEtat.deuxSources);
    });

    testWidgets('reduceMotion et preference : la meme phrase combinee', (
      WidgetTester tester,
    ) async {
      await _monter(tester, reduceMotion: true, preference: true);
      expect(_ligne(tester), t.compte.mouvementEtat.deuxSources);
    });

    testWidgets('aucune source : la ligne dit que les animations jouent', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      expect(_ligne(tester), t.compte.mouvementEtat.aucune);
      expect(
        MediaQuery.disableAnimationsOf(
          tester.element(find.byKey(cleEtatMouvement)),
        ),
        isFalse,
      );
    });

    testWidgets('le reglage de l appareil change apres l affichage : la '
        'ligne suit, sans redemarrer', (WidgetTester tester) async {
      await _monter(tester);
      expect(_ligne(tester), t.compte.mouvementEtat.aucune);
      // L'appareil active son reglage pendant que la page est ouverte :
      // didChangeAccessibilityFeatures, puis updateShouldNotify.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pump();
      expect(_ligne(tester), t.compte.mouvementEtat.systeme);
      // Puis iOS seul (reduceMotion), puis plus rien.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      await tester.pump();
      expect(_ligne(tester), t.compte.mouvementEtat.reduceMotion);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pump();
      expect(_ligne(tester), t.compte.mouvementEtat.aucune);
    });

    testWidgets('l interrupteur change la ligne sans toucher au systeme', (
      WidgetTester tester,
    ) async {
      final ProviderContainer c = await _monter(tester);
      await tester.tap(find.byKey(FeuilleAccessibiliteCompte.animationsKey));
      await tester.pump();
      expect(c.read(preferencesLocalesProvider).animationsReduites, isTrue);
      expect(_ligne(tester), t.compte.mouvementEtat.preference);
    });
  });

  group('ligne d etat dans la page des Reglages (ReglagesComptePage)', () {
    Future<void> monterPage(WidgetTester tester, Size taille) async {
      tester.view
        ..physicalSize = taille
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        hote(
          const ReglagesComptePage(),
          surcharges: <Override>[
            sourceSessionProvider.overrideWithValue(
              FausseSourceSession(
                const SessionState(
                  resolue: true,
                  role: AppRole.student,
                  profileId: 'p1',
                  accountStatus: AccountStatus.active,
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('la cle est la, avec la phrase du systeme', (
      WidgetTester tester,
    ) async {
      await monterPage(tester, const Size(390, 2400));
      expect(find.byKey(cleEtatMouvement), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(cleEtatMouvement),
          matching: find.text(t.compte.mouvementEtat.systeme),
        ),
        findsOneWidget,
      );
    });

    testWidgets('sur ordinateur, la ligne garde la largeur de lecture', (
      WidgetTester tester,
    ) async {
      await monterPage(tester, const Size(1440, 2400));
      expect(find.byKey(cleEtatMouvement), findsOneWidget);
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byKey(cleEtatMouvement),
                matching: find.text(t.compte.mouvementEtat.systeme),
              ),
            )
            .width,
        lessThanOrEqualTo(AppPage.largeurLecture),
      );
    });
  });

  test('les cinq phrases existent dans chaque langue, espace insecable '
      'avant les deux-points en francais', () async {
    for (final AppLocale langue in AppLocale.values) {
      final Traductions tr = await langue.build();
      final List<String> phrases = <String>[
        tr.compte.mouvementEtat.systeme,
        tr.compte.mouvementEtat.reduceMotion,
        tr.compte.mouvementEtat.preference,
        tr.compte.mouvementEtat.deuxSources,
        tr.compte.mouvementEtat.aucune,
      ];
      for (final String p in phrases) {
        expect(p.trim(), isNotEmpty, reason: '$langue');
      }
      if (langue == AppLocale.fr) {
        for (final String p in phrases) {
          expect(p, isNot(contains(' :')), reason: p);
          expect(p, contains(' :'), reason: p);
        }
      }
    }
  });

  test(
    'verite d\'abord : aucune phrase ne dit que les animations sont '
    'supprimees ; aucune ne nomme un modele d\'appareil ; l\'arabe ne '
    'reprend jamais « تقليل الحركة », le libelle de l\'interrupteur',
    () async {
      for (final AppLocale langue in AppLocale.values) {
        final Traductions tr = await langue.build();
        final List<String> phrases = <String>[
          tr.compte.mouvementEtat.systeme,
          tr.compte.mouvementEtat.reduceMotion,
          tr.compte.mouvementEtat.preference,
          tr.compte.mouvementEtat.deuxSources,
          tr.compte.mouvementEtat.aucune,
        ];
        for (final String p in phrases) {
          expect(p, isNot(contains('supprim')), reason: p);
          expect(p, isNot(contains('remove')), reason: p);
          expect(p, isNot(contains('يلغي')), reason: p);
          // « votre appareil » partout : l'application vise iPhone et iPad.
          expect(p, isNot(contains('iPhone')), reason: p);
          expect(p, isNot(contains('iPad')), reason: p);
        }
      }
      final Traductions ar = await AppLocale.ar.build();
      for (final String p in <String>[
        ar.compte.mouvementEtat.systeme,
        ar.compte.mouvementEtat.reduceMotion,
        ar.compte.mouvementEtat.preference,
        ar.compte.mouvementEtat.deuxSources,
        ar.compte.mouvementEtat.aucune,
      ]) {
        expect(p, isNot(contains('تقليل الحركة')), reason: p);
      }
    },
  );
}
