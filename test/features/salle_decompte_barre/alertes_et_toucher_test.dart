// SALLE-DECOMPTE-BARRE, revue independante du 16/12/2026 :
// - une alerte arrivee pendant que la fin presse (avertissement des cinq
//   minutes) n'est pas consommee sans etre vue : elle attend, son temps ne
//   court pas, et elle se montre apres ;
// - pendant « La seance est finie » (jusqu'a 14 min si la cloche est
//   muette), le toucher de la barre sert comme au repos : il deplie la
//   barre, puis la fin revient.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/marque_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/media_salle.dart';
import 'package:rewayah_academy/features/salle_seance/pilote_dynamique.dart';

import '../../capture/outil_capture.dart';
import 'harnais_decompte.dart';

final DateTime _avant = finDecompte.subtract(const Duration(minutes: 5));

PiloteDynamique _pilote(WidgetTester tester) =>
    PorteeMediaSalle.de(tester.element(find.byType(DynamiqueChrono).first))!
        .pilote!;

void main() {
  setUpAll(chargerPolicesDuDepot);

  testWidgets('une alerte arrivee pendant l avertissement attend, puis se '
      'montre', (WidgetTester tester) async {
    final (_, void Function(DateTime) regler) = await monterSalleDecompte(
      tester,
      'teacher',
    );
    final DateTime avertissement = coupureDecompte.subtract(
      const Duration(minutes: 5, seconds: -3),
    );
    await allerA(tester, regler, _avant, avertissement);
    expect(find.byKey(CoucheFinSeance.cleAvertissement), findsOneWidget);
    _pilote(
      tester,
    ).annoncer(AlerteChrono(id: 'essai-attente', titre: 'Alerte en attente'));
    await tester.pump();
    // Pendant l'avertissement : elle n'est pas montree.
    expect(find.text('Alerte en attente'), findsNothing);
    // Bien plus longtemps que sa duree (8 s) : l'avertissement passe (30 s).
    DateTime ici = avertissement;
    for (
      int i = 0;
      i < 40 &&
          find.byKey(CoucheFinSeance.cleAvertissement).evaluate().isNotEmpty;
      i++
    ) {
      ici = ici.add(const Duration(seconds: 1));
      regler(ici);
      await tester.pump(const Duration(seconds: 1));
    }
    // Plus longtemps que sa duree (8 s) a attendu.
    expect(
      ici.difference(avertissement),
      greaterThan(const Duration(seconds: 20)),
    );
    expect(find.byKey(CoucheFinSeance.cleAvertissement), findsNothing);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Apres : elle se montre.
    expect(find.text('Alerte en attente'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('« La seance est finie » : le toucher de la barre la deplie, '
      'puis la fin revient', (WidgetTester tester) async {
    final (_, void Function(DateTime) regler) = await monterSalleDecompte(
      tester,
      'teacher',
    );
    final DateTime finie = finDecompte.add(const Duration(seconds: 3));
    await allerA(tester, regler, _avant, finie);
    final Finder decompte = find.descendant(
      of: capsuleBarre(),
      matching: find.byKey(CoucheFinSeance.cleFinie),
    );
    expect(decompte, findsOneWidget);
    await tester.tap(capsuleBarre());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Le toucher a servi : la barre dit autre chose que la fin.
    expect(decompte, findsNothing);
    // Elle se replie seule : la fin revient.
    DateTime ici = finie;
    for (int i = 0; i < 8; i++) {
      ici = ici.add(const Duration(seconds: 1));
      regler(ici);
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.descendant(
        of: capsuleBarre(),
        matching: find.byKey(CoucheFinSeance.cleFinie),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('le pilote : en attente, l alerte ne court pas et ne se ferme pas au '
      'toucher', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    final PiloteDynamique p = PiloteDynamique()
      ..annoncer(AlerteChrono(id: 'a', titre: 'A'))
      ..suspendre(true);
    expect(p.alerte, isNull);
    p.avancer(const Duration(minutes: 1));
    expect(p.toucher(), isFalse);
    p.suspendre(false);
    expect(p.alerte?.id, 'a');
    p.dispose();
  });
}
