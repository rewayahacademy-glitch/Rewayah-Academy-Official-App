// Telephone couche, mode Classe : l'enseignant ne voyait aucun eleve, sa propre
// image prenait la hauteur (pilote, 25/12/2026 : « l'enseignant doit voir ses
// eleves avant de se voir lui-meme »). Prenoms inventes.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/cadre_visage.dart';
import 'package:rewayah_academy/core/widgets/grille_visages.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/media_salle.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart';
import '../../support/fin_1d.dart';
import '../../support/harnais.dart';
import '../../support/salle_chrono.dart';
import '../../support/scene_salle.dart';

const List<String> _prenoms = <String>[
  'Yasmine', 'Ilyes', 'Mariam', 'Adam', 'Khadija', 'Yusuf', //
  'Safiya', 'Bilal', 'Hafsa', 'Idris', 'Asma', 'Zakariya',
];

ParticipantSalle _personne(
  String id, {
  bool local = false,
  bool camera = true,
}) => ParticipantSalle(
  identite: id,
  nom: '',
  role: local ? 'teacher' : 'student',
  estLocal: local,
  micro: false,
  camera: camera,
  parle: false,
  qualite: QualiteLien.bonne,
);

Future<FauxMoteurSalle> _classe(
  WidgetTester tester, {
  required Size taille,
  required int eleves,
  double echelle = 1,
  int? presents,
  EdgeInsets zoneSure = EdgeInsets.zero,
  bool moderer = false,
  PauseSeance Function()? pause,
}) async {
  final FauxMoteurSalle moteur = await monterSalleChrono(
    tester,
    role: 'teacher',
    taille: taille,
    echelleTexte: echelle,
    page: false,
    zoneSure: zoneSure,
    moderer: moderer,
    pause: pause,
    prenoms: _prenoms.take(eleves).toList(),
  );
  moteur.publier(<ParticipantSalle>[
    _personne('t1', local: true),
    for (int i = 1; i <= (presents ?? eleves); i++) _personne('e$i'),
  ]);
  await tester.pumpAndSettle();
  if (!commandesVisibles(tester)) {
    await ramenerCommandes(tester, Offset(4, taille.height / 2));
  }
  return moteur;
}

final Finder _grille = find.byKey(GrilleVisages.cle);
final Finder _visages = find.descendant(
  of: _grille,
  matching: find.byType(CadreVisage),
);

