// Le moteur des documents : un PDF lisible (entete, table des objets, taille
// exacte en millimetres, pixels sans perte), la compression de secours relue par
// un vrai zlib, et une page peinte hors de l'ecran.

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/compression.dart';
import 'package:rewayah_academy/core/documents/ecrivain_pdf.dart';
import 'package:rewayah_academy/core/documents/format_page.dart';
import 'package:rewayah_academy/core/documents/rendu_hors_ecran.dart';

/// Une image d'essai : un aplat et du bruit.
Uint8List _pixels(int l, int h, {int graine = 7}) {
  final Random r = Random(graine);
  return Uint8List.fromList(<int>[
    for (int y = 0; y < h; y++)
      for (int x = 0; x < l; x++)
        ...(x < l ~/ 2
            ? const <int>[0x86, 0x52, 0xE6]
            : <int>[r.nextInt(256), r.nextInt(256), r.nextInt(256)]),
  ]);
}

/// Le fichier lu octet pour octet comme du latin-1 : les positions tiennent.
String _lire(Uint8List pdf) => latin1.decode(pdf);

/// Les places des objets, lues dans la table finale.
List<int> _table(String t) {
  final int debut = int.parse(
    RegExp(r'startxref\n(\d+)\n%%EOF\n$').firstMatch(t)!.group(1)!,
  );
  expect(t.substring(debut, debut + 5), 'xref\n');
  return <int>[
    for (final RegExpMatch m in RegExp(
      r'^(\d{10}) 00000 n $',
      multiLine: true,
    ).allMatches(t.substring(debut)))
      int.parse(m.group(1)!),
  ];
}

/// Les pixels d'une image du PDF, une fois decompresses et le predicteur defait.
Uint8List _relire(Uint8List pdf, int place, int largeur) {
  final String t = _lire(pdf);
  final int longueur = int.parse(
    RegExp(r'/Length (\d+) >>').firstMatch(t.substring(place))!.group(1)!,
  );
  final int debut = t.indexOf('stream\n', place) + 7;
  final List<int> brut = zlib.decode(pdf.sublist(debut, debut + longueur));
  final int parLigne = largeur * 3;
  final Uint8List sortie = Uint8List(brut.length ~/ (parLigne + 1) * parLigne);
  for (int y = 0; y * parLigne < sortie.length; y++) {
    expect(brut[y * (parLigne + 1)], 2, reason: 'predicteur de la ligne $y');
    for (int x = 0; x < parLigne; x++) {
      final int haut = y == 0 ? 0 : sortie[(y - 1) * parLigne + x];
      sortie[y * parLigne + x] =
          (brut[y * (parLigne + 1) + 1 + x] + haut) & 0xFF;
    }
  }
  return sortie;
}

