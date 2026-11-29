// Captures et mesures de la page Inscriptions et du dossier d'une demande
// (GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS, directeur, 28/11/2026), sur la
// VRAIE application et le vrai routeur en demonstration d'administration : la
// coque, la barre laterale et ses compteurs sont dans chaque PNG. Demandes
// FICTIVES (« Famille Exemple 01 »...), aucune personne reelle ; les ports de
// la gestion des eleves sont des faux (le serveur n'est pas installe).
//
// Saute sans CAPTURE_DIR (voir `test/capture/LISEZ-MOI.md`). Les PNG du lot
// sont ranges dans `docs/current/captures/E2E/ge-inscriptions/`.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admission/port_admissions_direction.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_effectives.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_arrivees.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/data_collection.dart';

import '../support/demo/mode_demonstration.dart';
import '../support/gestion_eleves/faux_arrivees.dart';
import '../support/gestion_eleves/faux_compteurs.dart';
import '../support/gestion_eleves/faux_conseils.dart';
import '../support/gestion_eleves/faux_placement.dart';
import 'outil_capture.dart';

/// Quarante demandes fictives, de toutes les files.
List<LigneArrivee> _demandes() => <LigneArrivee>[
  for (int i = 1; i <= 40; i++)
    ligneArriveeDeTest(
      id: 'd$i',
      reference: 'CAND-${i.toString().padLeft(5, '0')}',
      nom: 'Famille Exemple ${i.toString().padLeft(2, '0')}',
      vue: i % 9 == 0 ? 'a_completer' : 'a_decider',
      type: i % 7 == 0
          ? PopulationAdmission.eleveAdulte
          : PopulationAdmission.famille,
      courriel: 'famille$i@example.org',
      recueLe: DateTime(2026, 11, 28 - (i % 9), 10),
      apprenants: <ApprenantArrivee>[
        ApprenantArrivee(
          id: 'd$i-a1',
          detail: ApprenantAdmission(
            prenom: i.isEven ? 'Yasmine' : 'Bilal',
            titulaire: false,
            age: 6 + i % 10,
            genre: i.isEven ? 'female' : 'male',
            niveau: 'debutant',
            moments: const <String>['soir'],
            langue: 'fr',
          ),
          photo: i % 3 != 0,
        ),
        if (i % 4 == 0)
          ApprenantArrivee(
            id: 'd$i-a2',
            detail: const ApprenantAdmission(
              prenom: 'Amina',
              titulaire: false,
              age: 8,
              genre: 'female',
              niveau: 'debutant',
              moments: <String>['matin'],
              langue: 'fr',
            ),
            photo: true,
          ),
      ],
    ),
];

