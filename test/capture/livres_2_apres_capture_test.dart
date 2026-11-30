// LIVRES-2, captures « apres » : la page du Mushaf quand le texte du Coran
// (Tanzil) et la mise en page de Medine viennent du moteur des livres
// (fichiers de `web/livres/`, lus, verifies par leur empreinte, decodes), par
// les providers de l'application : aucune surcharge du corpus ni de la mise
// en page. Pages 1, 2, 50, 255, 544, 604, a 390 et 1440, clair ; puis
// l'attente (tranche en route) et l'echec (« Reessayer »), en 390.
//
// Les captures « avant » viennent de `main` (`0c7b47e2ce`, mise en page
// compilee, corpus lu comme en base depuis la migration 0013) : source dans
// `docs/current/captures/E2E/LIVRES-2/avant_capture_test.dart.txt`, verdict
// pixel par pixel dans `journal.txt`.
//
// Saute sans CAPTURE_DIR. Sortie : docs/current/captures/E2E/LIVRES-2/.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/livre_tranches.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/police_mushaf.dart';

import '../support/livres_du_site.dart';
import '../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;
import 'outil_capture.dart';

class _LecteurALaPage extends ControleurLectureCoran {
  _LecteurALaPage(this.page);

  final int page;

  @override
  EtatLectureCoran build() => EtatLectureCoran.ouverture(page: page, zoom: 1);
}

/// Une mise en page dont la tranche est retenue ou illisible.
class _LayoutPilotable extends LayoutMadina15 {
  _LayoutPilotable({this.retenue, this.echoue = false})
    : super(chargeur: ChargeurLivres(depot: DepotLivresMemoire()));

  final Completer<void>? retenue;
  bool echoue;

  @override
  Future<LayoutPage?> layoutDe(int numeroPage) async {
    final Completer<void>? r = retenue;
    if (r != null) await r.future;
    if (echoue) {
      throw const EchecLivre(MotifEchecLivre.reseau, 'tranche hors ligne');
    }
    return super.layoutDe(numeroPage);
  }
}

Future<void> _monter(
  WidgetTester tester, {
  required int page,
  required Size taille,
  PortLayoutMushaf? layout,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      const MushafPage(),
      surcharges: <Override>[
        // La police est chargee par le harnais, comme quand le manifeste la
        // declare (LIVRES-1) : seul le texte et la mise en page changent de
        // chemin ici.
        policeMushafDisponibleProvider.overrideWith(
          (Ref _) => Future<bool>.value(true),
        ),
        lectureCoranProvider.overrideWith(() => _LecteurALaPage(page)),
        portNavigationCoranProvider.overrideWithValue(FauxNavigationCoran()),
        if (layout != null) portLayoutMushafProvider.overrideWithValue(layout),
      ],
      interfaceMode: InterfaceMode.standard,
    ),
  );
  await stabiliser(tester);
}

void main() {
  // Les captures lisent le texte du Coran : il est demande au site des tests.
  servirLeTexteDuCoran();
  group('Capture : LIVRES-2 apres', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    setUp(() {
      masquerRubanDebug();
      // Chaque capture lit ses tranches comme une premiere visite.
      oublierLivresDecodes();
    });

    for (final int page in <int>[1, 2, 50, 255, 544, 604]) {
      for (final (String nom, Size taille) in <(String, Size)>[
        ('390', const Size(390, 844)),
        ('1440', const Size(1440, 900)),
      ]) {
        testWidgets('page $page $nom, texte et mise en page du moteur', (
          WidgetTester tester,
        ) async {
          await _monter(tester, page: page, taille: taille);
          expect(tester.takeException(), isNull);
          expect(find.byType(PageMadina15), findsWidgets);
          debugPrint(
            'PNG ${await capturer(tester, 'apres_mushaf_p${page}_$nom')}',
          );
        });
      }
    }

    testWidgets('tranche en route 390 : le squelette, jamais le texte', (
      WidgetTester tester,
    ) async {
      final Completer<void> retenue = Completer<void>();
      await _monter(
        tester,
        page: 544,
        taille: const Size(390, 844),
        layout: _LayoutPilotable(retenue: retenue),
      );
      expect(find.byType(PageMadina15), findsNothing);
      expect(find.byType(Skeleton), findsWidgets);
      debugPrint('PNG ${await capturer(tester, 'apres_attente_390')}');
      retenue.complete();
      await stabiliser(tester);
    });

    testWidgets('tranche illisible 390 : la phrase et « Reessayer »', (
      WidgetTester tester,
    ) async {
      final _LayoutPilotable layout = _LayoutPilotable(echoue: true);
      await _monter(
        tester,
        page: 544,
        taille: const Size(390, 844),
        layout: layout,
      );
      expect(find.byType(PageMadina15), findsNothing);
      expect(find.text('Réessayer'), findsWidgets);
      debugPrint('PNG ${await capturer(tester, 'apres_echec_390')}');
      // Les nouveaux essais de Riverpod aboutissent, aucun minuteur ne reste.
      layout.echoue = false;
      await tester.pump(const Duration(seconds: 30));
    });
  });
}
