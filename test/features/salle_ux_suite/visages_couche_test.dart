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
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/media_salle.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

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

/// L'enseignant touche « Camera », et elle ne s'allume pas.
Future<void> _refuserLaCamera(
  WidgetTester tester,
  FauxMoteurSalle moteur,
  Size taille,
) async {
  Future<void> commandes() async {
    await tester.pump(const Duration(milliseconds: 500));
    if (!commandesVisibles(tester)) {
      await ramenerCommandes(tester, Offset(4, taille.height / 2));
    }
  }

  moteur.erreurCamera = StateError('NotReadableError');
  await commandes();
  await tester.tap(
    find
        .descendant(
          of: find.byType(BarreCommandesTelephone),
          matching: find.bySemanticsLabel(RegExp(t.salle.ouvrirCamera)),
        )
        .first,
  );
  await tester.pump();
  await commandes();
}

/// La meme salle, dont la vue dit l'echec de la connexion : rien d'autre que son
/// bloc ne change.
void _greffer(WidgetTester tester) {
  final Element e = tester.element(find.byType(TelephonePleinEcran));
  final TelephonePleinEcran w = e.widget as TelephonePleinEcran;
  final ActionsSeance a = w.actions;
  tester.binding.buildOwner!.buildScope(tester.binding.rootElement!, () {
    e.update(
      TelephonePleinEcran(
        key: w.key,
        vue: w.vue.copyWith(connexion: ConnexionSeance.echec),
        actions: ActionsSeance(
          onRetour: a.onRetour,
          onQuitter: a.onQuitter,
          onMicro: a.onMicro,
          onCamera: a.onCamera,
          onAgrandir: a.onAgrandir,
          onReseau: a.onReseau,
          onEleves: a.onEleves,
          onSupports: a.onSupports,
          onCommandes: a.onCommandes,
          onAffichage: a.onAffichage,
          onAjusterEcran: a.onAjusterEcran,
          onOutil: a.onOutil,
          onPagePrecedente: a.onPagePrecedente,
          onPageSuivante: a.onPageSuivante,
          onZoomMoins: a.onZoomMoins,
          onZoomPlus: a.onZoomPlus,
          onNotifications: a.onNotifications,
          onReglages: a.onReglages,
          onCompte: a.onCompte,
          onNaviguer: a.onNaviguer,
          onRappeler: a.onRappeler,
          onChoisirPourReciter: a.onChoisirPourReciter,
          onNoter: a.onNoter,
          onSignaler: a.onSignaler,
          onOuvrirSupport: a.onOuvrirSupport,
          onBibliotheque: a.onBibliotheque,
          onReessayerConnexion: () {},
          onContinuerSansMicro: a.onContinuerSansMicro,
          onOuvrirReglages: a.onOuvrirReglages,
          onContexte: a.onContexte,
          onPause: a.onPause,
          onPresenter: a.onPresenter,
          onRanger: a.onRanger,
          onAllerA: a.onAllerA,
          gestesDocument: a.gestesDocument,
          onEffacerNotes: a.onEffacerNotes,
          onAutoriserEcrire: a.onAutoriserEcrire,
          onTableau: a.onTableau,
          onChangerCamera: a.onChangerCamera,
          onEcrireClasse: a.onEcrireClasse,
        ),
        local: w.local,
      ),
    );
  });
}

