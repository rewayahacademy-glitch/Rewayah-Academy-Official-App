// LIVRES-2 (directeur, 30/11/2026 : « que l'app marche bien, rapidement,
// sans surcharger la base, et qu'elle soit adaptee a des milliers de
// users ») : le texte du Coran (Tanzil Uthmani 1.1), la pagination, les juz
// et les sourates ne se lisent plus en base page par page. Ils viennent du
// livre « tanzil » du moteur des livres : des fichiers statiques versionnes
// (`web/livres/tanzil-*.json`), copies tels quels de la migration
// `0013_corpus_coranique.sql` (identite prouvee verset par verset par
// `test/core/coran/texte_tanzil_identite_test.dart`), gardes sur l'appareil.
// Lire une page : zero requete en base.

import 'package:flutter/foundation.dart';

import '../livres/catalogue_tanzil.g.dart';
import '../livres/chargeur_livres.dart';
import '../livres/livre_tranches.dart';
import 'service_coran.dart';

/// Ce que le sommaire du livre « tanzil » dit sans lire les pages : les
/// sourates, les juz, le juz et le premier verset de chaque page.
@immutable
class SommaireTanzil {
  /// Cree le sommaire.
  const SommaireTanzil({
    required this.sourates,
    required this.debutsDesJuz,
    required this.juzDesPages,
    required this.debutsDesPages,
  });

  /// Lit le JSON du sommaire.
  factory SommaireTanzil.depuisJson(Map<String, Object?> json) {
    List<Object?> liste(String cle) => json[cle]! as List<Object?>;
    final List<List<Object?>> pages = <List<Object?>>[
      for (final Object? p in liste('pages')) p! as List<Object?>,
    ];
    return SommaireTanzil(
      sourates: <Sourate>[
        for (final Object? s in liste('sourates'))
          if (s case <Object?>[
            final int numero,
            final String nomArabe,
            final String nomTranslittere,
            final String lieu,
            final int nombreVersets,
          ])
            Sourate(
              numero: numero,
              nomArabe: nomArabe,
              nomTranslittere: nomTranslittere,
              lieuRevelation: lieu,
              nombreVersets: nombreVersets,
            ),
      ],
      debutsDesJuz: <({int sourate, int verset})>[
        for (final Object? j in liste('juz'))
          if (j case <Object?>[final int _, final int s, final int v])
            (sourate: s, verset: v),
      ],
      juzDesPages: <int>[for (final List<Object?> p in pages) p[0]! as int],
      debutsDesPages: <({int sourate, int verset})>[
        for (final List<Object?> p in pages)
          (sourate: p[1]! as int, verset: p[2]! as int),
      ],
    );
  }

  /// Les 114 sourates, dans l'ordre.
  final List<Sourate> sourates;

  /// Le verset ou commence chaque juz, du juz 1 (indice 0) au juz 30.
  final List<({int sourate, int verset})> debutsDesJuz;

  /// Le juz de chaque page, de la page 1 (indice 0) a la derniere.
  final List<int> juzDesPages;

  /// Le premier verset qui commence sur chaque page.
  final List<({int sourate, int verset})> debutsDesPages;

  /// Le nombre de pages de l'edition.
  int get nombrePages => juzDesPages.length;

  /// La page ou commence le verset [sourate]:[verset], ou `null` quand il
  /// n'existe pas. Se LIT dans la pagination (la page d'un verset est la
  /// derniere page dont le premier verset ne le depasse pas), elle ne se
  /// calcule pas.
  int? pageDe(int sourate, int verset) {
    if (sourate < 1 || sourate > sourates.length) return null;
    if (verset < 1 || verset > sourates[sourate - 1].nombreVersets) {
      return null;
    }
    bool avant(({int sourate, int verset}) a) =>
        a.sourate < sourate || (a.sourate == sourate && a.verset <= verset);
    int bas = 0;
    int haut = debutsDesPages.length - 1;
    while (bas < haut) {
      final int milieu = (bas + haut + 1) >> 1;
      if (avant(debutsDesPages[milieu])) {
        bas = milieu;
      } else {
        haut = milieu - 1;
      }
    }
    return bas + 1;
  }
}

/// Une tranche du livre « tanzil » : les versets de quelques pages, par page.
@immutable
class TrancheTanzil {
  /// Cree la tranche.
  const TrancheTanzil(this.versetsParPage);

  /// Lit le JSON d'une tranche.
  factory TrancheTanzil.depuisJson(Map<String, Object?> json, int _) {
    final Map<int, List<VersetCoran>> parPage = <int, List<VersetCoran>>{};
    for (final Object? v in json['versets']! as List<Object?>) {
      if (v case <Object?>[
        final int sourate,
        final int numero,
        final int page,
        final String texte,
      ]) {
        parPage
            .putIfAbsent(page, () => <VersetCoran>[])
            .add(
              VersetCoran(
                sourateNumero: sourate,
                numero: numero,
                texte: texte,
                pageNumero: page,
              ),
            );
      }
    }
    return TrancheTanzil(<int, List<VersetCoran>>{
      for (final MapEntry<int, List<VersetCoran>> e in parPage.entries)
        e.key: List<VersetCoran>.unmodifiable(e.value),
    });
  }

  /// Les versets qui commencent sur chaque page, dans l'ordre du texte.
  final Map<int, List<VersetCoran>> versetsParPage;
}

/// Le corpus Tanzil, lu par le moteur des livres.
class CorpusTanzil {
  /// Cree le corpus sur [chargeur].
  CorpusTanzil({required ChargeurLivres chargeur, LivreTranches? livre})
    : _lecteur = LecteurLivre<SommaireTanzil, TrancheTanzil>(
        livre: livre ?? livreTanzil,
        chargeur: chargeur,
        lireSommaire: SommaireTanzil.depuisJson,
        lireTranche: TrancheTanzil.depuisJson,
      );

  final LecteurLivre<SommaireTanzil, TrancheTanzil> _lecteur;

  /// Le livre lu.
  LivreTranches get livre => _lecteur.livre;

  /// Le sommaire. Leve `EchecLivre`.
  Future<SommaireTanzil> sommaire() => _lecteur.sommaire();

  /// La page [numero], versets et juz, ou `null` hors de l'edition. Leve
  /// `EchecLivre`.
  Future<PageCoran?> page(int numero) async {
    final SommaireTanzil s = await _lecteur.sommaire();
    if (numero < 1 || numero > s.nombrePages) return null;
    final TrancheTanzil? t = await _lecteur.tranche(numero);
    if (t == null) return null;
    return PageCoran(
      numero: numero,
      versets: t.versetsParPage[numero] ?? const <VersetCoran>[],
      juzNumero: s.juzDesPages[numero - 1],
    );
  }

  /// Telecharge et garde tout le livre, sans le decoder.
  Future<bool> toutPrecharger() => _lecteur.toutPrecharger();
}
