// Trie tool/libelles_sources.json par cle (ordre des unites de code), sur les
// lignes brutes : aucun reencodage, les echappements («...) restent
// identiques octet pour octet. Une entree = une ligne.
//
//   dart run tool/trier_libelles_sources.dart                 trie le fichier
//   dart run tool/trier_libelles_sources.dart --verifier      code 1 si non trie
//   dart run tool/trier_libelles_sources.dart --union AUTRE   ajoute les cles
//       de AUTRE absentes, puis trie (resolution d'une fusion : prendre la
//       version de main, puis l'union avec celle de la PR).
//
// Autre fichier que le defaut : ajouter son chemin en argument libre.

import 'dart:convert';
import 'dart:io';

const String cheminDefaut = 'tool/libelles_sources.json';

final RegExp _ligneEntree = RegExp(r'^\s*("(?:[^"\\]|\\.)*")\s*:');

class ErreurLibelles implements Exception {
  ErreurLibelles(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Entrees (cle decodee -> ligne brute sans virgule finale) de [texte].
Map<String, String> lireEntrees(String texte, String nom) {
  final List<String> lignes = texte.split('\n');
  while (lignes.isNotEmpty && lignes.last.trim().isEmpty) {
    lignes.removeLast();
  }
  if (lignes.length < 2 ||
      lignes.first.trim() != '{' ||
      lignes.last.trim() != '}') {
    throw ErreurLibelles(
      '$nom : il faut "{" en premiere ligne et "}" en derniere.',
    );
  }
  try {
    jsonDecode(texte);
  } on FormatException catch (e) {
    throw ErreurLibelles('$nom : JSON invalide ($e).');
  }
  final Map<String, String> entrees = <String, String>{};
  for (final String l in lignes.sublist(1, lignes.length - 1)) {
    final RegExpMatch? m = _ligneEntree.firstMatch(l);
    if (m == null) {
      throw ErreurLibelles(
        '$nom : ligne qui n\'est pas une entree sur une ligne : ${l.length > 80 ? l.substring(0, 80) : l}',
      );
    }
    final String cle = jsonDecode(m.group(1)!) as String;
    if (entrees.containsKey(cle)) {
      throw ErreurLibelles('$nom : cle en double : $cle');
    }
    String brute = l.trimRight();
    if (brute.endsWith(',')) brute = brute.substring(0, brute.length - 1);
    // Une ligne = exactement une entree : refuse `"b": 1, "a": 2` sur une
    // meme ligne (sinon ni triee ni controlee contre les doublons).
    Object? decodee;
    try {
      decodee = jsonDecode('{$brute}');
    } on FormatException {
      decodee = null;
    }
    if (decodee is! Map<String, dynamic> || decodee.length != 1) {
      throw ErreurLibelles(
        '$nom : une ligne doit porter exactement une entree : ${l.length > 80 ? l.substring(0, 80) : l}',
      );
    }
    entrees[cle] = brute;
  }
  return entrees;
}

Object? _valeur(String brute) =>
    (jsonDecode('{$brute}') as Map<String, dynamic>).values.first;

int _comparer(String a, String b) {
  final int n = a.length < b.length ? a.length : b.length;
  for (int i = 0; i < n; i++) {
    final int d = a.codeUnitAt(i) - b.codeUnitAt(i);
    if (d != 0) return d;
  }
  return a.length - b.length;
}

String _ecrire(Map<String, String> entrees) {
  final List<String> cles = entrees.keys.toList()..sort(_comparer);
  final StringBuffer sb = StringBuffer('{\n');
  for (int i = 0; i < cles.length; i++) {
    sb.write(entrees[cles[i]]);
    sb.write(i < cles.length - 1 ? ',\n' : '\n');
  }
  sb.write('}\n');
  return sb.toString();
}

/// Le texte trie de [texte]. Avec [union], ajoute les cles absentes de
/// [union] ; une meme cle a deux valeurs differentes est une erreur.
String trierLibelles(String texte, {String? union}) {
  final Map<String, String> entrees = lireEntrees(texte, 'fichier');
  if (union != null) {
    final Map<String, String> autres = lireEntrees(union, 'union');
    autres.forEach((String cle, String brute) {
      final String? a = entrees[cle];
      if (a == null) {
        entrees[cle] = brute;
      } else if (_valeur(a) != _valeur(brute)) {
        throw ErreurLibelles(
          'cle presente avec deux valeurs differentes : $cle',
        );
      }
    });
  }
  return _ecrire(entrees);
}

/// Vrai si [texte] est deja exactement le texte trie.
bool estTrie(String texte) => trierLibelles(texte) == texte;

void main(List<String> args) {
  bool verifier = false;
  String? union;
  String chemin = cheminDefaut;
  for (int i = 0; i < args.length; i++) {
    if (args[i] == '--verifier') {
      verifier = true;
    } else if (args[i] == '--union') {
      if (i + 1 >= args.length || args[i + 1].startsWith('--')) {
        stderr.writeln('ERREUR --union attend le chemin d\'un fichier.');
        exit(2);
      }
      union = args[++i];
    } else if (args[i].startsWith('--')) {
      stderr.writeln(
        'ERREUR option inconnue : ${args[i]} (connues : --verifier, --union FICHIER)',
      );
      exit(2);
    } else {
      chemin = args[i];
    }
  }
  try {
    final String texte = File(chemin).readAsStringSync();
    if (verifier) {
      if (estTrie(texte)) {
        stdout.writeln('$chemin : trie.');
        return;
      }
      stderr.writeln(
        '$chemin n\'est pas trie : lancer dart run tool/trier_libelles_sources.dart',
      );
      exit(1);
    }
    final String sortie = trierLibelles(
      texte,
      union: union == null ? null : File(union).readAsStringSync(),
    );
    if (sortie != texte) File(chemin).writeAsStringSync(sortie);
    stdout.writeln('$chemin : trie.');
  } on ErreurLibelles catch (e) {
    stderr.writeln('ERREUR $e');
    exit(2);
  } on FileSystemException catch (e) {
    stderr.writeln('ERREUR fichier illisible : ${e.path ?? ''} (${e.message})');
    exit(2);
  }
}
