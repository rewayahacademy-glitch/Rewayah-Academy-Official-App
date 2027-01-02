// Le jeu « Les points » : l'histoire de chaque age, les gestes, et chaque
// chose a sa place sur chaque appareil.
//
// Captures seulement avec CAPTURE_DIR.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart' show InterfaceMode;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart'
    show DisqueRetour;
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/histoire_points.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_points_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/moteur_points.dart';
import 'package:rewayah_academy/features/livres_classe/peintre_page_livre.dart';
import 'package:rewayah_academy/features/livres_classe/personnages_points.dart';
import 'package:rewayah_academy/features/livres_classe/phare_points.dart';
import 'package:rewayah_academy/features/livres_classe/plan_points.dart';
import 'package:rewayah_academy/features/livres_classe/scene_points.dart';
import 'package:rewayah_academy/features/livres_classe/voix_du_jeu.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_lecteur_du_jeu.dart';
import '../../theme/support/lecteur_police.dart';

/// Les ecrans : le telephone debout et couche, la tablette debout et couchee,
/// l'ordinateur.
const Map<String, (Size, EdgeInsets)> _ecrans = <String, (Size, EdgeInsets)>{
  'telephone': (Size(390, 844), EdgeInsets.only(top: 47, bottom: 34)),
  'petit': (Size(360, 640), EdgeInsets.only(top: 24)),
  'tout-petit': (Size(320, 568), EdgeInsets.only(top: 20)),
  'couche': (Size(844, 390), EdgeInsets.only(bottom: 21)),
  'petit-couche': (Size(640, 360), EdgeInsets.zero),
  'tablette': (Size(820, 1180), EdgeInsets.only(top: 24, bottom: 20)),
  'tablette-768': (Size(768, 1024), EdgeInsets.only(top: 20)),
  'tablette-couchee': (Size(1180, 820), EdgeInsets.only(top: 24, bottom: 20)),
  'tablette-1024': (Size(1024, 768), EdgeInsets.only(top: 20)),
  'petite-tablette': (Size(600, 960), EdgeInsets.zero),
  // Relu le 25/12/2026 : un pliant ouvert, une tablette basse, avec les bandes
  // du systeme. « Revenir au livre » y entrait dans celle du bas.
  'pliant': (Size(673, 841), EdgeInsets.only(top: 24, bottom: 48)),
  'tablette-basse': (Size(600, 800), EdgeInsets.only(top: 24, bottom: 48)),
  'fenetre-basse': (Size(1280, 620), EdgeInsets.zero),
  'ordinateur-1280': (Size(1280, 800), EdgeInsets.zero),
  'ordinateur-1440': (Size(1440, 900), EdgeInsets.zero),
};

FutureOr<bool> Function() _serveur = () => true;
StockagePreferencesMemoire _appareil = StockagePreferencesMemoire();
int _retours = 0;

Traductions$livresClasse$jeuPoints$fr get _t => t.livresClasse.jeuPoints;

List<Override> _surcharges() => <Override>[
  lecteurDuJeuProvider.overrideWithValue(FauxLecteurDuJeu.new),
  memoireLivresClasseProvider.overrideWithValue(
    MemoireLivresClasse(_appareil, 'moi'),
  ),
  accesLivreClasseProvider.overrideWith(
    (Ref _, LivreClasse livre) async => _serveur(),
  ),
];

Future<void> _ouvrir(
  WidgetTester tester, {
  AgeLivre age = AgeLivre.enfants,
  String ecran = 'telephone',
  String lecon = 'L1',
  double echelleTexte = 1,
  bool calme = false,
  InterfaceMode interfaceMode = InterfaceMode.standard,
}) async {
  final (Size taille, EdgeInsets marges) = _ecrans[ecran]!;
  if (calme) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  fixerVueCapture(tester, taille, 1, zoneSure: marges);
  await tester.pumpWidget(
    hoteCapture(
      JeuPointsPage(
        age: age,
        lecon: lecon,
        jeu: JeuDuChapitre.points,
        onRetour: () => _retours++,
        hasard: math.Random(7),
      ),
      surcharges: _surcharges(),
      echelleTexte: echelleTexte,
      interfaceMode: interfaceMode,
    ),
  );
  await _passer(tester, 2500);
}

/// Le temps passe, image par image.
Future<void> _passer(WidgetTester tester, int ms) async {
  for (int t = 0; t < ms; t += 40) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

MoteurPoints _moteur(WidgetTester tester) =>
    tester.widget<ScenePoints>(find.byType(ScenePoints)).moteur;

/// Vrai quand les points se prennent.
bool _aToi(WidgetTester tester) =>
    tester.widget<ScenePoints>(find.byType(ScenePoints)).actif;

String? _lu(WidgetTester tester, Key cle) {
  final Finder ou = find.byKey(cle);
  if (ou.evaluate().isEmpty) return null;
  return tester
      .widgetList<Text>(find.descendant(of: ou, matching: find.byType(Text)))
      .map((Text x) => x.data ?? '')
      .join(' ');
}

/// Ce que dit la bulle.
String? _bulle(WidgetTester tester) => _lu(tester, BullePoints.cle);

/// Ce que demande la consigne.
String? _consigne(WidgetTester tester) => _lu(tester, ConsignePoints.cle);

/// Qui parle.
QuiPoints _parleur(WidgetTester tester) => tester
    .widgetList<PortraitPoints>(find.byType(PortraitPoints))
    .firstWhere((PortraitPoints p) => p.parle)
    .qui;

/// Glisse un point libre sur une lettre, a la souris ou au doigt (le point se
/// voit alors au-dessus du doigt).
Future<void> _glisser(
  WidgetTester tester,
  int lettre,
  ZonePoints zone, {
  bool doigt = false,
}) async {
  final MoteurPoints m = _moteur(tester);
  final FormeLettre f = m.partie.formes[lettre];
  final int deja = m.partie.points(lettre, zone).length;
  final (double x, double y) = f.place(zone, deja + 1, deja);
  await _porter(tester, m.lettres[lettre].point(x, y), doigt: doigt);
}

/// Porte un point libre jusqu'en [ou], sur la scene, et l'y lache.
Future<void> _porter(
  WidgetTester tester,
  Offset ou, {
  bool doigt = false,
}) async {
  final MoteurPoints m = _moteur(tester);
  final Offset origine = tester.getTopLeft(find.byType(ScenePoints));
  final int point = m.partie.libre!;
  final TestGesture g = await tester.startGesture(
    origine + m.points[point].place,
    kind: doigt ? PointerDeviceKind.touch : PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 40));
  final Offset but =
      origine + ou + (doigt ? Offset(0, m.plan.rayon + 14) : Offset.zero);
  final Offset de = origine + m.points[point].place;
  for (int i = 1; i <= 6; i++) {
    await g.moveTo(Offset.lerp(de, but, i / 6)!);
    await tester.pump(const Duration(milliseconds: 40));
  }
  await g.up();
  await tester.pump(const Duration(milliseconds: 40));
}

/// Remet tous les points de la lettre [i].
Future<void> _remplir(WidgetTester tester, int i, {bool doigt = false}) async {
  final MoteurPoints m = _moteur(tester);
  final FormeLettre f = m.partie.formes[i];
  for (int k = m.partie.points(i, f.zone).length; k < f.nombre; k++) {
    await _glisser(tester, i, f.zone, doigt: doigt);
  }
}

/// Un toucher sur la scene, loin des lettres : il passe la phrase. Le temps de
/// la lire : le second d'un double toucher, lui, ne compte pas.
Future<void> _toucher(WidgetTester tester) async {
  await _passer(tester, 440);
  final Offset scene = tester.getTopLeft(find.byType(ScenePoints));
  await tester.tapAt(scene + Offset(_moteur(tester).plan.taille.width / 2, 90));
  await tester.pump(const Duration(milliseconds: 40));
}

/// Joue l'histoire jusqu'a ce que ce soit a l'eleve, sans aide ; [vu] : il
/// regarde encore ses lettres.
Future<void> _jusquaSeul(WidgetTester tester, {bool vu = true}) async {
  if (vu) await tester.tap(find.byKey(JeuPointsPage.vuKey));
  for (int n = 0; n < 600; n++) {
    await _passer(tester, 200);
    if (!_aToi(tester)) {
      await _toucher(tester);
      continue;
    }
    final MoteurPoints m = _moteur(tester);
    if (m.arrangement != ArrangementPoints.seule) return;
    await _passer(tester, 600);
    await _remplir(tester, m.devant);
  }
  fail('l\'eleve n\'a jamais la main');
}

