// L'ecrivain de PDF : des pages a leur taille exacte, chacune une image peinte
// par l'application. Rien de plus que ce qu'un lecteur attend (PDF 1.7) :
// catalogue, pages, images compressees sans perte, table des objets.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'compression.dart';
import 'format_page.dart';

/// Une page de PDF : sa taille sur le papier et son image.
@immutable
class PagePdf {
  /// Cree la page.
  const PagePdf({
    required this.largeurMm,
    required this.hauteurMm,
    required this.largeur,
    required this.hauteur,
    required this.rvb,
  });

  /// La largeur du papier, en millimetres.
  final double largeurMm;

  /// La hauteur du papier, en millimetres.
  final double hauteurMm;

  /// La largeur de l'image, en pixels.
  final int largeur;

  /// La hauteur de l'image, en pixels.
  final int hauteur;

  /// Les pixels rouge, vert, bleu, ligne par ligne.
  final Uint8List rvb;
}

/// Ecrit le PDF de [pages], intitule [titre], dans la langue [langue] (`fr`),
/// date de [creeLe].
Future<Uint8List> ecrirePdf({
  required List<PagePdf> pages,
  required String titre,
  required String langue,
  required DateTime creeLe,
}) => ecrirePdfPageParPage(
  nombre: pages.length,
  page: (int i) async => pages[i],
  titre: titre,
  langue: langue,
  creeLe: creeLe,
);

/// Le meme, une page a la fois : [page] rend la page demandee, qui est
/// compressee puis oubliee. Une page A4 a 200 points par pouce pese 15 Mo de
/// pixels ; une liste de cinquante pages ne tient pas en memoire d'un coup.
Future<Uint8List> ecrirePdfPageParPage({
  required int nombre,
  required Future<PagePdf> Function(int i) page,
  required String titre,
  required String langue,
  required DateTime creeLe,
}) async {
  if (nombre < 1) throw ArgumentError.value(nombre, 'nombre', 'aucune page');
  final _Fichier f = _Fichier()
    ..texte('%PDF-1.7\n')
    // Des octets hauts : un transfert ne prend pas le fichier pour du texte.
    ..octets(const <int>[0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

  const int catalogue = 1;
  const int arbre = 2;
  const int infos = 3;
  // Trois objets par page : la page, son contenu, son image.
  int numero(int rang, int objet) => 4 + rang * 3 + objet;

  f
    // `PrintScaling /None` : l'impression garde la taille reelle, sans que la
    // personne ait a decocher « Ajuster a la page ».
    ..objet(
      catalogue,
      '<< /Type /Catalog /Pages $arbre 0 R /Lang (${_ascii(langue)}) '
      '/ViewerPreferences << /DisplayDocTitle true /PrintScaling /None >> >>',
    )
    ..objet(
      arbre,
      '<< /Type /Pages /Count $nombre /Kids ['
      '${<String>[for (int i = 0; i < nombre; i++) '${numero(i, 0)} 0 R'].join(' ')}'
      '] >>',
    )
    ..objet(
      infos,
      '<< /Title ${_utf16(titre)} /Author (Rewayah Academy) '
      '/Creator (Rewayah Academy) /CreationDate (${_date(creeLe)}) >>',
    );

  for (int i = 0; i < nombre; i++) {
    final PagePdf p = await page(i);
    if (p.rvb.length != p.largeur * p.hauteur * 3) {
      throw ArgumentError('page ${i + 1} : ${p.rvb.length} octets');
    }
    final String l = _nombre(FormatPage.enPoints(p.largeurMm));
    final String h = _nombre(FormatPage.enPoints(p.hauteurMm));
    final Uint8List contenu = ascii.encode('q $l 0 0 $h 0 0 cm /I Do Q');
    final Uint8List image = await compresserZlib(
      _differences(p.rvb, p.largeur * 3),
    );
    f
      ..objet(
        numero(i, 0),
        '<< /Type /Page /Parent $arbre 0 R /MediaBox [0 0 $l $h] '
        '/Resources << /XObject << /I ${numero(i, 2)} 0 R >> >> '
        '/Contents ${numero(i, 1)} 0 R >>',
      )
      ..flux(numero(i, 1), '', contenu)
      ..flux(
        numero(i, 2),
        '/Type /XObject /Subtype /Image /Width ${p.largeur} '
        '/Height ${p.hauteur} /ColorSpace /DeviceRGB /BitsPerComponent 8 '
        '/Filter /FlateDecode /DecodeParms << /Predictor 15 /Colors 3 '
        '/BitsPerComponent 8 /Columns ${p.largeur} >> ',
        image,
      );
  }
  return f.fin(racine: catalogue, infos: infos);
}

/// Chaque ligne devient sa difference avec celle du dessus (le predicteur
/// « Up » du PNG) : sur des aplats, presque tout devient zero et se compresse.
Uint8List _differences(Uint8List rvb, int parLigne) {
  final int lignes = rvb.length ~/ parLigne;
  final Uint8List sortie = Uint8List(lignes * (parLigne + 1));
  int s = 0;
  for (int y = 0; y < lignes; y++) {
    sortie[s++] = 2;
    final int debut = y * parLigne;
    if (y == 0) {
      sortie.setRange(s, s + parLigne, rvb);
      s += parLigne;
      continue;
    }
    for (int x = debut; x < debut + parLigne; x++) {
      sortie[s++] = (rvb[x] - rvb[x - parLigne]) & 0xFF;
    }
  }
  return sortie;
}

/// Un nombre de PDF : quatre decimales au plus, jamais d'exposant.
String _nombre(double v) {
  final String s = v.toStringAsFixed(4);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}

String _ascii(String s) => s.replaceAll(RegExp('[^A-Za-z0-9-]'), '');

/// Un texte de PDF en UTF-16 : tous les alphabets, l'arabe compris.
String _utf16(String s) {
  final StringBuffer b = StringBuffer('<FEFF');
  for (final int u in s.codeUnits) {
    b.write(u.toRadixString(16).padLeft(4, '0').toUpperCase());
  }
  return (b..write('>')).toString();
}

String _date(DateTime d) {
  final DateTime u = d.toUtc();
  String n(int v) => v.toString().padLeft(2, '0');
  return 'D:${u.year}${n(u.month)}${n(u.day)}${n(u.hour)}${n(u.minute)}'
      '${n(u.second)}Z';
}

class _Fichier {
  final BytesBuilder _b = BytesBuilder(copy: false);

  /// La place de chaque objet dans le fichier.
  final Map<int, int> _places = <int, int>{};

  void texte(String s) => _b.add(ascii.encode(s));

  void octets(List<int> o) => _b.add(o);

  void objet(int numero, String corps) {
    _places[numero] = _b.length;
    texte('$numero 0 obj\n$corps\nendobj\n');
  }

  void flux(int numero, String entete, Uint8List contenu) {
    _places[numero] = _b.length;
    texte('$numero 0 obj\n<< $entete/Length ${contenu.length} >>\nstream\n');
    octets(contenu);
    texte('\nendstream\nendobj\n');
  }

  Uint8List fin({required int racine, required int infos}) {
    final int table = _b.length;
    final int n = _places.length + 1;
    texte('xref\n0 $n\n0000000000 65535 f \n');
    for (int i = 1; i < n; i++) {
      texte('${_places[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    texte(
      'trailer\n<< /Size $n /Root $racine 0 R /Info $infos 0 R >>\n'
      'startxref\n$table\n%%EOF\n',
    );
    return _b.takeBytes();
  }
}
