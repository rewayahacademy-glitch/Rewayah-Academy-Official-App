// PERF-C (directeur, 29/11/2026 : « il faut penser performance ») : la liste
// des conversations se lit par pages de 50 (`com_lister_fils_resume`, PERF-S
// #767) au lieu de tous les messages de tous les fils. Le pied de liste
// (`PiedDeListe`) dit la tranche ; le total n'est dit qu'a la derniere page,
// le serveur ne le rendant pas. Un port sans pages garde la liste entiere.
//
// Captures R3 (jamais sans CAPTURE_DIR) : la page Messages, premiere et
// derniere page de la liste, 390 et 1440.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/pied_de_liste.dart';
import 'package:rewayah_academy/features/com_messages/liste_fils.dart';
import 'package:rewayah_academy/features/com_messages/messages_page.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import 'support_messages.dart';

/// Le port des tests, qui sait lire la liste par pages et compte ses
/// lectures.
class _PortParPages extends FauxMessagesMetier implements PortPagesFils {
  _PortParPages(int nombre)
    : super(
        fils: <FilMetier>[
          for (int i = 0; i < nombre; i++)
            filSimple(
              id: 'fil-${i.toString().padLeft(3, '0')}',
              texte: 'Message $i',
            ),
        ],
      );

  /// Les curseurs demandes, dans l'ordre (`null` : premiere page).
  final List<CurseurFils?> pages = <CurseurFils?>[];

  @override
  Future<PageFils> pageFils({CurseurFils? apres}) async {
    pages.add(apres);
    final List<ResumeFil> tous = await fils();
    final int debut = apres == null ? 0 : int.parse(apres.id.substring(4)) + 1;
    final int fin = (debut + PortPagesFils.taillePage).clamp(0, tous.length);
    final List<ResumeFil> page = tous.sublist(debut, fin);
    return PageFils(
      fils: page,
      suivante: fin < tous.length
          ? CurseurFils(activite: 'a$fin', id: page.last.id)
          : null,
    );
  }
}

Finder get _pied => find.byKey(EspaceMessagesMetier.clePied);

Finder get _defilement => find
    .descendant(
      of: find.byType(ListeFils),
      matching: find.byWidgetPredicate(
        (Widget w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;

/// Fait defiler la liste jusqu'a [cible] (les lignes se construisent au fur
/// et a mesure : le pied, en dernier, n'existe qu'une fois atteint).
Future<void> _jusqua(WidgetTester tester, Finder cible) async {
  await tester.scrollUntilVisible(cible, 400, scrollable: _defilement);
  await tester.pumpAndSettle();
}

/// Le pied, une fois atteint.
Future<PiedDeListe> _lePied(WidgetTester tester) async {
  await _jusqua(tester, _pied);
  return tester.widget<PiedDeListe>(_pied);
}

void main() {
  group('PERF-C : la liste des conversations par pages', () {
    testWidgets('120 conversations : 1-50, puis 51-100, puis 101-120 sur 120', (
      WidgetTester tester,
    ) async {
      final _PortParPages port = _PortParPages(120);
      await monterMessages(tester, port: port);
      expect(port.pages, <CurseurFils?>[null]);
      expect(find.byKey(ListeFils.cleLigne('fil-000')), findsOneWidget);
      final PiedDeListe pied = await _lePied(tester);
      expect((pied.debut, pied.fin, pied.total), (1, 50, null));
      expect(
        find.text(t.commun.listes.trancheOuverte(debut: 1, fin: 50)),
        findsOneWidget,
      );
      expect(pied.onPrecedent, isNull);

      pied.onSuivant!();
      await tester.pumpAndSettle();
      expect(port.pages.last?.id, 'fil-049');
      final PiedDeListe deux = await _lePied(tester);
      expect((deux.debut, deux.fin, deux.total), (51, 100, null));
      expect(find.byKey(ListeFils.cleLigne('fil-000')), findsNothing);
      await _jusqua(tester, find.byKey(ListeFils.cleLigne('fil-099')));

      deux.onSuivant!();
      await tester.pumpAndSettle();
      final PiedDeListe trois = await _lePied(tester);
      expect((trois.debut, trois.fin, trois.total), (101, 120, 120));
      expect(trois.onSuivant, isNull);
      expect(
        find.text(t.commun.listes.tranche(debut: 101, fin: 120, total: 120)),
        findsOneWidget,
      );

      // Revenir en arriere ne relit rien : la page est deja en memoire.
      final int lues = port.pages.length;
      trois.onPrecedent!();
      await tester.pumpAndSettle();
      expect(port.pages.length, lues);
      // La page precedente revient la ou on l'avait laissee.
      final PiedDeListe retour = await _lePied(tester);
      expect((retour.debut, retour.fin, retour.total), (51, 100, null));
    });

    testWidgets('une seule page : pas de pied, comme avant', (
      WidgetTester tester,
    ) async {
      final _PortParPages port = _PortParPages(12);
      await monterMessages(tester, port: port);
      await _jusqua(tester, find.byKey(ListeFils.cleLigne('fil-011')));
      expect(_pied, findsNothing);
    });

    testWidgets('un port sans pages rend toute la liste, sans pied', (
      WidgetTester tester,
    ) async {
      final FauxMessagesMetier port = FauxMessagesMetier(
        fils: <FilMetier>[
          for (int i = 0; i < 60; i++)
            filSimple(id: 'fil-${i.toString().padLeft(3, '0')}'),
        ],
      );
      await monterMessages(tester, port: port);
      await _jusqua(tester, find.byKey(ListeFils.cleLigne('fil-059')));
      expect(_pied, findsNothing);
      expect(port.lecturesListe, 1);
    });
  });

  group('Captures PERF-C (liste par pages)', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1440, 900),
    ]) {
      for (final bool derniere in <bool>[false, true]) {
        final String nom =
            'messages_liste_${derniere ? 'derniere_page' : 'premiere_page'}_'
            '${taille.width.toInt()}x${taille.height.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          final _PortParPages port = _PortParPages(73);
          await monterMessages(tester, port: port, taille: taille);
          if (derniere) {
            (await _lePied(tester)).onSuivant!();
            await tester.pumpAndSettle();
          }
          await _jusqua(tester, _pied);
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    }
  });
}
