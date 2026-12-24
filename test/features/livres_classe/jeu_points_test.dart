// Le jeu « Les points » : l'histoire de chaque age, les gestes, et chaque
// chose a sa place sur chaque appareil.
//
// Captures seulement avec CAPTURE_DIR.

import 'dart:async';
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
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_points_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/moteur_points.dart';
import 'package:rewayah_academy/features/livres_classe/scene_points.dart';

import '../../capture/outil_capture.dart';

/// Les ecrans : le telephone debout et couche, la tablette debout et couchee,
/// l'ordinateur.
const Map<String, (Size, EdgeInsets)> _ecrans = <String, (Size, EdgeInsets)>{
  'telephone': (Size(390, 844), EdgeInsets.only(top: 47, bottom: 34)),
  'petit': (Size(360, 640), EdgeInsets.only(top: 24)),
  'couche': (Size(844, 390), EdgeInsets.only(bottom: 21)),
  'tablette': (Size(820, 1180), EdgeInsets.only(top: 24, bottom: 20)),
  'tablette-couchee': (Size(1180, 820), EdgeInsets.only(top: 24, bottom: 20)),
  'ordinateur-1280': (Size(1280, 800), EdgeInsets.zero),
  'ordinateur-1440': (Size(1440, 900), EdgeInsets.zero),
};

FutureOr<bool> Function() _serveur = () => true;

List<Override> _surcharges() => <Override>[
  memoireLivresClasseProvider.overrideWithValue(
    MemoireLivresClasse(StockagePreferencesMemoire(), 'moi'),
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
}) async {
  final (Size taille, EdgeInsets marges) = _ecrans[ecran]!;
  fixerVueCapture(tester, taille, 1);
  tester.view.padding = FakeViewPadding(top: marges.top, bottom: marges.bottom);
  addTearDown(tester.view.resetPadding);
  await tester.pumpWidget(
    hoteCapture(
      JeuPointsPage(
        age: age,
        lecon: lecon,
        onRetour: () {},
        hasard: math.Random(7),
      ),
      surcharges: _surcharges(),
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

/// Glisse un point libre sur une lettre.
Future<void> _glisser(WidgetTester tester, int lettre, ZonePoints zone) async {
  final MoteurPoints m = _moteur(tester);
  final Offset origine = tester.getTopLeft(find.byType(ScenePoints));
  final int point = m.partie.libre!;
  final FormeLettre f = m.partie.formes[lettre];
  final int deja = m.partie.points(lettre, zone).length;
  final (double x, double y) = f.place(zone, deja + 1, deja);
  final TestGesture g = await tester.startGesture(
    origine + m.points[point].place,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 40));
  final Offset but = origine + m.lettres[lettre].point(x, y);
  final Offset de = origine + m.points[point].place;
  for (int i = 1; i <= 6; i++) {
    await g.moveTo(Offset.lerp(de, but, i / 6)!);
    await tester.pump(const Duration(milliseconds: 40));
  }
  await g.up();
  await tester.pump(const Duration(milliseconds: 40));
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

Future<void> _toucher(WidgetTester tester, Offset ou) async {
  await tester.tapAt(ou);
  await _passer(tester, 700);
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => _serveur = () => true);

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
  final Offset ailleurs = Offset(_ecrans[ecran]!.$1.width / 2, 150);
  int rang = 0;
  Future<void> photo(String nom) => _photo(
    tester,
    '${age.name}_${ecran}_${String.fromCharCode(97 + rang++)}_$nom',
  );
  Future<void> remplir(int i) async {
    final MoteurPoints m = _moteur(tester);
    final FormeLettre f = m.partie.formes[i];
    for (int k = m.partie.points(i, f.zone).length; k < f.nombre; k++) {
      await _glisser(tester, i, f.zone);
    }
    await _passer(tester, 480);
  }

  await photo('voir');
  await tester.tap(find.byKey(JeuPointsPage.vuKey));
  if (age == AgeLivre.enfants) {
    await _passer(tester, 1360);
    await photo('atchoum');
    await _passer(tester, 2200);
    await photo('louange');
    await _toucher(tester, ailleurs);
    await photo('reponse');
    await _toucher(tester, ailleurs);
    await photo('envoles');
    await _toucher(tester, ailleurs);
    await _passer(tester, 400);
    await photo('pareilles');
    await _toucher(tester, ailleurs);
    await photo('remettre');
    await _toucher(tester, ailleurs);
    await _passer(tester, 600);
    await photo('guide');
    for (int i = 0; i < 3; i++) {
      await remplir(i);
      if (i == 1) await photo('cest');
      await _passer(tester, 2200);
    }
    await _passer(tester, 2700);
    await _toucher(tester, ailleurs);
    await _toucher(tester, ailleurs);
    await photo('encore');
    await _toucher(tester, ailleurs);
  } else {
    await _passer(tester, 900);
    await photo('enlever');
    await _toucher(tester, ailleurs);
    await _passer(tester, 400);
    await photo('pareilles');
    await _toucher(tester, ailleurs);
    if (age == AgeLivre.adolescents) {
      await photo('remettre');
      await _toucher(tester, ailleurs);
    }
  }
  await _passer(tester, 700);
  await photo('seul');
  await _glisser(tester, 0, ZonePoints.dessus);
  await _passer(tester, 200);
  await photo('pas-encore');
  await _passer(tester, 900);
  await remplir(0);
  await remplir(1);
  await photo('juste');
  await remplir(2);
  await _passer(tester, 4200);
  await photo('fin');
}
