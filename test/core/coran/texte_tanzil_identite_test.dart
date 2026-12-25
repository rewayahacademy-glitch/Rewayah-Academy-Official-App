// Le texte du Coran du moteur des livres est identique, octet pour octet, a
// celui que le depot charge en base (la migration `0013_corpus_coranique.sql`,
// seule source des tables `verset`, `sourate`, `juz` et `page_mushaf`). Verset
// par verset, puis par une empreinte du tout que la base peut recalculer
// elle-meme (requete dans `tool/corpus_tanzil_sql.dart`).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/corpus_tanzil.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/livres/catalogue_tanzil.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/livre_tranches.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';

import '../../../tool/corpus_tanzil_sql.dart';
import '../../support/livres_du_site.dart';

/// Si la base de production porte le meme texte, la requete de
/// `empreinteVersets` y rend cette valeur.
const String _empreinteDuTexte =
    '4bdc7a81968f7960ae8645f76a9a0cbd0b14f363a07b757201f8b7ae40ee86cd';

void main() {
  // Ce fichier lit le texte du Coran : il le demande au site des tests.
  servirLeTexteDuCoran();
  final CorpusTanzilSql migration = CorpusTanzilSql.lire();
  final List<VersetSql> versetsDuLivre = <VersetSql>[];
  late SommaireTanzil sommaire;
  final List<PageCoran> pages = <PageCoran>[];

  setUpAll(() async {
    // Lecture des fichiers bruts, sans le moteur : ce que le site sert.
    for (final RessourceLivre r in livreTanzil.tranches) {
      final Map<String, Object?> j = jsonDecode(
        File('web/${(r.source as SourceWeb).chemin}').readAsStringSync(),
      ) as Map<String, Object?>;
      for (final Object? v in j['versets']! as List<Object?>) {
        final List<Object?> t = v! as List<Object?>;
        versetsDuLivre.add((
          sourate: t[0]! as int,
          numero: t[1]! as int,
          page: t[2]! as int,
          texte: t[3]! as String,
        ));
      }
    }
    // Puis par le moteur (verification de l'empreinte, decodage) : ce que
    // l'application lit.
    oublierLivresDecodes();
    final CorpusTanzil corpus = CorpusTanzil(
      chargeur: ChargeurLivres(depot: DepotLivresMemoire()),
    );
    sommaire = await corpus.sommaire();
    for (int p = 1; p <= 604; p++) {
      pages.add((await corpus.page(p))!);
    }
  });

  test('la migration porte 114 sourates, 30 juz, 604 pages, 6 236 versets', () {
    expect(migration.sourates, hasLength(114));
    expect(migration.juz, hasLength(30));
    expect(migration.juzDesPages, hasLength(604));
    expect(migration.versets, hasLength(6236));
    expect(migration.empreinteTexte, _empreinteDuTexte);
  });

  test('les 6 236 versets des fichiers sont ceux de la migration, octet pour '
      'octet', () {
    expect(versetsDuLivre, hasLength(6236));
    for (int i = 0; i < 6236; i++) {
      final VersetSql a = migration.versets[i];
      final VersetSql b = versetsDuLivre[i];
      expect(
        '${b.sourate}:${b.numero}:${b.page}',
        '${a.sourate}:${a.numero}:${a.page}',
      );
      expect(utf8.encode(b.texte), utf8.encode(a.texte), reason: '$i');
    }
    expect(empreinteVersets(versetsDuLivre), _empreinteDuTexte);
  });

  test('lus par le moteur, page par page, les memes 6 236 versets', () {
    final List<VersetCoran> versets = <VersetCoran>[
      for (final PageCoran p in pages) ...p.versets,
    ];
    expect(versets, hasLength(6236));
    // Le texte, dans l'ordre. La page, elle, est celle que l'ecran montre
    // (`pages_medine_test.dart`), pas celle de la migration.
    expect(
      empreinteVersets(<VersetSql>[
        for (final (int i, VersetCoran v) in versets.indexed)
          (
            sourate: v.sourateNumero,
            numero: v.numero,
            page: migration.versets[i].page,
            texte: v.texte,
          ),
      ]),
      _empreinteDuTexte,
    );
    for (final PageCoran p in pages) {
      expect(p.versets, isNotEmpty, reason: 'page ${p.numero}');
      expect(p.juzNumero, migration.juzDesPages[p.numero - 1]);
      for (final VersetCoran v in p.versets) {
        expect(v.pageNumero, p.numero);
      }
    }
  });

  test('les sourates et les juz sont ceux de la migration', () {
    expect(sommaire.sourates, hasLength(114));
    for (int i = 0; i < 114; i++) {
      final SourateSql a = migration.sourates[i];
      final Sourate b = sommaire.sourates[i];
      expect(b.numero, a.numero);
      expect(b.nomArabe, a.nomArabe);
      expect(b.nomTranslittere, a.nomTranslittere);
      expect(b.lieuRevelation, a.lieuRevelation);
      expect(b.nombreVersets, a.nombreVersets);
    }
    expect(sommaire.debutsDesJuz, <({int sourate, int verset})>[
      for (final (int _, int s, int v) in migration.juz)
        (sourate: s, verset: v),
    ]);
    expect(sommaire.juzDesPages, migration.juzDesPages);
  });

  test('56 versets ne sont pas a la page de la migration, qui suit une autre '
      'edition : une page a cote, jamais plus', () {
    int ailleurs = 0;
    for (final VersetSql v in migration.versets) {
      final int page = sommaire.pageDe(v.sourate, v.numero)!;
      if (page == v.page) continue;
      ailleurs++;
      expect((page - v.page).abs(), 1, reason: '$v');
    }
    expect(ailleurs, 56);
    expect(sommaire.pageDe(0, 1), isNull);
    expect(sommaire.pageDe(115, 1), isNull);
    expect(sommaire.pageDe(1, 8), isNull);
    expect(sommaire.pageDe(2, 0), isNull);
    expect(sommaire.pageDe(114, 6), 604);
  });
}
