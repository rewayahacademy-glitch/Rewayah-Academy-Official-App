// Captures de « En ce moment ».
// CAPTURE_DIR=docs/current/captures/E2E/CLASSES-EN-CE-MOMENT
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';

import '../features/cours_direct/faux_cours.dart' show FauxCoursDirect;
import '../support/gestion_eleves/faux_classes.dart';
import '../support/monde_moment.dart';
import 'outil_capture.dart';

void main() {
  group('captures EN CE MOMENT', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      for (final AppLocale l in <AppLocale>[
        AppLocale.ar,
        AppLocale.en,
        AppLocale.fr,
      ]) {
        await LocaleSettings.setLocale(l);
      }
    });
    setUp(masquerRubanDebug);

    for (final (double l, double h) in const <(double, double)>[
      (390, 844),
      (1280, 800),
      (1440, 900),
    ]) {
      testWidgets('cinquante cours $l', (WidgetTester tester) async {
        await monterMoment(
          tester,
          largeur: l,
          hauteur: h,
          cours: <CoursDirect>[
            ...coursABesoin(),
            ...coursTranquilles(47),
            for (int i = 0; i < 6; i++) coursBientot('n$i', 'Al-Badr'),
          ],
        );
        await capturerVue(tester, 'moment_50_${l.toInt()}');
        await demonterMoment(tester);
      });
      for (final int n in const <int>[0, 1, 3]) {
        testWidgets('$n cours $l', (WidgetTester tester) async {
          await monterMoment(
            tester,
            largeur: l,
            hauteur: h,
            cours: switch (n) {
              0 => const <CoursDirect>[],
              1 => coursTranquilles(1),
              _ => coursABesoin(),
            },
            classes: FauxClasses(
              lignes: <LigneClasse>[
                ligneClasse(
                  'c1',
                  'Al-Badr',
                  prochain: DateTime.utc(2027, 1, 4, 18),
                ),
              ],
            ),
          );
          await capturerVue(tester, 'moment_${n}_${l.toInt()}');
          await demonterMoment(tester);
        });
      }
      testWidgets('apercu $l', (WidgetTester tester) async {
        await monterMoment(
          tester,
          largeur: l,
          hauteur: h,
          cours: <CoursDirect>[...coursABesoin(), ...coursTranquilles(47)],
          classes: FauxClasses(
            lignes: <LigneClasse>[ligneClasse('c-fajr', 'Al-Fajr')],
          ),
        );
        await tester.tap(find.text('Al-Fajr'));
        await laisserMoment(tester);
        await capturerVue(tester, 'apercu_${l.toInt()}');
        await demonterMoment(tester);
      });
      testWidgets('toutes $l', (WidgetTester tester) async {
        await monterMoment(
          tester,
          largeur: l,
          hauteur: h,
          fuseau: 'Europe/Paris',
          cours: <CoursDirect>[...coursABesoin(), ...coursTranquilles(4)],
          chemin: '${Routes.adminOperationsGroupes}?aff=liste',
          classes: FauxClasses(lignes: classesDeLaMaquette()),
        );
        await capturerVue(tester, 'toutes_${l.toInt()}');
        if (l == 1440) {
          await tester.tap(find.byKey(ClassesPage.cleFiltres));
          await laisserMoment(tester);
          await capturerVue(tester, 'toutes_filtres_1440');
        }
        await demonterMoment(tester);
      });
      testWidgets('toutes, longue $l', (WidgetTester tester) async {
        await monterMoment(
          tester,
          largeur: l,
          hauteur: h,
          fuseau: 'Europe/Paris',
          cours: <CoursDirect>[coursLong('long')],
          chemin: '${Routes.adminOperationsGroupes}?aff=liste',
          classes: FauxClasses(
            lignes: <LigneClasse>[
              for (int i = 0; i < 20; i++)
                ligneClasse(
                  i == 0 ? 'c-long' : 'l$i',
                  'Al-Mouminoun',
                  numero: i + 1,
                  enseignant: 'Abdourahmane Exemple-Longuenom',
                  effectif: i % 7,
                  capacite: 6,
                  signaux: i.isEven
                      ? const <String>['langue_a_poser', 'etape_a_poser']
                      : const <String>[],
                  creneaux: const <CreneauLigneClasse>[
                    CreneauLigneClasse(jour: 1, heure: 18, duree: 60),
                    CreneauLigneClasse(jour: 3, heure: 20, duree: 60),
                  ],
                  eleves: <EleveLigneClasse>[
                    for (final String p in const <String>[
                      'Mouhammadou', 'Fatoumata-Binta', 'Abdoulkarim', //
                      'Khadidiatou', 'Aminata', 'Souleymane',
                    ].take(i % 7))
                      (id: '$i$p', prenom: p),
                  ],
                ),
            ],
          ),
        );
        await capturerVue(tester, 'toutes_long_${l.toInt()}');
        await demonterMoment(tester);
      });
      testWidgets('etats $l', (WidgetTester tester) async {
        Future<void> voir(
          String nom,
          List<CoursDirect> cours, {
          FauxSignaux? signaux,
          FauxCoursDirect? port,
          bool horsLigne = false,
          double hauteur = 0,
          ThemeMode mode = ThemeMode.light,
        }) async {
          await monterMoment(
            tester,
            largeur: l,
            hauteur: hauteur == 0 ? h : hauteur,
            cours: cours,
            signaux: signaux,
            port: port,
            horsLigne: horsLigne,
            mode: mode,
          );
          await capturerVue(tester, 'moment_${nom}_${l.toInt()}');
          await demonterMoment(tester);
        }

        final List<CoursDirect> melange = <CoursDirect>[
          ...coursABesoin(),
          ...coursTranquilles(5),
        ];
        await voir('long', <CoursDirect>[
          coursLong(
            'l0',
            probleme: ProblemeDuCours(
              code: CodeProbleme.elevesSeuls,
              depuis: ilYA(6),
              prise: PriseEnMain.remplacantCherche,
              geste: GesteProbleme.remplacer,
              personnes: const <PersonneDuProbleme>[
                PersonneDuProbleme(
                  id: '1',
                  appel: 'Mouhammadou',
                  genre: GenrePersonne.homme,
                ),
                PersonneDuProbleme(
                  id: '2',
                  appel: 'Fatoumata-Binta',
                  genre: GenrePersonne.femme,
                ),
                PersonneDuProbleme(
                  id: '3',
                  appel: 'Abdoulkarim',
                  genre: GenrePersonne.homme,
                ),
                PersonneDuProbleme(
                  id: '4',
                  appel: 'Khadidiatou',
                  genre: GenrePersonne.femme,
                ),
              ],
            ),
          ),
          for (int i = 1; i < 9; i++) coursLong('l$i'),
        ]);
        await voir('60', <CoursDirect>[
          ...coursABesoin(),
          ...coursTranquilles(57),
        ]);
        await voir('coupe', melange, signaux: FauxSignaux()..vivant = false);
        await voir('horsligne', melange, horsLigne: true);
        await voir(
          'erreur',
          melange,
          port: FauxCoursDirect(cours: melange)..echec = Exception('x'),
        );
        await voir('sombre', melange, mode: ThemeMode.dark);
        for (final (AppLocale langue, String code)
            in const <(AppLocale, String)>[
              (AppLocale.ar, 'ar'),
              (AppLocale.en, 'en'),
            ]) {
          LocaleSettings.setLocaleSync(langue);
          await voir(code, melange);
          await monterMoment(
            tester,
            largeur: l,
            hauteur: h,
            fuseau: 'Europe/Paris',
            cours: melange,
            chemin: '${Routes.adminOperationsGroupes}?aff=liste',
            classes: FauxClasses(lignes: classesDeLaMaquette()),
          );
          await capturerVue(tester, 'toutes_${code}_${l.toInt()}');
          await demonterMoment(tester);
        }
        LocaleSettings.setLocaleSync(AppLocale.fr);
      });
    }
  });
}