List<Rect> _rects(WidgetTester tester) => <Rect>[
  for (int i = 0; i < _visages.evaluate().length; i++)
    tester.getRect(_visages.at(i)),
];

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final Size taille in const <Size>[
    Size(568, 320),
    Size(667, 375),
    Size(740, 360),
    Size(800, 360),
  ]) {
    for (final double echelle in const <double>[1, 1.3, 2]) {
      for (final int eleves in const <int>[1, 4, 8, 12]) {
        testWidgets('${taille.width.toInt()}, texte x$echelle, $eleves '
            'eleves : chacun se voit avec son prenom', (
          WidgetTester tester,
        ) async {
          await _classe(
            tester,
            taille: taille,
            eleves: eleves,
            echelle: echelle,
          );
          expect(tester.takeException(), isNull);
          final List<Rect> visages = _rects(tester);
          // Quatre eleves au moins a la fois, les autres a une page de la.
          expect(visages.length, greaterThanOrEqualTo(eleves < 4 ? eleves : 4));
          final Rect ecran = Offset.zero & taille;
          final Rect capsule = tester.getRect(
            find.byType(CapsuleVideoTelephone),
          );
          final Rect barre = tester.getRect(
            find.byType(BarreCommandesTelephone),
          );
          final Rect moi = tester.getRect(
            find.descendant(
              of: find.byType(CapsuleVideoTelephone),
              matching: find.byType(CadreVisage),
            ),
          );
          for (final (int i, Rect r) in visages.indexed) {
            expect(r.width, greaterThanOrEqualTo(CadreVisage.seuilNom));
            expect(r.width, greaterThan(moi.width));
            expect(ecran.contains(r.topLeft), isTrue);
            expect(ecran.contains(r.bottomRight), isTrue);
            expect(r.overlaps(capsule), isFalse);
            expect(r.overlaps(barre), isFalse);
            for (final Rect autre in visages.skip(i + 1)) {
              expect(r.overlaps(autre), isFalse);
            }
            expect(find.text(_prenoms[i]), findsWidgets);
          }
          if (dossierCapture != null) {
            await capturerVue(
              tester,
              'visages-${taille.width.toInt()}-$eleves-x$echelle',
            );
          }
          // Tout le monde s'atteint : la derniere page porte le dernier.
          final Finder suivant = find.byKey(
            const ValueKey<String>('nav-suivant'),
          );
          while (suivant.evaluate().isNotEmpty) {
            await tester.tap(suivant);
            await tester.pumpAndSettle();
            if (!commandesVisibles(tester)) {
              await ramenerCommandes(tester, Offset(4, taille.height / 2));
            }
          }
          expect(find.text(_prenoms[eleves - 1]), findsWidgets);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  for (final int eleves in const <int>[4, 8]) {
    testWidgets('avec une encoche et la barre du systeme, $eleves eleves : '
        'rien dessous', (WidgetTester tester) async {
      const Size taille = Size(812, 375);
      const EdgeInsets zone = EdgeInsets.fromLTRB(44, 0, 44, 21);
      await _classe(tester, taille: taille, eleves: eleves, zoneSure: zone);
      expect(tester.takeException(), isNull);
      final Rect libre = zone.deflateRect(Offset.zero & taille);
      final List<Rect> visages = _rects(tester);
      expect(visages.length, greaterThanOrEqualTo(4));
      for (final Rect r in <Rect>[
        ...visages,
        tester.getRect(find.byType(CapsuleVideoTelephone)),
      ]) {
        expect(libre.expandToInclude(r), libre, reason: '$r hors de $libre');
      }
      if (dossierCapture != null) {
        await capturerVue(tester, 'encoche-812-$eleves');
      }
    });
  }

  testWidgets('en arabe, l ile et la vignette sont a droite, les visages a '
      'gauche', (WidgetTester tester) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    await _classe(tester, taille: const Size(568, 320), eleves: 4);
    expect(tester.takeException(), isNull);
    final Rect capsule = tester.getRect(find.byType(CapsuleVideoTelephone));
    for (final Rect r in _rects(tester)) {
      expect(r.right, lessThan(capsule.left));
    }
    if (dossierCapture != null) await capturerVue(tester, 'visages-568-4-ar');
  });

  testWidgets('« Bibliothèque » passe dans la petite capsule, et marche', (
    WidgetTester tester,
  ) async {
    await _classe(tester, taille: const Size(568, 320), eleves: 4);
    expect(find.byKey(ActionSousLaScene.cleBouton), findsNothing);
    final Finder action = find.byKey(CapsuleVideoTelephone.cleAction);
    expect(action.hitTestable(), findsOneWidget);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byKey(TiroirCommandesTelephone.cle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('« Plus » et « Eleves » s ouvrent par-dessus, la vignette '
      'revient', (WidgetTester tester) async {
    await _classe(tester, taille: const Size(568, 320), eleves: 8);
    for (final Key k in <Key>[
      BarreCommandesTelephone.clePlus,
      BarreCommandesTelephone.cleEleves,
    ]) {
      await tester.tap(find.byKey(k));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(CapsuleVideoTelephone), findsNothing);
      await tester.tap(find.byKey(PanneauSeance.cleReduire).first);
      await tester.pumpAndSettle();
      if (!commandesVisibles(tester)) {
        await ramenerCommandes(tester, const Offset(4, 160));
      }
      expect(find.byType(CapsuleVideoTelephone), findsOneWidget);
    }
  });

  // Relecture de #1158 (M1) : ce qui expire ne se cache jamais et se lit.
  for (final (Size taille, double echelle) in const <(Size, double)>[
    (Size(568, 320), 1),
    (Size(740, 360), 1),
    (Size(568, 320), 2),
    (Size(740, 360), 2),
  ]) {
    testWidgets(
      '${taille.width.toInt()}, texte x$echelle, derniere minute : le '
      'compte a rebours se lit, seul, sous « Plus » et sous « Eleves »',
      (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = echelle;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final SalleFin salle = await monterFin(
          tester,
          personne: enseignantFin,
          maintenant: coupureDemo.subtract(const Duration(seconds: 40)),
          taille: taille,
          seul: false,
        );
        Finder phrase() => find.text(t.salle.finSeance.fermeDansMoinsUneMinute);
        void seLit() {
          expect(tester.takeException(), isNull);
          expect(phrase(), findsOneWidget);
          // A sa taille (a un dixieme pres), jamais tassee.
          final RenderBox boite = tester.renderObject(phrase());
          final Rect lue = tester.getRect(phrase());
          expect(lue.height, greaterThan(boite.size.height * 0.9));
          expect((Offset.zero & taille).contains(lue.bottomRight), isTrue);
          final Rect barre = tester.getRect(
            find.byType(BarreCommandesTelephone),
          );
          expect(lue.overlaps(barre), isFalse);
          for (final Offset p in <Offset>[
            lue.centerLeft + const Offset(1, 0),
            lue.centerRight - const Offset(1, 0),
          ]) {
            final HitTestResult touche = HitTestResult();
            tester.binding.hitTestInView(touche, p, tester.view.viewId);
            expect(
              touche.path.any((HitTestEntry e) => e.target == boite),
              isTrue,
              reason: 'la phrase est couverte en $p',
            );
          }
        }

        if (!commandesVisibles(tester)) {
          await ramenerCommandes(tester, Offset(4, taille.height / 2));
        }
        seLit();
        if (dossierCapture != null) {
          await capturerVue(tester, 'fin-${taille.width.toInt()}-x$echelle');
        }
        for (final Key k in <Key>[
          BarreCommandesTelephone.clePlus,
          BarreCommandesTelephone.cleEleves,
        ]) {
          await tester.tap(find.byKey(k));
          await avancer(tester, salle, const Duration(seconds: 1));
          await tester.pump(const Duration(milliseconds: 500));
          seLit();
          if (dossierCapture != null) {
            await capturerVue(
              tester,
              'fin-${taille.width.toInt()}-x$echelle-'
              '${k == BarreCommandesTelephone.clePlus ? 'plus' : 'eleves'}',
            );
          }
          await tester.tap(find.byKey(PanneauSeance.cleReduire).first);
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final (Size taille, double echelle) in const <(Size, double)>[
    (Size(568, 320), 1),
    (Size(740, 360), 1),
    (Size(740, 360), 2),
    (Size(568, 320), 2),
  ]) {
    testWidgets('${taille.width.toInt()}, texte x$echelle, « La camera ne '
        's allume pas » : ni visage, ni fleche, ni vignette sous la barre', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await _classe(
        tester,
        taille: taille,
        eleves: 8,
        echelle: echelle,
      );
      moteur
        ..erreurCamera = StateError('NotReadableError')
        ..publier(<ParticipantSalle>[
          _personne('t1', local: true, camera: false),
          for (int i = 1; i <= 8; i++) _personne('e$i'),
        ]);
      await tester.pumpAndSettle();
      if (!commandesVisibles(tester)) {
        await ramenerCommandes(tester, Offset(4, taille.height / 2));
      }
      await tester.tap(
        find
            .descendant(
              of: find.byType(BarreCommandesTelephone),
              matching: find.bySemanticsLabel(RegExp(t.salle.ouvrirCamera)),
            )
            .first,
      );
      await tester.pumpAndSettle();
      if (!commandesVisibles(tester)) {
        await ramenerCommandes(tester, Offset(4, taille.height / 2));
      }
      expect(find.text(t.salle.cameraEchec), findsOneWidget);
      if (dossierCapture != null) {
        await capturerVue(tester, 'camera-${taille.width.toInt()}-x$echelle');
      }
      expect(tester.takeException(), isNull);
      final Rect barre = tester.getRect(find.byType(BarreCommandesTelephone));
      final List<Rect> poses = <Rect>[
        ..._rects(tester),
        for (final Element e
            in find.byKey(const ValueKey<String>('nav-suivant')).evaluate())
          tester.getRect(find.byWidget(e.widget)),
        if (find.byType(CapsuleVideoTelephone).evaluate().isNotEmpty)
          tester.getRect(find.byType(CapsuleVideoTelephone)),
      ];
      for (final Rect r in poses) {
        expect(r.overlaps(barre), isFalse, reason: '$r sous $barre');
      }
      for (final Rect r in _rects(tester)) {
        expect(r.width, greaterThanOrEqualTo(CadreVisage.seuilNom));
      }
    });
  }

  testWidgets('le numero de la page grandit avec le texte', (
    WidgetTester tester,
  ) async {
    await _classe(tester, taille: const Size(568, 320), eleves: 12);
    final Finder numero = find.byKey(const ValueKey<String>('nav-position'));
    final double normal = tester.getRect(numero).height;
    await tester.pumpWidget(const SizedBox());
    await _classe(tester, taille: const Size(568, 320), eleves: 12, echelle: 2);
    expect(tester.getRect(numero).height, greaterThan(normal * 1.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'une seule personne hors liste : la Bibliotheque reste a portee',
    (WidgetTester tester) async {
      final FauxMoteurSalle moteur = await _classe(
        tester,
        taille: const Size(568, 320),
        eleves: 1,
      );
      moteur.publier(<ParticipantSalle>[
        _personne('t1', local: true),
        _personne('inconnu'),
      ]);
      await tester.pumpAndSettle();
      if (!commandesVisibles(tester)) {
        await ramenerCommandes(tester, const Offset(4, 160));
      }
      expect(find.byKey(CapsuleVideoTelephone.cleAction), findsOneWidget);
    },
  );

  // Relecture de #1158 (M2) : tourner le telephone ne recree aucune image.
  testWidgets('trois allers-retours couche et debout : les memes images', (
    WidgetTester tester,
  ) async {
    await _classe(tester, taille: const Size(740, 360), eleves: 4);
    Set<Element> images() => find.byType(CadreVisage).evaluate().toSet();
    final Set<Element> avant = images();
    expect(avant, hasLength(5));
    for (int i = 0; i < 3; i++) {
      tester.view.physicalSize = const Size(360, 740);
      await tester.pumpAndSettle();
      expect(images().containsAll(avant), isTrue, reason: 'debout, tour $i');
      tester.view.physicalSize = const Size(740, 360);
      await tester.pumpAndSettle();
      expect(images().containsAll(avant), isTrue, reason: 'couche, tour $i');
    }
    expect(tester.takeException(), isNull);
  });

  // Relecture de #1158 (M3) : l'ile s'efface avec la barre quand elle ne porte
  // que le temps qui reste ; elle reste quand elle a quelque chose a dire.
  group('commandes effacees, l ile', () {
    double opacite(WidgetTester tester) => tester
        .widgetList<AnimatedOpacity>(
          find.ancestor(
            of: find.byKey(ZoneChrono.cle),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .map((AnimatedOpacity o) => o.opacity)
        .fold(1, (double a, double b) => a < b ? a : b);

    testWidgets('part quand elle ne dit que le temps, reste a une arrivee', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await _classe(
        tester,
        taille: const Size(740, 360),
        eleves: 3,
        presents: 2,
        moderer: true,
      );
      await tester.pump(AppMouvement.masquageSalle);
      // Rien ne s'annonce juste apres sa propre entree.
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(commandesVisibles(tester), isFalse);
      expect(opacite(tester), 0);
      moteur.publier(<ParticipantSalle>[
        _personne('t1', local: true),
        for (int i = 1; i <= 3; i++) _personne('e$i'),
      ]);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(commandesVisibles(tester), isFalse);
      expect(find.byKey(DynamiqueChrono.cleAlerte), findsOneWidget);
      expect(opacite(tester), 1);
    });

    testWidgets('reste pendant la pause', (WidgetTester tester) async {
      await _classe(
        tester,
        taille: const Size(740, 360),
        eleves: 2,
        pause: () => PauseSeance(
          statut: StatutPause.enCours,
          dureePrevueMinutes: 10,
          debutPrevuUtc: DateTime.now().toUtc(),
          debutUtc: DateTime.now().toUtc().subtract(const Duration(minutes: 2)),
          peutPiloter: true,
        ),
      );
      await tester.pump(AppMouvement.masquageSalle);
      await tester.pump(const Duration(seconds: 12));
      expect(opacite(tester), 1);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('debout, rien ne change : le bouton sous la grille, la grande '
      'capsule', (WidgetTester tester) async {
    await _classe(tester, taille: const Size(390, 844), eleves: 4);
    expect(tester.takeException(), isNull);
    expect(find.byKey(ActionSousLaScene.cleBouton), findsOneWidget);
    expect(find.byKey(CapsuleVideoTelephone.cleAction), findsNothing);
    expect(
      tester.widget<SceneCouchee>(find.byType(SceneCouchee)).couchee,
      isFalse,
    );
  });
}
