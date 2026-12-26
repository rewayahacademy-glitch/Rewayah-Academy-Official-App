// Telephone debout, on lit plus haut dans la conversation, un message arrive :
// ce qu'on lit ne bouge pas, des la premiere image. La liste est inversee,
// ancree a son bas : ce qui s'ajoute dessous poussait la lecture de toute la
// hauteur du message recu (96 a 288 points mesures dans un navigateur).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/image_message.dart';
import 'package:rewayah_academy/core/communications/textes_fil_communication.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/hote_theme.dart';

final DateTime _maintenant = DateTime.utc(2026, 11, 16, 12);

/// Un message fictif d'une a une dizaine de lignes, minute [i] de la matinee.
MessageFil _message(
  int i, {
  bool? deSoi,
  int? longueur,
  DateTime? instant,
  String debut = 'Message fictif',
  ImageMessage? image,
  int coeurs = 0,
  String? idLocal,
}) {
  final bool soi = deSoi ?? i.isEven;
  return MessageFil(
    id: 'm$i',
    auteur: soi ? 'Vous' : 'Parent Exemple',
    texte:
        '$debut $i${' et sa suite' * (longueur ?? i * 37 % 60 ~/ (i % 4 + 1))}',
    horodatage: 'long-$i',
    instant: instant ?? _maintenant.subtract(Duration(minutes: 400 - i)),
    deSoi: soi,
    image: image,
    coeurs: coeurs,
    idLocal: idLocal,
  );
}

/// La conversation du telephone, dont l'essai tient les messages.
class _Telephone {
  _Telephone(
    this.tester, {
    this.echelle = 1,
    this.sens = TextDirection.ltr,
    this.debut = 'Message fictif',
  });

  final WidgetTester tester;
  final double echelle;
  final TextDirection sens;
  final String debut;

  List<MessageFil> messages = <MessageFil>[];
  bool plusAnciens = false;
  Future<void> Function(String cle)? envoi;

  Finder get liste => find.byKey(FilDiscussion.cleMessages);

  ScrollPosition get position => tester
      .state<ScrollableState>(
        find.descendant(of: liste, matching: find.byType(Scrollable)).first,
      )
      .position;

  /// Rend UNE image avec les messages du moment.
  Future<void> montrer() => tester.pumpWidget(
    hoteTheme(
      Directionality(
        textDirection: sens,
        child: FilDiscussion(
          pleinEcran: true,
          messages: List<MessageFil>.of(messages),
          plusAnciens: plusAnciens,
          onPlusAnciens: () async {},
          textes: textesFilCommunication(),
          onEnvoyerMessage: (String cle, String _) async => envoi?.call(cle),
          delaisReessai: const <Duration>[],
          horloge: () => _maintenant,
        ),
      ),
      echelleTexte: echelle,
      defilant: false,
    ),
  );

