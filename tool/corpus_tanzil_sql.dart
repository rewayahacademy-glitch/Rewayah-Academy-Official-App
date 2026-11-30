// Lit le corpus Tanzil tel que le depot le charge en base : la migration
// `supabase/migrations/0013_corpus_coranique.sql` (114 sourates, 30 juz,
// 604 pages, 6 236 versets). Aucune autre migration n'ecrit dans ces tables.
//
// Employe par `tool/generer_livre_tanzil.dart` (qui ecrit les fichiers du
// livre) et par `test/core/coran/texte_tanzil_identite_test.dart` (qui prouve
// que le texte des fichiers est celui de la migration, octet pour octet).
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Le chemin de la migration source.
const String migrationCorpusTanzil =
    'supabase/migrations/0013_corpus_coranique.sql';

/// Une sourate de la table `sourate`.
typedef SourateSql = ({
  int numero,
  String nomArabe,
  String nomTranslittere,
  String lieuRevelation,
  int nombreVersets,
});

/// Un verset de la table `verset`.
typedef VersetSql = ({int sourate, int numero, String texte, int page});

/// Le corpus de la migration.
class CorpusTanzilSql {
  CorpusTanzilSql._({
    required this.blocLicence,
    required this.sourates,
    required this.juz,
    required this.juzDesPages,
    required this.versets,
  });

  /// Lit la migration [chemin].
  factory CorpusTanzilSql.lire([String chemin = migrationCorpusTanzil]) {
    final String sql = File(chemin).readAsStringSync();
    String section(String debut, String fin) =>
        sql.substring(sql.indexOf(debut), sql.indexOf(fin));
    final List<List<Object>> sourates = _tuples(
      section('-- 1. Les 114 sourates', '-- 2. Les 30 juz'),
    );
    final List<List<Object>> juz = _tuples(
      section('-- 2. Les 30 juz', '-- 3. Les 604 pages'),
    );
    final List<List<Object>> pages = _tuples(
      section('-- 3. Les 604 pages', '-- 4. Les 6236 versets'),
    );
    final List<List<Object>> versets = _tuples(
      section('-- 4. Les 6236 versets', '-- 5. Controles'),
    );
    // Le bloc va de « PLEASE DO NOT REMOVE » a son filet de fermeture, deux
    // lignes apres « Please check updates at: ».
    final List<String> lignes = const LineSplitter().convert(sql);
    final int debut = lignes.indexWhere(
      (String l) => l.contains('PLEASE DO NOT REMOVE OR CHANGE THIS COPYRIGHT'),
    );
    final int fin =
        lignes.indexWhere(
          (String l) => l.startsWith('-- Please check updates at:'),
        ) +
        2;
    return CorpusTanzilSql._(
      blocLicence: <String>[
        for (final String l in lignes.sublist(debut, fin + 1))
          l == '--' ? '' : l.substring(3),
      ],
      sourates: <SourateSql>[
        for (final List<Object> t in sourates)
          (
            numero: t[0] as int,
            nomArabe: t[1] as String,
            nomTranslittere: t[2] as String,
            lieuRevelation: t[3] as String,
            nombreVersets: t[4] as int,
          ),
      ],
      juz: <(int, int, int)>[
        for (final List<Object> t in juz)
          (t[0] as int, t[1] as int, t[2] as int),
      ],
      juzDesPages: <int>[for (final List<Object> t in pages) t[1] as int],
      versets: <VersetSql>[
        for (final List<Object> t in versets)
          (
            sourate: t[0] as int,
            numero: t[1] as int,
            texte: t[2] as String,
            page: t[3] as int,
          ),
      ],
    );
  }

  /// Le bloc de licence de Tanzil, ligne par ligne, mot pour mot (sans le
  /// prefixe de commentaire SQL) : la licence exige qu'il accompagne toute
  /// copie du texte.
  final List<String> blocLicence;

  /// Les 114 sourates, dans l'ordre.
  final List<SourateSql> sourates;

  /// Les 30 juz : numero, sourate de depart, verset de depart.
  final List<(int, int, int)> juz;

  /// Le juz de chaque page, de la page 1 (indice 0) a la page 604.
  final List<int> juzDesPages;

  /// Les 6 236 versets, dans l'ordre de la migration (sourate, puis verset).
  final List<VersetSql> versets;

  /// L'empreinte du texte, sous la forme que la base peut calculer elle-meme :
  /// pour chaque verset, dans l'ordre (sourate, verset),
  /// `sourate:verset:page`, une tabulation, le texte, un saut de ligne.
  String get empreinteTexte => empreinteVersets(versets);
}

/// L'empreinte de [versets] (voir [CorpusTanzilSql.empreinteTexte]). Requete
/// equivalente en base, en lecture seule :
///
/// ```sql
/// select encode(sha256(convert_to(string_agg(
///   v.sourate_numero || ':' || v.numero || ':' || v.page_numero || chr(9)
///   || v.texte || chr(10), '' order by v.sourate_numero, v.numero),
///   'UTF8')), 'hex')
/// from public.verset v join public.mushaf m on m.id = v.mushaf_id
/// where m.code = 'madina-hafs-604';
/// ```
String empreinteVersets(Iterable<VersetSql> versets) {
  final List<VersetSql> tries = versets.toList()
    ..sort(
      (VersetSql a, VersetSql b) => a.sourate != b.sourate
          ? a.sourate.compareTo(b.sourate)
          : a.numero.compareTo(b.numero),
    );
  final StringBuffer s = StringBuffer();
  for (final VersetSql v in tries) {
    s
      ..write('${v.sourate}:${v.numero}:${v.page}\t')
      ..write(v.texte)
      ..write('\n');
  }
  return sha256.convert(utf8.encode(s.toString())).toString();
}

/// Les tuples de valeurs d'une section (`  (1, 'texte', 2),` par ligne).
List<List<Object>> _tuples(String section) => <List<Object>>[
  for (final String brut in const LineSplitter().convert(section))
    if (brut.startsWith('  (')) _tuple(brut.trim()),
];

/// Lit un tuple SQL : entiers et chaines entre apostrophes (`''` pour une
/// apostrophe).
List<Object> _tuple(String ligne) {
  final List<Object> valeurs = <Object>[];
  int i = 1;
  while (i < ligne.length) {
    final String c = ligne[i];
    if (c == ' ' || c == ',') {
      i++;
    } else if (c == ')') {
      break;
    } else if (c == "'") {
      final StringBuffer s = StringBuffer();
      i++;
      while (true) {
        if (ligne[i] == "'") {
          if (i + 1 < ligne.length && ligne[i + 1] == "'") {
            s.write("'");
            i += 2;
            continue;
          }
          i++;
          break;
        }
        s.write(ligne[i]);
        i++;
      }
      valeurs.add(s.toString());
    } else {
      int j = i;
      while (j < ligne.length && ligne[j] != ',' && ligne[j] != ')') {
        j++;
      }
      valeurs.add(int.parse(ligne.substring(i, j).trim()));
      i = j;
    }
  }
  return valeurs;
}
