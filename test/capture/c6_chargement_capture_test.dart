// C6-CHARGEMENT (directeur, 03/12/2026) : captures de la premiere image de
// l'ecran de demarrage et de l'ecran de mise a jour, a 390 x 844, 412 x 915,
// 1280 x 800 et 1440 x 900, en clair et en sombre, en francais et en arabe
// (de droite a gauche). Revue finale du 04/12/2026 (arbitrage du pilote) :
// le demarrage prolonge a toutes ces tailles, et l'ecran de mise a jour lente
// (« Le chargement est lent… » et « Recharger », la phrase de Praxis finie),
// et le demarrage prolonge hors ligne. Elles se comparent a l'ouverture HTML
// (`web/index.html`) capturee aux memes tailles : meme ciel, meme Praxis a la
// meme place.
//
// Saute sans CAPTURE_DIR. Sortie de preuve :
// docs/current/captures/E2E/C6-CHARGEMENT/.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/etats_routeur.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/version/ecran_mise_a_jour.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_pleine.dart';

import '../support/harnais.dart';
import 'outil_capture.dart';

/// Seconde reprise du pilote (04/12/2026) : aucune capture pendant le vol
/// des mots. La scene avance image par image (16 ms) jusqu'a ce que Praxis
/// ait fini de parler (`th.parole` nulle), puis encore un instant.
Future<void> _apresParole(WidgetTester tester) async {
  final ScenePleinePraxisState scene = tester.state(
    find.byType(ScenePleinePraxis),
  );
  final bool parlait = scene.regie.th.parole != null;
  for (int i = 0; i < 900 && scene.regie.th.parole != null; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(scene.regie.th.parole, isNull);
  for (int i = 0; parlait && i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  group('Capture : C6-CHARGEMENT', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    final List<(Size, ThemeMode, AppLocale)> cas =
        <(Size, ThemeMode, AppLocale)>[
          for (final Size taille in const <Size>[
            Size(390, 844),
            Size(412, 915),
            Size(1280, 800),
            Size(1440, 900),
            // Fenetre basse, paysage : le pied et l'attente longue.
            Size(740, 360),
            Size(915, 412),
            Size(1280, 600),
          ])
            for (final ThemeMode theme in <ThemeMode>[
              ThemeMode.light,
              ThemeMode.dark,
            ])
              (taille, theme, AppLocale.fr),
          for (final Size taille in const <Size>[
            Size(390, 844),
            Size(412, 915),
            Size(1280, 800),
            Size(1440, 900),
          ])
            for (final ThemeMode theme in <ThemeMode>[
              ThemeMode.light,
              ThemeMode.dark,
            ])
              (taille, theme, AppLocale.ar),
        ];
    for (final (Size taille, ThemeMode theme, AppLocale langue) in cas) {
      {
        final String n =
            '${taille.width.toInt()}x${taille.height.toInt()}-'
            '${theme == ThemeMode.light ? 'clair' : 'sombre'}'
            '${langue == AppLocale.ar ? '-arabe' : ''}';

        testWidgets('demarrage, premiere image $n', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const EcranDemarrage(),
              themeMode: theme,
              surcharges: <Override>[
                sourceSessionProvider.overrideWithValue(FausseSourceSession()),
              ],
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, 'flutter-demarrage-0ms-$n')}',
          );
          for (int i = 0; i < 75; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await _apresParole(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'flutter-demarrage-1200ms-$n')}',
          );
          // L'attente longue, a toutes les tailles : une seule phrase au
          // pied, « Recharger » dessous ; capture une fois que Praxis a fini
          // de parler.
          await tester.pump(AppDelais.chargementProlonge);
          for (int i = 0; i < 30; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await _apresParole(tester);
          expect(tester.takeException(), isNull);
          expect(find.byKey(EcranDemarrage.cleRelancer), findsOneWidget);
          debugPrint(
            'PNG ${await capturer(tester, 'flutter-demarrage-lent-$n')}',
          );
        });

        // Seconde reprise du pilote (04/12/2026) : la premiere image du
        // demarrage qui suit « Mettre a jour » (« Mise a jour de
        // l'application »), a comparer a l'ouverture HTML dans le meme etat.
        testWidgets('demarrage apres une mise a jour, premiere image $n', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const EcranDemarrage(miseAJour: true),
              themeMode: theme,
              surcharges: <Override>[
                sourceSessionProvider.overrideWithValue(FausseSourceSession()),
              ],
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text(t.chargementPraxis.miseAJourTitre), findsOneWidget);
          debugPrint(
            'PNG ${await capturer(tester, 'flutter-demarrage-mise-a-jour-0ms-$n')}',
          );
        });

        // L'ecran de mise a jour hors ligne : « Vous etes hors ligne », aucun
        // bouton, le rechargement attend le reseau.
        testWidgets('mise a jour hors ligne $n', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              EcranMiseAJourPraxis(
                recharger: () {},
                ecouterDepart: (void Function() _) => () {},
                poserMarque: () {},
              ),
              themeMode: theme,
              surcharges: <Override>[
                serviceReseauProvider.overrideWithValue(
                  FauxServiceReseau(horsLigneRendu: true),
                ),
              ],
            ),
          );
          for (int i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await _apresParole(tester);
          await tester.pump(attenteMiseAJourMax);
          for (int i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(tester.takeException(), isNull);
          expect(find.text(t.commun.etats.horsLigne.titre), findsOneWidget);
          expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsNothing);
          debugPrint(
            'PNG ${await capturer(tester, 'flutter-mise-a-jour-hors-ligne-$n')}',
          );
        });

        // Reprise du pilote du 04/12/2026 : le demarrage prolonge hors ligne,
        // une seule phrase (« Vous etes hors ligne ») et Praxis qui se tait.
        testWidgets('demarrage prolonge hors ligne $n', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const EcranDemarrage(),
              themeMode: theme,
              surcharges: <Override>[
                sourceSessionProvider.overrideWithValue(FausseSourceSession()),
                serviceReseauProvider.overrideWithValue(
                  FauxServiceReseau(horsLigneRendu: true),
                ),
              ],
            ),
          );
          for (int i = 0; i < 75; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.pump(AppDelais.chargementProlonge);
          for (int i = 0; i < 90; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(tester.takeException(), isNull);
          expect(find.text(t.commun.etats.horsLigne.titre), findsOneWidget);
          expect(find.byKey(EcranDemarrage.cleRelancer), findsOneWidget);
          debugPrint(
            'PNG ${await capturer(tester, 'flutter-demarrage-lent-hors-ligne-$n')}',
          );
        });

        testWidgets('mise a jour $n', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              EcranMiseAJourPraxis(
                recharger: () {},
                // La page ne part jamais : le chargement est lent.
                ecouterDepart: (void Function() _) => () {},
                poserMarque: () {},
              ),
              themeMode: theme,
            ),
          );
          // Image par image : la scene avance a chaque image, comme a l'ecran
          // (elle n'avance que de 0,25 s par image) ; Praxis parle, puis la
          // capture, sans mot en vol.
          for (int i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await _apresParole(tester);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, 'flutter-mise-a-jour-$n')}');
          // Puis le temps passe jusqu'a l'attente lente : l'ecran tel qu'il
          // est 16 s apres le depart.
          final ScenePleinePraxisState scene = tester.state(
            find.byType(ScenePleinePraxis),
          );
          await tester.pump(attenteMiseAJourMax);
          await tester.pump(attenteDepartPage);
          for (int i = 0; i < 120; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(scene.regie.th.parole, isNull);
          expect(tester.takeException(), isNull);
          expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsOneWidget);
          expect(find.text(t.chargementPraxis.miseAJourLente), findsOneWidget);
          debugPrint(
            'PNG ${await capturer(tester, 'flutter-mise-a-jour-lente-$n')}',
          );
        });
      }
    }
  });
}