Future<void> _photo(WidgetTester tester, String nom) async {
  if (dossierCapture == null) return;
  final double densite = tester.view.devicePixelRatio;
  final Size taille = tester.view.physicalSize;
  final FakeViewPadding marges = tester.view.padding;
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = taille * 2
    ..padding = FakeViewPadding(top: marges.top * 2, bottom: marges.bottom * 2);
  await tester.pump();
  final OffsetLayer couche =
      tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final ui.Rect tout = Offset.zero & tester.view.physicalSize;
  final File fichier = File(cheminSortie(nom));
  await tester.runAsync(() async {
    final ui.Image image = await couche.toImage(tout);
    final ByteData? png = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    await fichier.parent.create(recursive: true);
    await fichier.writeAsBytes(png!.buffer.asUint8List());
  });
  tester.view
    ..devicePixelRatio = densite
    ..physicalSize = taille
    ..padding = marges;
  await tester.pump();
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(VoixDuJeu.sansVoix.clear);
  tearDown(
    () => expect(
      VoixDuJeu.sansVoix,
      isEmpty,
      reason: 'une phrase affichee que personne ne dit',
    ),
  );
  setUp(() {
    _serveur = () => true;
    _appareil = StockagePreferencesMemoire();
    _retours = 0;
  });

  testWidgets('un enfant : l\'eternuement, la main, puis seul ; le phare', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    // Il regarde aussi longtemps qu'il veut, et rien ne bouge sous son doigt.
    expect(_bulle(tester), _t.enfant.voir);
    expect(_parleur(tester), QuiPoints.bilal);
    await _passer(tester, 60000);
    await _toucher(tester);
    expect(_bulle(tester), _t.enfant.voir);
    expect(_aToi(tester), isFalse);
    expect(_moteur(tester).entieres, isTrue);

    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await tester.pump();
    expect(find.byKey(JeuPointsPage.vuKey), findsNothing);
    expect(_bulle(tester), _t.atchoum);
    expect(_moteur(tester).entieres, isTrue);
    await _passer(tester, 1200);
    // Les points sont partis : aucun n'est plus sur une lettre.
    final MoteurPoints m = _moteur(tester);
    expect(m.entieres, isFalse);
    expect(m.partie.total, 6);
    expect(<PosePoint?>[
      for (int i = 0; i < 6; i++) m.partie.pose(i),
    ], everyElement(isNull));
    // L'eternuement suffit a l'histoire : aucune invocation dans un jeu sans
    // les mots du directeur (pilote, 24/12/2026). Le reste attend l'enfant.
    await _passer(tester, 1600);
    for (final String phrase in <String>[
      _t.enfant.envoles,
      _t.enfant.pareilles,
      _t.enfant.remettre,
    ]) {
      expect(_bulle(tester), phrase);
      await _passer(tester, 20000);
      expect(_bulle(tester), phrase);
      // Au lecteur d'ecran : la phrase, une fois, dans son bouton.
      expect(find.bySemanticsLabel(RegExp(RegExp.escape(phrase))), findsOne);
      expect(find.bySemanticsLabel('$phrase ${t.commun.continuer}'), findsOne);
      await _toucher(tester);
    }

    // Une lettre a la fois : la consigne et la main. Le soleil, haut jusque-la,
    // descend un peu a chacune.
    expect(m.soleil, lessThan(0.05));
    double soleil = -1;
    for (final (int i, String aFaire, String nom) in <(int, String, String)>[
      (0, _t.poser.dessous1, 'bâ'),
      (1, _t.poser.dessus2, 'tâ'),
      (2, _t.poser.dessus3, 'thâ'),
    ]) {
      expect(_aToi(tester), isTrue);
      expect(m.arrangement, ArrangementPoints.seule);
      expect(m.devant, i);
      expect(_consigne(tester), '${_t.aToi} $aFaire');
      expect(m.geste, isNotNull, reason: 'la main montre');
      expect(m.soleil, greaterThan(soleil), reason: 'il descend');
      soleil = m.soleil;
      await _passer(tester, 900);
      await _remplir(tester, i, doigt: true);
      expect(
        _bulle(tester),
        _t.cest(
          bravo: i.isEven ? _t.enfant.bravo : _t.enfant.exactement,
          nom: nom,
        ),
      );
      expect(_aToi(tester), isFalse);
      await _passer(tester, 1800);
    }

    // Il eternue encore ; cette fois, sans aide.
    expect(_bulle(tester), _t.atchoum);
    await _passer(tester, 2700);
    expect(_bulle(tester), _t.enfant.encore);
    await _toucher(tester);
    expect(_aToi(tester), isTrue);
    expect(m.arrangement, ArrangementPoints.rangee);
    expect(m.geste, isNull);
    expect(_consigne(tester), '${_t.aToi} ${_t.enfant.consigne}');
    await _passer(tester, 800);
    expect(m.soleil, inExclusiveRange(soleil, 1));

    // Dans l'ordre qu'il veut.
    for (final (int i, String bravo) in <(int, String)>[
      (2, _t.enfant.bravo),
      (0, _t.enfant.exactement),
      (1, _t.enfant.oeil),
    ]) {
      await _remplir(tester, i, doigt: true);
      expect(_bulle(tester), bravo);
      expect(m.partie.finie(i), isTrue);
    }
    await _passer(tester, 2000);
    expect(m.soleil, greaterThan(0.9), reason: 'la nuit tombe');
    expect(find.byType(PharePoints), findsOneWidget);
    expect(_bulle(tester), '${_t.enfant.fin} ${_t.enfant.finTout}');
    expect(
      tester.widget<PharePoints>(find.byType(PharePoints)).resultat,
      <ResultatLettre>[
        (lettre: 'ب', sue: true),
        (lettre: 'ت', sue: true),
        (lettre: 'ث', sue: true),
      ],
    );
    expect(find.bySemanticsLabel('bâ. tâ. thâ'), findsOneWidget);

    // Rien n'est garde sur l'appareil.
    expect(_appareil.valeurs, isEmpty);
    await tester.tap(find.byKey(JeuPointsPage.fermerKey));
    expect(_retours, 1);
  });

  testWidgets('une erreur se corrige ; la lettre se note « A renforcer »', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    await _jusquaSeul(tester);
    final MoteurPoints m = _moteur(tester);

    // Le point du ba, dessus : non. Il rentre seul, la phrase reste.
    await _glisser(tester, 0, ZonePoints.dessus);
    expect(_bulle(tester), _t.enfant.place);
    expect(m.partie.points(0, ZonePoints.dessus), hasLength(1));
    expect(m.geste, isNull);
    await _passer(tester, 700);
    expect(m.partie.points(0, ZonePoints.dessus), isEmpty);
    expect(m.partie.libre, isNotNull);
    await _passer(tester, 5000);
    expect(_bulle(tester), _t.enfant.place);

    // Deux points au ta, du mauvais cote : le premier suffit pour le dire.
    await _glisser(tester, 1, ZonePoints.dessous);
    expect(_bulle(tester), _t.enfant.autre);
    await _passer(tester, 700);

    // La deuxieme fois, la main montre ; puis il le fait.
    await _glisser(tester, 0, ZonePoints.dessus);
    expect(m.geste, isNotNull);
    await _passer(tester, 700);
    await _remplir(tester, 0);
    expect(m.geste, isNull);
    expect(m.partie.finie(0), isTrue);
    await _remplir(tester, 1);
    await _remplir(tester, 2);
    await _passer(tester, 2000);
    expect(_bulle(tester), _t.enfant.finUne);
    expect(
      find.bySemanticsLabel('bâ, À renforcer. tâ, À renforcer. thâ'),
      findsOneWidget,
    );
  });

  testWidgets('au dernier point aussi, la main montre', (
    WidgetTester tester,
  ) async {
    // Kha est la derniere, et n'a qu'un point : mal pose, il n'en reste aucun
    // de libre, et la main ne venait jamais.
    for (final bool calme in <bool>[false, true]) {
      await _ouvrir(tester, lecon: 'L4', calme: calme);
      await _jusquaSeul(tester);
      await _passer(tester, 700);
      final MoteurPoints m = _moteur(tester);
      bool montre() => calme
          ? m.vise == (lettre: 2, zone: ZonePoints.dessus)
          : m.geste != null;
      await _remplir(tester, 0);
      for (int fois = 1; fois <= 2; fois++) {
        await _glisser(tester, 2, ZonePoints.dessous);
        expect(m.partie.libre, isNull);
        expect(montre(), fois == 2, reason: 'erreur $fois, calme $calme');
        await _passer(tester, 700);
        expect(m.partie.libre, 1);
      }
      if (!calme) {
        // Elle prend le point la ou il est rentre, et va au bon endroit.
        for (int k = 0; k < 80 && m.geste!.appui < 1; k++) {
          await tester.pump(const Duration(milliseconds: 40));
        }
        expect(m.geste!.bout, within(distance: 12, from: m.plan.maison(1)));
        final FormeLettre f = m.partie.formes[2];
        final (double x, double y) = f.place(ZonePoints.dessus, 1, 0);
        expect(
          m.geste!.vers(),
          within(distance: 1, from: m.lettres[2].point(x, y)),
        );
      }
      await _remplir(tester, 2);
      expect(m.partie.terminee, isTrue);
      await _passer(tester, 2000);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a la fin, ce qui est vrai : aucune, une, deux, puis toutes', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    await _jusquaSeul(tester);
    for (final (int ratees, String phrase) in <(int, String)>[
      (3, _t.enfant.finAucune),
      (2, _t.enfant.finUne),
      (1, _t.enfant.finDeux),
      (0, '${_t.enfant.fin} ${_t.enfant.finTout}'),
    ]) {
      final MoteurPoints m = _moteur(tester);
      for (int i = 0; i < 3; i++) {
        if (i < ratees) {
          final ZonePoints bonne = m.partie.formes[i].zone;
          await _glisser(
            tester,
            i,
            ZonePoints.values.firstWhere((ZonePoints z) => z != bonne),
          );
          await _passer(tester, 700);
        }
        await _remplir(tester, i);
      }
      await _passer(tester, 2000);
      expect(_bulle(tester), phrase);
      // Autant de fenetres allumees que la phrase le dit.
      expect(
        tester
            .widget<PharePoints>(find.byType(PharePoints))
            .resultat
            .where((ResultatLettre r) => r.sue),
        hasLength(3 - ratees),
      );
      if (ratees == 0) return;
      await tester.tap(find.byKey(JeuPointsPage.rejouerKey));
      await _passer(tester, 1200);
      expect(m.soleil, 0, reason: 'une autre partie, un autre jour');
      await _jusquaSeul(tester);
    }
  });

  testWidgets('un point qu\'on prend se voit pris : plus gros, son ombre '
      'dessous ; la souris le dit aussi', (WidgetTester tester) async {
    await _ouvrir(tester, age: AgeLivre.adolescents, ecran: 'ordinateur-1280');
    await _jusquaSeul(tester);
    await _passer(tester, 900);
    final MoteurPoints m = _moteur(tester);
    final Offset origine = tester.getTopLeft(find.byType(ScenePoints));
    final Finder scene = find.descendant(
      of: find.byType(ScenePoints),
      matching: find.byType(CustomPaint),
    );
    MouseCursor curseur() => tester
        .widget<MouseRegion>(
          find
              .descendant(
                of: find.byType(ScenePoints),
                matching: find.byType(MouseRegion),
              )
              .first,
        )
        .cursor;
    final double rayon = m.plan.rayon;
    final Color ombre = AppPaletteJeu.nuit.sol.background.withValues(
      alpha: 0.55,
    );
    PaintPattern peint(double r, Color c) =>
        paints..something((Symbol methode, List<dynamic> args) {
          if (methode != #drawCircle) return false;
          final double vu = args[1] as double;
          return (vu - r).abs() < 1 &&
              (args[2] as Paint).color.toARGB32() == c.toARGB32();
        });

    final TestGesture g = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await g.addPointer(location: Offset.zero);
    addTearDown(g.removePointer);
    // Au bord de sa cible de quarante-huit points, il se prend deja.
    await g.moveTo(origine + m.plan.maison(0) + const Offset(24, 0));
    await tester.pump();
    expect(curseur(), SystemMouseCursors.grab);
    expect(scene, isNot(peint(rayon * MoteurPoints.grossi, ombre)));
    await g.down(origine + m.plan.maison(0));
    await _passer(tester, 600);
    expect(curseur(), SystemMouseCursors.grabbing);
    expect(m.tenu, 0);
    expect(MoteurPoints.grossi, greaterThan(1.25));
    expect(scene, peint(rayon * MoteurPoints.grossi, ombre));
    await g.up();
    await _passer(tester, 800);
    expect(m.tenu, isNull);
    expect(scene, isNot(peint(rayon * MoteurPoints.grossi, ombre)));
    expect(m.points[0].taille.valeur, within(distance: 0.5, from: rayon));
  });

  testWidgets('un point porte jusqu\'au bord de l\'ecran reste entier, et ne '
      'tremble pas', (WidgetTester tester) async {
    for (final String ecran in <String>['telephone', 'ordinateur-1280']) {
      await _ouvrir(tester, age: AgeLivre.adolescents, ecran: ecran);
      await _jusquaSeul(tester);
      await _passer(tester, 900);
      final MoteurPoints m = _moteur(tester);
      final Offset origine = tester.getTopLeft(find.byType(ScenePoints));
      final Rect tout = Offset.zero & m.plan.taille;
      final TestGesture g = await tester.startGesture(
        origine + m.plan.maison(0),
        kind: ecran == 'telephone'
            ? PointerDeviceKind.touch
            : PointerDeviceKind.mouse,
      );
      for (final Offset coin in <Offset>[
        tout.topLeft + const Offset(1, 1),
        tout.bottomRight - const Offset(1, 1),
      ]) {
        await g.moveTo(origine + coin);
        await _passer(tester, 900);
        final Offset la = m.points[0].place;
        final Rect r = Rect.fromCircle(
          center: la,
          radius: m.points[0].taille.valeur,
        );
        expect(tout.expandToInclude(r), tout, reason: '$ecran, $coin');
        await _passer(tester, 200);
        expect(m.points[0].place, within(distance: 0.5, from: la));
      }
      await g.up();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('l\'eternuement : les points rebondissent, rien ne sort de '
      'l\'ecran', (WidgetTester tester) async {
    for (final String ecran in _ecrans.keys) {
      await _ouvrir(tester, ecran: ecran);
      final MoteurPoints m = _moteur(tester);
      final Rect tout = Offset.zero & m.plan.taille;
      await tester.tap(find.byKey(JeuPointsPage.vuKey));
      double plusHaut = double.infinity;
      for (int t = 0; t < 3000; t += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        for (final PointPoints p in m.points) {
          final Rect r = Rect.fromCircle(
            center: p.place,
            radius: p.taille.valeur,
          );
          expect(tout.expandToInclude(r), tout, reason: '$ecran, a $t ms');
          plusHaut = math.min(plusHaut, p.place.dy);
        }
        for (final LettrePoints l in m.lettres) {
          final Rect r = m.plan.cadre(
            m.partie.formes[l.rang],
            l.place,
            l.taille.valeur,
            juste: true,
          );
          expect(r.left, greaterThan(0), reason: '$ecran, a $t ms');
          expect(r.right, lessThan(tout.right), reason: '$ecran, a $t ms');
        }
      }
      expect(plusHaut, lessThan(m.plan.ligne), reason: 'ils se sont envoles');
      // Puis chacun attend a sa place.
      for (int i = 0; i < m.points.length; i++) {
        expect(
          m.points[i].place,
          within(distance: 6, from: m.plan.maison(i)),
          reason: ecran,
        );
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  // Relu le 25/12/2026 : « Ah… ah… atchoum ! » se lisait mal, des points
  // passaient dessus pendant une seconde.
  testWidgets('l\'eternuement : les points s\'envolent derriere la bulle', (
    WidgetTester tester,
  ) async {
    bool bulleDevant() {
      final List<Widget> dans = tester
          .widget<Stack>(
            find
                .ancestor(
                  of: find.byType(ScenePoints),
                  matching: find.byType(Stack),
                )
                .first,
          )
          .children;
      int rang(String cle) =>
          dans.indexWhere((Widget w) => w.key == ValueKey<String>(cle));
      return rang('jeu-points-parole') > rang('jeu-points-scene');
    }

    for (final String ecran in <String>['telephone', 'petite-tablette']) {
      await _ouvrir(tester, ecran: ecran);
      final MoteurPoints m = _moteur(tester);
      await tester.tap(find.byKey(JeuPointsPage.vuKey));
      int dessus = 0;
      for (int t = 0; t < 3000; t += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        if (_bulle(tester) != _t.atchoum) continue;
        final Rect mots = tester
            .getRect(find.byKey(BullePoints.cle))
            .shift(-tester.getTopLeft(find.byType(ScenePoints)));
        if (m.points.any(
          (PointPoints p) => mots.overlaps(
            Rect.fromCircle(center: p.place, radius: p.taille.valeur),
          ),
        )) {
          dessus++;
          expect(bulleDevant(), isTrue, reason: '$ecran, a $t ms');
        }
      }
      expect(dessus, isPositive, reason: '$ecran : aucun n\'est passe la');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('une lettre qui dit non ne sort pas de l\'ecran', (
    WidgetTester tester,
  ) async {
    for (final String ecran in <String>['petit', 'telephone', 'tablette']) {
      await _ouvrir(tester, ecran: ecran);
      await _jusquaSeul(tester);
      await _passer(tester, 700);
      final MoteurPoints m = _moteur(tester);
      for (final int bord in <int>[0, 2]) {
        final ZonePoints bonne = m.partie.formes[bord].zone;
        await _glisser(
          tester,
          bord,
          ZonePoints.values.firstWhere((ZonePoints z) => z != bonne),
        );
        double penche = 0;
        for (int k = 0; k < 40; k++) {
          await tester.pump(const Duration(milliseconds: 20));
          final LettrePoints l = m.lettres[bord];
          penche = math.max(penche, l.angle.valeur.abs());
          final Rect r = m.plan.cadre(
            m.partie.formes[bord],
            l.place,
            l.taille.valeur,
            juste: true,
          );
          expect(r.left, greaterThan(0), reason: '$ecran, lettre $bord');
          expect(
            r.right,
            lessThan(m.plan.taille.width),
            reason: '$ecran, lettre $bord',
          );
        }
        expect(penche, greaterThan(5), reason: 'elle dit non, en degres');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('une erreur pendant qu\'on lui montre ne compte pas', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await _passer(tester, 2700);
    for (int i = 0; i < 3; i++) {
      await _toucher(tester);
    }
    final MoteurPoints m = _moteur(tester);
    await _passer(tester, 900);
    await _glisser(tester, 0, ZonePoints.dessus);
    // La consigne reste, la main remontre ; pas de reproche.
    expect(_bulle(tester), isNull);
    expect(_consigne(tester), '${_t.aToi} ${_t.poser.dessous1}');
    expect(m.geste, isNotNull);
    await _passer(tester, 700);
    for (int i = 0; i < 3; i++) {
      await _remplir(tester, i);
      await _passer(tester, 2300);
    }
    await _passer(tester, 2700);
    await _toucher(tester);
    await _passer(tester, 700);
    expect(_aToi(tester), isTrue);
    // Seul, sa premiere erreur : on le lui dit, la main ne vient pas encore.
    await _glisser(tester, 0, ZonePoints.dessus);
    expect(_bulle(tester), _t.enfant.place);
    expect(m.geste, isNull);
    await _passer(tester, 700);
    for (int i = 0; i < 3; i++) {
      await _remplir(tester, i);
    }
    await _passer(tester, 2000);
    expect(find.bySemanticsLabel('bâ, À renforcer. tâ. thâ'), findsOneWidget);
  });

  testWidgets('un point lache a cote, repris, ou en trop', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    await _jusquaSeul(tester);
    await _passer(tester, 700);
    final MoteurPoints m = _moteur(tester);
    final Offset origine = tester.getTopLeft(find.byType(ScenePoints));

    // A cote : il rentre, sans un mot, et rien n'est note.
    final TestGesture g = await tester.startGesture(
      origine + m.points[0].place,
      kind: PointerDeviceKind.mouse,
    );
    await g.moveTo(origine + Offset(30, m.plan.zone.bottom - 10));
    await _passer(tester, 120);
    expect(m.tenu, 0);
    await g.up();
    await _passer(tester, 800);
    expect(m.tenu, isNull);
    expect(_bulle(tester), isNull);
    expect(m.points[0].place, within(distance: 2, from: m.plan.maison(0)));

    // Un des deux points du ta, puis il le reprend d'un toucher.
    await _glisser(tester, 1, ZonePoints.dessus);
    expect(m.partie.points(1, ZonePoints.dessus), <int>[0]);
    expect(_bulle(tester), isNull);
    await _passer(tester, 600);
    await tester.tapAt(origine + m.points[0].place);
    await tester.pump(const Duration(milliseconds: 40));
    expect(m.partie.points(1, ZonePoints.dessus), isEmpty);

    // Un toucher sur la lettre y pose le premier point libre.
    final (double x, double y) = m.partie.formes[0].dessous;
    await tester.tapAt(origine + m.lettres[0].point(x, y));
    await tester.pump(const Duration(milliseconds: 40));
    expect(m.partie.finie(0), isTrue);
    // Une lettre finie n'en prend plus, et garde le sien.
    await _passer(tester, 400);
    final int pose = m.partie.points(0, ZonePoints.dessous).single;
    await tester.tapAt(origine + m.lettres[0].point(x, y));
    await tester.pump(const Duration(milliseconds: 40));
    expect(m.partie.points(0, ZonePoints.dessous), <int>[pose]);
    expect(m.partie.sue(0), isTrue);
  });

  testWidgets('un point lache loin des lettres revient, et ne compte pas', (
    WidgetTester tester,
  ) async {
    for (final (String ecran, bool doigt) in <(String, bool)>[
      ('petit', true),
      ('petit', false),
      ('ordinateur-1280', false),
    ]) {
      await _ouvrir(tester, age: AgeLivre.adultes, ecran: ecran);
      await _jusquaSeul(tester);
      await _passer(tester, 900);
      final MoteurPoints m = _moteur(tester);
      // Au-dessus et au-dessous de chaque lettre, un peu plus loin que la place
      // de ses points : du mauvais cote comme du bon.
      for (int i = 0; i < 3; i++) {
        for (final ZonePoints z in ZonePoints.values) {
          final String quoi = '$ecran, lettre $i, ${z.name}, au doigt $doigt';
          final Rect place = m.placeDesPoints(i, z);
          final double air = m.plan.rayon * MoteurPoints.grossi + 4;
          final bool attendu = m.partie.attend((lettre: i, zone: z));
          await _porter(
            tester,
            z == ZonePoints.dessus
                ? place.topCenter - Offset(0, air)
                : place.bottomCenter + Offset(0, air),
            doigt: doigt,
          );
          expect(_bulle(tester), isNull, reason: quoi);
          expect(m.partie.sue(i) || !m.partie.finie(i), isTrue, reason: quoi);
          // Le doigt, lui, touche la bonne place : le point s'y pose.
          final bool pose = doigt && attendu && z == ZonePoints.dessus;
          expect(m.partie.points(i, z).length, pose ? 1 : 0, reason: quoi);
          if (pose) {
            await _passer(tester, 600);
            final int p = m.partie.points(i, z).single;
            await tester.tapAt(
              tester.getTopLeft(find.byType(ScenePoints)) + m.points[p].place,
            );
          }
          await _passer(tester, 700);
          expect(m.partie.libre, 0, reason: quoi);
        }
      }
      // Rien n'a compte : la partie finit comme du premier coup.
      for (int i = 0; i < 3; i++) {
        await _remplir(tester, i);
      }
      await _passer(tester, 2000);
      expect(_bulle(tester), '${_t.adulte.fin} ${_t.adulte.finTout}');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('un double toucher : le second ne passe pas ce qui vient '
      'd\'apparaitre', (WidgetTester tester) async {
    for (final AgeLivre age in AgeLivre.values) {
      await _ouvrir(tester, age: age);
      final MoteurPoints m = _moteur(tester);
      Future<void> deuxFois(Offset ou) async {
        await tester.tapAt(ou);
        await _passer(tester, 160);
        await tester.tapAt(ou);
        await _passer(tester, 160);
      }

      // « J'ai regarde » : ce qui suit reste a voir et a lire.
      await deuxFois(tester.getCenter(find.byKey(JeuPointsPage.vuKey)));
      expect(find.byKey(JeuPointsPage.vuKey), findsNothing);
      switch (age) {
        case AgeLivre.enfants:
          expect(_bulle(tester), _t.atchoum);
          expect(m.entieres, isTrue, reason: 'il n\'a pas encore eternue');
        case AgeLivre.adolescents:
          expect(_bulle(tester), _t.adolescent.enlever);
        case AgeLivre.adultes:
          expect(_bulle(tester), _t.adulte.enlever);
      }
      await _jusquaSeul(tester, vu: false);
      for (int i = 0; i < 3; i++) {
        await _remplir(tester, i);
      }
      await _passer(tester, 2500);
      // « Rejouer » : la ou il etait, il y a deja « J'ai regarde ».
      final Offset ou =
          tester.getRect(find.byKey(JeuPointsPage.rejouerKey)).bottomCenter -
          const Offset(0, 8);
      await deuxFois(ou);
      final Finder regarde = find.byKey(JeuPointsPage.vuKey);
      expect(tester.getRect(regarde).contains(ou), isTrue);
      expect(m.entieres, isTrue);
      // Le temps de lever le doigt, il repond.
      await _passer(tester, 200);
      await tester.tapAt(ou);
      await tester.pump(const Duration(milliseconds: 40));
      expect(regarde, findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('une lettre sans point : on le dit, et on n\'en met pas', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, lecon: 'L4');
    expect(_moteur(tester).partie.lettres, <String>['ج', 'ح', 'خ']);
    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await _passer(tester, 2700);
    for (int i = 0; i < 3; i++) {
      await _toucher(tester);
    }
    expect(_consigne(tester), '${_t.aToi} ${_t.poser.ventre1}');
    await _passer(tester, 800);
    await _remplir(tester, 0);
    await _passer(tester, 1800);
    expect(_aToi(tester), isFalse);
    expect(_bulle(tester), _t.sansPoint(nom: 'ḥâ'));
    await _toucher(tester);
    expect(_consigne(tester), '${_t.aToi} ${_t.poser.dessus1}');
    await _passer(tester, 800);
    await _remplir(tester, 2);
    await _passer(tester, 4600);
    await _toucher(tester);
    await _passer(tester, 700);
    expect(_aToi(tester), isTrue);
    await _glisser(tester, 1, ZonePoints.dessus);
    expect(_bulle(tester), _t.enfant.sansPoint);
    await _passer(tester, 700);
    await _remplir(tester, 0);
    await _remplir(tester, 2);
    await _passer(tester, 2000);
    expect(find.bySemanticsLabel('jîm. ḥâ, À renforcer. khâ'), findsOneWidget);
  });

  testWidgets('sans geste, la main revient ; elle ne presse jamais', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await _passer(tester, 2700);
    for (int i = 0; i < 3; i++) {
      await _toucher(tester);
    }
    final MoteurPoints m = _moteur(tester);
    expect(m.geste, isNotNull);
    await _passer(tester, 6500);
    expect(m.geste, isNull);
    await _passer(tester, 3000);
    expect(m.geste, isNotNull);
    // Prendre un point la fait partir.
    final Offset origine = tester.getTopLeft(find.byType(ScenePoints));
    final TestGesture g = await tester.startGesture(
      origine + m.points[0].place,
    );
    await tester.pump(const Duration(milliseconds: 40));
    expect(m.geste, isNull);
    await g.up();
    await tester.pump(const Duration(milliseconds: 40));
    // Une minute plus tard, rien n'a change : on l'attend.
    await _passer(tester, 60000);
    expect(m.devant, 0);
    expect(_consigne(tester), '${_t.aToi} ${_t.poser.dessous1}');
  });

  testWidgets(
    'la main qui montre se couche plutot que de couvrir la consigne',
    (WidgetTester tester) async {
      // Son dessin, au bout du doigt pres : jamais plus bas que ce que dit le
      // plan.
      await tester.runAsync(() async {
        final LivreLu d = LivreLu.depuisJson(
          jsonDecode(dessinsDuJeu) as Map<String, Object?>,
        );
        final ui.PictureRecorder trait = ui.PictureRecorder();
        final TextesPageLivre textes = TextesPageLivre();
        PeintrePageLivre(
          livre: d,
          page: d.page('', DessinJeu.main.index + 1),
          textes: textes,
        ).paint(Canvas(trait), Size(d.largeur, d.hauteur));
        final int l = d.largeur.ceil(), h = d.hauteur.ceil();
        final ui.Image image = await trait.endRecording().toImage(l, h);
        final ByteData peint = (await image.toByteData())!;
        image.dispose();
        textes.liberer();
        for (double a = 0; a <= math.pi / 4; a += math.pi / 36) {
          double bas = 0;
          for (int y = 0; y < h; y++) {
            for (int x = 0; x < l; x++) {
              if (peint.getUint8((y * l + x) * 4 + 3) < 40) continue;
              bas = math.max(
                bas,
                (y - 60) * math.cos(a) - (x - 120) * math.sin(a),
              );
            }
          }
          expect(bas, greaterThan(100));
          expect(
            PlanPoints.profondeurMain(a),
            inInclusiveRange(bas - 0.2, bas + 3),
          );
        }
      });
      for (final (String ecran, String lecon, double texte)
          in <(String, String, double)>[
            ('tout-petit', 'A', 1),
            ('tout-petit', 'A', 2),
            ('tout-petit', 'L2', 1),
            ('tablette-768', 'A', 1),
            ('telephone', 'L1', 1),
          ]) {
        await _ouvrir(tester, ecran: ecran, lecon: lecon, echelleTexte: texte);
        await tester.tap(find.byKey(JeuPointsPage.vuKey));
        final MoteurPoints m = _moteur(tester);
        bool dessous() =>
            m.arrangement == ArrangementPoints.seule &&
            m.partie.formes[m.devant].zone == ZonePoints.dessous;
        // Jusqu'a la lettre qui a son point dessous.
        for (int n = 0; n < 400 && !(_aToi(tester) && dessous()); n++) {
          await _passer(tester, 200);
          if (!_aToi(tester)) {
            await _toucher(tester);
          } else if (!dessous()) {
            await _passer(tester, 600);
            await _remplir(tester, m.devant);
          }
        }
        expect(dessous(), isTrue, reason: '$ecran, $lecon');
        bool posee = false;
        double couche = 0;
        for (int k = 0; k < 120 && !posee; k++) {
          await tester.pump(const Duration(milliseconds: 40));
          final GesteMontre g = m.geste!;
          posee = g.bout == g.vers();
          couche = g.angle;
        }
        expect(posee, isTrue);
        final double bas =
            tester.getTopLeft(find.byType(ScenePoints)).dy +
            m.geste!.bout.dy +
            PlanPoints.profondeurMain(couche) * m.plan.main;
        expect(
          bas,
          lessThanOrEqualTo(
            tester.getTopLeft(find.byKey(ConsignePoints.cle)).dy,
          ),
          reason: '$ecran, $lecon, texte x $texte',
        );
        // La ou elle a sa place, elle reste droite.
        expect(couche, ecran == 'telephone' ? 0 : greaterThan(0.3));
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('rejouer : les memes lettres, un autre ordre, sans la lecon', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    await _jusquaSeul(tester);
    for (int i = 0; i < 3; i++) {
      await _remplir(tester, i);
    }
    await _passer(tester, 2000);
    final MoteurPoints m = _moteur(tester);
    for (int partie = 0; partie < 3; partie++) {
      final List<String> avant = m.partie.lettres;
      await tester.tap(find.byKey(JeuPointsPage.rejouerKey));
      await _passer(tester, 2500);
      expect(m.partie.lettres, isNot(avant));
      expect(m.partie.lettres.toSet(), avant.toSet());
      expect(m.entieres, isTrue);
      expect(find.byType(PharePoints), findsNothing);
      expect(_bulle(tester), _t.enfant.voir);
      await tester.tap(find.byKey(JeuPointsPage.vuKey));
      await _passer(tester, 2700);
      // Pas de lettre une par une : droit a « sans aide ».
      expect(_bulle(tester), _t.enfant.encore);
      await _toucher(tester);
      await _passer(tester, 700);
      for (int i = 0; i < 3; i++) {
        await _remplir(tester, i);
      }
      await _passer(tester, 2000);
      expect(
        tester
            .widget<PharePoints>(find.byType(PharePoints))
            .resultat
            .map((ResultatLettre r) => r.lettre),
        m.partie.lettres,
      );
    }
  });

  testWidgets('un adolescent : Khadija les enleve, il les remet de memoire', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, age: AgeLivre.adolescents);
    expect(_bulle(tester), _t.adolescent.voir);
    expect(_parleur(tester), QuiPoints.khadija);
    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await _passer(tester, 400);
    expect(_moteur(tester).entieres, isFalse);
    for (final (QuiPoints qui, String phrase) in <(QuiPoints, String)>[
      (QuiPoints.khadija, _t.adolescent.enlever),
      (QuiPoints.bilal, _t.adolescent.pareilles),
      (QuiPoints.khadija, _t.adolescent.remettre),
    ]) {
      expect(_bulle(tester), phrase);
      expect(_parleur(tester), qui);
      await _toucher(tester);
    }
    expect(_consigne(tester), '${_t.aToi} ${_t.adolescent.consigne}');
    await _passer(tester, 700);
    await _glisser(tester, 0, ZonePoints.dessus);
    expect(_bulle(tester), _t.adolescent.place);
    await _passer(tester, 700);
    for (int i = 0; i < 3; i++) {
      await _remplir(tester, i);
      expect(_bulle(tester), isNull, reason: 'pas de bravo a chaque lettre');
      // Faite, une lettre n'a plus de place ou poser, au clavier non plus.
      expect(
        find.byKey(ValueKey<String>('jeu-points-dessus-$i')),
        findsNothing,
      );
      expect(
        find.byKey(ValueKey<String>('jeu-points-dessous-${i + 1}')),
        i < 2 ? findsOneWidget : findsNothing,
      );
    }
    await _passer(tester, 2000);
    expect(find.byType(PharePoints), findsNothing);
    expect(_bulle(tester), _t.adolescent.finDeux);
    expect(
      find.bySemanticsLabel(
        'bâ, un point dessous, À renforcer. tâ, deux points dessus. '
        'thâ, trois points dessus',
      ),
      findsOneWidget,
    );
    // Une autre partie, tout de suite.
    await tester.tap(find.byKey(JeuPointsPage.rejouerKey));
    await _passer(tester, 800);
    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await tester.pump();
    expect(_bulle(tester), _t.adolescent.enlever);
    await _passer(tester, 3000);
    expect(_aToi(tester), isTrue);
  });

  testWidgets('un adulte : on montre, on enleve, il remet ; vouvoye', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, age: AgeLivre.adultes, lecon: 'L5');
    expect(_bulle(tester), _t.adulte.voir);
    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await _passer(tester, 400);
    expect(_bulle(tester), _t.adulte.enlever);
    expect(_parleur(tester), QuiPoints.bilal);
    await _toucher(tester);
    // Dal, dhal, kha : ce n'est pas trois fois la meme forme.
    expect(_bulle(tester), _t.adulte.perdues);
    expect(_parleur(tester), QuiPoints.khadija);
    expect(_moteur(tester).arrangement, ArrangementPoints.rangee);
    await _toucher(tester);
    expect(_consigne(tester), '${_t.aVous} ${_t.adulte.consigne}');
    await _passer(tester, 700);
    for (int i = 0; i < 3; i++) {
      await _remplir(tester, i);
    }
    await _passer(tester, 2000);
    expect(_bulle(tester), '${_t.adulte.fin} ${_t.adulte.finTout}');
    expect(
      find.bySemanticsLabel(
        'dâl, sans point. dhâl, un point dessus. khâ, un point dessus',
      ),
      findsOneWidget,
    );
  });

  testWidgets('au lecteur d\'ecran : combien de points, et ou ; une lettre '
      'reussie s\'annonce', (WidgetTester tester) async {
    for (final (AgeLivre age, String lecon, String entieres, List<String> dites)
        in <(AgeLivre, String, String, List<String>)>[
          (
            AgeLivre.adolescents,
            'L1',
            'bâ, un point dessous. tâ, deux points dessus. '
                'thâ, trois points dessus',
            <String>[
              'bâ, un point dessous\u00a0: c\'est juste.',
              'tâ, deux points dessus\u00a0: c\'est juste.',
              'thâ, trois points dessus\u00a0: c\'est juste.',
            ],
          ),
          (
            AgeLivre.adultes,
            'L4',
            'jîm, un point dans son ventre. ḥâ, sans point. '
                'khâ, un point dessus',
            <String>[
              'jîm, un point dans son ventre\u00a0: c\'est juste.',
              'khâ, un point dessus\u00a0: c\'est juste.',
            ],
          ),
        ]) {
      await _ouvrir(tester, age: age, lecon: lecon);
      final MoteurPoints m = _moteur(tester);
      // On les regarde : tout se dit.
      expect(find.bySemanticsLabel(entieres), findsOneWidget);
      await _jusquaSeul(tester);
      // Sans leurs points : leurs noms seulement. Que l'une n'en ait pas, c'est
      // a lui de le savoir.
      final List<String> noms = m.partie.lettres.map(nomDe).toList();
      expect(find.bySemanticsLabel(noms.join('. ')), findsOneWidget);
      await _passer(tester, 700);
      tester.takeAnnouncements();
      final List<String> entendu = <String>[];
      for (int i = 0; i < 3; i++) {
        if (m.partie.formes[i].nombre == 0) continue;
        await _remplir(tester, i);
        entendu.addAll(
          tester.takeAnnouncements().map(
            (CapturedAccessibilityAnnouncement a) => a.message,
          ),
        );
        if (i == 0) {
          expect(
            find.bySemanticsLabel(
              <String>[lueDe(m.partie.lettres[0]), ...noms.skip(1)].join('. '),
            ),
            findsOneWidget,
          );
        }
      }
      expect(entendu, dites);
      await _passer(tester, 2000);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'ce qu\'on lit est devant les points ; pendant qu\'on joue, celui '
    'qu\'on porte est devant tout',
    (WidgetTester tester) async {
      List<Type> ordre() => tester
          .widgetList(
            find.byWidgetPredicate(
              (Widget w) => w is BullePoints || w is ScenePoints,
            ),
          )
          .map((Widget w) => w.runtimeType)
          .toList();
      await _ouvrir(tester);
      await tester.tap(find.byKey(JeuPointsPage.vuKey));
      await _passer(tester, 1400);
      expect(_bulle(tester), _t.atchoum);
      expect(ordre(), <Type>[ScenePoints, BullePoints]);
      // Un toucher sur cette phrase la passe, comme partout ailleurs.
      await tester.tapAt(tester.getCenter(find.byKey(BullePoints.cle)));
      await tester.pump(const Duration(milliseconds: 40));
      expect(_bulle(tester), _t.enfant.envoles);
      expect(ordre(), <Type>[ScenePoints, BullePoints]);
      // La meme partie, a lui de jouer : une reponse passe derriere sa main.
      await tester.pumpWidget(const SizedBox());
      await _ouvrir(tester);
      await _jusquaSeul(tester);
      await _remplir(tester, 0);
      await _passer(tester, 200);
      expect(_aToi(tester), isTrue);
      expect(_bulle(tester), isNotNull);
      expect(ordre(), <Type>[BullePoints, ScenePoints]);
    },
  );

  testWidgets('la nuit, aucune etoile pres du titre : elle se lirait comme un '
      'point ou une virgule', (WidgetTester tester) async {
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      for (final String ecran in _ecrans.keys) {
        await _ouvrir(tester, ecran: ecran);
        await _jusquaSeul(tester);
        for (int i = 0; i < 3; i++) {
          await _remplir(tester, i);
        }
        await _passer(tester, 2600);
        final Finder phare = find.byType(PharePoints);
        expect(phare, findsOneWidget);
        final Rect titre = tester
            .getRect(
              find.descendant(
                of: find.byType(DisqueRetour),
                matching: find.byType(Pressable),
              ),
            )
            .expandToInclude(
              find.byType(FittedBox).evaluate().isEmpty
                  ? Rect.zero
                  : tester.getRect(
                      find.descendant(
                        of: find.byType(FittedBox).first,
                        matching: find.byType(Column),
                      ),
                    ),
            );
        final Offset origine = tester.getTopLeft(phare);
        final Rect interdit = find.byType(FittedBox).evaluate().isEmpty
            ? tester.getRect(find.byType(DisqueRetour))
            : titre;
        int etoiles = 0;
        expect(
          find.descendant(of: phare, matching: find.byType(CustomPaint)),
          paints..everything((Symbol methode, List<dynamic> args) {
            if (methode != #drawCircle) return true;
            final double r = args[1] as double;
            if (r > 2.6) return true;
            etoiles++;
            final Offset ou = origine + (args[0] as Offset);
            return !interdit.inflate(3).contains(ou);
          }),
          reason: '${langue.name}, $ecran',
        );
        expect(etoiles, greaterThan(3), reason: '${langue.name}, $ecran');
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('en arabe, « الدرس 2 » tient sur une ligne, sur chaque ecran', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final String ecran in _ecrans.keys) {
      if (ecran.contains('couche') && !ecran.startsWith('tablette')) continue;
      for (final double texte in <double>[1, 2]) {
        await _ouvrir(tester, ecran: ecran, lecon: 'L4', echelleTexte: texte);
        final RenderParagraph p = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.textContaining('الدرس'),
            matching: find.byType(RichText),
          ),
        );
        expect(_lignes(p), 1, reason: '$ecran, texte x $texte');
        // Le numero se voit, sur la meme ligne que le mot.
        final int ou = p.text.toPlainText().indexOf('4');
        final List<ui.TextBox> numero = p.getBoxesForSelection(
          TextSelection(baseOffset: ou, extentOffset: ou + 1),
        );
        expect(numero, hasLength(1), reason: '$ecran, texte x $texte');
        expect(numero.single.right, greaterThan(numero.single.left));
        expect(numero.single.bottom, lessThanOrEqualTo(p.size.height + 4));
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('en arabe, le nom d\'une lettre ne donne pas la reponse', (
    WidgetTester tester,
  ) async {
    // « جيم » : le nom commence par la lettre, avec son point.
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      for (final AgeLivre age in AgeLivre.values) {
        await _ouvrir(tester, age: age, lecon: 'L4');
        final MoteurPoints m = _moteur(tester);
        expect(m.partie.lettres, <String>['ج', 'ح', 'خ']);
        expect(m.nommees, <int>{0, 1, 2}, reason: 'il regarde');
        await _jusquaSeul(tester);
        await _passer(tester, 700);
        if (langue != AppLocale.ar) {
          expect(m.nommees, <int>{0, 1, 2}, reason: langue.name);
          await tester.pumpWidget(const SizedBox());
          continue;
        }
        expect(m.nommees, isEmpty, reason: 'sans aide');
        // Juste : le nom revient, avec les points.
        await _remplir(tester, 0);
        expect(m.nommees, <int>{0});
        // Une erreur : qu'il cherche encore. A la deuxieme, la main montre.
        await _glisser(tester, 2, ZonePoints.dessous);
        expect(m.nommees, <int>{0});
        await _passer(tester, 700);
        await _glisser(tester, 2, ZonePoints.dessous);
        expect(m.geste, isNotNull);
        expect(m.nommees, <int>{0, 2});
        await _passer(tester, 700);
        // « Cette lettre n'a pas de point » : c'est dit.
        await _glisser(tester, 1, ZonePoints.dessus);
        expect(m.nommees, <int>{0, 1, 2});
        await tester.pumpWidget(const SizedBox());
        // Sans une erreur : la lettre sans point garde son secret jusqu'a la
        // fin, et tous les noms y sont.
        await _ouvrir(tester, age: age, lecon: 'L4');
        final MoteurPoints n = _moteur(tester);
        await _jusquaSeul(tester);
        await _remplir(tester, 0);
        expect(n.nommees, <int>{0});
        await _remplir(tester, 2);
        expect(n.nommees, <int>{0, 1, 2});
        await _passer(tester, 2500);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('moins d\'animations : rien ne bouge, tout se joue', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, calme: true);
    // Plus aucune image en attente : ni vagues, ni clins d'oeil.
    await tester.pumpAndSettle();
    final MoteurPoints m = _moteur(tester);
    // D'un bout a l'autre de la partie, meme quand un doigt porte un point :
    // la mer et les nuages restent ou ils sont ; le soleil ne glisse pas, il
    // change de place d'un coup ; aucun point ne grossit peu a peu.
    final Set<double> mer = <double>{}, soleil = <double>{};
    void noter() {
      mer.add(m.temps);
      soleil.add(m.soleil);
      expect(m.repos, isTrue);
    }

    m.addListener(noter);
    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1600));
    expect(m.points[0].place, m.plan.maison(0));
    for (int i = 0; i < 3; i++) {
      await _toucher(tester);
    }
    await tester.pumpAndSettle();
    // La main ne passe pas : la place s'eclaire.
    expect(m.geste, isNull);
    expect(m.vise, (lettre: 0, zone: ZonePoints.dessous));
    // L'ecran tourne : tout est a sa place des l'image suivante.
    final (Size couche, EdgeInsets marges) = _ecrans['couche']!;
    final (Size debout, EdgeInsets autour) = _ecrans['telephone']!;
    fixerVueCapture(tester, couche, 1, zoneSure: marges);
    await tester.pump();
    expect(m.plan.forme, FormePoints.telephoneCouche);
    expect(m.repos, isTrue);
    expect(m.points[0].place, m.plan.maison(0));
    fixerVueCapture(tester, debout, 1, zoneSure: autour);
    await tester.pumpAndSettle();
    for (int i = 0; i < 3; i++) {
      await _remplir(tester, i, doigt: true);
      await tester.pump(const Duration(milliseconds: 1800));
    }
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 1600));
    await _toucher(tester);
    await tester.pumpAndSettle();
    expect(m.vise, isNull);
    for (int i = 0; i < 3; i++) {
      await _remplir(tester, i, doigt: true);
    }
    m.removeListener(noter);
    expect(mer, <double>{0});
    expect(soleil, <double>{0, 0.18, 0.18 * 2, 0.18 * 3, 0.78, 1});
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();
    expect(_bulle(tester), '${_t.enfant.fin} ${_t.enfant.finTout}');
  });

  testWidgets('au clavier seul : la tabulation et Entree suffisent', (
    WidgetTester tester,
  ) async {
    await _ouvrir(
      tester,
      age: AgeLivre.adultes,
      ecran: 'ordinateur-1280',
      calme: true,
    );
    Future<void> allerA(String libelle) async {
      for (int i = 0; i < 20; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final BuildContext? ici = primaryFocus?.context;
        final Pressable? la = ici?.findAncestorWidgetOfExactType<Pressable>();
        if (la?.libelleSemantique == libelle) return;
      }
      fail('« $libelle » hors d\'atteinte au clavier');
    }

    Future<void> entree() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 500));
    }

    await allerA(_t.adulte.vu);
    await entree();
    await tester.pumpAndSettle();
    await allerA('${_t.adulte.enlever} ${t.commun.continuer}');
    await entree();
    await tester.pumpAndSettle();
    await allerA('${_t.adulte.pareilles} ${t.commun.continuer}');
    await entree();
    await tester.pumpAndSettle();
    await allerA(_t.zoneDessous(rang: 1, nom: 'bâ'));
    await entree();
    for (int i = 0; i < 2; i++) {
      await allerA(_t.zoneDessus(rang: 2, nom: 'tâ'));
      await entree();
    }
    for (int i = 0; i < 3; i++) {
      await allerA(_t.zoneDessus(rang: 3, nom: 'thâ'));
      await entree();
    }
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();
    expect(_bulle(tester), '${_t.adulte.fin} ${_t.adulte.finTout}');
  });

  testWidgets('l\'ecran tourne en pleine partie : rien n\'est perdu', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, ecran: 'tablette');
    await _jusquaSeul(tester);
    await _passer(tester, 700);
    final MoteurPoints m = _moteur(tester);
    await _remplir(tester, 0);
    await _glisser(tester, 1, ZonePoints.dessus);
    for (final String ecran in <String>[
      'tablette-couchee',
      'telephone',
      'couche',
      'tablette',
    ]) {
      final (Size taille, EdgeInsets marges) = _ecrans[ecran]!;
      fixerVueCapture(tester, taille, 1, zoneSure: marges);
      await _passer(tester, 1500);
      expect(tester.takeException(), isNull);
      expect(_moteur(tester), same(m));
      expect(m.partie.finie(0), isTrue);
      expect(m.partie.points(1, ZonePoints.dessus), hasLength(1));
      // Tout s'est remis a sa place, a la taille de cet ecran.
      expect(
        m.lettres[2].x.valeur,
        moreOrLessEquals(m.plan.lettre(2, 3).dx, epsilon: 1),
      );
      expect(m.lettres[2].taille.valeur, moreOrLessEquals(m.plan.em));
    }
  });

  testWidgets('pas ouvert, pas joignable, deja ouvert : la phrase juste', (
    WidgetTester tester,
  ) async {
    _serveur = () => false;
    await _ouvrir(tester);
    expect(find.byType(ScenePoints), findsNothing);
    expect(find.text(t.tc.bibliotheque.introuvable.message), findsOneWidget);
    await tester.tap(find.byKey(JeuPointsPage.retourKey));
    expect(_retours, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    _serveur = () => throw Exception('hors ligne');
    await _ouvrir(tester);
    expect(find.text(t.tc.bibliotheque.indisponible.message), findsOneWidget);
    expect(find.byType(ScenePoints), findsNothing);
    _serveur = () => true;
    await tester.tap(find.text(t.tc.bibliotheque.indisponible.action));
    await _passer(tester, 2500);
    expect(_bulle(tester), _t.enfant.voir);

    // Hors ligne, un livre deja ouvert sur cet appareil se joue.
    await tester.pumpWidget(const SizedBox.shrink());
    _serveur = () => throw Exception('hors ligne');
    await MemoireLivresClasse(
      _appareil,
      'moi',
    ).garderOuvert(LivreClasse.apprendre, ouvert: true);
    await _ouvrir(tester);
    expect(_bulle(tester), _t.enfant.voir);
  });

  // La partie entiere, avec une erreur, sur chaque ecran : aucun debordement.
  // Le texte agrandi et l'arabe prennent le plus de place.
  for (final (String nom, AgeLivre age, double texte, AppLocale langue)
      in <(String, AgeLivre, double, AppLocale)>[
        ('texte agrandi', AgeLivre.enfants, 2, AppLocale.fr),
        ('en arabe', AgeLivre.adultes, 1, AppLocale.ar),
        ('en anglais', AgeLivre.adolescents, 1.3, AppLocale.en),
        ('un enfant, en arabe', AgeLivre.enfants, 1, AppLocale.ar),
        ('un enfant, en anglais', AgeLivre.enfants, 1.3, AppLocale.en),
        ('texte agrandi, en arabe', AgeLivre.adolescents, 2, AppLocale.ar),
      ]) {
    for (final String ecran in _ecrans.keys) {
      testWidgets('rien ne deborde : $nom, $ecran', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        await _ouvrir(tester, ecran: ecran, age: age, echelleTexte: texte);
        await _raconter(tester, age, '${ecran}_${langue.name}');
        expect(tester.takeException(), isNull);
      });
    }
  }

  // Ses tailles viennent de l'ecran : l'Interface guidee n'y grossit pas les
  // boutons jusque sur les personnages.
  for (final String ecran in <String>[
    'tout-petit',
    'telephone',
    'couche',
    'tablette-1024',
  ]) {
    testWidgets('en Interface guidee, la meme scene : $ecran', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, ecran: ecran, interfaceMode: InterfaceMode.enfant);
      await _raconter(tester, AgeLivre.enfants, '${ecran}_guidee');
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(JeuPointsPage.rejouerKey)).height,
        lessThan(72),
      );
    });
  }

  test('chaque lettre du jeu a un nom, que les polices savent ecrire', () {
    Set<int> police(String fichier) =>
        LecteurPolice('assets/fonts/$fichier').couverture;
    // Un nom s'ecrit en Plus Jakarta Sans, ou dans l'arabe de l'interface.
    final Set<int> noms = police('PlusJakartaSans-Variable.ttf')
      ..addAll(police('NotoSansArabic-Variable.ttf'));
    final Set<int> phrases = <int>{...noms, ...police('DMSans-Variable.ttf')};
    void ecrit(String texte, Set<int> polices) {
      expect(texte, isNotEmpty);
      for (final int signe in texte.runes) {
        // Ils isolent un nom dans une phrase en arabe ; rien ne s'en dessine.
        if (signe == 0x2068 || signe == 0x2069) continue;
        expect(
          polices,
          contains(signe),
          reason: '« $texte » : ${String.fromCharCode(signe)}',
        );
      }
    }

    for (final AppLocale langue in AppLocale.values) {
      LocaleSettings.setLocaleSync(langue);
      for (final String l in formesDesLettres.keys) {
        ecrit(nomDe(l), noms);
        ecrit(_t.sansPoint(nom: nomDe(l)), phrases);
      }
    }
    LocaleSettings.setLocaleSync(AppLocale.fr);
    // Deux lettres d'un meme jeu n'ont jamais le meme nom.
    for (final String l in lettresDuJeu.values) {
      expect(l.split('').map(nomDe).toSet(), hasLength(3), reason: l);
    }
    expect(
      formesDesLettres.keys.map(nomDe).toSet(),
      hasLength(formesDesLettres.length),
    );
  });

  test('aucune invocation, aucun nom d\'Allah dans le jeu, sans les mots du '
      'directeur (pilote, 24/12/2026)', () {
    List<String> phrases(Object? noeud) => switch (noeud) {
      final String s => <String>[s],
      final Map<String, Object?> m => <String>[
        for (final Object? v in m.values) ...phrases(v),
      ],
      _ => <String>[],
    };
    for (final String langue in <String>['fr', 'en', 'ar']) {
      final Map<String, Object?> tout = jsonDecode(
        File('assets/i18n/$langue.i18n.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final List<String> jeu = phrases(
        (tout['livresClasse']! as Map<String, Object?>)['jeuPoints'],
      );
      expect(jeu.length, greaterThan(60), reason: langue);
      for (final String phrase in jeu) {
        final String nu = phrase.replaceAll(
          RegExp('[\u064b-\u065f\u0670]'),
          '',
        );
        expect(
          nu,
          isNot(
            matches(
              RegExp(
                'الله|لله|الحمد|سبحان|allah|hamd|louange|praise|mis[eé]ricorde',
                caseSensitive: false,
              ),
            ),
          ),
          reason: langue,
        );
      }
    }
  });

  group('images des autres lecons', skip: sautSansCapture, () {
    for (final String lecon in <String>['A', 'L6', 'L8', 'L10', 'L3', 'L11']) {
      for (final String ecran in <String>[
        'telephone',
        'couche',
        'tablette',
        'ordinateur-1280',
      ]) {
        testWidgets('$lecon, $ecran', (WidgetTester tester) async {
          await _ouvrir(tester, ecran: ecran, lecon: lecon);
          await _photo(tester, 'lecon_${ecran}_${lecon}_a');
          await tester.tap(find.byKey(JeuPointsPage.vuKey));
          await _passer(tester, 3400);
          for (int i = 0; i < 3; i++) {
            await _toucher(tester);
            await _passer(tester, 660);
          }
          await _passer(tester, 700);
          await _photo(tester, 'lecon_${ecran}_${lecon}_b');
        });
      }
    }
  });

  group('images', skip: sautSansCapture, () {
    for (final String ecran in _ecrans.keys) {
      for (final AgeLivre age in AgeLivre.values) {
        testWidgets('${age.name}, $ecran', (WidgetTester tester) async {
          await _ouvrir(tester, ecran: ecran, age: age);
          await _raconter(tester, age, ecran);
        });
      }
    }
  });
}

/// Joue la partie entiere, avec une erreur sur la premiere lettre, et prend une
/// image de chaque moment.
Future<void> _raconter(WidgetTester tester, AgeLivre age, String ecran) async {
  int rang = 0;
  Future<void> photo(String nom) => _photo(
    tester,
    '${age.name}_${ecran}_${String.fromCharCode(97 + rang++)}_$nom',
  );
  Future<void> suite([int ms = 660]) async {
    await _toucher(tester);
    await _passer(tester, ms);
  }

  await photo('voir');
  _boutonsEntiers(tester, <Key>[JeuPointsPage.vuKey]);
  await tester.tap(find.byKey(JeuPointsPage.vuKey));
  if (age == AgeLivre.enfants) {
    await _passer(tester, 1360);
    await photo('atchoum');
    await _passer(tester, 2200);
    await photo('envoles');
    await suite(1000);
    await photo('pareilles');
    await suite();
    await photo('remettre');
    await suite(1240);
    await photo('guide');
    for (int i = 0; i < 3; i++) {
      await _remplir(tester, i);
      await _passer(tester, 480);
      if (i == 1) await photo('cest');
      await _passer(tester, 2200);
    }
    await _passer(tester, 2700);
    await photo('encore');
    await suite();
  } else {
    await _passer(tester, 900);
    await photo('enlever');
    await suite(1000);
    await photo('pareilles');
    await suite();
    if (age == AgeLivre.adolescents) {
      await photo('remettre');
      await suite();
    }
  }
  await _passer(tester, 700);
  expect(_aToi(tester), isTrue);
  await photo('seul');
  await _glisser(tester, 0, ZonePoints.dessus);
  await _passer(tester, 200);
  await photo('pas-encore');
  await _passer(tester, 900);
  await _remplir(tester, 0);
  await _passer(tester, 480);
  await _remplir(tester, 1);
  await _passer(tester, 480);
  await photo('juste');
  await _remplir(tester, 2);
  await _passer(tester, 4700);
  // L'un sur l'autre au telephone debout, ailleurs sur une ligne.
  _boutonsEntiers(tester, <Key>[
    JeuPointsPage.rejouerKey,
    JeuPointsPage.fermerKey,
  ]);
  final Rect rejouer = tester.getRect(find.byKey(JeuPointsPage.rejouerKey));
  final Rect fermer = tester.getRect(find.byKey(JeuPointsPage.fermerKey));
  if (_moteur(tester).plan.boutonsEnColonne) {
    expect(rejouer.left, moreOrLessEquals(fermer.left, epsilon: 1));
    expect(rejouer.width, moreOrLessEquals(fermer.width, epsilon: 1));
    expect(rejouer.bottom, lessThan(fermer.top));
  } else {
    expect(rejouer.center.dy, moreOrLessEquals(fermer.center.dy, epsilon: 1));
  }
  await photo('fin');
}

/// Combien de lignes prend [p], celles qu'on ne voit pas comprises.
int _lignes(RenderParagraph p) {
  final TextStyle style = (p.text as TextSpan).style!;
  final double ligne = p.textScaler.scale(style.fontSize!) * style.height!;
  return (p.size.height / ligne).round();
}

/// Chaque bouton tient dans sa place, a la hauteur d'un doigt ; ses mots tiennent
/// sur une ligne : c'est le texte qui se resserre, jamais le bouton.
void _boutonsEntiers(WidgetTester tester, List<Key> cles) {
  final Rect place = _moteur(tester).plan.boutons
      .shift(tester.getTopLeft(find.byType(ScenePoints)))
      .inflate(1);
  for (final Key cle in cles) {
    final Rect r = tester.getRect(find.byKey(cle));
    expect(place.contains(r.topLeft), isTrue, reason: '$r dans $place');
    expect(place.contains(r.bottomRight), isTrue, reason: '$r dans $place');
    expect(r.height, greaterThanOrEqualTo(48), reason: '$cle : $r');
    expect(r.width, greaterThanOrEqualTo(48), reason: '$cle : $r');
    final RenderParagraph mots = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.byKey(cle), matching: find.byType(RichText)),
    );
    expect(_lignes(mots), 1, reason: '$cle : ses mots sur une ligne');
    // Sur une tablette, un ordinateur : au moins aussi gros qu'au telephone.
    final Size ecran = _moteur(tester).plan.taille;
    if (ecran.shortestSide >= 560) {
      final TextStyle style = (mots.text as TextSpan).style!;
      expect(
        mots.textScaler.scale(style.fontSize!),
        greaterThanOrEqualTo(16),
        reason: '$cle, sur ${ecran.width} x ${ecran.height}',
      );
    }
  }
}
