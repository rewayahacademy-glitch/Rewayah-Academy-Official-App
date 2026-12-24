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
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/theme/app_palette.dart';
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

import '../../capture/outil_capture.dart';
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
  'tablette-couchee': (Size(1180, 820), EdgeInsets.only(top: 24, bottom: 20)),
  'ordinateur-1280': (Size(1280, 800), EdgeInsets.zero),
  'ordinateur-1440': (Size(1440, 900), EdgeInsets.zero),
};

FutureOr<bool> Function() _serveur = () => true;
StockagePreferencesMemoire _appareil = StockagePreferencesMemoire();
int _retours = 0;

Traductions$livresClasse$jeuPoints$fr get _t => t.livresClasse.jeuPoints;

List<Override> _surcharges() => <Override>[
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
  String lecon = 'L2',
  double echelleTexte = 1,
  bool calme = false,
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
        onRetour: () => _retours++,
        hasard: math.Random(7),
      ),
      surcharges: _surcharges(),
      echelleTexte: echelleTexte,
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
  final Offset origine = tester.getTopLeft(find.byType(ScenePoints));
  final int point = m.partie.libre!;
  final FormeLettre f = m.partie.formes[lettre];
  final int deja = m.partie.points(lettre, zone).length;
  final (double x, double y) = f.place(zone, deja + 1, deja);
  final TestGesture g = await tester.startGesture(
    origine + m.points[point].place,
    kind: doigt ? PointerDeviceKind.touch : PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 40));
  final Offset but =
      origine +
      m.lettres[lettre].point(x, y) +
      (doigt ? Offset(0, m.plan.rayon + 14) : Offset.zero);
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

/// Un toucher sur la scene, loin des lettres : il passe la phrase.
Future<void> _toucher(WidgetTester tester) async {
  final Offset scene = tester.getTopLeft(find.byType(ScenePoints));
  await tester.tapAt(scene + Offset(_moteur(tester).plan.taille.width / 2, 90));
  await tester.pump(const Duration(milliseconds: 40));
}

/// Joue l'histoire jusqu'a ce que ce soit a l'eleve, sans aide.
Future<void> _jusquaSeul(WidgetTester tester) async {
  await tester.tap(find.byKey(JeuPointsPage.vuKey));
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
    // La louange et sa reponse passent seules, en arabe avec leurs voyelles.
    await _passer(tester, 1600);
    expect(_bulle(tester), '${_t.louange} ${HistoirePoints.louangeArabe}');
    expect(_parleur(tester), QuiPoints.bilal);
    await _passer(tester, 2900);
    expect(
      _bulle(tester),
      '${_t.enfant.reponse} ${HistoirePoints.reponseArabe}',
    );
    expect(_parleur(tester), QuiPoints.khadija);
    await _passer(tester, 2900);
    // Le reste attend l'enfant.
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
      expect(_bulle(tester), _t.cest(nom: nom));
      expect(_aToi(tester), isFalse);
      await _passer(tester, 1800);
    }

    // Il eternue encore ; cette fois, sans aide.
    expect(_bulle(tester), _t.atchoum);
    await _passer(tester, 2700);
    await _toucher(tester);
    await _toucher(tester);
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
          penche = math.max(penche, l.radians.abs());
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
        expect(penche, greaterThan(0.08), reason: 'elle dit non');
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
    for (int i = 0; i < 5; i++) {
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
    for (int i = 0; i < 3; i++) {
      await _toucher(tester);
    }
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
    await g.moveTo(origine + const Offset(200, 80));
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

  testWidgets('une lettre sans point : on le dit, et on n\'en met pas', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, lecon: 'L4');
    expect(_moteur(tester).partie.lettres, <String>['ج', 'ح', 'خ']);
    await tester.tap(find.byKey(JeuPointsPage.vuKey));
    await _passer(tester, 2700);
    for (int i = 0; i < 5; i++) {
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
    await _toucher(tester);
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
    for (int i = 0; i < 5; i++) {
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
            ('tout-petit', 'L2', 1),
            ('tout-petit', 'L2', 2),
            ('petit', 'L1', 1),
            ('telephone', 'L2', 1),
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
      await _toucher(tester);
      await _toucher(tester);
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
    expect(find.bySemanticsLabel('bâ, À renforcer. tâ. thâ'), findsOneWidget);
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
    expect(find.bySemanticsLabel('dâl. dhâl. khâ'), findsOneWidget);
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
    for (int i = 0; i < 5; i++) {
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
    await _toucher(tester);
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
      await tester.pump(const Duration(milliseconds: 200));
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

  group('images des autres lecons', skip: sautSansCapture, () {
    for (final String lecon in <String>[
      'L1',
      'L6',
      'L8',
      'L10',
      'L12',
      'L14',
    ]) {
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
          for (int i = 0; i < 5; i++) {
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
  await tester.tap(find.byKey(JeuPointsPage.vuKey));
  if (age == AgeLivre.enfants) {
    await _passer(tester, 1360);
    await photo('atchoum');
    await _passer(tester, 2200);
    await photo('louange');
    await suite();
    await photo('reponse');
    await suite();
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
    await suite();
    await suite();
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
  // Les deux boutons, entiers, dans leur place : l'un sur l'autre au telephone
  // debout, ailleurs sur une ligne.
  final PlanPoints plan = _moteur(tester).plan;
  final Rect place = plan.boutons
      .shift(tester.getTopLeft(find.byType(ScenePoints)))
      .inflate(1);
  final Rect rejouer = tester.getRect(find.byKey(JeuPointsPage.rejouerKey));
  final Rect fermer = tester.getRect(find.byKey(JeuPointsPage.fermerKey));
  for (final Rect r in <Rect>[rejouer, fermer]) {
    expect(place.contains(r.topLeft), isTrue, reason: '$r dans $place');
    expect(place.contains(r.bottomRight), isTrue, reason: '$r dans $place');
  }
  if (plan.boutonsEnColonne) {
    expect(rejouer.center.dx, moreOrLessEquals(fermer.center.dx, epsilon: 1));
    expect(rejouer.bottom, lessThan(fermer.top));
  } else {
    expect(rejouer.center.dy, moreOrLessEquals(fermer.center.dy, epsilon: 1));
  }
  await photo('fin');
}
