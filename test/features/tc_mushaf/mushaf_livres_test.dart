// LIVRES-2 : la mise en page de Medine arrive par le moteur des livres (une
// tranche de vingt pages), plus du code compile. Pendant l'attente, le
// squelette, jamais le texte continu qui sauterait ensuite en page de Medine ;
// en echec, la phrase et « Reessayer », qui relit la mise en page.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../../capture/outil_capture.dart' show stabiliser;
import '../../support/mushaf_15l.dart';

/// Une mise en page dont la lecture peut etre retenue ou echouer, comme une
/// tranche qui arrive lentement ou pas du tout.
class _LayoutPilotable extends LayoutMadina15 {
  _LayoutPilotable()
    : super(chargeur: ChargeurLivres(depot: DepotLivresMemoire()));

  Completer<void>? retenue;
  bool echoue = false;
  int lectures = 0;

  @override
  Future<LayoutPage?> layoutDe(int numeroPage) async {
    lectures++;
    final Completer<void>? r = retenue;
    if (r != null) await r.future;
    if (echoue) {
      throw const EchecLivre(MotifEchecLivre.reseau, 'tranche hors ligne');
    }
    return super.layoutDe(numeroPage);
  }
}

void main() {
  setUpAll(chargerPoliceMadina15);

  testWidgets('tranche en route : le squelette, jamais le texte continu', (
    WidgetTester tester,
  ) async {
    final _LayoutPilotable layout = _LayoutPilotable()
      ..retenue = Completer<void>();
    await monterPageMadina15(
      tester,
      page: 544,
      taille: const Size(390, 844),
      layout: layout,
    );
    expect(find.byType(Skeleton), findsWidgets);
    expect(find.byType(PageMadina15), findsNothing);
    expect(find.byType(ParagrapheVersets), findsNothing);
    expect(find.text(t.eleve.coran.reessayer), findsNothing);

    layout.retenue!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byType(PageMadina15), findsOneWidget);
    expect(find.byType(ParagrapheVersets), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tranche illisible : la phrase et « Reessayer », qui relit la '
      'mise en page', (WidgetTester tester) async {
    final _LayoutPilotable layout = _LayoutPilotable()..echoue = true;
    await monterPageMadina15(
      tester,
      page: 544,
      taille: const Size(390, 844),
      layout: layout,
      stabiliserApres: false,
    );
    await tester.pump();
    await tester.pump();
    expect(
      find.text(t.tc.coran.echecPage.titreArrivee(page: 544)),
      findsOneWidget,
    );
    expect(find.text(t.eleve.coran.reessayer), findsOneWidget);
    expect(find.byType(PageMadina15), findsNothing);
    expect(find.byType(ParagrapheVersets), findsNothing);

    layout.echoue = false;
    final int avant = layout.lectures;
    await tester.tap(find.text(t.eleve.coran.reessayer));
    // Quelques images : les sources relues se resolvent l'une apres l'autre.
    await stabiliser(tester);
    expect(layout.lectures, greaterThan(avant));
    expect(find.byType(PageMadina15), findsOneWidget);
    expect(
      find.text(t.tc.coran.echecPage.titreArrivee(page: 544)),
      findsNothing,
    );
    // Les nouveaux essais de Riverpod, s'il en reste, aboutissent.
    await tester.pump(const Duration(seconds: 30));
    expect(tester.takeException(), isNull);
  });
}
