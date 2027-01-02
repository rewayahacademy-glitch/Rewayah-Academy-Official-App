// « La semaine », captures aux vraies polices, double densite, sous le vrai
// routeur. Sautees sans CAPTURE_DIR :
//
//   CAPTURE_DIR=docs/current/captures/E2E/LA-SEMAINE \
//     flutter test --no-pub test/features/semaine/semaine_capture_test.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Seance;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import 'jeu_semaine.dart';

void main() {
  group('captures', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.en);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    tearDown(() {
      poserMonHorlogePourTest(null);
      LocaleSettings.setLocaleSync(AppLocale.fr);
    });

    Future<void> prendre(
      WidgetTester tester,
      String nom, {
      required bool enseignant,
      required Size taille,
      required List<Override> surcharges,
      bool adulte = false,
      AppLocale langue = AppLocale.fr,
      ThemeMode theme = ThemeMode.light,
    }) async {
      await LocaleSettings.setLocale(langue);
      masquerRubanDebug();
      await monterRouteur(
        tester,
        adulte
            ? Routes.eleveAdulteSemaine
            : enseignant
            ? Routes.enseignantSemaine
            : Routes.tuteurSemaine,
        taille: taille,
        themeMode: theme,
        source: FausseSourceSession(
          adulte
              ? sessionEleve
              : sessionActive(enseignant ? AppRole.teacher : AppRole.guardian),
        ),
        direction: langue == AppLocale.ar
            ? TextDirection.rtl
            : TextDirection.ltr,
        surcharges: surcharges,
      );
      await stabiliser(tester);
      expect(tester.takeException(), isNull);
      debugPrint(await capturerVue(tester, nom, finesse: 2));
    }

    final List<(String, Size)> tailles = <(String, Size)>[
      ('390', const Size(390, 1560)),
      ('1280', const Size(1280, 900)),
      ('1440', const Size(1440, 900)),
    ];
    for (final bool ens in <bool>[true, false]) {
      final String qui = ens ? 'enseignant' : 'famille';
      List<Override> donnees() =>
          ens ? surchargesEnseignante() : surchargesFoyer();
      for (final (String l, Size t) in tailles) {
        testWidgets(
          '$qui $l',
          (WidgetTester tester) => prendre(
            tester,
            '$qui-$l-fr',
            enseignant: ens,
            taille: t,
            surcharges: donnees(),
          ),
        );
      }
      for (final AppLocale langue in <AppLocale>[AppLocale.ar, AppLocale.en]) {
        testWidgets(
          '$qui 390 ${langue.name}',
          (WidgetTester tester) => prendre(
            tester,
            '$qui-390-${langue.name}',
            enseignant: ens,
            taille: const Size(390, 1560),
            langue: langue,
            surcharges: donnees(),
          ),
        );
      }
      testWidgets(
        '$qui sombre',
        (WidgetTester tester) => prendre(
          tester,
          '$qui-390-sombre',
          enseignant: ens,
          taille: const Size(390, 1560),
          theme: ThemeMode.dark,
          surcharges: donnees(),
        ),
      );
      testWidgets(
        '$qui vide',
        (WidgetTester tester) => prendre(
          tester,
          '$qui-390-vide',
          enseignant: ens,
          taille: const Size(390, 844),
          surcharges: ens
              ? surchargesEnseignante(seances: const <Never>[])
              : surchargesFoyer(seances: const <Never>[]),
        ),
      );
    }
    // La feuille « Exporter » ouverte, par role, au telephone et au bureau.
    for (final String qui in <String>['enseignant', 'famille', 'adulte']) {
      for (final (String l, Size t) in <(String, Size)>[
        ('390', const Size(390, 844)),
        ('1280', const Size(1280, 900)),
      ]) {
        testWidgets('exporter $qui $l', (WidgetTester tester) async {
          await prendre(
            tester,
            'avant-exporter-$qui-$l',
            enseignant: qui == 'enseignant',
            adulte: qui == 'adulte',
            taille: t,
            surcharges: switch (qui) {
              'enseignant' => surchargesEnseignante(),
              'famille' => surchargesFoyer(),
              _ => surchargesAdulte(autonome: true),
            },
          );
          await tester.tap(find.byKey(const ValueKey<String>('exporter')));
          await stabiliser(tester);
          expect(tester.takeException(), isNull);
          debugPrint(
            await capturerVue(tester, 'exporter-$qui-$l', finesse: 2),
          );
        });
      }
    }
    testWidgets(
      'adulte',
      (WidgetTester tester) => prendre(
        tester,
        'adulte-390-fr',
        enseignant: false,
        adulte: true,
        taille: const Size(390, 1100),
        surcharges: surchargesAdulte(autonome: true),
      ),
    );
    testWidgets(
      'famille, plus tard et echec partiel',
      (WidgetTester tester) => prendre(
        tester,
        'famille-390-plus-tard',
        enseignant: false,
        taille: const Size(390, 1560),
        surcharges: surchargesFoyer(
          heures: const HeuresIllisibles(),
          seances: <Seance>[
            ...coursFoyer,
            seance(
              'loin',
              'g-m',
              DateTime.utc(2027, 1, 27, 17),
              eleveId: 'e-m',
              prenom: 'Mariam',
              statut: StatutSeance.annulee,
              motif: const MotifAnnulation(texte: "Vacances de l'académie."),
            ),
          ],
        ),
      ),
    );
    testWidgets(
      'famille erreur',
      (WidgetTester tester) => prendre(
        tester,
        'famille-390-erreur',
        enseignant: false,
        taille: const Size(390, 844),
        surcharges: surchargesFoyer(erreur: const HttpException('refus')),
      ),
    );
  });
}