Future<void> _monter(
  WidgetTester tester, {
  required ThemeMode mode,
  required String route,
}) async {
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        ...surchargesDemoAdmin(environnement: 'staging'),
        portArriveesProvider.overrideWithValue(FauxArrivees(_demandes())),
        portCompteursProvider.overrideWithValue(
          FauxCompteurs(
            const CompteursGestion(
              aDecider: 34,
              aCompleter: 4,
              interrompues: 2,
              sansClasse: 11,
              enPause: 1,
              classesAOuvrir: 3,
            ),
          ),
        ),
        portPlacementProvider.overrideWithValue(FauxPlacement()),
        portConseilsProvider.overrideWithValue(
          FauxConseils(<Conseil>[
            conseilClasseDeTest(),
            conseilClasseDeTest(
              id: 'c2',
              libelle: 'Classe du mercredi',
              rang: 2,
              score: 71,
              places: 1,
              raisons: const <RaisonConseil>[
                RaisonConseil(code: 'horaire_proche', sens: 'plus'),
                RaisonConseil(code: 'niveau_voisin', sens: 'moins'),
              ],
            ),
            conseilClasseDeTest(
              id: 'c3',
              libelle: 'Classe du matin',
              rang: 3,
              score: 40,
              conforme: false,
              places: 0,
              raisons: const <RaisonConseil>[
                RaisonConseil(code: 'classe_pleine', sens: 'bloque'),
              ],
            ),
          ]),
        ),
        capacitesDirectionProvider.overrideWith(
          (Ref _) async => capacitesToutes,
        ),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                darkTheme: AppTheme.pour(
                  InterfaceMode.standard,
                  Brightness.dark,
                ),
                themeMode: mode,
                locale: TranslationProvider.of(context).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(route);
  await stabiliser(tester);
  await stabiliser(tester);
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('GE inscriptions : captures R3', skip: sautSansCapture, () {
    testWidgets('garde-fou : les vraies polices sont actives', (
      WidgetTester tester,
    ) async {
      expect(
        largeurSonde('PlusJakartaSans'),
        lessThan(largeurSonde('FamilleInexistante') * 0.6),
      );
    });

    const Size b1440 = Size(1440, 900);
    const Size b1366 = Size(1366, 768);
    const Size b1280 = Size(1280, 800);
    const Size tel = Size(390, 844);
    for (final (String, Size, ThemeMode, AppLocale, double) c
        in <(String, Size, ThemeMode, AppLocale, double)>[
          ('1440_fr_clair', b1440, ThemeMode.light, AppLocale.fr, 1),
          ('1440_fr_sombre', b1440, ThemeMode.dark, AppLocale.fr, 1),
          ('1366_fr_clair', b1366, ThemeMode.light, AppLocale.fr, 1),
          ('1280_fr_clair', b1280, ThemeMode.light, AppLocale.fr, 1),
          ('390_fr_clair', tel, ThemeMode.light, AppLocale.fr, 1),
          ('390_ar_clair', tel, ThemeMode.light, AppLocale.ar, 1),
          ('1440_fr_texte_x2', b1440, ThemeMode.light, AppLocale.fr, 2),
        ]) {
      testWidgets('liste ${c.$1}', (WidgetTester tester) async {
        await LocaleSettings.setLocale(c.$4);
        tester.platformDispatcher.textScaleFactorTestValue = c.$5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        fixerVueCapture(tester, c.$2, c.$2.width < 500 ? 2 : 1);
        await _monter(tester, mode: c.$3, route: '/admin/inscriptions');
        debugPrint('MESURE liste_${c.$1} ${_mesurer(tester, c.$2)}');
        debugPrint('PNG ${await capturer(tester, 'liste_${c.$1}')}');
      });
    }

    for (final (String, Size, ThemeMode, AppLocale) c
        in <(String, Size, ThemeMode, AppLocale)>[
          ('1440_fr_clair', b1440, ThemeMode.light, AppLocale.fr),
          ('390_fr_clair', tel, ThemeMode.light, AppLocale.fr),
          ('390_ar_clair', tel, ThemeMode.light, AppLocale.ar),
        ]) {
      testWidgets('dossier ${c.$1}', (WidgetTester tester) async {
        await LocaleSettings.setLocale(c.$4);
        fixerVueCapture(tester, c.$2, c.$2.width < 500 ? 2 : 1);
        await _monter(
          tester,
          mode: c.$3,
          route: '/admin/inscriptions/CAND-00004?vue=a_decider',
        );
        debugPrint('PNG ${await capturer(tester, 'dossier_${c.$1}')}');
        // Accepter et placer : les classes conseillees, leurs raisons.
        final Finder placer = find.byKey(
          const ValueKey<String>('decision-accepter-placer'),
        );
        await tester.ensureVisible(placer);
        await tester.tap(placer);
        await stabiliser(tester);
        debugPrint('PNG ${await capturer(tester, 'placer_${c.$1}')}');
      });
    }

    testWidgets('liste 1440 : panneau des filtres et recherche', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, b1440, 1);
      await _monter(
        tester,
        mode: ThemeMode.light,
        route: '/admin/inscriptions',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('inscriptions-bascule-filtres')),
      );
      await stabiliser(tester);
      debugPrint('PNG ${await capturer(tester, 'liste_1440_filtres')}');
    });
  });
}

/// Les lignes de la liste, du haut vers le bas.
List<Rect> _lignes(WidgetTester tester) =>
    find
        .descendant(
          of: find.byType(DataCollection<LigneArrivee>),
          matching: find.byWidgetPredicate(
            (Widget w) => w is KeyedSubtree && w.key is ValueKey<String>,
          ),
        )
        .evaluate()
        .map((Element e) => tester.getRect(find.byWidget(e.widget)))
        .toList()
      ..sort((Rect a, Rect b) => a.top.compareTo(b.top));

/// Le haut de la premiere ligne et le nombre de lignes entieres visibles sans
/// defiler, plus le nombre de defilements verticaux (il doit valoir 1).
String _mesurer(WidgetTester tester, Size vue) {
  final List<Rect> lignes = _lignes(tester);
  if (lignes.isEmpty) return 'aucune ligne';
  final int entieres = lignes
      .where((Rect r) => r.top >= 0 && r.bottom <= vue.height)
      .length;
  int defilements = 0;
  for (final Element e in find.byType(Scrollable).evaluate()) {
    final ScrollableState etat =
        (e as StatefulElement).state as ScrollableState;
    final ScrollPosition p = etat.position;
    if ((etat.axisDirection == AxisDirection.down ||
            etat.axisDirection == AxisDirection.up) &&
        p.hasContentDimensions &&
        p.maxScrollExtent > 0) {
      defilements++;
    }
  }
  return 'premiere ligne y=${lignes.first.top.toStringAsFixed(0)}, '
      'hauteur=${lignes.first.height.toStringAsFixed(0)}, '
      'lignes entieres visibles=$entieres, '
      'defilements verticaux qui debordent=$defilements';
}
