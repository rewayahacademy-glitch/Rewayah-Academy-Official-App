// L'enseignant voit sur la fiche de l'eleve que la lecon a ete revisee, une
// fois que l'eleve l'a dit (pilote, 25/12/2026).
//
// CAPTURE_DIR=... : la fiche, au telephone et sur ordinateur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/lecon_du_jour.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_eleve_enseignant.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../point_seance/carte_lecon_test.dart' show FauxLecon, leconBrute;

Future<void> _fiche(
  WidgetTester tester,
  Map<String, Object?>? lecon, {
  Size taille = const Size(390, 1800),
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      Directionality(
        textDirection: sens,
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: FicheEleveEnseignant(
                  eleve: const EleveFiche(
                    membre: MembreSeance(
                      studentId: 'e1',
                      identifiantImmuable: 'RA-DEMO-001',
                      prenom: 'Mariam',
                    ),
                    classe: 'An-Nour',
                    groupeId: 'c1',
                  ),
                  onSignaler: () {},
                ),
              ),
            ),
          ),
        ),
      ),
      surcharges: <Override>[
        portLeconProvider.overrideWithValue(FauxLecon(lecon)),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final Finder ligne = find.byKey(FicheEleveEnseignant.revisionKey);

  testWidgets('revisee, rattrapee : la fiche le dit, avec le jour du cours', (
    WidgetTester tester,
  ) async {
    await _fiche(tester, leconBrute(reviseeLe: DateTime.now()));
    expect(ligne, findsOneWidget);
    expect(
      find.text(t.lecon.reviseAujourdhuiDe(prenom: 'Mariam')),
      findsOneWidget,
    );
    expect(
      find.text(
        t.lecon.coursDu(
          date: jourDuCours(DateTime.parse('2026-12-24T18:00:00Z').toLocal()),
        ),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    final DateTime le = DateTime(2026, 12, 20, 12);
    await _fiche(tester, leconBrute(aRattraper: true, reviseeLe: le));
    expect(
      find.text(
        t.lecon.rattrapeLe(numero: '20', mois: t.commun.dates.mois[11]),
      ),
      findsOneWidget,
    );
  });

  testWidgets('rien n est dit tant que l eleve ne l a pas dit', (
    WidgetTester tester,
  ) async {
    await _fiche(tester, leconBrute());
    expect(ligne, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _fiche(tester, null);
    expect(ligne, findsNothing);
  });

  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final (String nom, Size taille) in <(String, Size)>[
        ('telephone', const Size(390, 844)),
        ('ordinateur', const Size(1440, 900)),
      ]) {
        testWidgets('$nom ${langue.languageCode}', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _fiche(
            tester,
            leconBrute(reviseeLe: DateTime.now()),
            taille: taille,
            sens: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          await capturerVue(
            tester,
            '8-fiche-enseignant-$nom-${langue.languageCode}',
            finesse: 2,
          );
        });
      }
    }
  });
}
