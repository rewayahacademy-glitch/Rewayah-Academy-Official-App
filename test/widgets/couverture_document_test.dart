// La couverture d'un document sans image (idee M ; pilote, 24/12/2026 : « le
// même cadre à ornements que les livres, titre écrit dedans […] le titre long se
// coupe proprement sur trois lignes au plus puis s'abrège, il se lit dans les
// trois langues et en arabe de droite à gauche, et une couleur par type de
// document plutôt qu'au hasard »).

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/contenu_arabe.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couvertures_livres.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/theme/app_color_pair.dart';
import 'package:rewayah_academy/core/widgets/couverture_document.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';

import '../capture/outil_capture.dart';

/// Tous les types, le Coran a part : il a sa propre couverture.
final List<TypeRessource> _types = <TypeRessource>[
  for (final TypeRessource t in TypeRessource.values)
    if (t != TypeRessource.quran) t,
];

/// Des titres comme la direction en ecrit : courts, longs, tres longs, dans les
/// trois langues, avec un mot plus large que le cadre.
const List<String> _titres = <String>[
  'Lettres',
  'Les règles du tajwid',
  "L'essentiel des règles de la récitation pour bien commencer",
  "Le carnet de l'élève : tout ce qu'il faut savoir avant la première séance, "
      'expliqué pas à pas aux parents et aux enfants',
  'Letters and vowels, a first reading book for beginners',
  'Anticonstitutionnellement',
  'الحروف',
  'أحكام التجويد للمبتدئين',
  'كتاب القراءة الأوّل: الحروف والحركات والكلمات القصيرة مع تمارين يومية للأطفال '
      'والكبار في البيت وفي الدرس',
  'Leçon 3 : الحروف القمرية',
];

const List<double> _largeurs = <double>[110, 128, 160, 171, 240, 320];

double _contraste(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Future<void> _monter(
  WidgetTester tester,
  List<Widget> couvertures, {
  required double largeur,
  double texte = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  fixerVueCapture(tester, const Size(1200, 2400), 1);
  await tester.pumpWidget(
    hoteCapture(
      Directionality(
        textDirection: sens,
        child: Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              children: <Widget>[
                for (final Widget c in couvertures)
                  SizedBox(width: largeur, height: largeur * 4 / 3, child: c),
              ],
            ),
          ),
        ),
      ),
      echelleTexte: texte,
    ),
  );
  await tester.pump();
}

/// Le texte peint d'une couverture.
RenderParagraph _paragraphe(WidgetTester tester, Finder couverture) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: couverture, matching: find.byType(RichText)).last,
    );

