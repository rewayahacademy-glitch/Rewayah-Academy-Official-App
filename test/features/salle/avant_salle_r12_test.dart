// R-12 et L17 : l'avant-salle (interrupteurs camera et micro, appareil choisi
// lisible, « Ecouter un son », nom de la Classe), Praxis dans l'attente, la
// scene de la pause, la fenetre « autre appareil » centree.
//
// Ce que ces tests prouvent : des widgets sous un faux essai, un faux son et
// une ancre de serveur imposee. Ils ne prouvent rien sur une vraie camera, un
// vrai micro, un vrai haut-parleur, ni sur un navigateur.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/passage_second_appareil.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle/scene_pause.dart';

import '../../support/faux_essai.dart';
import '../../support/harnais.dart';
import '../../support/salle_chrono.dart';

class _FauxSon implements SonDeTest {
  _FauxSon({this.echec = false});

  final bool echec;
  int joues = 0;

  @override
  Future<void> jouer() async {
    joues++;
    if (echec) throw StateError('pas de sortie');
  }
}

/// Un bip dont la fin se fait attendre.
class _SonLent implements SonDeTest {
  int joues = 0;
  final Completer<void> fin = Completer<void>();

  @override
  Future<void> jouer() {
    joues++;
    return fin.future;
  }
}

Future<void> _monter(
  WidgetTester tester, {
  required FauxEssaiMateriel essai,
  required SonDeTest son,
  Size taille = const Size(390, 844),
  EtapeEntree? entree,
  String? nomClasse,
  bool tutoiement = false,
  bool testerMateriel = true,
  bool suitLeCours = true,
  Duration ouvreDans = const Duration(minutes: 10),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // Un arbre neuf : l'etat d'un essai precedent ne reste pas.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: AvantSalle(
          ouvertureUtc: DateTime.now().toUtc().add(ouvreDans),
          testerMateriel: testerMateriel,
          suitLeCours: suitLeCours,
          onRejoindre: (_) {},
          onRetour: () {},
          entree: entree,
          nomClasse: nomClasse,
          tutoiement: tutoiement,
        ),
      ),
      surcharges: <Override>[
        essaiMaterielProvider.overrideWithValue(essai),
        sonDeTestProvider.overrideWithValue(son),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump();
}

const Key _cleCamera = ValueKey<String>('avant-salle-interrupteur-camera');
const Key _cleMicro = ValueKey<String>('avant-salle-interrupteur-micro');