/// L'echec a l'ecran, « Reessayer » amene dans la vue. La vraie salle ne connait
/// pas cet etat et l'efface des qu'elle se refait (une seconde du compte, un
/// signal) : il est alors redit.
Future<void> _direLEchec(WidgetTester tester) async {
  final Finder reessayer = find.text(t.salle.secours.reessayer);
  for (int essai = 0; essai < 20; essai++) {
    _greffer(tester);
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    if (reessayer.evaluate().isEmpty) continue;
    await tester.ensureVisible(reessayer);
    await tester.pump();
    if (reessayer.evaluate().isNotEmpty) return;
  }
  fail("le bloc de l'echec ne reste pas a l'ecran");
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
      moteur.publier(<ParticipantSalle>[
        _personne('t1', local: true, camera: false),
        for (int i = 1; i <= 8; i++) _personne('e$i'),
      ]);
      await tester.pumpAndSettle();
      await _refuserLaCamera(tester, moteur, taille);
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
      // A 200 %, le message prend la hauteur : aucun visage ici, ils attendent
      // qu'on le ferme.
      expect(_rects(tester), echelle == 2 ? isEmpty : isNotEmpty);
      for (final Rect r in _rects(tester)) {
        expect(r.width, greaterThanOrEqualTo(CadreVisage.seuilNom));
      }
      // « Plus » s'ouvre sous le message, jamais dessus, quand il y a la place.
      await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(BarreCommandesTelephone)), barre);
      if (echelle == 1) {
        expect(
          tester
              .getRect(find.text(t.salle.cameraEchec))
              .overlaps(
                tester.getRect(find.byKey(TiroirCommandesTelephone.cle)),
              ),
          isFalse,
        );
      }
    });
  }

  for (final Size taille in const <Size>[Size(568, 320), Size(740, 360)]) {
    testWidgets('${taille.width.toInt()}, texte x2, message de la camera et '
        'derniere minute : le compte se lit et la barre reste entiere', (
      WidgetTester tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final SalleFin salle = await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: coupureDemo.subtract(const Duration(seconds: 40)),
        taille: taille,
        seul: false,
      );
      await _refuserLaCamera(tester, salle.moteur, taille);
      for (final bool panneau in const <bool>[false, true]) {
        if (panneau) {
          await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(tester.takeException(), isNull);
        final Rect barre = tester.getRect(find.byType(BarreCommandesTelephone));
        expect((Offset.zero & taille).expandToInclude(barre).size, taille);
        final Rect compte = tester.getRect(
          find.text(t.salle.finSeance.fermeDansMoinsUneMinute),
        );
        expect(compte.overlaps(barre), isFalse);
        expect(compte.top, greaterThan(0));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  // Relecture de #1158 : la connexion tombe pendant la derniere minute.
  for (final (Size taille, double echelle) in const <(Size, double)>[
    (Size(568, 320), 1),
    (Size(740, 360), 1),
    (Size(740, 360), 2),
    (Size(568, 320), 2),
  ]) {
    testWidgets('${taille.width.toInt()}, texte x$echelle, derniere minute et '
        'bloc de secours : « Reessayer » et le compte se lisent', (
      WidgetTester tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = echelle;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final SalleFin salle = await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: coupureDemo.subtract(const Duration(seconds: 40)),
        taille: taille,
        seul: false,
      );
      for (final bool panneau in const <bool>[false, true]) {
        if (panneau) {
          await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
        }
        await avancer(tester, salle, const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 500));
        await _direLEchec(tester);
        if (dossierCapture != null) {
          await capturerVue(
            tester,
            'echec-fin-${taille.width.toInt()}-x$echelle'
            '${panneau ? '-plus' : ''}',
          );
        }
        expect(tester.takeException(), isNull);
        final Rect barre = tester.getRect(find.byType(BarreCommandesTelephone));
        // A 200 %, le bloc garde un cinquieme de l'ecran et defile en
        // lui-meme : « Reessayer » s'y atteint.
        final Finder reessayer = find.text(t.salle.secours.reessayer);
        expect(reessayer.hitTestable(), findsOneWidget);
        final Rect compte = tester.getRect(
          find.text(t.salle.finSeance.fermeDansMoinsUneMinute),
        );
        expect(compte.overlaps(barre), isFalse, reason: '$compte $barre');
        expect(
          find.text(t.salle.finSeance.fermeDansMoinsUneMinute).hitTestable(),
          findsOneWidget,
        );
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  // La vraie salle quitte la scene quand la connexion est perdue pour de bon :
  // sa page garde « Reessayer » a portee, texte agrandi compris.
  testWidgets('568, texte x2, connexion perdue : « Reessayer » s atteint', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final SalleFin salle = await monterFin(
      tester,
      personne: enseignantFin,
      maintenant: coupureDemo.subtract(const Duration(seconds: 40)),
      taille: const Size(568, 320),
      seul: false,
    );
    salle.moteur.poser(EtatSalle.echec);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    final Finder reessayer = find.text(t.commun.reessayer);
    await tester.ensureVisible(reessayer);
    await tester.pump();
    expect(reessayer.hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('740, texte x1, derniere minute : le message de la camera, qui '
      'tient, reste', (WidgetTester tester) async {
    const Size taille = Size(740, 360);
    final SalleFin salle = await monterFin(
      tester,
      personne: enseignantFin,
      maintenant: coupureDemo.subtract(const Duration(seconds: 40)),
      taille: taille,
      seul: false,
    );
    await _refuserLaCamera(tester, salle.moteur, taille);
    expect(find.text(t.salle.cameraEchec), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  // « Visite de controle possible. » protege les enfants : jamais couverte.
  for (final Size taille in const <Size>[
    Size(568, 320),
    Size(667, 375),
    Size(740, 360),
  ]) {
    testWidgets('${taille.width.toInt()}, texte x2, menu ouvert : la mention '
        'de la visite se lit', (WidgetTester tester) async {
      await _classe(tester, taille: taille, eleves: 8, echelle: 2);
      for (final Key k in <Key>[
        BarreCommandesTelephone.clePlus,
        BarreCommandesTelephone.cleEleves,
      ]) {
        if (!commandesVisibles(tester)) {
          await ramenerCommandes(tester, Offset(4, taille.height / 2));
        }
        await tester.tap(find.byKey(k));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final Rect mention = tester.getRect(
          find.text(t.salle.bandeauPermanent),
        );
        final Rect menu = tester.getRect(find.byType(PanneauSeance));
        if (dossierCapture != null) {
          await capturerVue(
            tester,
            'mention-${taille.width.toInt()}-x2-'
            '${k == BarreCommandesTelephone.clePlus ? 'plus' : 'eleves'}',
          );
        }
        expect(menu.overlaps(mention), isFalse, reason: '$menu $mention');
        await tester.tap(find.byKey(PanneauSeance.cleReduire).first);
        await tester.pumpAndSettle();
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

  // Seconde relecture : couche et debout ne decoupent pas la classe pareil. Les
  // visages qui restent a l'ecran gardent leur image, et la page annoncee est
  // celle qu'on voit.
  Map<String, Element> images() {
    final Map<String, Element> lues = <String, Element>{};
    for (int i = 0; i < _prenoms.length; i++) {
      final Finder cadre = find.descendant(
        of: find.descendant(
          of: _grille,
          matching: find.byKey(ValueKey<String>('e${i + 1}')),
        ),
        matching: find.byType(CadreVisage),
      );
      if (cadre.evaluate().isNotEmpty) {
        lues[_prenoms[i]] = cadre.evaluate().first;
      }
    }
    return lues;
  }

  void memesImages(Map<String, Element> avant, Map<String, Element> apres) {
    for (final String p in avant.keys) {
      if (apres.containsKey(p)) {
        expect(identical(avant[p], apres[p]), isTrue, reason: 'image de $p');
      }
    }
  }

  for (final (Size couche, int eleves) in const <(Size, int)>[
    (Size(800, 360), 9),
    (Size(800, 360), 12),
    (Size(812, 375), 9),
    (Size(812, 375), 12),
    (Size(568, 320), 4),
  ]) {
    for (final bool depuisDebout in const <bool>[false, true]) {
      testWidgets('${couche.width.toInt()}, $eleves eleves, '
          '${depuisDebout ? 'depuis debout' : 'depuis couche'} : tourner garde '
          'les images et la page', (WidgetTester tester) async {
        final Size debout = Size(couche.height, couche.width);
        final Size depart = depuisDebout ? debout : couche;
        await _classe(tester, taille: depart, eleves: eleves);
        final Finder suivant = find.byKey(
          const ValueKey<String>('nav-suivant'),
        );
        if (suivant.evaluate().isNotEmpty) {
          await tester.tap(suivant);
          await tester.pumpAndSettle();
        }
        final Set<String> vus = images().keys.toSet();
        for (int i = 0; i < 2; i++) {
          for (final Size taille in <Size>[
            if (depuisDebout) couche else debout,
            depart,
          ]) {
            final Map<String, Element> avant = images();
            tester.view.physicalSize = taille;
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final Map<String, Element> apres = images();
            memesImages(avant, apres);
            // Personne ne se perd : il en reste de ceux qu'on regardait.
            expect(
              avant.keys.toSet().intersection(apres.keys.toSet()),
              isNotEmpty,
            );
          }
          // Revenu au depart : la meme page, et ses fleches justes.
          expect(images().keys.toSet(), vus);
          if (!commandesVisibles(tester)) {
            await ramenerCommandes(tester, Offset(4, depart.height / 2));
          }
          final bool derniere = vus.contains(_prenoms[eleves - 1]);
          expect(suivant.evaluate().isEmpty, derniere);
        }
      });
    }
  }

  testWidgets('un eleve part et revient : la page annoncee est celle qu on '
      'voit', (WidgetTester tester) async {
    final FauxMoteurSalle moteur = await _classe(
      tester,
      taille: const Size(812, 375),
      eleves: 9,
    );
    Future<void> publier(int n) async {
      moteur.publier(<ParticipantSalle>[
        _personne('t1', local: true),
        for (int i = 1; i <= n; i++) _personne('e$i'),
      ]);
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
    await tester.pumpAndSettle();
    expect(images().keys, contains(_prenoms[8]));
    await publier(8);
    expect(images(), hasLength(8));
    final Map<String, Element> avant = images();
    await publier(9);
    // Les huit visages qu'on voyait sont encore a l'ecran, les memes.
    expect(images().keys.toSet(), containsAll(avant.keys));
    memesImages(avant, images());
    final String numero = tester
        .widget<Text>(find.byKey(const ValueKey<String>('nav-position')))
        .data!;
    expect(numero.startsWith('2'), images().containsKey(_prenoms[8]));
    expect(
      find.byKey(const ValueKey<String>('nav-suivant')).evaluate().isEmpty,
      images().containsKey(_prenoms[8]),
    );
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

    testWidgets('reste quand la pause est proposee (Oui, Non), puis avec sa '
        'marque', (WidgetTester tester) async {
      await _classe(
        tester,
        taille: const Size(740, 360),
        eleves: 2,
        moderer: true,
        pause: () => PauseSeance(
          statut: StatutPause.programmee,
          dureePrevueMinutes: 10,
          debutPrevuUtc: DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          ),
          proposerAUtc: DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          ),
          peutPiloter: true,
        ),
      );
      final d = t.salle.dynamique;
      await tester.pump(AppMouvement.masquageSalle);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(d.oui), findsOneWidget);
      expect(find.text(d.non), findsOneWidget);
      expect(opacite(tester), 1);
      await tester.pump(AppMouvement.propositionPause);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text(d.oui), findsNothing);
      expect(commandesVisibles(tester), isFalse);
      expect(opacite(tester), 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('reste pendant la fin', (WidgetTester tester) async {
      final SalleFin salle = await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: coupureDemo.subtract(const Duration(seconds: 50)),
        taille: const Size(740, 360),
        seul: false,
      );
      for (int i = 0; i < 12; i++) {
        await avancer(tester, salle, const Duration(seconds: 1));
      }
      expect(commandesVisibles(tester), isFalse);
      expect(opacite(tester), 1);
      await tester.pumpWidget(const SizedBox());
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
