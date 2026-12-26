// On lit plus haut dans une conversation, un message y arrive : la lecture ne
// bouge plus, un avis le dit donc en haut de l'ecran. Un seul, meme si cinq
// messages arrivent ; le toucher descend au premier qu'on n'a pas vu ; il part
// seul quand on arrive au bas de la conversation.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/textes_fil_communication.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/video/garde_fermeture.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/hote_theme.dart';

final DateTime _maintenant = DateTime.utc(2026, 11, 16, 12);

/// Un message fictif d'une a une dizaine de lignes, minute [i] de la matinee.
MessageFil _message(int i, {bool deSoi = false}) => MessageFil(
  id: 'm$i',
  auteur: deSoi ? 'Vous' : 'Parent Exemple',
  texte: 'Message fictif $i${' et sa suite' * (i * 37 % 60 ~/ (i % 4 + 1))}',
  horodatage: 'long-$i',
  instant: _maintenant.subtract(Duration(minutes: 600 - i)),
  deSoi: deSoi,
);

/// Le meme, qui note quand sa rangee est dessinee.
class _MessageNote extends MessageFil {
  _MessageNote(MessageFil m, this.dessinees)
    : super(
        id: m.id,
        auteur: m.auteur,
        texte: m.texte,
        horodatage: m.horodatage,
        instant: m.instant,
        deSoi: m.deSoi,
      );

  final Set<String> dessinees;

  @override
  String get texte {
    dessinees.add(id);
    return super.texte;
  }
}

/// Une conversation sous la couche des avis, dont l'essai tient les messages.
class _Fil {
  _Fil(
    this.tester, {
    required this.pleinEcran,
    this.echelle = 1,
    this.sens = TextDirection.ltr,
    this.sansMouvement = false,
  });

  final WidgetTester tester;
  final bool pleinEcran;
  final double echelle;
  final TextDirection sens;
  final bool sansMouvement;

  List<MessageFil> messages = <MessageFil>[
    for (int i = 61; i <= 160; i++) _message(i, deSoi: i.isEven),
  ];

  /// Les avis dits depuis l'ouverture.
  final List<String> dits = <String>[];

  Finder get liste => find.byKey(FilDiscussion.cleMessages);
  Finder get avis => find.byType(AvisFlottant);

  ScrollPosition get position => tester
      .state<ScrollableState>(
        find.descendant(of: liste, matching: find.byType(Scrollable)).first,
      )
      .position;

  /// Ce qui reste a lire sous l'ecran.
  double get reste => pleinEcran ? position.pixels : position.extentAfter;

  /// [devant] : faux, une autre page couvre la conversation.
  Future<void> montrer({bool conversation = true, bool devant = true}) =>
      tester.pumpWidget(
        hoteTheme(
          Directionality(
            textDirection: sens,
            child: MediaQuery(
              data: MediaQueryData.fromView(tester.view).copyWith(
                textScaler: TextScaler.linear(echelle),
                disableAnimations: sansMouvement,
              ),
              child: CoucheAvis(
                avis: const <Widget>[BandeauAvisEphemere()],
                child: !conversation
                    ? const SizedBox.shrink()
                    : TickerMode(
                        enabled: devant,
                        child: FilDiscussion(
                          pleinEcran: pleinEcran,
                          messages: List<MessageFil>.of(messages),
                          textes: textesFilCommunication(),
                          onEnvoyerMessage: (String _, String _) async {},
                          horloge: () => _maintenant,
                        ),
                      ),
              ),
            ),
          ),
          defilant: false,
        ),
      );

