// Les listes lues page par page, sur le vrai routeur (directeur, 25/12/2026 :
// « elle ne se finit jamais […] parce que tu n'ajoutes pas la pagination »).
// Donnees inventees.
//
//   CAPTURE_DIR=... flutter test --no-pub \
//     test/capture/listes_par_pages_capture_test.dart
//
// Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/service_qualite.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_observation/port_historique_observations.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/suivi_foyer/donnees_historique.dart';

import '../fixtures/tuteur/faux_observation.dart';
import '../support/demo/mode_demonstration.dart';
import '../support/listes_par_pages.dart';
import 'outil_capture.dart';

Future<void> _direction(
  WidgetTester tester, {
  required String route,
  required Size taille,
  AppLocale langue = AppLocale.fr,
  List<Override> plus = const <Override>[],
}) => _monter(
  tester,
  surchargesDemoAdmin(environnement: 'staging'),
  route: route,
  taille: taille,
  langue: langue,
  plus: plus,
);

Future<void> _monter(
  WidgetTester tester,
  List<Override> role, {
  required String route,
  required Size taille,
  AppLocale langue = AppLocale.fr,
  List<Override> plus = const <Override>[],
}) async {
  masquerRubanDebug();
  await tester.runAsync(() => LocaleSettings.setLocale(langue));
  fixerVueCapture(tester, taille, 2);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[...role, ...plus],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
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
  await tester.pump(const Duration(milliseconds: 600));
  expect(tester.takeException(), isNull);
}

Future<void> _png(WidgetTester tester, String nom) async =>
    debugPrint('PNG ${await capturer(tester, nom)}');

const List<String> _enseignants = <String>[
  'Idriss', 'Amina', 'Youssef', 'Khadija', 'Bilal', 'Salma', 'Omar', //
];
const List<String> _enseignantsArabes = <String>[
  'إدريس', 'أمينة', 'يوسف', 'خديجة', 'بلال', 'سلمى', 'عمر', //
];

/// 44 seances sans point, un blocage, une evaluation en retard.
List<AnomalieQualite> _anomalies({bool arabe = false}) => <AnomalieQualite>[
  for (int i = 0; i < 44; i++)
    AnomalieQualite(
      type: TypeAnomalieQualite.rapportManquant,
      refId: 'r$i',
      studentId: null,
      studentPrenom: null,
      studentNom: null,
      teacherId: 't${i % 7}',
      teacherPrenom: (arabe ? _enseignantsArabes : _enseignants)[i % 7],
      teacherNom: null,
      depuis: DateTime.now().subtract(Duration(days: 1 + i ~/ 3, hours: 2)),
      controleStatut: StatutControleQualite.ouvert,
      controleNote: null,
    ),
  for (final (TypeAnomalieQualite type, String id, String fr, String ar, int j)
      in <(TypeAnomalieQualite, String, String, String, int)>[
        (TypeAnomalieQualite.blocageSansSuivi, 'b', 'Yasmine', 'ياسمين', 9),
        (TypeAnomalieQualite.evaluationEnRetard, 'e', 'Ilyes', 'إلياس', 4),
      ])
    AnomalieQualite(
      type: type,
      refId: id,
      studentId: 's-$id',
      studentPrenom: arabe ? ar : fr,
      studentNom: null,
      teacherId: null,
      teacherPrenom: null,
      teacherNom: null,
      depuis: DateTime.now().subtract(Duration(days: j, hours: 2)),
      controleStatut: StatutControleQualite.ouvert,
      controleNote: null,
    ),
];

Override _qualite({bool arabe = false}) => pageQualiteProvider.overrideWith(
  (Ref _, ({VueQualite vue, String? curseur}) cle) =>
      FauxServiceQualite(_anomalies(arabe: arabe))
          .page(cle.vue, curseur: cle.curseur),
);

