// Un message est « lu » quand il a ete a l'ecran, pas quand la conversation etait
// ouverte. Le plus grave d'abord : au serveur, c'est `com_marquer_lu`, et elle
// seule, qui ferme l'alerte « message recu » de la cloche (base : declencheur
// `com_lectures_z_clore_candidat`, scenario
// `supabase/tests/scenarios_messagerie_push.sql`, 4-5). Un message arrive plus bas
// que ce qu'on lit la fermait : plus rien ne le rappelait.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/capacites_communication.dart';
import 'package:rewayah_academy/core/communications/veille_messages.dart';
import 'package:rewayah_academy/core/communications/visibilite_onglet.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/core/widgets/ligne_conversation.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';
import 'package:rewayah_academy/features/comptable/beneficiaires/fil_profil_paiement_page.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/demo/communications/com_messages_demo.dart';
import '../../support/demo/communications/demo_communications_page.dart';
import '../../support/demo/comptable/beneficiaires_demo.dart';
import '../../support/harnais.dart';
import 'support_messages.dart';
import 'support_serveur_fiable.dart';

/// Le serveur et son alerte : un message recu l'ouvre, la lecture la ferme.
class _Serveur extends ServeurFiable {
  _Serveur() : super(portDemo(RoleDemoCommunications.enseignant));

  bool alerte = true;
  int lectures = 0;

  /// Ses messages non lus : le nombre au bout de sa ligne, dans la liste. Et ceux
  /// d'une autre conversation.
  int nonLus = 0;
  int ailleurs = 0;
  static const String autreFil = 'fil-yasmine';

  /// Ce que la liste, et la conversation, mettent a repondre.
  Duration attenteListe = Duration.zero;
  Duration attenteFil = Duration.zero;

  /// La reponse de la prochaine lecture ; `null` : immediate.
  Completer<void>? reponse;

  @override
  void arrive(String texte) {
    super.arrive(texte);
    alerte = true;
    nonLus++;
  }

  @override
  Future<void> marquerLu(String id) async {
    lectures++;
    alerte = false;
    nonLus = 0;
    await reponse?.future;
  }

  @override
  Future<FilMetier?> fil(String id) async {
    final FilMetier? lu = await super.fil(id);
    if (attenteFil > Duration.zero) await Future<void>.delayed(attenteFil);
    return lu;
  }

  @override
  Future<List<ResumeFil>> fils() async {
    final Map<String, int> nombres = <String, int>{
      ServeurFiable.filId: nonLus,
      autreFil: ailleurs,
    };
    final List<ResumeFil> liste = <ResumeFil>[
      for (final ResumeFil r in await super.fils())
        if (nombres[r.id] case final int nombre)
          ResumeFil(
            id: r.id,
            objet: r.objet,
            interlocuteurs: r.interlocuteurs,
            apercu: r.apercu,
            dernierMessageLe: r.dernierMessageLe,
            attention: IndicateurAttention(nonLus: nombre),
          )
        else
          r,
    ];
    if (attenteListe > Duration.zero) await Future<void>.delayed(attenteListe);
    return liste;
  }
}

/// L'application, vue ou cachee par le test.
class _Vue implements PortVisibilite {
  final StreamController<bool> _flux = StreamController<bool>.broadcast(
    sync: true,
  );

  @override
  bool visible = true;

  void rendre({required bool visible}) {
    this.visible = visible;
    _flux.add(visible);
  }

  @override
  Stream<bool> changements() => _flux.stream;
}

/// Ou la conversation est ouverte, et sous quelle forme.
class _Lieu {
  const _Lieu(
    this.taille, {
    this.surPlace = false,
    this.echelle = 1,
    this.ecriture = true,
  });

  final Size taille;

  /// Dans une autre page (« Echanger avec... »), au lieu de Messages.
  final bool surPlace;
  final double echelle;
  final bool ecriture;

  @override
  String toString() =>
      '${surPlace ? 'ouverte sur place' : 'Messages'}, '
      '${taille.width.toInt()} x ${taille.height.toInt()}'
      '${echelle == 1 ? '' : ', texte x $echelle'}'
      '${ecriture ? '' : ', lecture seule'}';
}

const _Lieu _telephone = _Lieu(Size(390, 844));
const _Lieu _surPlace = _Lieu(Size(390, 844), surPlace: true);
const _Lieu _ordinateur = _Lieu(Size(1440, 900));

const List<_Lieu> _lieux = <_Lieu>[
  _telephone,
  _surPlace,
  _Lieu(Size(740, 360)),
  _Lieu(Size(768, 1024)),
  _ordinateur,
  // Le champ defile avec les messages, sous eux.
  _Lieu(Size(1024, 768), echelle: 2),
  _Lieu(Size(768, 1024), ecriture: false),
];

