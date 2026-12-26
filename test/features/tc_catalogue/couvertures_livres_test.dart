// Les six couvertures dessinees : le bon livre a la bonne image, le nom dans la
// bande vide quand la carte est assez large, jamais sans l'image. Images avec
// CAPTURE_DIR : six livres, trois langues, telephone et ordinateur.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/contenu_arabe.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couvertures_livres.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/widgets/couverture_support.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';
import 'package:rewayah_academy/features/tc_catalogue/vignette_ressource.dart';

import '../../capture/outil_capture.dart';

String _id(int n) => 'c1a55e00-0000-4000-8000-${'$n'.padLeft(12, '0')}';

File _fichier(CouvertureLivre c) => File('web/livres/${c.image}');

ImageProvider _surLeDisque(String chemin) =>
    FileImage(File('web/livres/$chemin'));

/// Lit et decode les images avant l'ecran, a la taille ou il les demande : le
/// temps simule d'un test ne lit pas le disque.
Future<void> _lire(
  WidgetTester tester,
  Iterable<CouvertureLivre> livres,
  double pixels,
) => tester.runAsync(() async {
  for (final CouvertureLivre c in livres) {
    final Completer<void> lue = Completer<void>();
    ResizeImage(FileImage(_fichier(c)), width: ImageDuSite.palier(pixels))
        .resolve(ImageConfiguration.empty)
        .addListener(
          ImageStreamListener(
            (ImageInfo _, bool _) => lue.isCompleted ? null : lue.complete(),
            onError: (Object e, StackTrace? _) => lue.completeError(e),
          ),
        );
    await lue.future;
  }
});

/// Le titre du document, pas celui de sa couverture dessinee.
const String _titre = 'Le document';

