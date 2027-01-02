// La taille de l'accueil des reglages avec les vraies polices, et les images :
// `CAPTURE_DIR` les ecrit, sinon seule la taille se verifie.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/reglages/reglage.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_effectives.dart'
    show capacitesToutes;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/selecteur_motif.dart';
import 'package:rewayah_academy/features/admin_reglages/ligne_reglage.dart';
import 'package:rewayah_academy/features/admin_reglages/section_reglages.dart';

import '../../capture/outil_capture.dart';
import '../../support/aucun_mot_coupe.dart';
import 'jeu_reglages.dart';

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  Future<void> monter(
    WidgetTester tester,
    Size taille, {
    String depart = Routes.adminConfiguration,
    ThemeMode theme = ThemeMode.light,
    GoRouter? autre,
    double echelle = 1,
  }) async {
    fixerVueCapture(tester, taille, 1);
    final GoRouter routeur = autre ?? routeurReglages(depart);
    addTearDown(routeur.dispose);
    await tester.pumpWidget(
      hoteReglages(
        routeur,
        theme: theme,
        echelle: echelle,
        surcharges: <Override>[
          ...surchargesReglages(
            classes: classesFictives,
            historique: changementsFictifs,
          ),
          capacitesDirectionProvider.overrideWith((_) async => capacitesToutes),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  double reste(WidgetTester tester) => tester
      .stateList<ScrollableState>(find.byType(Scrollable))
      .where((ScrollableState s) => s.position.axis == Axis.vertical)
      .map((ScrollableState s) => s.position.maxScrollExtent)
      .fold(0, (double a, double b) => a > b ? a : b);

  // 1040 : la largeur laissee par le panneau de la direction a 1280.
  testWidgets('accueil a 1280 : sans defiler', (WidgetTester tester) async {
    await monter(tester, const Size(1040, 800));
    expect(reste(tester), 0);
  });

  testWidgets('accueil a 390 : deux ecrans au plus', (
    WidgetTester tester,
  ) async {
    await monter(tester, const Size(390, 844));
    expect(reste(tester), lessThanOrEqualTo(844));
  });

  for (final (String nom, double largeur, double echelle)
      in const <(String, double, double)>[
        ('320', 320, 1),
        ('390 texte x2', 390, 2),
        ('1280', 1040, 1),
      ]) {
    for (final AppLocale langue in AppLocale.values) {
      testWidgets('aucun mot coupe, $nom, ${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await LocaleSettings.setLocale(langue);
        for (final String depart in <String>[
          Routes.adminConfiguration,
          for (final RubriqueReglages r in RubriqueReglages.values)
            Routes.reglagesRubrique(r.name),
        ]) {
          await monter(
            tester,
            Size(largeur, 1200),
            depart: depart,
            echelle: echelle,
          );
          expect(tester.takeException(), isNull, reason: depart);
          verifierEcranSansMotCoupe(tester);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }

  group('images', skip: sautSansCapture, () {
    Future<void> image(WidgetTester tester, String nom) async =>
        debugPrint('PNG ${await capturer(tester, nom)}');

    for (final (String nom, Size taille, ThemeMode theme, AppLocale langue)
        in const <(String, Size, ThemeMode, AppLocale)>[
          ('390', Size(390, 1500), ThemeMode.light, AppLocale.fr),
          ('1280', Size(1040, 800), ThemeMode.light, AppLocale.fr),
          ('390_sombre', Size(390, 1500), ThemeMode.dark, AppLocale.fr),
          ('390_ar', Size(390, 1500), ThemeMode.light, AppLocale.ar),
        ]) {
      testWidgets('accueil $nom', (WidgetTester tester) async {
        await LocaleSettings.setLocale(langue);
        await monter(tester, taille, theme: theme);
        await image(tester, 'accueil_$nom');
      });
    }

    for (final RubriqueReglages r in RubriqueReglages.values) {
      for (final (String nom, Size taille) in const <(String, Size)>[
        ('390', Size(390, 2900)),
        ('1280', Size(1040, 1500)),
      ]) {
        testWidgets('${r.name} $nom', (WidgetTester tester) async {
          await monter(tester, taille, depart: Routes.reglagesRubrique(r.name));
          await image(tester, '${r.name}_$nom');
        });
      }
    }

    testWidgets('feuille, avant et apres', (WidgetTester tester) async {
      await monter(
        tester,
        const Size(390, 1100),
        depart: Routes.reglagesRubrique('classes'),
      );
      await tester.tap(
        find.text(reglageParId('groupe.capacite_enfant')!.titre),
      );
      await tester.pumpAndSettle();
      await image(tester, 'feuille_390');
      await tester.tap(find.byKey(SelecteurEntier.clePuce(6)));
      await tester.pumpAndSettle();
      await image(tester, 'feuille_change_390');
    });

    testWidgets('feuille, argent', (WidgetTester tester) async {
      await monter(
        tester,
        const Size(1040, 1100),
        depart: Routes.reglagesRubrique('familles'),
      );
      await tester.tap(
        find.text(reglageParId('paiement.premier_avant_cours')!.titre),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('reglage-choix-false')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(FeuilleReglage.cleEnvoyer));
      await tester.pumpAndSettle();
      await image(tester, 'feuille_argent_1280');
    });

    testWidgets('recherche et changements', (WidgetTester tester) async {
      await monter(tester, const Size(390, 900));
      await tester.enterText(find.byType(EditableText), 'pause');
      await tester.pumpAndSettle();
      await image(tester, 'recherche_390');
      await tester.pumpWidget(const SizedBox());
      await monter(
        tester,
        const Size(390, 700),
        depart: Routes.adminConfigurationChangements,
      );
      await image(tester, 'changements_390');
    });

    testWidgets('dans une classe', (WidgetTester tester) async {
      await monter(
        tester,
        const Size(390, 1500),
        autre: GoRouter(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (BuildContext _, GoRouterState _) => Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: SectionReglagesClasse(
                    classeId: 'g-1',
                    type: TypePublicGroupe.enfant,
                    places: 4,
                    onVisites: () {},
                    onChange: () {},
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      await tester.tap(find.byKey(SectionReglages.cleOuvrir));
      await tester.pumpAndSettle();
      await image(tester, 'classe_390');
    });
  });
}
