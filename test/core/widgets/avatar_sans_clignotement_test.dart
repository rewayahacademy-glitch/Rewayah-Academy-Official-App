// FLUIDITE-4 (directeur, 03/12/2026, video de son telephone, carte
// « A regarder ») : l'avatar passait par trois etats, la lettre, un cercle
// vide, puis la photo. Ces tests prouvent qu'il n'existe plus aucune image ou
// l'on ne voit ni les initiales ni la photo.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderView, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';

import '../../support/harnais.dart';

/// Une image dont le decodage arrive quand le test le decide.
class _ImageDifferee extends ImageProvider<_ImageDifferee> {
  _ImageDifferee({this.synchrone});

  final Completer<ImageInfo> completer = Completer<ImageInfo>();

  /// Une image deja en memoire : rendue des la premiere image.
  final ImageInfo? synchrone;

  @override
  Future<_ImageDifferee> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_ImageDifferee>(this);

  @override
  ImageStreamCompleter loadImage(_ImageDifferee key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(
        synchrone != null
            ? SynchronousFuture<ImageInfo>(synchrone!)
            : completer.future,
      );
}

Future<ui.Image> _image(WidgetTester tester) async =>
    (await tester.runAsync(() => createTestImage(width: 8, height: 8)))!;

/// Ce qu'on voit dans l'avatar a cette image : les initiales (en entier, non
/// masquees) et l'opacite de la photo peinte (0 si aucune photo n'est peinte).
({bool initiales, double photo}) _etat(WidgetTester tester) {
  final bool initiales = find.text('AM').evaluate().isNotEmpty;
  final Iterable<RawImage> images = tester.widgetList<RawImage>(
    find.byType(RawImage),
  );
  final bool peinte = images.any((RawImage r) => r.image != null);
  if (!peinte) return (initiales: initiales, photo: 0);
  final Iterable<FadeTransition> fondus = tester.widgetList<FadeTransition>(
    _fondusDeLAvatar,
  );
  final double opacite = fondus.isEmpty
      ? 1
      : fondus
            .map((FadeTransition f) => f.opacity.value)
            .reduce((double a, double b) => a * b);
  return (initiales: initiales, photo: opacite);
}

/// Vrai si l'arbre lu par le lecteur d'ecran contient [libelle].
bool _luParLeLecteur(WidgetTester tester, String libelle) {
  bool trouve = false;
  bool visiter(SemanticsNode noeud) {
    if (noeud.label.contains(libelle)) trouve = true;
    noeud.visitChildren(visiter);
    return !trouve;
  }

  for (final RenderView vue in tester.binding.renderViews) {
    final SemanticsNode? racine = vue.owner?.semanticsOwner?.rootSemanticsNode;
    if (racine != null) visiter(racine);
  }
  return trouve;
}

/// Les fondus poses DANS l'avatar (pas ceux de la route).
final Finder _fondusDeLAvatar = find.descendant(
  of: find.byType(AvatarTile),
  matching: find.byType(FadeTransition),
);

Widget _avatar(ImageProvider image) => hote(
  Center(
    child: AvatarTile(prenom: 'Amina Mansour', imageDeTest: image),
  ),
);

void main() {
  testWidgets(
    'decodage differe : a chaque image, les initiales ou la photo pleine ; '
    'jamais un cercle vide',
    (WidgetTester tester) async {
      final SemanticsHandle semantique = tester.ensureSemantics();
      final _ImageDifferee image = _ImageDifferee();
      await tester.pumpWidget(_avatar(image));
      final List<String> journal = <String>[];

      void verifier(String moment) {
        final ({bool initiales, double photo}) e = _etat(tester);
        journal.add(
          '$moment : initiales ${e.initiales}, '
          'photo ${e.photo.toStringAsFixed(2)}',
        );
        expect(
          e.initiales || e.photo >= 1,
          isTrue,
          reason: 'cercle vide a « $moment »',
        );
      }

      // Le telechargement et le decodage prennent du temps.
      for (int i = 0; i < 5; i++) {
        verifier('attente $i');
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(_etat(tester).initiales, isTrue);

      // La photo arrive : fondu au-dessus des initiales.
      final ui.Image decodee = await _image(tester);
      await tester.runAsync(() async {
        image.completer.complete(ImageInfo(image: decodee));
        await Future<void>.delayed(Duration.zero);
      });
      for (int i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        verifier('fondu $i');
        // Revue adverse de #829 (point 2) : pendant le fondu, les initiales
        // ne sont qu'un fond, le lecteur d'ecran ne lit pas « AM ».
        if (_etat(tester).photo > 0) {
          expect(_luParLeLecteur(tester, 'AM'), isFalse, reason: 'fondu $i');
        }
      }
      await tester.pumpAndSettle();
      verifier('fin');
      expect(_etat(tester).photo, 1);
      // Le fondu fini, la photo reste seule : plus de lettres dessous (une
      // photo transparente les laissait voir).
      expect(find.text('AM'), findsNothing);
      expect(_luParLeLecteur(tester, 'AM'), isFalse);
      semantique.dispose();
      debugPrint('FLUIDITE-4 apres :\n  ${journal.join('\n  ')}');
    },
  );

  testWidgets(
    'photo deja en memoire : affichee tout de suite, sans fondu ni initiales',
    (WidgetTester tester) async {
      final ui.Image decodee = await _image(tester);
      final _ImageDifferee image = _ImageDifferee(
        synchrone: ImageInfo(image: decodee),
      );
      await tester.pumpWidget(_avatar(image));
      final ({bool initiales, double photo}) e = _etat(tester);
      expect(e.photo, 1);
      expect(e.initiales, isFalse);
      expect(_fondusDeLAvatar, findsNothing);
    },
  );

  testWidgets('mouvement reduit : la photo remplace les initiales sans fondu', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final _ImageDifferee image = _ImageDifferee();
    await tester.pumpWidget(_avatar(image));
    expect(_etat(tester).initiales, isTrue);
    final ui.Image decodee = await _image(tester);
    await tester.runAsync(() async {
      image.completer.complete(ImageInfo(image: decodee));
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(_etat(tester).photo, 1);
  });

  testWidgets("une erreur de chargement rend le repli, jamais l'erreur", (
    WidgetTester tester,
  ) async {
    final _ImageDifferee image = _ImageDifferee();
    await tester.pumpWidget(_avatar(image));
    await tester.runAsync(() async {
      image.completer.completeError(StateError('reseau'));
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(_etat(tester).initiales, isTrue);
    expect(tester.takeException(), isNull);
  });

  // Revue adverse de #829 (pilote, 04/12/2026) : un element d'AvatarTile
  // reutilise pour une autre personne (liste sans cle, apres un filtre ou une
  // recherche) gardait le visage de la precedente sous le nouveau nom, jusqu'au
  // decodage de la nouvelle photo.
  testWidgets(
    'meme element, autre personne : ses initiales, jamais le visage de la '
    'precedente',
    (WidgetTester tester) async {
      final ui.Image visageA = await _image(tester);
      final _ImageDifferee photoA = _ImageDifferee(
        synchrone: ImageInfo(image: visageA),
      );
      await tester.pumpWidget(
        hote(
          Center(
            child: AvatarTile(prenom: 'Amina Mansour', imageDeTest: photoA),
          ),
        ),
      );
      expect(_etat(tester).photo, 1);

      // Le meme element montre maintenant Bilal, dont la photo est lente.
      final _ImageDifferee photoB = _ImageDifferee();
      await tester.pumpWidget(
        hote(
          Center(
            child: AvatarTile(prenom: 'Bilal Karim', imageDeTest: photoB),
          ),
        ),
      );
      for (int i = 0; i < 5; i++) {
        final bool visageAPeint = tester
            .widgetList<RawImage>(find.byType(RawImage))
            .any(
              (RawImage r) => r.image != null && r.image!.isCloneOf(visageA),
            );
        expect(
          visageAPeint,
          isFalse,
          reason: 'le visage d Amina sous le nom de Bilal (image $i)',
        );
        expect(find.text('BK'), findsOneWidget, reason: 'image $i');
        await tester.pump(const Duration(milliseconds: 50));
      }
    },
  );

  test('memeObjetPhoto : une nouvelle signature est le meme objet, une autre '
      'cle est un autre objet', () {
    const String base = 'https://r2.example.test/photos/eleve-12.jpg';
    expect(
      memeObjetPhoto(const NetworkImage('$base?X-Amz-Signature=aa&exp=1')),
      memeObjetPhoto(const NetworkImage('$base?X-Amz-Signature=bb&exp=2')),
    );
    expect(
      memeObjetPhoto(const NetworkImage('$base?X-Amz-Signature=aa')),
      isNot(
        memeObjetPhoto(
          const NetworkImage(
            'https://r2.example.test/photos/eleve-13.jpg?X-Amz-Signature=aa',
          ),
        ),
      ),
    );
  });
}
