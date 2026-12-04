// FLUIDITE-0 (03-04/12/2026) : captures de preuve de la ligne d'etat du
// mouvement reduit, clair.
// - La feuille Accessibilite du Compte, a 412 (telephone) et 1280
//   (ordinateur) : sans demande, demande de l'appareil, preference locale,
//   les deux ensemble ; et en arabe a 412 (les deux ensemble).
// - La page des reglages (`ReglagesComptePage`, sa `SettingRow`
//   `cleEtatMouvement`) a 1280 et 1440 : la ligne bornee a la largeur de
//   lecture (B4).
// Saute sans CAPTURE_DIR (test/capture/LISEZ-MOI.md).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/mode_accessibilite.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/compte/compte_page.dart';
import 'package:rewayah_academy/features/compte/lignes_compte.dart';

import 'outil_capture.dart';

class _Session extends SessionControleur {
  @override
  SessionState build() =>
      const SessionState(resolue: true, role: AppRole.teacher);
}

/// Comme `hoteCapture`, avec le VRAI `ReglageMouvement` sous
/// `MaterialApp.builder` (comme `RewayahApp`) : la feuille ouverte au-dessus
/// de la page lit les memes sources que dans l'application.
Widget _hote(ProviderContainer c, {bool page = false}) =>
    UncontrolledProviderScope(
      container: c,
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Builder(
            builder: (BuildContext context) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              locale: TranslationProvider.of(context).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (BuildContext _, Widget? app) =>
                  ReglageMouvement(child: app!),
              home: page
                  ? const ReglagesComptePage()
                  : Builder(
                      builder: (BuildContext contexte) => PageShell(
                        titre: t.compte.reglagesTitre,
                        child: GroupeReglages(
                          lignes: <LigneRubrique>[
                            ligneAccessibiliteCompte(contexte),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );

/// Monte [cas] a [taille] (la feuille Accessibilite ouverte, ou la page des
/// reglages avec [page]) et capture [nom].
Future<void> _capturer(
  WidgetTester tester,
  String nom, {
  required Size taille,
  required String cas,
  bool page = false,
}) async {
  fixerVueCapture(tester, taille, 1);
  if (cas == 'systeme' || cas == 'deuxSources') {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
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
  if (cas == 'preference' || cas == 'deuxSources') {
    c.read(preferencesLocalesProvider.notifier).animations(true);
  }
  await tester.pumpWidget(_hote(c, page: page));
  await stabiliser(tester);
  if (!page) {
    await tester.tap(find.text(t.compte.accessibilite).first);
    await stabiliser(tester);
  }
  expect(find.byKey(cleEtatMouvement), findsOneWidget);
  await capturer(tester, nom);
  // Rien ne reste en attente : l'arbre puis le conteneur sont fermes avant
  // la verification des minuteries du test.
  await tester.pumpWidget(const SizedBox.shrink());
  c.dispose();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() async {
    if (dossierCapture != null) await chargerPolicesDuDepot();
  });

  group('FLUIDITE-0 : ligne d etat du mouvement reduit', () {
    for (final Size taille in const <Size>[Size(412, 915), Size(1280, 800)]) {
      for (final String cas in const <String>[
        'aucune',
        'systeme',
        'preference',
        'deuxSources',
      ]) {
        final String nom =
            'FLUIDITE-0_accessibilite_${taille.width.toInt()}_$cas';
        testWidgets(nom, (WidgetTester tester) async {
          await _capturer(tester, nom, taille: taille, cas: cas);
        });
      }
    }

    testWidgets('FLUIDITE-0_accessibilite_412_deuxSources_arabe', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      try {
        await _capturer(
          tester,
          'FLUIDITE-0_accessibilite_412_deuxSources_arabe',
          taille: const Size(412, 915),
          cas: 'deuxSources',
        );
      } finally {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr));
      }
    });

    for (final Size taille in const <Size>[Size(1280, 800), Size(1440, 900)]) {
      final String nom =
          'FLUIDITE-0_reglages_${taille.width.toInt()}_deuxSources';
      testWidgets(nom, (WidgetTester tester) async {
        await _capturer(
          tester,
          nom,
          taille: taille,
          cas: 'deuxSources',
          page: true,
        );
      });
    }
  }, skip: sautSansCapture);
}
