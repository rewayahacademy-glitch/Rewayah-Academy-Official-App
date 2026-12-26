// Lot 5 tablette et ordinateur, retouche 3 de la relecture : dans la vraie page
// Messages, le clavier s'ouvre ou se referme pendant que des messages plus
// anciens arrivent ou qu'un envoi descend la liste. Ce qu'on lit au bas de la
// liste y reste ; un message qu'on vient d'envoyer se voit en entier.

import 'dart:async';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/demo/communications/demo_communications_page.dart';
import '../../support/image_du_navigateur.dart';
import 'support_messages.dart';
import 'support_serveur_fiable.dart';

/// Une tablette debout, puis couchee, et la hauteur de son clavier.
const List<(Size, double)> _tablettes = <(Size, double)>[
  (Size(768, 1024), 330),
  (Size(1024, 690), 400),
];

const String _envoi = 'Envoi fictif';

final Finder _champ = find.byKey(FilDiscussion.champKey);
final Finder _messages = find.byKey(FilDiscussion.cleMessages);

Finder _message(String texte) =>
    find.descendant(of: _messages, matching: find.text(texte));

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(listeDesMessages()).position;

/// Des messages d'une a dix lignes : la fin d'une liste paresseuse n'est alors
/// qu'une estimation.
String _suite(int numero) {
  final int i = numero - 1;
  final int mots = (i * 37 + i ~/ 7 * 11) % 60;
  return ' mot de plus' * (i % 5 == 0 ? mots : mots ~/ 12);
}