  Future<void> attendre() async {
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Lit [place] points au-dessus de la fin, chaque bulle a sa place (elles
  /// entrent en glissant). La liste ne mesure les messages arrives plus bas que
  /// lorsqu'elle y passe : sa distance de la fin est juste une fois la-bas.
  Future<void> lireA(double place) async {
    await attendre();
    for (int i = 0; i < 400; i++) {
      position.jumpTo(place);
      await tester.pump();
      if (position.pixels == place) break;
    }
    await attendre();
    expect(position.pixels, place, reason: 'le fil est trop court');
  }

  /// Le haut de chaque texte visible, compte depuis le bas de la liste.
  Map<String, double> get vus {
    final Rect vue = tester.getRect(liste);
    return <String, double>{
      for (final Element e
          in find.descendant(of: liste, matching: find.byType(Text)).evaluate())
        if ((e.widget as Text).data case final String s
            when s.startsWith(debut))
          if (tester.getRect(find.byWidget(e.widget)) case final Rect r
              when r.overlaps(vue))
            s: r.top - vue.bottom,
    };
  }

  /// La derniere rangee de la conversation, meme sous l'ecran.
  Finder get ligneDuBas => find.byWidgetPredicate(
    (Widget w) => w is IndexedSemantics && w.index == 0,
    skipOffstage: false,
  );

  /// Les numeros des messages visibles.
  Set<int> get rangsVus => <int>{
    for (final String s in vus.keys)
      int.parse(RegExp(r'\d+').firstMatch(s)!.group(0)!),
  };

  /// Le numero du message visible le plus bas.
  double get plusBasVisible => rangsVus.reduce(math.max).toDouble();

  /// Aucun des textes [avant] n'a bouge.
  void rienNaBouge(Map<String, double> avant, String quand) {
    expect(avant, isNotEmpty);
    final Map<String, double> ici = vus;
    for (final MapEntry<String, double> e in avant.entries) {
      expect(
        ici[e.key],
        moreOrLessEquals(e.value, epsilon: 0.01),
        reason: '$quand : « ${e.key} » a bouge',
      );
    }
    expect(tester.takeException(), isNull);
  }

  /// [geste] change la conversation : la premiere image est deja juste, et rien
  /// ne bouge ensuite.
  Future<void> tenir(void Function() geste) async {
    final Map<String, double> avant = vus;
    geste();
    await montrer();
    rienNaBouge(avant, 'premiere image');
    await attendre();
    rienNaBouge(avant, 'ensuite');
  }
}

Future<_Telephone> _ouvrir(
  WidgetTester tester, {
  Size taille = const Size(390, 844),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
  String debut = 'Message fictif',
  int messages = 60,
}) async {
  fixerVue(tester, taille);
  final _Telephone fil = _Telephone(
    tester,
    echelle: echelle,
    sens: sens,
    debut: debut,
  );
  fil.messages = <MessageFil>[
    for (int i = 101; i <= 100 + messages; i++) _message(i, debut: debut),
  ];
  await fil.montrer();
  await fil.attendre();
  expect(fil.position.pixels, 0);
  return fil;
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  // Le clavier ouvert ne laisse que 508 points ; le telephone couche a part.
  for (final Size taille in const <Size>[
    Size(390, 844),
    Size(390, 508),
    Size(320, 568),
    Size(740, 360),
  ]) {
    for (final double place in <double>[65, 300, 1700]) {
      final String ou = '$taille, lu a $place';

      testWidgets('$ou : un autre ecrit', (WidgetTester tester) async {
        final _Telephone fil = await _ouvrir(tester, taille: taille);
        await fil.lireA(place);
        await fil.tenir(() => fil.messages.add(_message(161, longueur: 20)));
      });

      testWidgets('$ou : le meme ecrit aussitot, l heure quitte son message '
          'd avant', (WidgetTester tester) async {
        final _Telephone fil = await _ouvrir(tester, taille: taille);
        await fil.lireA(place);
        await fil.tenir(() {
          fil.messages.add(_message(161, deSoi: false));
        });
        await fil.tenir(() {
          fil.messages.add(_message(162, deSoi: false));
        });
      });

      testWidgets('$ou : trente messages d un coup', (
        WidgetTester tester,
      ) async {
        final _Telephone fil = await _ouvrir(tester, taille: taille);
        await fil.lireA(place);
        await fil.tenir(() {
          for (int i = 161; i <= 190; i++) {
            fil.messages.add(_message(i));
          }
        });
      });

      testWidgets('$ou : un nouveau jour commence', (
        WidgetTester tester,
      ) async {
        final _Telephone fil = await _ouvrir(tester, taille: taille);
        await fil.lireA(place);
        await fil.tenir(
          () => fil.messages.add(
            _message(161, instant: _maintenant.add(const Duration(hours: 20))),
          ),
        );
      });

      testWidgets('$ou : une photo arrive', (WidgetTester tester) async {
        final _Telephone fil = await _ouvrir(tester, taille: taille);
        await fil.lireA(place);
        await fil.tenir(
          () => fil.messages.add(
            _message(
              161,
              image: const ImageMessage(id: 'i', largeur: 3, hauteur: 4),
            ),
          ),
        );
      });
    }
  }

  for (final double echelle in <double>[1.3, 1.5, 2]) {
    testWidgets('texte x$echelle : trois messages arrivent', (
      WidgetTester tester,
    ) async {
      final _Telephone fil = await _ouvrir(tester, echelle: echelle);
      await fil.lireA(600);
      await fil.tenir(() {
        for (int i = 161; i <= 163; i++) {
          fil.messages.add(_message(i));
        }
      });
    });
  }

  testWidgets('en arabe', (WidgetTester tester) async {
    final _Telephone fil = await _ouvrir(
      tester,
      sens: TextDirection.rtl,
      debut: 'رسالة تجريبية',
    );
    await fil.lireA(600);
    await fil.tenir(
      () => fil.messages.add(_message(161, debut: 'رسالة تجريبية')),
    );
  });

  testWidgets('sous le doigt : le texte reste sous lui, puis le suit', (
    WidgetTester tester,
  ) async {
    final _Telephone fil = await _ouvrir(tester);
    await fil.lireA(400);
    final TestGesture doigt = await tester.startGesture(const Offset(195, 300));
    for (int i = 0; i < 4; i++) {
      await doigt.moveBy(const Offset(0, 15));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final Map<String, double> avant = fil.vus;
    fil.messages.add(_message(161, longueur: 30));
    await fil.montrer();
    fil.rienNaBouge(avant, 'premiere image');
    await doigt.moveBy(const Offset(0, 25));
    await tester.pump(const Duration(milliseconds: 16));
    final Map<String, double> apres = fil.vus;
    final String temoin = avant.keys.firstWhere(apres.containsKey);
    expect(apres[temoin]! - avant[temoin]!, moreOrLessEquals(25));
    await doigt.up();
    await fil.attendre();
    expect(tester.takeException(), isNull);
  });

  testWidgets('sur son elan, la liste continue sans a-coup', (
    WidgetTester tester,
  ) async {
    /// Le chemin parcouru a chaque image, avec ou sans message recu a la
    /// sixieme.
    Future<List<double>> elan({required bool recoit}) async {
      final _Telephone fil = await _ouvrir(tester);
      await fil.lireA(400);
      await tester.flingFrom(
        const Offset(195, 300),
        const Offset(0, 120),
        1500,
      );
      final List<double> pas = <double>[];
      for (int i = 0; i < 20; i++) {
        final Map<String, double> avant = fil.vus;
        if (recoit && i == 6) {
          fil.messages.add(_message(161, longueur: 30));
          await fil.montrer();
        }
        await tester.pump(const Duration(milliseconds: 16));
        final Map<String, double> apres = fil.vus;
        final Iterable<String> communs = avant.keys.where(apres.containsKey);
        pas.add(
          communs.isEmpty
              ? double.nan
              : apres[communs.first]! - avant[communs.first]!,
        );
      }
      await fil.attendre();
      await tester.pumpWidget(const SizedBox.shrink());
      return pas;
    }

    final List<double> temoin = await elan(recoit: false);
    final List<double> recu = await elan(recoit: true);
    expect(temoin.reduce(math.max), greaterThan(5), reason: 'elan trop faible');
    for (int i = 0; i < temoin.length; i++) {
      expect(
        recu[i],
        moreOrLessEquals(temoin[i], epsilon: 3),
        reason: 'image $i : $recu, sans message : $temoin',
      );
    }
  });

  testWidgets('le clavier s ouvre quand le message arrive', (
    WidgetTester tester,
  ) async {
    final _Telephone fil = await _ouvrir(tester);
    await fil.lireA(400);
    final Map<String, double> avant = fil.vus;
    tester.view.physicalSize = const Size(390, 508);
    fil.messages.add(_message(161, longueur: 20));
    await fil.montrer();
    final Map<String, double> apres = fil.vus;
    // Les textes restes a l'ecran sont a la meme distance du champ.
    expect(apres, isNotEmpty);
    for (final MapEntry<String, double> e in apres.entries) {
      expect(e.value, moreOrLessEquals(avant[e.key]!, epsilon: 0.01));
    }
  });

  testWidgets('une page d anciens et un message recu dans la meme image', (
    WidgetTester tester,
  ) async {
    final _Telephone fil = await _ouvrir(tester);
    await fil.lireA(900);
    await fil.tenir(() {
      fil.messages = <MessageFil>[for (int i = 51; i <= 163; i++) _message(i)];
    });
  });

  testWidgets('sous la lecture, un message disparait ou recoit un coeur', (
    WidgetTester tester,
  ) async {
    final _Telephone fil = await _ouvrir(tester);
    await fil.lireA(900);
    await fil.tenir(() => fil.messages.removeLast());
    await fil.tenir(() => fil.messages.last = _message(159, coeurs: 2));
  });

  testWidgets('sous la lecture, son propre message echoue, puis revient du '
      'serveur', (WidgetTester tester) async {
    final _Telephone fil = await _ouvrir(tester);
    String? cle;
    fil.envoi = (String c) =>
        Future<void>.delayed(const Duration(seconds: 2), () {
          cle = c;
          throw StateError('coupe');
        });
    await fil.montrer();
    await tester.enterText(find.byKey(FilDiscussion.champKey), 'Le mien');
    await tester.pump();
    await tester.tap(find.byKey(FilDiscussion.envoyerKey));
    await fil.attendre();
    expect(find.text('Le mien'), findsOneWidget);
    await fil.lireA(150);
    final double hauteur = tester.getSize(fil.ligneDuBas).height;
    final Map<String, double> avant = fil.vus;
    await tester.pump(const Duration(seconds: 2));
    fil.rienNaBouge(avant, 'en echec');
    expect(tester.getSize(fil.ligneDuBas).height, greaterThan(hauteur));
    await fil.tenir(
      () => fil.messages.add(
        _message(161, deSoi: true, longueur: 0, idLocal: cle),
      ),
    );
    expect(find.text('Le mien', skipOffstage: false), findsNothing);
    expect(tester.getSize(fil.ligneDuBas).height, lessThan(hauteur + 1));
  });

  for (final int recus in <int>[1, 5, 30, 200]) {
    testWidgets('$recus messages recus plus bas, puis le sien part : la liste '
        'arrive a la fin', (WidgetTester tester) async {
      final _Telephone fil = await _ouvrir(tester);
      await fil.lireA(500);
      await fil.tenir(() {
        for (int i = 161; i < 161 + recus; i++) {
          fil.messages.add(_message(i));
        }
      });
      await tester.enterText(find.byKey(FilDiscussion.champKey), 'Le mien');
      await tester.pump();
      await tester.tap(find.byKey(FilDiscussion.envoyerKey));
      // La lecture ne remonte jamais en route.
      double reste = double.infinity;
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final double ici = fil.plusBasVisible;
        expect(ici, greaterThanOrEqualTo(reste == double.infinity ? 0 : reste));
        reste = ici;
      }
      expect(fil.position.pixels, 0);
      expect(
        tester.getRect(find.text('Le mien')).bottom,
        lessThan(tester.getRect(fil.liste).bottom),
      );
    });

    testWidgets(
      '$recus messages recus plus bas, puis le doigt redescend : tous '
      'passent a l ecran, dans l ordre',
      (WidgetTester tester) async {
        final _Telephone fil = await _ouvrir(tester);
        await fil.lireA(500);
        await fil.tenir(() {
          for (int i = 161; i < 161 + recus; i++) {
            fil.messages.add(_message(i));
          }
        });
        final Set<int> vus = <int>{};
        for (int geste = 0; geste < 400 && fil.position.pixels > 0; geste++) {
          final TestGesture doigt = await tester.startGesture(
            const Offset(195, 400),
          );
          await doigt.moveBy(const Offset(0, -20));
          await tester.pump(const Duration(milliseconds: 16));
          for (int i = 0; i < 4; i++) {
            final Map<String, double> avant = fil.vus;
            await doigt.moveBy(const Offset(0, -40));
            await tester.pump(const Duration(milliseconds: 16));
            final Map<String, double> apres = fil.vus;
            final String temoin = avant.keys.firstWhere(apres.containsKey);
            final double pas = apres[temoin]! - avant[temoin]!;
            // La fin arrete la liste avant le doigt.
            expect(
              pas,
              fil.position.pixels > 0
                  ? moreOrLessEquals(-40)
                  : inInclusiveRange(-40, 0),
              reason: 'geste $geste, image $i',
            );
            vus.addAll(fil.rangsVus);
          }
          await tester.pump(const Duration(milliseconds: 200));
          await doigt.up();
          await fil.attendre();
          vus.addAll(fil.rangsVus);
        }
        expect(fil.position.pixels, 0);
        expect(
          vus,
          containsAll(<int>[for (int i = 161; i < 161 + recus; i++) i]),
        );
      },
    );
  }

  testWidgets('a 64 points de la fin, on descend jusqu au message recu', (
    WidgetTester tester,
  ) async {
    final _Telephone fil = await _ouvrir(tester);
    await fil.lireA(64);
    fil.messages.add(_message(161));
    await fil.montrer();
    await fil.attendre();
    expect(fil.position.pixels, 0);
    expect(
      fil.vus.keys.any((String s) => s.startsWith('Message fictif 161')),
      isTrue,
    );
  });

  testWidgets('trop de messages disparaissent dessous : la fin, sans vide', (
    WidgetTester tester,
  ) async {
    final _Telephone fil = await _ouvrir(tester);
    await fil.lireA(300);
    fil.messages.removeRange(fil.messages.length - 6, fil.messages.length);
    await fil.montrer();
    await fil.attendre();
    expect(fil.position.pixels, greaterThanOrEqualTo(0));
    expect(fil.vus, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  // Des suites tirees au hasard (graines fixes) : apres chaque changement, le
  // message lu le plus bas n'a pas bouge.
  for (int graine = 1; graine <= 12; graine++) {
    testWidgets('au hasard, graine $graine', (WidgetTester tester) async {
      final math.Random hasard = math.Random(graine);
      final _Telephone fil = await _ouvrir(tester);
      int premier = 101;
      int dernier = 160;
      final Map<int, MessageFil Function(int coeurs)> connus =
          <int, MessageFil Function(int coeurs)>{};
      final Map<int, int> coeurs = <int, int>{};
      void ecrire(int i, {bool? deSoi, int? longueur, DateTime? instant}) =>
          connus[i] = (int coeurs) => _message(
            i,
            deSoi: deSoi,
            longueur: longueur,
            instant: instant,
            coeurs: coeurs,
          );
      void ranger() => fil.messages = <MessageFil>[
        for (int i = premier; i <= dernier; i++)
          ?connus[i]?.call(coeurs[i] ?? 0),
      ];
      for (int i = premier; i <= dernier; i++) {
        ecrire(i);
      }
      await fil.lireA(500);
      for (int tour = 0; tour < 60; tour++) {
        final int geste = hasard.nextInt(6);
        if (geste == 0) {
          final double max = math.min(fil.position.maxScrollExtent, 4000);
          await fil.lireA(65 + hasard.nextInt((max - 65).floor()).toDouble());
          continue;
        }
        final Map<String, double> avant = fil.vus;
        switch (geste) {
          case 1:
            for (int n = hasard.nextInt(5); n >= 0; n--) {
              ecrire(
                ++dernier,
                deSoi: hasard.nextBool(),
                longueur: hasard.nextInt(60),
              );
            }
          case 2:
            for (int n = 0; n < 10; n++) {
              ecrire(--premier);
            }
          case 3:
            coeurs[dernier] = hasard.nextInt(3);
          case 4:
            connus.remove(dernier - hasard.nextInt(2));
          default:
            ecrire(
              ++dernier,
              deSoi: false,
              instant: _maintenant.add(Duration(days: tour)),
            );
        }
        ranger();
        final bool enBas = fil.position.pixels <= FilDiscussion.presDeLaFin;
        await fil.montrer();
        final Map<String, double> apres = fil.vus;
        final List<MapEntry<String, double>> restes =
            avant.entries
                .where(
                  (MapEntry<String, double> e) =>
                      fil.messages.any((MessageFil m) => m.texte == e.key),
                )
                .toList()
              ..sort(
                (MapEntry<String, double> a, MapEntry<String, double> b) =>
                    b.value.compareTo(a.value),
              );
        // Pres de la fin, la liste y reste ; tout l'ecran retire, rien a tenir.
        if (enBas || restes.isEmpty || fil.position.pixels == 0) {
          await fil.lireA(500);
          continue;
        }
        expect(
          apres[restes.first.key],
          moreOrLessEquals(restes.first.value, epsilon: 0.01),
          reason: 'tour $tour, geste $geste : « ${restes.first.key} »',
        );
        expect(tester.takeException(), isNull);
      }
    });
  }
}