Future<void> _images(WidgetTester tester, [int nombre = 60]) async {
  for (int i = 0; i < nombre; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Le signal du serveur : la page va relire la liste et la conversation.
void _signaler(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(FilDiscussion)))
        .read(etatVeilleMessagesProvider.notifier)
        .relire();

/// La page relit la conversation, comme au signal du serveur.
Future<void> _relire(WidgetTester tester) async {
  _signaler(tester);
  await _images(tester);
}

Future<void> _arrive(WidgetTester tester, _Serveur serveur, String texte) {
  serveur.arrive(texte);
  return _relire(tester);
}

Future<void> _monter(
  WidgetTester tester,
  _Serveur serveur,
  _Lieu lieu, {
  int anciens = 60,
  List<Override> surcharges = const <Override>[],
}) async {
  await serveur.preparer(anciens: anciens);
  if (lieu.surPlace) {
    return monterFilPleinEcran(
      tester,
      port: serveur,
      taille: lieu.taille,
      avecAvis: true,
      surcharges: surcharges,
    );
  }
  await monterMessages(
    tester,
    port: serveur,
    taille: lieu.taille,
    depart: cheminFilTest(ServeurFiable.filId),
    echelleTexte: lieu.echelle,
    ecritureOuverte: lieu.ecriture,
    surcharges: surcharges,
  );
}

/// Le doigt fait defiler de [points] : vers le bas, on remonte.
Future<void> _glisser(WidgetTester tester, double points) async {
  await tester.drag(listeDesMessages(), Offset(0, points));
  await _images(tester);
}

/// On descend par petits pas, jusqu'a ce que l'alerte se ferme.
Future<void> _descendre(WidgetTester tester, _Serveur serveur) async {
  for (int i = 0; i < 80 && serveur.alerte; i++) {
    await _glisser(tester, -60);
  }
}

/// Le nombre de messages non lus, au bout de la ligne d'une conversation.
Finder _nombreDe(String fil) => find.descendant(
  of: find.byKey(ValueKey<String>('ligne-$fil')),
  matching: find.byKey(LigneConversation.cleNonLus),
);
final Finder _nombre = _nombreDe(ServeurFiable.filId);
final Finder _nombreAilleurs = _nombreDe(_Serveur.autreFil);

/// Le message [texte] se voit en entier dans la liste.
void _verifierVu(WidgetTester tester, String texte) {
  final Rect liste = tester.getRect(listeDesMessages());
  final Rect message = tester.getRect(find.text(texte));
  expect(message.top, greaterThanOrEqualTo(liste.top));
  expect(message.bottom, lessThanOrEqualTo(liste.bottom));
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final _Lieu lieu in _lieux) {
    group('$lieu :', () {
      testWidgets("on lit plus haut, un message arrive : l'alerte reste "
          "jusqu'a ce qu'on l'ait vu", (WidgetTester tester) async {
        final _Serveur serveur = _Serveur();
        await _monter(tester, serveur, lieu);
        // Ouverte sur ses derniers messages : ils sont lus.
        expect(serveur.alerte, isFalse);
        expect(serveur.lectures, 1);

        await _glisser(tester, 600);
        await _arrive(tester, serveur, 'Premier message fictif.');
        expect(serveur.alerte, isTrue);
        await _arrive(tester, serveur, 'Second message fictif.');
        await tester.pump(const Duration(minutes: 5));
        expect(serveur.alerte, isTrue);
        expect(serveur.lectures, 1);

        await _descendre(tester, serveur);
        expect(serveur.alerte, isFalse);
        _verifierVu(tester, 'Second message fictif.');
        // Une seule fois, pour les deux.
        expect(serveur.lectures, 2);
        expect(tester.takeException(), isNull);
      });

      testWidgets('on est a la fin, un message arrive : il est lu, une fois', (
        WidgetTester tester,
      ) async {
        final _Serveur serveur = _Serveur();
        await _monter(tester, serveur, lieu);
        await _arrive(tester, serveur, 'Message fictif arrive.');
        expect(serveur.alerte, isFalse);
        expect(serveur.lectures, 2);
        // Une relecture sans nouveau message ne redit rien, un aller-retour non
        // plus.
        await _relire(tester);
        await _glisser(tester, 300);
        await _glisser(tester, -600);
        expect(serveur.lectures, 2);
      });

      testWidgets('une conversation vide, puis un message : tout est a '
          "l'ecran, tout est lu", (WidgetTester tester) async {
        final _Serveur serveur = _Serveur();
        await _monter(tester, serveur, lieu, anciens: 0);
        expect(serveur.lectures, 1);
        await _arrive(tester, serveur, 'Message fictif arrive.');
        expect(serveur.alerte, isFalse);
        expect(serveur.lectures, 2);
      });

      testWidgets("l'application est cachee : rien n'est lu avant le retour", (
        WidgetTester tester,
      ) async {
        final _Serveur serveur = _Serveur();
        final _Vue vue = _Vue()..visible = false;
        await _monter(
          tester,
          serveur,
          lieu,
          surcharges: <Override>[portVisibiliteProvider.overrideWithValue(vue)],
        );
        // Ouverte pendant ce temps, par un onglet remis au demarrage.
        expect(serveur.lectures, 0);
        vue.rendre(visible: true);
        await _images(tester);
        expect(serveur.lectures, 1);

        vue.rendre(visible: false);
        await _arrive(tester, serveur, 'Message fictif arrive.');
        expect(serveur.alerte, isTrue);
        vue.rendre(visible: true);
        await _images(tester);
        expect(serveur.alerte, isFalse);
        expect(serveur.lectures, 2);
      });
    });
  }

  for (final _Lieu lieu in const <_Lieu>[
    _Lieu(Size(768, 1024)),
    _Lieu(Size(1024, 768)),
    _ordinateur,
  ]) {
    testWidgets('$lieu : a cote, la ligne de la conversation ne montre un '
        'nombre que si un message attend plus bas', (
      WidgetTester tester,
    ) async {
      final _Serveur serveur = _Serveur();
      await _monter(tester, serveur, lieu);
      expect(_nombre, findsNothing);

      // On est a la fin : aucun nombre ne passe, que la liste reponde avant la
      // conversation, avec elle, ou pendant qu'elle descend jusqu'au message.
      for (final (int liste, int fil) in const <(int, int)>[
        (0, 40),
        (0, 0),
        (40, 0),
      ]) {
        serveur
          ..attenteListe = Duration(milliseconds: liste)
          ..attenteFil = Duration(milliseconds: fil)
          ..arrive('Message fictif ($liste, $fil).');
        _signaler(tester);
        for (int i = 0; i < 180; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(_nombre, findsNothing, reason: '($liste, $fil), image $i');
        }
        _verifierVu(tester, 'Message fictif ($liste, $fil).');
      }

      await _glisser(tester, 600);
      await _arrive(tester, serveur, 'Dernier message fictif.');
      expect(_nombre, findsOneWidget);
      await _descendre(tester, serveur);
      _verifierVu(tester, 'Dernier message fictif.');
      expect(_nombre, findsNothing);
    });

    testWidgets('$lieu : a cote, la liste ne se fait pas attendre quand la '
        'conversation ne repond pas', (WidgetTester tester) async {
      final _Serveur serveur = _Serveur();
      await _monter(tester, serveur, lieu);
      expect(_nombreAilleurs, findsNothing);
      serveur
        ..attenteFil = const Duration(seconds: 25)
        ..ailleurs = 1;
      _signaler(tester);
      await tester.pump();
      await tester.pump(AppDelais.attenteFilOuvert);
      await _images(tester, 2);
      expect(_nombreAilleurs, findsOneWidget);
      await tester.pump(serveur.attenteFil);
    });

    testWidgets(
      '$lieu : a cote, une liste lue plus tot ne remplace pas une plus '
      'recente',
      (WidgetTester tester) async {
        final _Serveur serveur = _Serveur();
        await _monter(tester, serveur, lieu);
        // La liste part, et attend la conversation. Quelqu'un d'autre ecrit, on
        // repond ici : la liste repart, et arrive la premiere.
        serveur.attenteFil = const Duration(seconds: 1);
        _signaler(tester);
        await _images(tester, 2);
        serveur.ailleurs = 1;
        await tester.enterText(find.byKey(FilDiscussion.champKey), 'Reponse.');
        await _images(tester, 2);
        await tester.tap(find.byKey(FilDiscussion.envoyerKey));
        await _images(tester, 10);
        expect(_nombreAilleurs, findsOneWidget);
        await _images(tester, 90);
        expect(_nombreAilleurs, findsOneWidget);
      },
    );
  }

  for (final _Lieu lieu in const <_Lieu>[_telephone, _ordinateur]) {
    testWidgets('$lieu : un message vu pendant que la lecture precedente part '
        'est lu a son tour', (WidgetTester tester) async {
      final _Serveur serveur = _Serveur()..reponse = Completer<void>();
      await _monter(tester, serveur, lieu);
      expect(serveur.lectures, 1);
      await _arrive(tester, serveur, 'Message fictif arrive.');
      _verifierVu(tester, 'Message fictif arrive.');
      expect(serveur.lectures, 1);
      serveur.reponse!.complete();
      await _images(tester);
      expect(serveur.lectures, 2);
      expect(serveur.alerte, isFalse);
    });

    testWidgets('$lieu : on repond en lisant plus haut, on descend, le message '
        'recu est vu', (WidgetTester tester) async {
      final _Serveur serveur = _Serveur();
      await _monter(tester, serveur, lieu);
      await _glisser(tester, 600);
      await _arrive(tester, serveur, 'Message fictif arrive.');
      expect(serveur.alerte, isTrue);
      await tester.enterText(find.byKey(FilDiscussion.champKey), 'Reponse.');
      await _images(tester, 2);
      await tester.tap(find.byKey(FilDiscussion.envoyerKey));
      await _images(tester);
      _verifierVu(tester, 'Message fictif arrive.');
      expect(serveur.alerte, isFalse);
      expect(serveur.lectures, 2);
      // Sa propre reponse, revenue du serveur, n'est pas un message recu.
      await _relire(tester);
      expect(serveur.lectures, 2);
    });
  }

  testWidgets("le droit d'ecrire arrive apres les messages : la conversation "
      'est refaite, sa lecture ne repart pas', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    final Completer<CapacitesCommunication> droits =
        Completer<CapacitesCommunication>();
    await _monter(
      tester,
      serveur,
      const _Lieu(Size(1024, 768), ecriture: false),
      surcharges: <Override>[
        capacitesCommunicationProvider.overrideWith((Ref _) => droits.future),
      ],
    );
    expect(find.byKey(FilDiscussion.champKey), findsNothing);
    expect(serveur.lectures, 1);
    droits.complete(
      CapacitesCommunication(const <CapaciteCommunication>{
        CapaciteCommunication.ecrireDansFil,
      }),
    );
    await _images(tester);
    expect(find.byKey(FilDiscussion.champKey), findsOneWidget);
    expect(serveur.lectures, 1);
  });

  testWidgets("le toucher de l'avis mene au premier message non vu : l'alerte "
      'reste tant que le dernier ne se voit pas', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    await _monter(tester, serveur, _surPlace);
    await _glisser(tester, 600);
    for (int i = 1; i <= 40; i++) {
      serveur.arrive('Arrivee fictive $i.');
    }
    await _arrive(tester, serveur, 'Derniere arrivee fictive.');
    await tester.tap(find.byType(AvisFlottant));
    await _images(tester);
    _verifierVu(tester, 'Arrivee fictive 1.');
    expect(serveur.alerte, isTrue);
    expect(serveur.lectures, 1);
    await _descendre(tester, serveur);
    _verifierVu(tester, 'Derniere arrivee fictive.');
    expect(serveur.lectures, 2);
  });

  testWidgets('une autre page est par-dessus : le message attend le retour', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    await _monter(tester, serveur, _surPlace);
    final NavigatorState pages = tester.state(find.byType(Navigator).first);
    unawaited(
      pages.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Autre')),
        ),
      ),
    );
    await _images(tester);
    serveur.arrive('Message fictif arrive.');
    ProviderScope.containerOf(tester.element(find.text('Autre')))
        .read(etatVeilleMessagesProvider.notifier)
        .relire();
    await _images(tester);
    expect(serveur.alerte, isTrue);
    pages.pop();
    await _images(tester);
    _verifierVu(tester, 'Message fictif arrive.');
    expect(serveur.alerte, isFalse);
  });

  for (final Size taille in const <Size>[Size(390, 844), Size(1024, 768)]) {
    testWidgets('la conversation d un profil de paiement, $taille : lue quand '
        "elle est a l'ecran", (WidgetTester tester) async {
      tester.view.physicalSize = taille;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final _Paiement port = _Paiement();
      final _Vue vue = _Vue()..visible = false;
      await tester.pumpWidget(
        hote(
          const FilProfilPaiementPage(
            beneficiaireId: ProfilsBeneficiairesDemo.modifieRecemment,
          ),
          surcharges: <Override>[
            horsLigneProvider.overrideWith(
              (Ref _) => Stream<bool>.value(false),
            ),
            portMessagesMetierProvider.overrideWithValue(port),
            portVisibiliteProvider.overrideWithValue(vue),
            capaciteEcrireOuverteTest,
          ],
        ),
      );
      await _images(tester);
      expect(find.byType(FilDiscussion), findsOneWidget);
      expect(port.lectures, 0);
      vue.rendre(visible: true);
      await _images(tester);
      expect(port.lectures, 1);
    });
  }
}

/// Les conversations du Comptable, dont on compte les lectures.
class _Paiement extends MessagesMetierDemo {
  _Paiement() : super.surObjets(aOuvrir: conversationsProfilPaiementDemo());

  int lectures = 0;

  @override
  Future<void> marquerLu(String filId) {
    lectures++;
    return super.marquerLu(filId);
  }
}
