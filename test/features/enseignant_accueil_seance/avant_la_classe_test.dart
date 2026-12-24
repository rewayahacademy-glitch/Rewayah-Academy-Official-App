// « Avant la classe », pour qui enseigne (proposition, 23/12/2026) : l'heure du
// debut et ce qu'il relit avant d'entrer, le meme bloc que la carte d'Aujourd'hui.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/fiche_groupe/preparation_seance.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../../support/harnais.dart';
import '../../support/scene_salle.dart';

const ValueKey<String> _debut = ValueKey<String>('avant-salle-debut');
const ValueKey<String> _bloc = ValueKey<String>('journee-avant-de-rentrer');

Future<void> _monter(
  WidgetTester tester,
  Duration dans, {
  String role = 'teacher',
}) async {
  fixerVueCapture(tester, const Size(390, 1400), 1);
  final DateTime debut = DateTime.now().add(dans);
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: seanceScene, verifierAvantEntree: true),
      surcharges: <Override>[
        ...surchargesScene(role, FauxMoteurSalle(), essai: FauxEssaiMateriel()),
        seancesEnseignantProvider.overrideWith(
          (Ref _) async => <SeanceEnseignant>[
            SeanceEnseignant(
              id: seanceScene,
              debut: debut,
              fin: debut.add(const Duration(minutes: 90)),
              statut: StatutSeance.planifiee,
              nbParticipants: 3,
              cahierDepose: false,
              groupeId: 'g1',
              groupeLibelle: 'An-Nour',
            ),
          ],
        ),
        preparationSeanceProvider('g1')
            .overrideWithValue(const PreparationSeance(pageReprise: 42)),
      ],
    ),
  );
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _finir(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 10));
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  testWidgets('avant l heure : le debut, le temps qui reste, la reprise, les '
      'eleves', (WidgetTester tester) async {
    await _monter(tester, const Duration(minutes: 3, seconds: 30));
    expect(
      tester.widget<Text>(find.byKey(_debut)).data,
      allOf(contains('Début à'), contains('4')),
    );
    final Finder bloc = find.byKey(_bloc);
    expect(bloc, findsOneWidget);
    for (final String texte in <String>[
      t.cahierC1.onReprendPage(page: 42),
      t.enseignant.journee.effectif(nombre: 3),
    ]) {
      expect(
        find.descendant(of: bloc, matching: find.text(texte)),
        findsOneWidget,
      );
    }
    await _finir(tester);
  });

  testWidgets('en retard : la phrase de la carte d Aujourd hui', (
    WidgetTester tester,
  ) async {
    await _monter(tester, const Duration(minutes: -7, seconds: -10));
    expect(
      tester.widget<Text>(find.byKey(_debut)).data,
      allOf(contains('a commencé'), contains('7')),
    );
    await _finir(tester);
  });

  testWidgets('l eleve : rien ne change', (WidgetTester tester) async {
    await _monter(tester, const Duration(minutes: 3), role: 'student');
    expect(find.byKey(_debut), findsNothing);
    expect(find.byKey(_bloc), findsNothing);
    await _finir(tester);
  });
}