/// 47 seances observees par le parent, une tous les trois jours ; les plus
/// anciennes dans une classe fermee.
FauxHistoriqueObservations _observations({bool arabe = false}) =>
    FauxHistoriqueObservations(
      lignes: <Map<String, dynamic>>[
        for (int i = 0; i < 47; i++)
          for (int rang = 1; rang <= (i % 3 == 1 ? 2 : 1); rang++)
            if (DateTime.now().subtract(
                  Duration(days: 1 + i * 3, minutes: 90 - rang * 20),
                )
                case final DateTime entree)
              ligneVisite(
                id: 'o$i-$rang',
                seanceId: 'o$i',
                groupeId: i < 16
                    ? DonneesDemo.classes[DonneesDemo.aichaId]!.groupeId
                    : 'fermee',
                enfantId: DonneesDemo.aichaId,
                entree: entree.toUtc().toIso8601String(),
                sortie: i == 3
                    ? null
                    : entree
                          .add(Duration(seconds: 70 + i))
                          .toUtc()
                          .toIso8601String(),
                duree: i == 3 ? null : 70 + i,
                rang: rang,
              ),
      ],
    )..classes = <String, String>{'fermee': arabe ? 'الفجر' : 'Al-Fajr'};

void main() {
  group('Listes par pages', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final (String nom, Size taille, AppLocale langue)
        in <(String, Size, AppLocale)>[
          ('390_fr', const Size(390, 2560), AppLocale.fr),
          ('390_ar', const Size(390, 2560), AppLocale.ar),
          ('1440_fr', const Size(1440, 1640), AppLocale.fr),
        ]) {
      testWidgets('qualite $nom', (WidgetTester tester) async {
        await _direction(
          tester,
          route: Routes.adminPedagogieQualite,
          taille: taille,
          langue: langue,
          plus: <Override>[_qualite(arabe: langue == AppLocale.ar)],
        );
        await _png(tester, 'qualite_$nom');
      });
    }

    testWidgets('qualite, la derniere page et une vue vide', (
      WidgetTester tester,
    ) async {
      await _direction(
        tester,
        route: Routes.adminPedagogieQualite,
        taille: const Size(1440, 1000),
        plus: <Override>[_qualite()],
      );
      for (int i = 0; i < 2; i++) {
        await tester.ensureVisible(pageSuivante);
        await tester.tap(pageSuivante);
        await stabiliser(tester);
      }
      await _png(tester, 'qualite_derniere_1440_fr');
      await tester.tap(find.text(t.admin.qualite.filtreTraitees).first);
      await stabiliser(tester);
      await _png(tester, 'qualite_traitees_1440_fr');
    });

    for (final (String nom, Size taille, AppLocale langue)
        in <(String, Size, AppLocale)>[
          ('390_fr', const Size(390, 2620), AppLocale.fr),
          ('390_ar', const Size(390, 2620), AppLocale.ar),
          ('1440_fr', const Size(1440, 1860), AppLocale.fr),
        ]) {
      testWidgets('observations $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          surchargesDemoTuteur(environnement: 'staging'),
          route: Routes.tuteurSuiviObservations,
          taille: taille,
          langue: langue,
          plus: <Override>[
            pageObservationsProvider.overrideWith(
              (Ref _, ({DemandeObservations demande, String? curseur}) cle) =>
                  _observations(arabe: langue == AppLocale.ar)
                      .page(cle.demande, curseur: cle.curseur),
            ),
          ],
        );
        await _png(tester, 'observations_$nom');
      });
    }

    for (final (String nom, Size taille, AppLocale langue)
        in <(String, Size, AppLocale)>[
          ('390_fr', const Size(390, 1500), AppLocale.fr),
          ('390_en', const Size(390, 1500), AppLocale.en),
          ('390_ar', const Size(390, 1500), AppLocale.ar),
          ('1440_fr', const Size(1440, 1000), AppLocale.fr),
        ]) {
      testWidgets('tableau de bord $nom', (WidgetTester tester) async {
        await _direction(
          tester,
          route: Routes.admin,
          taille: taille,
          langue: langue,
        );
        await _png(tester, 'tableau_$nom');
      });
    }
  });
}