Future<void> _monter(
  WidgetTester tester, {
  required double largeur,
  Iterable<CouvertureLivre> livres = CouvertureLivre.values,
  bool avecImage = true,
  ThemeMode theme = ThemeMode.light,
}) async {
  ImageDuSite.imageDesTests = avecImage ? _surLeDisque : null;
  addTearDown(() => ImageDuSite.imageDesTests = null);
  fixerVueCapture(tester, Size(largeur * 4 + 100, largeur * 3 + 40), 2);
  if (avecImage) await _lire(tester, livres, largeur * 2);
  await tester.pumpWidget(
    hoteCapture(
      Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: <Widget>[
                for (final CouvertureLivre c in livres)
                  SizedBox(
                    width: largeur,
                    child: VignetteRessource(
                      titre: _titre,
                      livre: c,
                      couverture: const CouvertureRessource(
                        type: TypeRessource.lecon,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      surcharges: const [],
      themeMode: theme,
    ),
  );
  await stabiliser(tester);
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('chaque livre a son image, et son nom porte son empreinte', () {
    for (final CouvertureLivre c in CouvertureLivre.values) {
      final File f = _fichier(c);
      expect(f.existsSync(), isTrue, reason: c.fichier);
      expect(
        c.fichier,
        contains(md5.convert(f.readAsBytesSync()).toString().substring(0, 8)),
      );
    }
    expect(
      Directory('web/livres/couvertures').listSync(),
      hasLength(CouvertureLivre.values.length),
    );
  });

  test('le service hors ligne ne les precharge pas', () {
    expect(
      utf8.decode(File('web/push_worker.js').readAsBytesSync()),
      contains("var RACINES_HORS = ['livres'];"),
    );
  });

  test('le Coran par son type, les cinq livres par leur identifiant, les '
      'autres documents sans couverture dessinee', () {
    CouvertureLivre? de(String id, [TypeRessource t = TypeRessource.lecon]) =>
        CouvertureLivre.de(id: id, type: t);
    expect(de('x', TypeRessource.quran), CouvertureLivre.moushaf);
    expect(de(_id(1)), CouvertureLivre.amma);
    expect(de(_id(5)), CouvertureLivre.invocations);
    expect(de(_id(6)), isNull);
    expect(de('x'), isNull);
  });

  test(
    'les six livres ont leurs mots dans la langue de la personne ; en '
    'francais, ceux du serveur ; tout autre document garde les siens',
    () async {
      for (final AppLocale langue in AppLocale.values) {
        await LocaleSettings.setLocale(langue);
        for (final CouvertureLivre c in CouvertureLivre.values) {
          final int? n = c.numero;
          final MotsDocument mots = motsDuDocument(
            id: n == null ? 'x' : _id(n),
            type: n == null ? TypeRessource.quran : TypeRessource.lecon,
            titre: 'Titre du serveur',
            description: 'Texte du serveur.',
          );
          final bool francais = langue == AppLocale.fr;
          final String raison = '$langue, ${c.name}';
          expect(mots.deLApplication, !francais, reason: raison);
          expect(mots.titre == 'Titre du serveur', francais, reason: raison);
          expect(
            mots.description == 'Texte du serveur.',
            francais && c != CouvertureLivre.moushaf,
            reason: raison,
          );
          // Le Coran dit son edition, a chacun comme a l'eleve.
          if (c == CouvertureLivre.moushaf) {
            expect(mots.description, t.apprendre.bibliotheque.coran.edition);
          }
          for (final String texte in <String>[mots.titre, mots.description!]) {
            expect(
              commenceParArabe(texte),
              langue == AppLocale.ar,
              reason: raison,
            );
          }
        }
        expect(
          motsDuDocument(id: 'x', type: TypeRessource.pdf, titre: 'Un livret'),
          (titre: 'Un livret', description: null, deLApplication: false),
        );
      }
    },
  );

  testWidgets('assez large : le nom est dans la bande, sur une ligne', (
    WidgetTester tester,
  ) async {
    await _monter(tester, largeur: 160);
    for (final CouvertureLivre c in CouvertureLivre.values) {
      final Finder nom = find.text(c.nom);
      expect(nom, findsOneWidget, reason: c.name);
      final Rect carte = tester.getRect(
        find.ancestor(of: nom, matching: find.byType(VignetteRessource)),
      );
      final Rect ecrit = tester.getRect(nom);
      expect(ecrit.left, greaterThanOrEqualTo(carte.left + 160 * 0.153 - 0.5));
      expect(ecrit.right, lessThanOrEqualTo(carte.left + 160 * 0.847 + 0.5));
      expect(
        ecrit.center.dy,
        closeTo(carte.top + carte.height * 0.759, 1),
        reason: c.name,
      );
    }
    expect(tester.takeException(), isNull);
  });

  test('de la grille a la liste, la meme image decodee : passer de l une a '
      'l autre ne la recharge pas', () {
    for (final double densite in <double>[1, 2, 3]) {
      final int liste = ImageDuSite.palier(64 * densite);
      // La largeur d'une couverture de la grille : telephone, tablette,
      // ordinateur.
      for (final double grille in <double>[128, 171, 240]) {
        if (grille * densite > 512) continue;
        expect(ImageDuSite.palier(grille * densite), liste);
      }
    }
  });

  testWidgets('petite carte : l image sans nom', (WidgetTester tester) async {
    await _monter(tester, largeur: 64);
    expect(find.byType(Image), findsNWidgets(CouvertureLivre.values.length));
    expect(find.text(CouvertureLivre.apprendre.nom), findsNothing);
  });

  testWidgets('sans image : la couverture par defaut, aucun nom pose dessus', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      largeur: 160,
      livres: <CouvertureLivre>[CouvertureLivre.apprendre],
      avecImage: false,
    );
    expect(find.text(_titre, findRichText: true), findsOneWidget);
    expect(
      find.text(CouvertureLivre.apprendre.nom, findRichText: true),
      findsNothing,
    );
  });

  testWidgets(
    'sur l etagere de la salle : la meme image ; un support a valider '
    'garde la couverture qui porte sa mention',
    (WidgetTester tester) async {
      ImageDuSite.imageDesTests = _surLeDisque;
      addTearDown(() => ImageDuSite.imageDesTests = null);
      Future<void> poser(String? mention) => tester.pumpWidget(
        hoteCapture(
          Center(
            child: SizedBox(
              width: 120,
              child: CouvertureSupport(
                titre: 'Coran',
                couverture: const CouvertureRessource.coran(),
                livre: CouvertureLivre.moushaf,
                mention: mention,
              ),
            ),
          ),
          surcharges: const [],
        ),
      );
      await poser(null);
      expect(find.byType(ImageLivre), findsOneWidget);
      await poser('À valider');
      expect(find.byType(ImageLivre), findsNothing);
    },
  );

  group('Capture : couvertures', skip: sautSansCapture, () {
    for (final AppLocale l in AppLocale.values) {
      testWidgets(l.languageCode, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(l));
        await _monter(tester, largeur: 171, theme: ThemeMode.dark);
        await capturer(tester, 'couvertures-${l.languageCode}');
      });
    }
  });
}