  Future<void> attendre([int images = 40]) async {
    for (int i = 0; i < images; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Lit [place] points au-dessus de la fin, a un vingtieme pres : la longueur
  /// de ce qui n'est pas encore mesure est une estimation.
  Future<void> lireA(double place) async {
    await attendre();
    for (int i = 0; i < 40 && (reste - place).abs() > place / 20; i++) {
      position.jumpTo(pleinEcran ? place : position.maxScrollExtent - place);
      await attendre(3);
    }
    await attendre();
    expect(reste, moreOrLessEquals(place, epsilon: place / 20));
  }

  /// Descend au doigt, jusqu'a ce que [assez] soit vrai.
  Future<void> descendre(bool Function() assez) async {
    for (int i = 0; i < 200 && !assez(); i++) {
      await tester.drag(liste, const Offset(0, -120));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(assez(), isTrue);
  }

  Future<void> recevoir(Iterable<MessageFil> recus) async {
    messages.addAll(recus);
    await montrer();
    await attendre(12);
  }

  Finder _texte(int i) => find.byWidgetPredicate(
    (Widget w) =>
        w is Text && RegExp('^Message fictif $i( |\$)').hasMatch(w.data ?? ''),
    skipOffstage: false,
  );

  /// Le message [i] se lit en entier.
  bool seLit(int i) {
    final Finder texte = _texte(i);
    if (texte.evaluate().length != 1) return false;
    final Rect vue = tester.getRect(liste);
    final Rect r = tester.getRect(texte);
    return r.top >= vue.top && r.bottom <= vue.bottom;
  }

  double haut(int i) =>
      tester.getRect(_texte(i)).top - tester.getRect(liste).top;

  Future<void> toucher() async {
    await tester.tap(avis);
    await attendre();
    expect(tester.takeException(), isNull);
  }
}

Future<_Fil> _ouvrir(
  WidgetTester tester,
  Size taille, {
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
  bool sansMouvement = false,
}) async {
  fixerVue(tester, taille);
  final _Fil fil = _Fil(
    tester,
    pleinEcran: taille.width < 600,
    echelle: echelle,
    sens: sens,
    sansMouvement: sansMouvement,
  );
  await fil.montrer();
  ProviderScope.containerOf(tester.element(find.byType(CoucheAvis)))
      .listen<String?>(avisEphemereProvider, (String? _, String? dit) {
        if (dit != null) fil.dits.add(dit);
      });
  await fil.attendre();
  expect(fil.reste, moreOrLessEquals(0, epsilon: 0.01));
  return fil;
}

const Size _debout = Size(390, 844);
const Size _tablette = Size(768, 1024);

void main() {
  setUpAll(chargerPolicesDuDepot);

  final String nouveau = t.com.messages.direct.nouveau;

  for (final Size taille in const <Size>[
    _debout,
    Size(320, 568),
    Size(740, 360),
    _tablette,
    Size(1280, 800),
  ]) {
    testWidgets('$taille : cinq messages arrivent, un seul avis', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      for (int i = 161; i <= 165; i++) {
        await fil.recevoir(<MessageFil>[_message(i)]);
        expect(fil.avis, findsOneWidget);
      }
      // Bref, comme les autres : il ne reste pas pose sur la conversation.
      await fil.attendre(250);
      expect(fil.avis, findsNothing);
      await fil.recevoir(<MessageFil>[_message(166)]);
      expect(fil.avis, findsNothing);
      expect(fil.dits, <String>[nouveau]);
    });

    testWidgets('$taille : a la fin de la conversation, rien a dire', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.recevoir(<MessageFil>[_message(161)]);
      await fil.attendre();
      expect(fil.dits, isEmpty);
      expect(fil.seLit(161), isTrue);
    });

    for (final double place in <double>[90, 300, 1700, 4000]) {
      testWidgets('$taille, lu a $place : le toucher descend a la fin quand ce '
          'qui est arrive y tient', (WidgetTester tester) async {
        final _Fil fil = await _ouvrir(tester, taille);
        await fil.lireA(place);
        await fil.recevoir(<MessageFil>[_message(161), _message(164)]);
        await fil.toucher();
        expect(fil.avis, findsNothing);
        expect(fil.reste, moreOrLessEquals(0, epsilon: 0.01));
        expect(fil.seLit(161), isTrue);
        expect(fil.seLit(164), isTrue);
      });

      testWidgets('$taille, lu a $place : au premier message non vu quand la '
          'suite depasse l ecran', (WidgetTester tester) async {
        final _Fil fil = await _ouvrir(tester, taille);
        await fil.lireA(place);
        await fil.recevoir(<MessageFil>[
          for (int i = 161; i <= 190; i++) _message(i),
        ]);
        await fil.toucher();
        expect(fil.avis, findsNothing);
        expect(fil.haut(161), inInclusiveRange(0, 48));
        expect(fil.seLit(161), isTrue);
        expect(fil.reste, greaterThan(0));
        final double arrive = fil.haut(161);
        await fil.attendre();
        expect(fil.haut(161), arrive);
      });
    }

    testWidgets('$taille : arrive au bas, l avis part ; plus haut, le suivant '
        'se dit de nouveau', (WidgetTester tester) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      await fil.recevoir(<MessageFil>[_message(161)]);
      expect(fil.avis, findsOneWidget);
      // Au doigt, jusqu'au bout.
      await fil.descendre(() => fil.reste < 0.01);
      await fil.attendre(25);
      expect(fil.avis, findsNothing);
      await fil.lireA(300);
      await fil.recevoir(<MessageFil>[_message(162)]);
      expect(fil.avis, findsOneWidget);
      expect(fil.dits, <String>[nouveau, nouveau]);
    });
  }

