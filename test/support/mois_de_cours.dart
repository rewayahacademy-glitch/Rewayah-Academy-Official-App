// Le calendrier des cours, touche comme une personne le touche : les fleches
// jusqu'au mois, puis le jour.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/widgets/calendrier_mois.dart';
import 'package:rewayah_academy/features/suivi_foyer/cours_du_mois.dart';

import '../router/support_routeur.dart' show stabiliser;

/// Le cours [id] dans le jour ouvert.
Finder coursOuvert(String id) => find.byKey(ValueKey<String>('cours-$id'));

/// Un texte affiche qui contient [texte], sans ses marques de sens invisibles
/// (un nom est isole dans la phrase qui le porte).
Finder texteNu(String texte) => find.byWidgetPredicate(
  (Widget w) =>
      w is Text &&
      (w.data ?? w.textSpan?.toPlainText() ?? '')
          .replaceAll(RegExp('[\u2066-\u2069\u200E\u061C]'), '')
          .contains(texte),
);

/// [texte] dans le jour ouvert.
Finder dansLeJour(String texte) => find.descendant(
  of: find.byKey(CoursDuMois.jourKey),
  matching: texteNu(texte),
);

/// Un texte de la page qui contient [motif], hors du calendrier des cours :
/// « Mes cours » montre le mois et ses jours, la carte et le chemin d'un enfant
/// de 6 a 9 ans n'ont ni date ni duree.
Finder horsDesCours(Pattern motif) => find.byElementPredicate((Element e) {
  final Widget w = e.widget;
  return w is Text &&
      (w.data ?? w.textSpan?.toPlainText() ?? '').contains(motif) &&
      e.findAncestorWidgetOfExactType<CoursDuMois>() == null;
});

/// Le mois montre.
DateTime moisMontre(WidgetTester tester) =>
    tester.widget<CalendrierMois>(find.byType(CalendrierMois)).mois;

/// Touche la fleche du mois d'avant ([avant]) ou d'apres.
Future<void> tournerLeMois(WidgetTester tester, {bool avant = true}) =>
    _toucher(
      tester,
      find.byKey(ValueKey<String>(avant ? 'nav-precedent' : 'nav-suivant')),
    );

/// Touche le [jour] du mois montre.
Future<void> toucherLeJour(WidgetTester tester, int jour) =>
    _toucher(tester, find.byKey(CalendrierMois.cleJour(jour)));

/// Tourne les pages jusqu'au mois de [instant].
Future<void> tournerJusqua(WidgetTester tester, DateTime instant) async {
  final DateTime jour = chezMoi(instant);
  int ecart() {
    final DateTime m = moisMontre(tester);
    return (jour.year - m.year) * 12 + jour.month - m.month;
  }

  for (int reste = ecart().abs(); reste > 0; reste--) {
    await tournerLeMois(tester, avant: ecart() < 0);
  }
}

/// Ouvre le cours [seance], quel que soit le mois montre.
Future<void> ouvrirCours(WidgetTester tester, Seance seance) async {
  await tournerJusqua(tester, seance.debut);
  await toucherLeJour(tester, chezMoi(seance.debut).day);
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await stabiliser(tester);
  await tester.tap(cible);
  await stabiliser(tester);
}
