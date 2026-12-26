// Des messages plus anciens s'ajoutent au-dessus de ce qu'on lit (tablette et
// ordinateur, liste non inversee) : le message lu ne bouge pas. La liste est
// paresseuse, elle ne mesure que ce qu'elle montre, et de vrais messages n'ont
// pas tous la meme hauteur : une longueur estimee ne suffit pas.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/textes_fil_communication.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/hote_theme.dart';

final DateTime _maintenant = DateTime.utc(2026, 11, 16, 12);

/// Le message [i], d'une a une dizaine de lignes.
MessageFil _message(int i) => MessageFil(
  id: 'm$i',
  auteur: i.isEven ? 'Vous' : 'Parent Exemple',
  texte: 'Message fictif $i${' et sa suite' * (i * 37 % 60 ~/ (i % 4 + 1))}',
  horodatage: 'long-$i',
  instant: _maintenant.subtract(Duration(minutes: 400 - i)),
  deSoi: i.isEven,
);

/// Un fil dont la page precedente ne revient que quand l'essai le dit.
class _Fil {
  _Fil(this.tester);

  final WidgetTester tester;
  Completer<void> _page = Completer<void>();

  Finder get _liste => find.byKey(FilDiscussion.cleMessages);

  Future<void> montrer(int premier, int dernier) => tester.pumpWidget(
    hoteTheme(
      FilDiscussion(
        messages: <MessageFil>[
          for (int i = premier; i <= dernier; i++) _message(i),
        ],
        plusAnciens: premier > 1,
        onPlusAnciens: () => _page.future,
        textes: textesFilCommunication(),
        onEnvoyer: (String _) async {},
        horloge: () => _maintenant,
      ),
      defilant: false,
    ),
  );

  /// La page demandee revient.
  Future<void> recevoir(int premier, int dernier) {
    _page.complete();
    _page = Completer<void>();
    return montrer(premier, dernier);
  }

  Future<void> attendre() async {
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  void aller(double place) => tester
      .state<ScrollableState>(
        find.descendant(of: _liste, matching: find.byType(Scrollable)).first,
      )
      .position
      .jumpTo(place);

  /// Les messages poses, et ou ils sont.
  Map<String, Rect> get places => <String, Rect>{
    for (final Element e
        in find.descendant(of: _liste, matching: find.byType(Text)).evaluate())
      if ((e.widget as Text).data case final String s
          when s.startsWith('Message fictif'))
        s: tester.getRect(find.byWidget(e.widget)),
  };

  /// Le dernier message qui commence dans la fenetre, et ou il est.
  MapEntry<String, Rect> get lu {
    final double bas = tester.getRect(_liste).bottom;
    return places.entries
        .where((MapEntry<String, Rect> e) => e.value.top < bas)
        .reduce(
          (MapEntry<String, Rect> a, MapEntry<String, Rect> b) =>
              a.value.top > b.value.top ? a : b,
        );
  }
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final Size taille in const <Size>[
    Size(706, 900),
    Size(616, 460),
    Size(1000, 420),
  ]) {
    for (final double place in <double>[0, 300, 1700, 3900]) {
      /// Remonte en haut, ou la page se demande, puis lit a [place].
      Future<(_Fil, MapEntry<String, Rect>)> lire(WidgetTester tester) async {
        fixerVue(tester, taille);
        final _Fil fil = _Fil(tester);
        await fil.montrer(101, 150);
        await fil.attendre();
        fil.aller(0);
        await fil.attendre();
        expect(find.byKey(FilDiscussion.clePlusAnciens), findsOneWidget);
        fil.aller(place);
        await fil.attendre();
        return (fil, fil.lu);
      }

      Future<void> verifier(_Fil fil, MapEntry<String, Rect> lu) async {
        await fil.attendre();
        expect(
          fil.places[lu.key]?.top,
          moreOrLessEquals(lu.value.top, epsilon: 0.5),
          reason: '« ${lu.key} » a bouge',
        );
        expect(fil.tester.takeException(), isNull);
      }

      testWidgets('$taille, lu a $place : une page s ajoute', (
        WidgetTester tester,
      ) async {
        final (_Fil fil, MapEntry<String, Rect> lu) = await lire(tester);
        await fil.recevoir(51, 150);
        await verifier(fil, lu);
      });

      testWidgets(
        '$taille, lu a $place : deux pages, une image apres l autre',
        (WidgetTester tester) async {
          final (_Fil fil, MapEntry<String, Rect> lu) = await lire(tester);
          await fil.recevoir(51, 150);
          await fil.recevoir(1, 150);
          await verifier(fil, lu);
        },
      );

      testWidgets('$taille, lu a $place : une page s ajoute quand trois '
          'messages arrivent', (WidgetTester tester) async {
        final (_Fil fil, MapEntry<String, Rect> lu) = await lire(tester);
        await fil.recevoir(51, 153);
        await verifier(fil, lu);
      });
    }
  }
}