/// La phrase de Praxis, lue dans le panneau de sa pancarte.
String _replique(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ScenePause.cleReplique),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  setUpAll(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('sans essai, la salle ne se dit pas fermee quand elle est ouverte', () {
    for (final (String, Duration, int) cas in const <(String, Duration, int)>[
      ('fermee', Duration(minutes: 10), 1),
      ('ouverte', Duration(minutes: -1), 0),
    ]) {
      testWidgets(cas.$1, (WidgetTester tester) async {
        await _monter(
          tester,
          essai: FauxEssaiMateriel(),
          son: _FauxSon(),
          testerMateriel: false,
          ouvreDans: cas.$2,
        );
        expect(find.text(t.avantSalle.introSansEssai), findsNWidgets(cas.$3));
        expect(find.text(t.avantSalle.ouverte), findsNWidgets(1 - cas.$3));
      });
    }
  });

  group('l eleve sait avant d entrer que son micro sera ferme', () {
    testWidgets('dit a l eleve, tutoye au besoin, jamais a l enseignant', (
      WidgetTester tester,
    ) async {
      await _monter(tester, essai: FauxEssaiMateriel(), son: _FauxSon());
      expect(find.text(t.avantSalle.microEleve), findsOneWidget);
      await _monter(
        tester,
        essai: FauxEssaiMateriel(),
        son: _FauxSon(),
        tutoiement: true,
      );
      expect(find.text(t.avantSalle.tu.microEleve), findsOneWidget);
      await _monter(
        tester,
        essai: FauxEssaiMateriel(),
        son: _FauxSon(),
        suitLeCours: false,
      );
      expect(find.text(t.avantSalle.microEleve), findsNothing);
    });
  });

  group('R-12 : l essai de la camera et du micro', () {
    testWidgets('le nom de la Classe est dit sous le titre ; absent, rien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        essai: FauxEssaiMateriel(),
        son: _FauxSon(),
        nomClasse: 'Les bases, mardi',
      );
      expect(
        find.text(t.avantSalle.classeDe(nom: 'Les bases, mardi')),
        findsOneWidget,
      );
      await _monter(tester, essai: FauxEssaiMateriel(), son: _FauxSon());
      expect(
        find.byKey(const ValueKey<String>('avant-salle-classe')),
        findsNothing,
      );
    });

    testWidgets('l interrupteur de la camera la ferme (le voyant s eteint), '
        'le dit, puis la rouvre', (WidgetTester tester) async {
      final FauxEssaiMateriel essai = FauxEssaiMateriel();
      await _monter(tester, essai: essai, son: _FauxSon());
      expect(find.byKey(const ValueKey<String>('faux-apercu')), findsOneWidget);
      expect(find.text(t.avantSalle.cameraCoupee), findsNothing);

      await _toucher(
        tester,
        find.descendant(
          of: find.byKey(_cleCamera),
          matching: find.byType(Switch),
        ),
      );
      expect(essai.ouvertes.single.cameraCoupee, isTrue);
      expect(find.byKey(const ValueKey<String>('faux-apercu')), findsNothing);
      expect(find.text(t.avantSalle.cameraCoupee), findsOneWidget);
      expect(
        find.text(
          '${t.avantSalle.reglages.camera} · '
          '${t.avantSalle.reglages.fermee}',
        ),
        findsOneWidget,
      );

      await _toucher(
        tester,
        find.descendant(
          of: find.byKey(_cleCamera),
          matching: find.byType(Switch),
        ),
      );
      expect(essai.ouvertes.single.cameraCoupee, isFalse);
      expect(find.byKey(const ValueKey<String>('faux-apercu')), findsOneWidget);
    });

    testWidgets('l interrupteur du micro le coupe : la barre retombe et la '
        'phrase le dit ; la voix entendue dit « On vous entend »', (
      WidgetTester tester,
    ) async {
      final FauxEssaiMateriel essai = FauxEssaiMateriel();
      await _monter(tester, essai: essai, son: _FauxSon());
      expect(find.text(t.avantSalle.microParlez), findsOneWidget);

      essai.ouvertes.single.entendre = 0.6;
      await tester.pump();
      expect(find.text(t.avantSalle.microEntendu), findsOneWidget);

      await _toucher(
        tester,
        find.descendant(
          of: find.byKey(_cleMicro),
          matching: find.byType(Switch),
        ),
      );
      expect(essai.ouvertes.single.microCoupe, isTrue);
      expect(essai.ouvertes.single.niveau.value, 0);
      expect(find.text(t.avantSalle.microCoupe), findsOneWidget);
      expect(find.text(t.avantSalle.microEntendu), findsNothing);
    });

    testWidgets('l enfant est tutoye', (WidgetTester tester) async {
      final FauxEssaiMateriel essai = FauxEssaiMateriel();
      await _monter(tester, essai: essai, son: _FauxSon(), tutoiement: true);
      await _toucher(
        tester,
        find.descendant(
          of: find.byKey(_cleCamera),
          matching: find.byType(Switch),
        ),
      );
      expect(find.text(t.avantSalle.tu.cameraCoupee), findsOneWidget);
      expect(find.text(t.avantSalle.cameraCoupee), findsNothing);
    });

    testWidgets('l appareil choisi se lit : le nom, jamais un identifiant', (
      WidgetTester tester,
    ) async {
      final FauxEssaiMateriel essai = FauxEssaiMateriel(
        liste: const <AppareilEssai>[
          AppareilEssai(
            id: 'c1',
            libelle: 'camera2 1, facing front',
            camera: true,
          ),
          AppareilEssai(
            id: 'm1',
            libelle: 'Micro de la tablette',
            camera: false,
          ),
        ],
      );
      await _monter(tester, essai: essai, son: _FauxSon());
      expect(find.text('Caméra avant'), findsOneWidget);
      expect(find.text('Micro de la tablette'), findsOneWidget);
      expect(find.textContaining('camera2'), findsNothing);
    });

    testWidgets('plusieurs appareils : celui qui est ouvert se lit, pas les '
        'autres', (WidgetTester tester) async {
      final FauxEssaiMateriel essai = FauxEssaiMateriel(
        premiersParDefaut: true,
        liste: const <AppareilEssai>[
          AppareilEssai(
            id: 'c1',
            libelle: 'camera2 1, facing front',
            camera: true,
          ),
          AppareilEssai(
            id: 'c2',
            libelle: 'camera2 0, facing back',
            camera: true,
          ),
          AppareilEssai(id: 'm1', libelle: 'Micro integre', camera: false),
          AppareilEssai(id: 'm2', libelle: 'Casque Bluetooth', camera: false),
        ],
      );
      await _monter(tester, essai: essai, son: _FauxSon());
      expect(find.text('Caméra avant'), findsOneWidget);
      expect(find.text('Micro integre'), findsOneWidget);
      expect(find.text('Casque Bluetooth'), findsNothing);
    });

    testWidgets('« Ecouter un son » joue un son sur l appareil, sans reseau ; '
        'un echec se dit en une phrase', (WidgetTester tester) async {
      final _FauxSon son = _FauxSon();
      await _monter(tester, essai: FauxEssaiMateriel(), son: son);
      expect(
        find.byKey(const ValueKey<String>('avant-salle-son-phrase')),
        findsNothing,
      );
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('avant-salle-son')),
      );
      expect(son.joues, 1);
      expect(find.text(t.avantSalle.sonJoue), findsOneWidget);

      final _FauxSon muet = _FauxSon(echec: true);
      await _monter(tester, essai: FauxEssaiMateriel(), son: muet);
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('avant-salle-son')),
      );
      expect(find.text(t.avantSalle.sonEchec), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('H11-TER : « Ecouter un son » montre son attente tant que le '
        'bip joue, et un second appui ne le rejoue pas', (
      WidgetTester tester,
    ) async {
      final _SonLent son = _SonLent();
      await _monter(tester, essai: FauxEssaiMateriel(), son: son);
      final Finder lien = find.byKey(const ValueKey<String>('avant-salle-son'));
      expect(find.byKey(LienFleche.cleAttente), findsNothing);
      await _toucher(tester, lien);
      expect(son.joues, 1);
      expect(find.byKey(LienFleche.cleAttente), findsOneWidget);
      await _toucher(tester, lien);
      expect(son.joues, 1);
      son.fin.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(LienFleche.cleAttente), findsNothing);
      expect(find.text(t.avantSalle.sonJoue), findsOneWidget);
    });

    testWidgets('pendant l entree : ni interrupteur, ni son (rien a regler)', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        essai: FauxEssaiMateriel(),
        son: _FauxSon(),
        entree: EtapeEntree.connexion,
      );
      expect(find.byKey(_cleCamera), findsNothing);
      expect(find.byKey(_cleMicro), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('avant-salle-son')),
        findsNothing,
      );
    });
  });

  group('L17 : Praxis dans l attente', () {
    testWidgets('l etape se dit avec Praxis, une phrase a la fois', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        essai: FauxEssaiMateriel(),
        son: _FauxSon(),
        entree: EtapeEntree.ouverture,
      );
      expect(find.text(t.avantSalle.entree.ouverture), findsOneWidget);
      expect(find.text(t.avantSalle.entree.connexion), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('praxis-candidat-vivant')),
        findsOneWidget,
      );
      // Rien d'autre ne parle : aucun conseil pendant l'entree.
      expect(
        find.byKey(const ValueKey<String>('avant-salle-conseil')),
        findsNothing,
      );
    });
  });

  group('L17 : la scene de la pause', () {
    Future<void> monterScene(
      WidgetTester tester, {
      required Duration reste,
      bool priere = false,
      bool tutoie = false,
      bool sansAncre = false,
    }) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final DateTime serveur = DateTime.utc(2026, 12, 11, 17, 40);
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: ScenePause(
              repriseUtc: serveur.add(reste),
              priere: priere,
              tutoie: tutoie,
            ),
          ),
          surcharges: <Override>[
            ancreServeurMesureeProvider.overrideWith(
              (Ref _) async => sansAncre
                  ? null
                  : AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('le compte a rebours vient de la reprise servie, la reprise se '
        'dit, une replique de Praxis', (WidgetTester tester) async {
      await monterScene(tester, reste: const Duration(minutes: 10));
      expect(
        tester.widget<Text>(find.byKey(ScenePause.cleCompte)).data,
        startsWith('09:5'),
      );
      expect(
        find.byKey(const ValueKey<String>('scene-pause-reprise')),
        findsOne,
      );
      // La scene dit que le micro et la camera ont ete fermes.
      expect(
        tester.widget<Text>(find.byKey(ScenePause.cleMateriel)).data,
        t.salle.scenePause.materielFerme,
      );
      expect(find.text(t.salle.scenePause.titre), findsOneWidget);
      expect(
        repliquesDePause(tutoie: false).map((Replique r) => r.phrase),
        contains(_replique(tester)),
      );
    });

    testWidgets('la replique tourne toutes les 20 s et ne se repete jamais '
        'deux fois de suite', (WidgetTester tester) async {
      await monterScene(tester, reste: const Duration(minutes: 10));
      String lire() => _replique(tester);
      final List<String> vues = <String>[lire()];
      for (int i = 0; i < 8; i++) {
        await tester.pump(ScenePause.rythme);
        // La pancarte retourne son panneau avant d'ecrire la nouvelle phrase.
        await tester.pump(AppMouvement.retournementPancarte);
        vues.add(lire());
      }
      for (int i = 1; i < vues.length; i++) {
        expect(vues[i], isNot(vues[i - 1]));
      }
      expect(vues.toSet().length, greaterThan(3));
    });

    testWidgets('la derniere minute : « On revient dans une minute » ; le '
        'temps ecoule : la reprise est dite', (WidgetTester tester) async {
      await monterScene(tester, reste: const Duration(seconds: 50));
      await tester.pump(AppMouvement.retournementPancarte);
      expect(find.text(t.salle.scenePause.derniereMinute), findsOneWidget);
      await monterScene(tester, reste: const Duration(seconds: -5));
      await tester.pump(AppMouvement.retournementPancarte);
      expect(find.text(t.salle.scenePause.ecoule), findsOneWidget);
      expect(find.byKey(ScenePause.cleCompte), findsNothing);
    });

    testWidgets('pause de priere : une phrase paisible, aucune plaisanterie', (
      WidgetTester tester,
    ) async {
      await monterScene(
        tester,
        reste: const Duration(minutes: 8),
        priere: true,
      );
      expect(find.text(t.salle.scenePause.titrePriere), findsOneWidget);
      await tester.pump(ScenePause.rythme);
      await tester.pump(ScenePause.rythme);
      expect(find.text(t.salle.scenePause.priere), findsOneWidget);
    });

    testWidgets('sans heure du serveur, l appareil ne decide pas : la reprise '
        'seule, aucun compte', (WidgetTester tester) async {
      await monterScene(
        tester,
        reste: const Duration(minutes: 10),
        sansAncre: true,
      );
      expect(find.byKey(ScenePause.cleCompte), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('scene-pause-reprise')),
        findsOne,
      );
    });

    testWidgets('l enfant est tutoye', (WidgetTester tester) async {
      await monterScene(
        tester,
        reste: const Duration(minutes: 10),
        tutoie: true,
      );
      expect(
        repliquesDePause(tutoie: true).map((Replique r) => r.phrase),
        contains(_replique(tester)),
      );
    });

    testWidgets('dans la vraie salle : la pause EN COURS prend la scene, une '
        'pause seulement programmee la laisse', (WidgetTester tester) async {
      final DateTime maintenant = DateTime.now().toUtc();
      Future<void> monterAvec(PauseSeance Function() pause) async {
        await monterSalleChrono(
          tester,
          role: 'teacher',
          taille: const Size(1280, 800),
          pause: pause,
          autres: <Override>[
            ancreServeurMesureeProvider.overrideWith(
              (Ref _) async => AncreServeur(
                serveurUtc: maintenant,
                appareil: DateTime.now(),
              ),
            ),
          ],
        );
      }

      await monterAvec(
        () => PauseSeance(
          statut: StatutPause.enCours,
          dureePrevueMinutes: 10,
          debutUtc: maintenant,
          peutPiloter: true,
        ),
      );
      expect(find.byType(SallePage), findsOneWidget);
      expect(find.byKey(ScenePause.cle), findsOneWidget);
      expect(find.byKey(ScenePause.cleCompte), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());

      await monterAvec(
        () => PauseSeance(
          statut: StatutPause.programmee,
          dureePrevueMinutes: 10,
          debutPrevuUtc: maintenant.add(const Duration(minutes: 20)),
          peutPiloter: true,
        ),
      );
      expect(find.byKey(ScenePause.cle), findsNothing);
    });
  });

  group('L17 : la fenetre de l autre appareil', () {
    Future<void> monterFenetre(WidgetTester tester, Size taille) async {
      tester.view.physicalSize = taille;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: DialogueAutreAppareil(
                  libelle: 'Chrome · Android',
                  onAccepter: () {},
                  onRefuser: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('sur ordinateur, deux boutons a leur taille au bord de fin, '
        'jamais etires sur toute la fenetre ; au telephone, pleine largeur', (
      WidgetTester tester,
    ) async {
      await monterFenetre(tester, const Size(1280, 800));
      final double carte = tester
          .getSize(find.byKey(DialogueAutreAppareil.cle))
          .width;
      final Size accepter = tester.getSize(
        find.byKey(DialogueAutreAppareil.accepterKey),
      );
      final Size refuser = tester.getSize(
        find.byKey(DialogueAutreAppareil.refuserKey),
      );
      expect(accepter.width, lessThan(carte / 2));
      expect(refuser.width, lessThan(carte / 2));
      // L'action de l'instant est la derniere, au bord de fin.
      expect(
        tester.getTopRight(find.byKey(DialogueAutreAppareil.accepterKey)).dx,
        greaterThan(
          tester.getTopRight(find.byKey(DialogueAutreAppareil.refuserKey)).dx,
        ),
      );

      await monterFenetre(tester, const Size(390, 844));
      final double carteT = tester
          .getSize(find.byKey(DialogueAutreAppareil.cle))
          .width;
      expect(
        tester.getSize(find.byKey(DialogueAutreAppareil.accepterKey)).width,
        greaterThan(carteT * 0.7),
      );
    });
  });
}