Future<void> _images(WidgetTester tester, int nombre) async {
  for (int i = 0; i < nombre; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Ce que fait le clavier, image par image.
enum _Clavier {
  immobile,
  ouvre,
  ouvreParPas,
  ferme,
  fermeParPas;

  bool get seFerme => this == ferme || this == fermeParPas;

  /// Sa hauteur a l'image [i] de son mouvement, pour une hauteur [pleine].
  double? hauteur(int i, double pleine) {
    if (this == immobile || i < 0) return null;
    final double part = this == ouvre || this == ferme
        ? 1
        : ((i + 1) / 8).clamp(0, 1);
    return seFerme ? pleine * (1 - part) : pleine * part;
  }
}

/// La page Messages d'un enseignant, le champ en saisie, le clavier dans la
/// position d'ou part [clavier].
Future<ServeurFiable> _monter(
  WidgetTester tester,
  Size taille,
  double pleine,
  _Clavier clavier,
) async {
  final ServeurFiable serveur = ServeurFiable(
    portDemo(RoleDemoCommunications.enseignant),
  );
  await serveur.preparer(anciens: 300, suite: _suite);
  await monterMessages(
    tester,
    port: serveur,
    taille: taille,
    depart: cheminFilTest(ServeurFiable.filId),
  );
  await tester.tap(_champ);
  await tester.pump();
  if (clavier.seFerme) {
    tester.view.viewInsets = FakeViewPadding(bottom: pleine);
  }
  await tester.enterText(_champ, _envoi);
  await tester.pumpAndSettle();
  return serveur;
}

/// Quarante images : le clavier bouge a partir de l'image [debutClavier], et la
/// page des messages plus anciens arrive a l'image [page].
Future<void> _derouler(
  WidgetTester tester,
  ServeurFiable serveur, {
  required double pleine,
  required _Clavier clavier,
  int debutClavier = 0,
  int? page,
}) async {
  for (int i = page != null && page < 0 ? page : 0; i < 40; i++) {
    final double? hauteur = clavier.hauteur(i - debutClavier, pleine);
    if (hauteur != null) {
      tester.view.viewInsets = FakeViewPadding(bottom: hauteur);
    }
    if (i == page) {
      serveur.pageSuspendue!.complete();
      serveur.pageSuspendue = null;
    }
    await _images(tester, 1);
  }
}

/// La meme chose, rendue par un navigateur, une image toutes les [pas]
/// millisecondes. Rend le nombre d'images ou la liste, au-dela de sa fin, ne
/// montre rien.
Future<int> _deroulerDansUnNavigateur(
  WidgetTester tester, {
  required double pleine,
  required _Clavier clavier,
  required int pas,
  ServeurFiable? serveur,
  int debutClavier = 0,
  int? page,
}) async {
  int vides = 0;
  for (int i = 0; i < 45; i++) {
    final double? hauteur = clavier.hauteur(i - debutClavier, pleine);
    if (hauteur != null) {
      tester.view.viewInsets = FakeViewPadding(bottom: hauteur);
    }
    if (i == page) {
      serveur!.pageSuspendue!.complete();
      serveur.pageSuspendue = null;
    }
    await imageDuNavigateur(tester, Duration(milliseconds: i == 0 ? 16 : pas));
    final ScrollPosition p = _position(tester);
    if (p.pixels - p.maxScrollExtent >= p.viewportDimension) vides++;
  }
  return vides;
}

/// Le dernier message qui commence dans la fenetre, et ou il finit au-dessus
/// (ou au-dessous) de son bas.
(String, double) _lu(WidgetTester tester) {
  final Rect liste = tester.getRect(_messages);
  String lu = '';
  Rect place = Rect.zero;
  for (final Element e
      in find
          .descendant(of: _messages, matching: find.byType(Text))
          .evaluate()) {
    final String texte = (e.widget as Text).data ?? '';
    if (!texte.startsWith('Message fictif')) continue;
    final Rect r = tester.getRect(_message(texte));
    if (r.top < liste.bottom && (lu.isEmpty || r.top > place.top)) {
      (lu, place) = (texte, r);
    }
  }
  return (lu, liste.bottom - place.bottom);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final (Size taille, double pleine) in _tablettes) {
    final String ecran = '${taille.width.toInt()} x ${taille.height.toInt()}';

    group('$ecran : des messages plus anciens arrivent pendant la lecture', () {
      for (final (_Clavier clavier, int page) in <(_Clavier, int)>[
        (_Clavier.immobile, 0),
        for (final _Clavier c in <_Clavier>[_Clavier.ouvre, _Clavier.ferme])
          for (final int page in <int>[-1, 0, 1, 3]) (c, page),
        for (final _Clavier c in <_Clavier>[
          _Clavier.ouvreParPas,
          _Clavier.fermeParPas,
        ])
          for (final int page in <int>[0, 3, 20]) (c, page),
      ]) {
        testWidgets('clavier : ${clavier.name}, page a l\'image $page', (
          WidgetTester tester,
        ) async {
          final ServeurFiable serveur = await _monter(
            tester,
            taille,
            pleine,
            clavier,
          );
          serveur.pageSuspendue = Completer<void>();
          _position(tester).jumpTo(40);
          await _images(tester, 4);
          _position(tester).jumpTo(700);
          await _images(tester, 30);
          final (String lu, double place) = _lu(tester);

          await _derouler(
            tester,
            serveur,
            pleine: pleine,
            clavier: clavier,
            page: page,
          );

          expect(serveur.pagesLues, isPositive);
          expect(_message(lu), findsOneWidget, reason: 'le message lu a file');
          expect(
            tester.getRect(_messages).bottom -
                tester.getRect(_message(lu)).bottom,
            moreOrLessEquals(place, epsilon: 1),
            reason: 'le message lu a bouge',
          );
        });
      }
    });

    testWidgets('$ecran : le clavier se referme, la liste est a sa fin ; elle '
        'reste ou on la mene ensuite', (WidgetTester tester) async {
      await _monter(tester, taille, pleine, _Clavier.ferme);
      expect(_position(tester).extentAfter, 0);
      tester.view.viewInsets = FakeViewPadding.zero;
      await _images(tester, 1);
      // La molette, par exemple : aucun doigt ne fait defiler.
      final double place = _position(tester).maxScrollExtent - 900;
      _position(tester).jumpTo(place);
      await _images(tester, 40);
      expect(_position(tester).pixels, place);
    });

    group('$ecran : le message envoye se voit en entier', () {
      for (final (String depart, _Clavier clavier, int debut, int? page)
          in <(String, _Clavier, int, int?)>[
            for (final _Clavier c in <_Clavier>[_Clavier.ouvre, _Clavier.ferme])
              for (final int debut in <int>[0, 3]) ('la fin', c, debut, null),
            for (final int page in <int>[1, 12])
              ('le haut', _Clavier.immobile, 0, page),
            for (final _Clavier c in <_Clavier>[_Clavier.ouvre, _Clavier.ferme])
              for (final (int debut, int page) in <(int, int)>[
                (0, 1),
                (0, 12),
                (3, 5),
                (8, 16),
              ])
                ('le haut', c, debut, page),
          ]) {
        testWidgets('depuis $depart, clavier : ${clavier.name} a l\'image '
            '$debut, page a l\'image $page', (WidgetTester tester) async {
          final ServeurFiable serveur = await _monter(
            tester,
            taille,
            pleine,
            clavier,
          );
          if (page != null) {
            serveur.pageSuspendue = Completer<void>();
            _position(tester).jumpTo(40);
            await _images(tester, 30);
          }

          await tester.tap(find.byKey(FilDiscussion.envoyerKey));
          await _derouler(
            tester,
            serveur,
            pleine: pleine,
            clavier: clavier,
            debutClavier: debut,
            page: page,
          );
          await _images(tester, 20);

          expect(serveur.pagesLues, page == null ? 0 : isPositive);
          expect(_message(_envoi), findsOneWidget, reason: 'hors de la vue');
          expect(
            tester.getRect(_message(_envoi)).bottom,
            lessThan(tester.getRect(_messages).bottom),
          );
          expect(
            _position(tester).extentAfter,
            0,
            reason: 'la fin de la liste',
          );
        });
      }
    });

    for (final bool molette in <bool>[false, true]) {
      testWidgets('$ecran : un message part, la liste descend, '
          '${molette ? 'la molette' : 'un doigt'} l\'arrete ; elle reste la', (
        WidgetTester tester,
      ) async {
        await _monter(tester, taille, pleine, _Clavier.immobile);
        _position(tester).jumpTo(1500);
        await _images(tester, 30);
        await tester.tap(find.byKey(FilDiscussion.envoyerKey));
        for (int i = 0; i < 4; i++) {
          await imageDuNavigateur(tester, const Duration(milliseconds: 16));
        }
        final Offset milieu = tester.getCenter(_messages);
        TestGesture? doigt;
        if (molette) {
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: milieu,
              scrollDelta: const Offset(0, -100),
            ),
          );
        } else {
          doigt = await tester.startGesture(milieu);
        }
        final double place = _position(tester).pixels;
        expect(place, greaterThan(1500));
        expect(_position(tester).extentAfter, greaterThan(200));
        for (int i = 0; i < 40; i++) {
          await imageDuNavigateur(tester, const Duration(milliseconds: 16));
        }
        expect(_position(tester).pixels, place);
        await doigt?.up();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('$ecran : deux messages partent coup sur coup, le clavier '
        's\'ouvre ; on voit le second', (WidgetTester tester) async {
      await _monter(tester, taille, pleine, _Clavier.ouvre);
      _position(tester).jumpTo(1500);
      await _images(tester, 30);
      await tester.tap(find.byKey(FilDiscussion.envoyerKey));
      await _images(tester, 4);
      const String second = 'Second envoi fictif';
      await tester.enterText(_champ, second);
      await _images(tester, 1);
      await tester.tap(find.byKey(FilDiscussion.envoyerKey));
      await _images(tester, 3);
      expect(_position(tester).extentAfter, greaterThan(200));
      tester.view.viewInsets = FakeViewPadding(bottom: pleine);
      await _images(tester, 60);

      expect(_message(second), findsOneWidget, reason: 'hors de la vue');
      expect(_position(tester).extentAfter, 0);
    });

    group('$ecran : dans un navigateur, le clavier bouge, on lit', () {
      for (final double dessous in <double>[0, 60]) {
        for (final _Clavier clavier in <_Clavier>[
          _Clavier.ouvre,
          _Clavier.ferme,
        ]) {
          testWidgets('a $dessous points de la fin, clavier : '
              '${clavier.name}', (WidgetTester tester) async {
            await _monter(tester, taille, pleine, clavier);
            _position(tester)
                .jumpTo(_position(tester).maxScrollExtent - dessous);
            await tester.pumpAndSettle();
            final (String lu, double place) = _lu(tester);

            final int vides = await _deroulerDansUnNavigateur(
              tester,
              pleine: pleine,
              clavier: clavier,
              pas: 16,
            );

            expect(
              _message(lu),
              findsOneWidget,
              reason: 'le message lu a file',
            );
            expect(
              tester.getRect(_messages).bottom -
                  tester.getRect(_message(lu)).bottom,
              moreOrLessEquals(place, epsilon: 1),
              reason: 'le message lu a bouge',
            );
            expect(vides, lessThanOrEqualTo(1), reason: 'la liste reste vide');
          });
        }
      }
    });

    group('$ecran : dans un navigateur qui peine, le message envoye se voit en '
        'entier', () {
      for (final (int pas, _Clavier clavier, int debut, int? page)
          in <(int, _Clavier, int, int?)>[
            for (final int pas in <int>[50, 100])
              for (final _Clavier c in <_Clavier>[
                _Clavier.immobile,
                _Clavier.ouvre,
                _Clavier.ferme,
              ])
                for (final int? page in <int?>[null, 2]) (pas, c, 0, page),
            // Le clavier s'ouvre a l'image ou la liste arrive.
            (50, _Clavier.ouvre, 1, null),
            (50, _Clavier.ouvre, 3, null),
            (50, _Clavier.ouvre, 3, 4),
          ]) {
        testWidgets('images de $pas ms, clavier : ${clavier.name} a l\'image '
            '$debut, page a l\'image $page', (WidgetTester tester) async {
          final ServeurFiable serveur = await _monter(
            tester,
            taille,
            pleine,
            clavier,
          );
          serveur.pageSuspendue = Completer<void>();
          _position(tester).jumpTo(0);
          await _images(tester, 30);

          await tester.tap(find.byKey(FilDiscussion.envoyerKey));
          final int vides = await _deroulerDansUnNavigateur(
            tester,
            serveur: serveur,
            pleine: pleine,
            clavier: clavier,
            debutClavier: debut,
            page: page,
            pas: pas,
          );

          expect(_message(_envoi), findsOneWidget, reason: 'hors de la vue');
          expect(
            tester.getRect(_message(_envoi)).bottom,
            lessThan(tester.getRect(_messages).bottom),
          );
          expect(_position(tester).extentAfter, 0);
          expect(vides, lessThanOrEqualTo(1), reason: 'la liste reste vide');
          // Une page demandee finit par arriver.
          serveur.pageSuspendue?.complete();
          await tester.pumpAndSettle();
        });
      }
    });
  }
}