  for (final Size taille in const <Size>[_debout, _tablette]) {
    for (final double echelle in <double>[1.5, 2]) {
      testWidgets('$taille, texte x$echelle : au premier message non vu', (
        WidgetTester tester,
      ) async {
        final _Fil fil = await _ouvrir(tester, taille, echelle: echelle);
        await fil.lireA(600);
        await fil.recevoir(<MessageFil>[
          for (int i = 161; i <= 180; i++) _message(i),
        ]);
        await fil.toucher();
        expect(fil.haut(161), inInclusiveRange(0, 80));
      });
    }

    testWidgets('$taille, de droite a gauche : au premier message non vu', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille, sens: TextDirection.rtl);
      await fil.lireA(600);
      await fil.recevoir(<MessageFil>[
        for (int i = 161; i <= 190; i++) _message(i),
      ]);
      await fil.toucher();
      expect(fil.haut(161), inInclusiveRange(0, 48));
    });

    testWidgets('$taille, sans animation : au premier message non vu', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille, sansMouvement: true);
      await fil.lireA(600);
      await fil.recevoir(<MessageFil>[
        for (int i = 161; i <= 190; i++) _message(i),
      ]);
      await fil.toucher();
      expect(fil.haut(161), inInclusiveRange(0, 48));
    });

    testWidgets('$taille : un message de soi, ecrit d un autre appareil, ne se '
        'dit pas', (WidgetTester tester) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      await fil.recevoir(<MessageFil>[_message(161, deSoi: true)]);
      expect(fil.dits, isEmpty);
      // Celui de l'autre se dit ensuite, et c'est a lui que l'avis mene.
      await fil.recevoir(<MessageFil>[
        for (int i = 162; i <= 190; i++) _message(i),
        _message(191, deSoi: true),
      ]);
      expect(fil.dits, <String>[nouveau]);
      await fil.toucher();
      expect(fil.haut(162), inInclusiveRange(0, 48));
    });

    testWidgets('$taille : un message retire ne se dit pas', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      fil.messages.removeLast();
      await fil.recevoir(const <MessageFil>[]);
      expect(fil.dits, isEmpty);
    });

    testWidgets('$taille : la page precedente ne se dit pas', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      fil.messages.insertAll(0, <MessageFil>[
        for (int i = 11; i <= 60; i++) _message(i),
      ]);
      await fil.recevoir(const <MessageFil>[]);
      expect(fil.dits, isEmpty);
    });

    testWidgets('$taille : la conversation quittee, l avis part avec elle', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      await fil.recevoir(<MessageFil>[_message(161)]);
      expect(fil.avis, findsOneWidget);
      await fil.montrer(conversation: false);
      await fil.attendre();
      expect(fil.avis, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$taille : un avis venu d ailleurs entre-temps reste', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      await fil.recevoir(<MessageFil>[_message(161)]);
      ProviderScope.containerOf(tester.element(find.byType(CoucheAvis)))
          .read(avisEphemereProvider.notifier)
          .echec('Phrase d echec fictive');
      await fil.attendre();
      await fil.montrer(conversation: false);
      await fil.attendre();
      expect(find.text('Phrase d echec fictive'), findsOneWidget);
    });

    testWidgets('$taille : rien pendant une seance, l avis suit la sortie', (
      WidgetTester tester,
    ) async {
      final StreamController<bool> appel = StreamController<bool>();
      addTearDown(appel.close);
      addTearDown(GardeFermeture.remettre);
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      GardeFermeture.suivre(appel.stream, initial: true);
      await fil.recevoir(<MessageFil>[_message(161)]);
      expect(fil.dits, isEmpty);
      appel.add(false);
      await fil.recevoir(<MessageFil>[
        for (int i = 162; i <= 190; i++) _message(i),
      ]);
      expect(fil.dits, <String>[nouveau]);
      // Le premier non vu est celui de la seance.
      await fil.toucher();
      expect(fil.haut(161), inInclusiveRange(0, 48));
    });
  }

  testWidgets('$_debout : de tout en haut, le toucher ne dessine pas toute la '
      'conversation', (WidgetTester tester) async {
    final Set<String> dessinees = <String>{};
    final _Fil fil = await _ouvrir(tester, _debout);
    fil.messages = <MessageFil>[
      for (int i = 1; i <= 160; i++)
        _MessageNote(_message(i, deSoi: i.isEven), dessinees),
    ];
    await fil.montrer();
    for (int i = 0; i < 40 && !fil.seLit(1); i++) {
      fil.position.jumpTo(fil.position.maxScrollExtent);
      await fil.attendre(3);
    }
    await fil.recevoir(<MessageFil>[_message(161)]);
    dessinees.clear();
    await fil.toucher();
    expect(fil.seLit(161), isTrue);
    expect(fil.reste, moreOrLessEquals(0, epsilon: 0.01));
    // Un ecran depuis la lecture, un ecran avant la fin.
    expect(dessinees.length, inInclusiveRange(1, 40));
  });

  for (final Size taille in const <Size>[_debout, _tablette]) {
    testWidgets('$taille : deja plus bas que le premier non vu, le toucher ne '
        'remonte pas', (WidgetTester tester) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      await fil.recevoir(<MessageFil>[
        for (int i = 161; i <= 190; i++) _message(i),
      ]);
      // Au doigt, au milieu de la suite : l'avis est encore la.
      await fil.descendre(() => fil.seLit(180));
      expect(fil.seLit(161), isFalse);
      expect(fil.seLit(190), isFalse);
      expect(fil.avis, findsOneWidget);
      await fil.toucher();
      expect(fil.reste, moreOrLessEquals(0, epsilon: 0.01));
    });

    testWidgets('$taille : sous une autre page, l avis attend le retour', (
      WidgetTester tester,
    ) async {
      final _Fil fil = await _ouvrir(tester, taille);
      await fil.lireA(300);
      await fil.montrer(devant: false);
      fil.messages.add(_message(161));
      await fil.montrer(devant: false);
      await fil.attendre();
      expect(fil.dits, isEmpty);
      await fil.montrer();
      await fil.attendre(12);
      expect(fil.dits, <String>[nouveau]);
      await fil.toucher();
      expect(fil.seLit(161), isTrue);
    });
  }

  testWidgets('au clavier et au lecteur d ecran, l avis est un bouton lu tout '
      'de suite', (WidgetTester tester) async {
    final SemanticsHandle semantique = tester.ensureSemantics();
    final _Fil fil = await _ouvrir(tester, _tablette);
    await fil.lireA(300);
    await fil.recevoir(<MessageFil>[_message(161)]);
    expect(
      tester.getSemantics(find.text(nouveau)),
      isSemantics(
        label: nouveau,
        isButton: true,
        isLiveRegion: true,
        hasTapAction: true,
        hasDismissAction: true,
        isFocusable: true,
      ),
    );
    tester.semantics.performAction(
      find.semantics.byLabel(nouveau),
      SemanticsAction.tap,
    );
    await fil.attendre();
    expect(fil.reste, moreOrLessEquals(0, epsilon: 0.01));
    semantique.dispose();
  });
}
