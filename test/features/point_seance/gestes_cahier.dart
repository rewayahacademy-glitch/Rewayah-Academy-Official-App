// Les gestes de l'enseignant dans le cahier : une carte par eleve, puis la
// relecture, puis l'envoi.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/features/point_seance/cartes_cahier.dart';

/// Les prenoms de `faux_point_seance.dart`.
const Map<String, String> prenomsDuPoint = <String, String>{
  'e1': 'Aïcha',
  'e2': 'Bilal',
  'e3': 'Chams',
  'e4': 'Dalia',
  'e5': 'Eyüp',
};

/// Touche [cible], amenee a l'ecran.
Future<void> toucherVisible(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Ouvre la carte de [eleve].
Future<void> ouvrirCarte(WidgetTester tester, String eleve) async {
  if (find.byKey(CartesCahier.cleCarte(eleve)).evaluate().isNotEmpty) return;
  await toucherVisible(
    tester,
    find.descendant(
      of: find.byType(SelecteurProfils),
      matching: find.text(prenomsDuPoint[eleve]!),
    ),
  );
}

/// Touche [libelle] sur la carte de [eleve].
Future<void> choisirReponse(
  WidgetTester tester,
  String eleve,
  String libelle,
) async {
  await ouvrirCarte(tester, eleve);
  await toucherVisible(
    tester,
    find.descendant(
      of: find.byKey(ValueKey<String>('point-seance-choix-$eleve')),
      matching: find.text(libelle),
    ),
  );
}

/// Touche [reponse] sur la carte de [eleve].
Future<void> repondre(
  WidgetTester tester,
  String eleve,
  ReponsePoint reponse,
) => choisirReponse(tester, eleve, libelleReponsePoint(reponse));

/// Confirme chaque carte, jusqu'a la relecture ; s'arrete sur une carte sans
/// reponse.
Future<void> relireLeCahier(WidgetTester tester) async {
  final Finder confirmer = find.byKey(CartesCahier.cleConfirmer);
  final Finder relire = find.byKey(CartesCahier.cleRelire);
  for (int i = 0; i < 10; i++) {
    if (confirmer.evaluate().isNotEmpty) {
      await toucherVisible(tester, confirmer);
    } else if (relire.evaluate().isNotEmpty) {
      await toucherVisible(tester, relire);
    } else {
      return;
    }
  }
}

/// Ecrit la note libre, sur la relecture.
Future<void> ecrireLaNote(WidgetTester tester, String note) async {
  await relireLeCahier(tester);
  await tester.enterText(
    find.byKey(const ValueKey<String>('point-seance-note')),
    note,
  );
  await tester.pump();
}

/// Confirme ce qui reste, puis « Envoyer ».
Future<void> envoyerLeCahier(WidgetTester tester) async {
  final Finder envoyer = find.byKey(CartesCahier.cleEnvoyer);
  if (envoyer.evaluate().isEmpty) await relireLeCahier(tester);
  await tester.ensureVisible(envoyer);
  await tester.pump();
  await tester.tap(envoyer);
  await tester.pump();
}