void main() {
  group('Le PDF', () {
    late Uint8List pdf;
    final Uint8List recto = _pixels(24, 15);
    final Uint8List verso = _pixels(24, 15, graine: 8);

    setUpAll(() async {
      pdf = await ecrirePdf(
        titre: 'Carte de membre, بطاقة العضوية',
        langue: 'fr',
        creeLe: DateTime.utc(2026, 12, 22, 9, 5),
        pages: <PagePdf>[
          for (final Uint8List rvb in <Uint8List>[recto, verso])
            PagePdf(
              largeurMm: FormatPage.carte.largeurMm,
              hauteurMm: FormatPage.carte.hauteurMm,
              largeur: 24,
              hauteur: 15,
              rvb: rvb,
            ),
        ],
      );
    });

    test('commence et finit comme un PDF, et se declare binaire', () {
      final String t = _lire(pdf);
      expect(t, startsWith('%PDF-1.7\n%'));
      expect(pdf.sublist(10, 14).every((int o) => o > 127), isTrue);
      expect(t, endsWith('%%EOF\n'));
    });

    test('la table dit la place exacte de chaque objet', () {
      final String t = _lire(pdf);
      final List<int> places = _table(t);
      expect(places, hasLength(3 + 2 * 3));
      for (int i = 0; i < places.length; i++) {
        expect(t.substring(places[i]), startsWith('${i + 1} 0 obj\n'));
      }
      expect(t, contains('/Size ${places.length + 1} /Root 1 0 R /Info 3 0 R'));
      expect(t, contains('/Count 2 /Kids [4 0 R 7 0 R]'));
    });

    test('chaque page mesure 85,6 x 54 mm, au millieme de millimetre', () {
      final Iterable<RegExpMatch> boites = RegExp(
        r'/MediaBox \[0 0 ([\d.]+) ([\d.]+)\]',
      ).allMatches(_lire(pdf));
      expect(boites, hasLength(2));
      for (final RegExpMatch b in boites) {
        expect(double.parse(b.group(1)!) / 72 * 25.4, closeTo(85.6, 0.001));
        expect(double.parse(b.group(2)!) / 72 * 25.4, closeTo(54, 0.001));
      }
      // L'image remplit la page, et l'impression garde la taille reelle.
      expect(_lire(pdf), contains('q 242.6457 0 0 153.0709 0 0 cm /I Do Q'));
      expect(_lire(pdf), contains('/PrintScaling /None'));
    });

    test('les pixels ressortent intacts', () {
      final List<int> places = _table(_lire(pdf));
      expect(_relire(pdf, places[5], 24), recto);
      expect(_relire(pdf, places[8], 24), verso);
    });

    test('le titre garde l\'arabe, la date est en temps universel', () {
      final String t = _lire(pdf);
      final String hexa = RegExp(r'/Title <([0-9A-F]+)>')
          .firstMatch(t)!
          .group(1)!;
      expect(
        String.fromCharCodes(<int>[
          for (int i = 4; i < hexa.length; i += 4)
            int.parse(hexa.substring(i, i + 4), radix: 16),
        ]),
        'Carte de membre, بطاقة العضوية',
      );
      expect(t, contains('/CreationDate (D:20261222090500Z)'));
      expect(t, contains('/Lang (fr)'));
    });

    test('refuse un document vide ou une image a la mauvaise taille', () {
      expect(
        ecrirePdf(
          pages: const <PagePdf>[],
          titre: 't',
          langue: 'fr',
          creeLe: DateTime.utc(2026),
        ),
        throwsArgumentError,
      );
      expect(
        ecrirePdf(
          pages: <PagePdf>[
            PagePdf(
              largeurMm: 10,
              hauteurMm: 10,
              largeur: 4,
              hauteur: 4,
              rvb: Uint8List(5),
            ),
          ],
          titre: 't',
          langue: 'fr',
          creeLe: DateTime.utc(2026),
        ),
        throwsArgumentError,
      );
    });
  });

  test('la compression de secours se relit avec un vrai zlib', () {
    final Random r = Random(3);
    final Map<String, Uint8List> cas = <String, Uint8List>{
      'vide': Uint8List(0),
      'un octet': Uint8List.fromList(<int>[200]),
      'toutes les longueurs de repetition': Uint8List.fromList(<int>[
        for (int n = 1; n <= 600; n++)
          for (int i = 0; i < n; i++) n & 0xFF,
      ]),
      'bruit': Uint8List.fromList(<int>[
        for (int i = 0; i < 40000; i++) r.nextInt(256),
      ]),
      'aplat': Uint8List(500000),
    };
    cas.forEach((String nom, Uint8List octets) {
      expect(zlib.decode(compresserZlibPur(octets)), octets, reason: nom);
    });
    expect(compresserZlibPur(cas['aplat']!).length, lessThan(5000));
  });

  testWidgets(
    'une page se peint hors de l\'ecran, a sa taille et sur du blanc',
    (WidgetTester tester) async {
      await tester.runAsync(() async {
        final PagePeinte page = await peindrePageHorsEcran(
          const Align(
            alignment: AlignmentDirectional.topStart,
            child: SizedBox(
              width: 10,
              height: 10,
              child: ColoredBox(color: Color(0xFF110E20)),
            ),
          ),
          taille: const Size(40, 20),
          echelle: 2,
          sens: TextDirection.rtl,
        );
        expect((page.largeur, page.hauteur), (80, 40));
        final Uint8List rvb = await page.enRvb();
        expect(rvb.sublist(0, 3), <int>[
          255,
          255,
          255,
        ], reason: 'blanc a gauche');
        expect(rvb.sublist(79 * 3, 80 * 3), <int>[
          0x11,
          0x0E,
          0x20,
        ], reason: 'le debut de ligne est a droite en arabe');
        expect((await page.enPng()).sublist(1, 4), ascii.encode('PNG'));
        page.fermer();
      });
      // Rien n'est monte a l'ecran.
      expect(find.byType(ColoredBox), findsNothing);
    },
  );

  test('un texte de 6 points tient sa taille sur la carte', () {
    expect(FormatPage.carte.texte(6), closeTo(21.17, 0.01));
    for (final FormatPage f in <FormatPage>[FormatPage.carte, FormatPage.a4]) {
      for (final double ppp in <double>[127, 300, 600]) {
        final double e = f.echellePour(ppp);
        expect(e * f.unitesParMm * 25.4, greaterThanOrEqualTo(ppp - 0.001));
        expect(f.taille.width * e % 1, 0, reason: 'largeur entiere');
        expect(f.taille.height * e % 1, 0, reason: 'hauteur entiere');
      }
    }
  });
}