/// Chaque mot sur une seule ligne, et les lignes comptees.
int _lignesSansMotCoupe(RenderParagraph p, String raison) {
  final String texte = p.text.toPlainText();
  final Set<int> lignes = <int>{};
  for (final RegExpMatch m in RegExp(r'\S+').allMatches(texte)) {
    final Set<int> hauts = <int>{
      for (final ui.TextBox b in p.getBoxesForSelection(
        TextSelection(baseOffset: m.start, extentOffset: m.end),
      ))
        ((b.top + b.bottom) / 2 / 4).round(),
    };
    expect(
      hauts.reduce(math.max) - hauts.reduce(math.min),
      lessThanOrEqualTo(1),
      reason: '$raison : « ${m[0]} » est coupe',
    );
    lignes.add(
      p.getOffsetForCaret(TextPosition(offset: m.start), Rect.zero).dy.round(),
    );
  }
  return lignes.length;
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  test('un cadre par sorte de document, et son nom porte son empreinte', () {
    for (final SorteDocument s in SorteDocument.values) {
      final File f = File('web/livres/${cadreDocument(s)}');
      expect(f.existsSync(), isTrue, reason: s.name);
      expect(
        f.path,
        endsWith(
          '/${s.name}-'
          '${md5.convert(f.readAsBytesSync()).toString().substring(0, 8)}.webp',
        ),
      );
      expect(f.lengthSync(), lessThan(60 * 1024), reason: 'une image legere');
    }
    expect(
      Directory('web/livres/cadres').listSync(),
      hasLength(SorteDocument.values.length),
    );
  });

  test('une couleur par sorte, jamais celle d un livre ; le titre s y lit a 5 '
      'pour 1 au moins', () {
    final Map<Color, String> vues = <Color, String>{};
    for (final (String, AppColorPair) c in <(String, AppColorPair)>[
      for (final CouvertureLivre l in CouvertureLivre.values)
        (l.name, CouvertureDocument.couleurDe(TypeRessource.lecon, l)),
      for (final SorteDocument s in SorteDocument.values)
        (
          s.name,
          CouvertureDocument.couleurDe(
            _types.firstWhere((TypeRessource t) => SorteDocument.de(t) == s),
          ),
        ),
    ]) {
      expect(vues, isNot(contains(c.$2.background)), reason: c.$1);
      vues[c.$2.background] = c.$1;
      expect(
        _contraste(c.$2.background, c.$2.onBackground),
        greaterThanOrEqualTo(5),
        reason: c.$1,
      );
    }
    for (final TypeRessource t in _types) {
      expect(
        CouvertureDocument.couleurDe(t),
        CouvertureDocument.couleurDe(
          _types.firstWhere(
            (TypeRessource u) => SorteDocument.de(u) == SorteDocument.de(t),
          ),
        ),
      );
    }
  });

  testWidgets('la couleur posee avant l image est celle de l image : rien ne '
      'saute quand elle arrive', (WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final (String chemin, Color fond) in <(String, Color)>[
        for (final CouvertureLivre l in CouvertureLivre.values)
          (
            l.image,
            CouvertureDocument.couleurDe(TypeRessource.lecon, l).background,
          ),
        for (final TypeRessource t in _types)
          (
            cadreDocument(SorteDocument.de(t)),
            CouvertureDocument.couleurDe(t).background,
          ),
      ]) {
        final ui.Codec codec = await ui.instantiateImageCodec(
          File('web/livres/$chemin').readAsBytesSync(),
        );
        final ui.Image image = (await codec.getNextFrame()).image;
        expect(image.width / image.height, 3 / 4, reason: chemin);
        final ByteData points = (await image.toByteData())!;
        // Le milieu de la bande d'un livre, le bas du cadre d'un document.
        final int x = image.width ~/ 2;
        final int y = (image.height * 0.759).round();
        final int i = (y * image.width + x) * 4;
        for (final (int lu, double voulu) in <(int, double)>[
          (points.getUint8(i), fond.r * 255),
          (points.getUint8(i + 1), fond.g * 255),
          (points.getUint8(i + 2), fond.b * 255),
        ]) {
          expect(lu, closeTo(voulu, 4), reason: chemin);
        }
      }
    });
  });

  for (final double largeur in _largeurs) {
    testWidgets('a ${largeur.toInt()} de large : trois lignes au plus, aucun '
        'mot coupe, dans le cadre, dans sa langue', (
      WidgetTester tester,
    ) async {
      for (final TextDirection sens in TextDirection.values) {
        await _monter(
          tester,
          <Widget>[
            for (final String t in _titres)
              CouvertureDocument(
                key: ValueKey<String>(t),
                titre: t,
                type: TypeRessource.pdf,
              ),
          ],
          largeur: largeur,
          sens: sens,
        );
        for (final String titre in _titres) {
          final String raison = '$titre, $largeur, ${sens.name}';
          final Finder c = find.byKey(ValueKey<String>(titre));
          final RenderParagraph p = _paragraphe(tester, c);
          final Rect carte = tester.getRect(c);
          final Rect mots = p.localToGlobal(Offset.zero) & p.size;
          expect(
            mots.left,
            greaterThanOrEqualTo(carte.left + largeur * 0.15 - 1),
            reason: raison,
          );
          expect(
            mots.right,
            lessThanOrEqualTo(carte.right - largeur * 0.15 + 1),
            reason: raison,
          );
          expect(
            mots.top,
            greaterThanOrEqualTo(carte.top + carte.height * 0.39),
            reason: '$raison : sous le medaillon',
          );
          expect(
            mots.bottom,
            lessThanOrEqualTo(carte.top + carte.height * 0.78),
            reason: '$raison : au-dessus de la guirlande',
          );
          expect(
            _lignesSansMotCoupe(p, raison),
            lessThanOrEqualTo(CouvertureDocument.lignes),
            reason: raison,
          );
          expect(
            p.textDirection,
            commenceParArabe(titre) ? TextDirection.rtl : TextDirection.ltr,
            reason: raison,
          );
          // Entier, ou ses premiers mots suivis de « … » : seulement quand il est
          // trop long pour trois lignes a la plus petite taille.
          final String peint = p.text.toPlainText();
          final double mot = titre
              .split(' ')
              .map((String m) => m.length)
              .reduce(math.max)
              .toDouble();
          if (titre.length < 57 && mot < 20) {
            expect(peint, titre, reason: '$raison : abrege sans besoin');
          }
          if (peint != titre) {
            expect(peint, endsWith('…'), reason: raison);
            final String debut = peint.substring(0, peint.length - 1).trim();
            expect(titre, startsWith(debut), reason: raison);
            expect(titre[debut.length], ' ', reason: '$raison : mot entame');
          }
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'un titre court est grand ; un titre de deux mots ou plus n a pas '
    'un petit mot seul a la fin',
    (WidgetTester tester) async {
      double taille(String titre) => _paragraphe(
        tester,
        find.byKey(ValueKey<String>(titre)),
      ).text.style!.fontSize!;
      const String balance = 'Les plus belles histoires du soir à';
      await _monter(tester, <Widget>[
        for (final String t in <String>['Lettres', _titres[3], balance])
          CouvertureDocument(
            key: ValueKey<String>(t),
            titre: t,
            type: TypeRessource.pdf,
          ),
      ], largeur: 171);
      expect(taille('Lettres'), greaterThan(taille(_titres[3]) * 1.5));
      // Pas plus petit que le nom d'un livre dans sa bande.
      expect(taille(_titres[3]), greaterThanOrEqualTo(171 * 0.067 - 0.01));
      final RenderParagraph p = _paragraphe(
        tester,
        find.byKey(const ValueKey<String>(balance)),
      );
      // La derniere ligne porte plus que « à ».
      final double derniere = p
          .getOffsetForCaret(
            const TextPosition(offset: balance.length),
            Rect.zero,
          )
          .dy;
      final double avantDernier = p
          .getOffsetForCaret(
            TextPosition(offset: balance.indexOf('soir')),
            Rect.zero,
          )
          .dy;
      expect(avantDernier, closeTo(derniere, 2));
    },
  );

  testWidgets('un nom de fichier se lit : il passe a la ligne apres ses signes, '
      'ou s abrege ; jamais minuscule', (WidgetTester tester) async {
    // Entier, ou abrege.
    const Map<String, bool> noms = <String, bool>{
      'Compte_rendu_reunion_parents.pdf': true,
      'Regles-du-tajwid-resume.v2.pdf': true,
      'شرح_الدرس_الأول_للأطفال.pdf': true,
      'Anticonstitutionnellement': true,
      'IMG_20261224_183045_HDR_version_finale_corrigee_relue_par_la_direction_'
              'de_l_academie.jpeg':
          false,
      'a8f5f167f44f4964e6c998dee827110c5e1f7a90': false,
      'Leçon 3 a8f5f167f44f4964e6c998dee827110c5e1f7a90': false,
    };
    for (final double largeur in _largeurs) {
      await _monter(tester, <Widget>[
        for (final String t in noms.keys)
          CouvertureDocument(
            key: ValueKey<String>(t),
            titre: t,
            type: TypeRessource.pdf,
          ),
      ], largeur: largeur);
      noms.forEach((String nom, bool entier) {
        final String raison = '$nom, $largeur';
        final Finder c = find.byKey(ValueKey<String>(nom));
        final RenderParagraph p = _paragraphe(tester, c);
        final Rect carte = tester.getRect(c);
        final Rect mots = p.localToGlobal(Offset.zero) & p.size;
        expect(
          mots.left,
          greaterThanOrEqualTo(carte.left + largeur * 0.15 - 1),
        );
        expect(mots.right, lessThanOrEqualTo(carte.right - largeur * 0.15 + 1));
        expect(mots.height, lessThanOrEqualTo(carte.height * 0.39));
        expect(
          p.text.style!.fontSize,
          greaterThanOrEqualTo(
            largeur * 0.067 * (nom == 'Anticonstitutionnellement' ? 0.75 : 1) -
                0.01,
          ),
          reason: raison,
        );
        // Ce qui se lit, sans les coupures invisibles.
        final String peint = p.text.toPlainText();
        final String lu = peint.replaceAll('\u200B', '');
        expect(lu, entier ? nom : endsWith('…'), reason: raison);
        if (!entier) {
          final String debut = lu.substring(0, lu.length - 1);
          expect(nom, startsWith(debut), reason: raison);
          expect(debut.length, greaterThan(12), reason: raison);
        }
        // Aucune ligne ne coupe un morceau.
        for (final RegExpMatch m in RegExp('[^ \u200B]+').allMatches(peint)) {
          final List<double> milieux = <double>[
            for (final ui.TextBox b in p.getBoxesForSelection(
              TextSelection(baseOffset: m.start, extentOffset: m.end),
            ))
              (b.top + b.bottom) / 2,
          ];
          expect(
            milieux.reduce(math.max) - milieux.reduce(math.min),
            lessThan(p.text.style!.fontSize! * 0.6),
            reason: '$raison : « ${m[0]} » est coupe',
          );
        }
      });
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('les retours a la ligne d un titre colle ne comptent pas', (
    WidgetTester tester,
  ) async {
    const List<String> titres = <String>[
      'Les règles du tajwid pour bien commencer',
      '\n Les règles\n\ndu\ttajwid\n pour   bien\r\ncommencer \n',
    ];
    await _monter(tester, <Widget>[
      for (final String t in titres)
        CouvertureDocument(
          key: ValueKey<String>(t),
          titre: t,
          type: TypeRessource.pdf,
        ),
    ], largeur: 171);
    final List<RenderParagraph> p = <RenderParagraph>[
      for (final String t in titres)
        _paragraphe(tester, find.byKey(ValueKey<String>(t))),
    ];
    expect(p[0].text.toPlainText(), titres[0]);
    expect(p[1].text.toPlainText(), titres[0]);
    expect(p[1].text.style!.fontSize, p[0].text.style!.fontSize);
    expect(p[1].size, p[0].size);
  });

  testWidgets('petite, elle n ecrit rien : la couleur et le signe ; sans titre '
      'non plus', (WidgetTester tester) async {
    await _monter(tester, <Widget>[
      for (final TypeRessource t in _types)
        CouvertureDocument(titre: 'Lettres', type: t),
    ], largeur: 64);
    expect(find.text('Lettres', findRichText: true), findsNothing);
    for (final TypeRessource t in _types) {
      expect(find.byIcon(CouvertureDocument.signeDe(t).repos), findsOneWidget);
    }
    await _monter(tester, const <Widget>[
      CouvertureDocument(titre: ' ', type: TypeRessource.pdf),
    ], largeur: 160);
    expect(find.byType(Icon), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la direction a depose une image : la couleur et le signe '
      'l attendent, sans cadre a charger ni titre', (
    WidgetTester tester,
  ) async {
    await _monter(tester, <Widget>[
      for (final TypeRessource t in _types)
        CouvertureDocument(titre: 'Lettres', type: t, aSonImage: true),
    ], largeur: 171);
    expect(find.byType(ImageDuSite), findsNothing);
    expect(find.text('Lettres', findRichText: true), findsNothing);
    for (final TypeRessource t in _types) {
      final Finder signe = find.byIcon(CouvertureDocument.signeDe(t).repos);
      expect(
        tester.getCenter(signe),
        within(
          distance: 1,
          from: tester.getCenter(
            find.ancestor(of: signe, matching: find.byType(CouvertureDocument)),
          ),
        ),
        reason: t.name,
      );
    }
  });

  testWidgets('l agrandissement des textes de la personne ne la deborde pas', (
    WidgetTester tester,
  ) async {
    double? avant;
    for (final double texte in <double>[1, 2]) {
      await _monter(
        tester,
        <Widget>[
          CouvertureDocument(titre: _titres[3], type: TypeRessource.pdf),
        ],
        largeur: 160,
        texte: texte,
      );
      final double hauteur = _paragraphe(
        tester,
        find.byType(CouvertureDocument),
      ).size.height;
      expect(hauteur, avant ?? hauteur);
      avant = hauteur;
    }
  });

  testWidgets('le livre qui arrive : sa couleur et son titre, ni cadre de '
      'document ni signe', (WidgetTester tester) async {
    await _monter(tester, const <Widget>[
      CouvertureDocument(
        titre: 'La prière',
        type: TypeRessource.lecon,
        livre: CouvertureLivre.priere,
      ),
    ], largeur: 160);
    expect(find.text('La prière', findRichText: true), findsOneWidget);
    expect(find.byType(Icon), findsNothing);
    expect(find.byType(ImageDuSite), findsNothing);
  });
}
