// La compression d'un flux de PDF (zlib, RFC 1950 et 1951). L'appareil sait la
// faire presque partout, vite et hors du fil de l'ecran ; sinon, la version
// ecrite ici prend le relais. Aucun paquet n'est ajoute.
library;

import 'dart:typed_data';

import 'compression_memoire.dart'
    if (dart.library.io) 'compression_io.dart'
    if (dart.library.js_interop) 'compression_web.dart';

/// Compresse [octets] au format zlib.
Future<Uint8List> compresserZlib(Uint8List octets) async =>
    await compresserNatif(octets) ?? compresserZlibPur(octets);

/// La version de secours, en Dart seul : des repetitions d'un meme octet et le
/// code de Huffman fixe. Suffisant ici, parce que l'ecrivain de PDF ne donne que
/// des differences entre lignes : sur des aplats, presque toutes sont nulles.
Uint8List compresserZlibPur(Uint8List octets) {
  final _Bits s = _Bits(octets.length ~/ 8 + 64)
    // L'entete zlib, puis un seul bloc final au code fixe.
    ..octet(0x78)
    ..octet(0x01)
    ..bits(1, 1)
    ..bits(1, 2);
  final int n = octets.length;
  int i = 0;
  while (i < n) {
    final int valeur = octets[i];
    s.litteral(valeur);
    i++;
    int suite = 0;
    while (i + suite < n && octets[i + suite] == valeur) {
      suite++;
    }
    while (suite >= 3) {
      // Une repetition va de 3 a 258 ; n'en laisser ni 1 ni 2 orphelins n'est
      // pas necessaire, ils partent en litteraux au tour suivant.
      final int pas = suite > 258 ? 258 : suite;
      s.repetition(pas);
      i += pas;
      suite -= pas;
    }
  }
  s
    ..code(256)
    ..aligner();
  int a = 1;
  int b = 0;
  for (int k = 0; k < n;) {
    // Adler-32, reduit par tranches : 5552 octets tiennent dans 32 bits.
    final int fin = k + 5552 < n ? k + 5552 : n;
    for (; k < fin; k++) {
      a += octets[k];
      b += a;
    }
    a %= 65521;
    b %= 65521;
  }
  s
    ..octet(b >> 8 & 0xFF)
    ..octet(b & 0xFF)
    ..octet(a >> 8 & 0xFF)
    ..octet(a & 0xFF);
  return s.fin();
}

/// Les bases et les bits de plus des longueurs 257 a 285 (RFC 1951, 3.2.5).
const List<int> _bases = <int>[
  3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, //
  35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258,
];
const List<int> _supplements = <int>[
  0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, //
  3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0,
];

class _Bits {
  _Bits(int capacite) : _o = Uint8List(capacite);

  Uint8List _o;
  int _n = 0;
  int _reste = 0;
  int _nb = 0;

  void octet(int v) {
    if (_n == _o.length) {
      _o = Uint8List(_o.length * 2)..setAll(0, _o);
    }
    _o[_n++] = v;
  }

  /// [nb] bits de [v], le plus faible d'abord.
  void bits(int v, int nb) {
    _reste |= v << _nb;
    _nb += nb;
    while (_nb >= 8) {
      octet(_reste & 0xFF);
      _reste >>= 8;
      _nb -= 8;
    }
  }

  /// Un code de Huffman : le bit de poids fort d'abord.
  void _huffman(int v, int nb) {
    int r = 0;
    for (int i = 0; i < nb; i++) {
      r = r << 1 | (v >> i & 1);
    }
    bits(r, nb);
  }

  /// Le symbole [s] du code fixe (0 a 287).
  void code(int s) {
    if (s < 144) {
      _huffman(0x30 + s, 8);
    } else if (s < 256) {
      _huffman(0x190 + s - 144, 9);
    } else if (s < 280) {
      _huffman(s - 256, 7);
    } else {
      _huffman(0xC0 + s - 280, 8);
    }
  }

  void litteral(int v) => code(v);

  /// L'octet precedent, encore [longueur] fois.
  void repetition(int longueur) {
    int k = _bases.length - 1;
    while (_bases[k] > longueur) {
      k--;
    }
    code(257 + k);
    bits(longueur - _bases[k], _supplements[k]);
    // La distance 1 : le symbole 0 du code des distances, sur 5 bits.
    _huffman(0, 5);
  }

  void aligner() {
    if (_nb > 0) bits(0, 8 - _nb);
  }

  Uint8List fin() => Uint8List.sublistView(_o, 0, _n);
}
