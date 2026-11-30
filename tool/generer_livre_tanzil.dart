// Genere le livre « tanzil » du moteur des livres (lot LIVRES-2) : le texte
// du Coran (Tanzil Uthmani 1.1), la pagination, les juz et les sourates, tels
// que la migration `0013_corpus_coranique.sql` les charge en base.
//
//   dart run tool/generer_livre_tanzil.dart
//
// Sorties :
//   web/livres/tanzil-sommaire-<empreinte>.json  sourates, juz, debut de chaque page
//   web/livres/tanzil-pNNN-<empreinte>.json      versets des pages NNN a NNN+19
//   lib/core/livres/catalogue_tanzil.g.dart      le catalogue (empreintes, tailles)
//
// Le texte n'est jamais modifie : il est copie tel quel depuis la migration
// (test/core/coran/texte_tanzil_identite_test.dart le prouve verset par
// verset), et chaque fichier porte le bloc de licence de Tanzil mot pour mot,
// comme la licence l'exige.
import 'corpus_tanzil_sql.dart';
import 'livres_tranches.dart';

/// Le titre de l'edition, tel que le bloc de licence le donne.
const String _titre = 'Tanzil Quran Text (Uthmani, Version 1.1)';

/// La source, pour qui ouvre le fichier.
const String _source =
    'Tanzil Project (https://tanzil.net), copie tel quel depuis '
    '$migrationCorpusTanzil';

void main() {
  final CorpusTanzilSql corpus = CorpusTanzilSql.lire();
  final int nombrePages = corpus.juzDesPages.length;
  if (corpus.sourates.length != 114 ||
      corpus.juz.length != 30 ||
      nombrePages != 604 ||
      corpus.versets.length != 6236) {
    throw StateError('corpus incomplet');
  }

  // La premiere page de chaque verset est celle ou il commence ; le premier
  // verset de chaque page donne la page de n'importe quel verset.
  final List<List<int>?> debuts = List<List<int>?>.filled(nombrePages, null);
  for (final VersetSql v in corpus.versets) {
    debuts[v.page - 1] ??= <int>[v.sourate, v.numero];
  }
  if (debuts.contains(null)) {
    throw StateError('une page ne porte aucun verset');
  }

  final Map<String, Object?> entete = <String, Object?>{
    'livre': 'tanzil',
    'titre': _titre,
    'licence': corpus.blocLicence,
    'source': _source,
  };
  ecrireLivre(
    livre: 'tanzil',
    constante: 'livreTanzil',
    generateur: 'tool/generer_livre_tanzil.dart',
    documentation: const <String>[
      'Le texte du Coran (Tanzil Uthmani 1.1), sa pagination de Medine, ses',
      'juz et ses sourates : le corpus de la migration',
      '`0013_corpus_coranique.sql`, servi par le moteur des livres et garde',
      'sur l appareil. Lire une page ne lit plus rien en base (lot LIVRES-2).',
    ],
    nombrePages: nombrePages,
    sommaire: <String, Object?>{
      ...entete,
      'nombrePages': nombrePages,
      'sourates': <List<Object>>[
        for (final SourateSql s in corpus.sourates)
          <Object>[
            s.numero,
            s.nomArabe,
            s.nomTranslittere,
            s.lieuRevelation,
            s.nombreVersets,
          ],
      ],
      'juz': <List<int>>[
        for (final (int n, int s, int v) in corpus.juz) <int>[n, s, v],
      ],
      'pages': <List<int>>[
        for (int p = 0; p < nombrePages; p++)
          <int>[corpus.juzDesPages[p], ...debuts[p]!],
      ],
    },
    tranches: <Map<String, Object?>>[
      for (int i = 0; i < nombreTranches(nombrePages); i++)
        <String, Object?>{
          ...entete,
          'pages': <int>[
            bornesTranche(i, nombrePages).$1,
            bornesTranche(i, nombrePages).$2,
          ],
          'versets': <List<Object>>[
            for (final VersetSql v in corpus.versets)
              if (v.page >= bornesTranche(i, nombrePages).$1 &&
                  v.page <= bornesTranche(i, nombrePages).$2)
                <Object>[v.sourate, v.numero, v.page, v.texte],
          ],
        },
    ],
    catalogue: 'lib/core/livres/catalogue_tanzil.g.dart',
  );
}
