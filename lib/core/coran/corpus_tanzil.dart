// Le texte du Coran (Tanzil Uthmani 1.1), les juz et les sourates ne se lisent
// plus en base page par page. Ils viennent du livre « tanzil » du moteur des
// livres : des fichiers statiques versionnes
// (`web/livres/tanzil-*.json`), copies tels quels de la migration
// `0013_corpus_coranique.sql` (identite prouvee verset par verset par
// `test/core/coran/texte_tanzil_identite_test.dart`), gardes sur l'appareil.
// Lire une page : zero requete en base.
//
// **Les pages, elles, sont celles que l'application montre** : la mise en page
// du Mushaf de Medine ([premiersVersetsDesPagesMedine]), dans les deux sens. Les
// fichiers rangent le texte selon une autre edition, ou 56 versets sont sur la
// page d'a cote : « 94:3 » ouvrait la page 596, qui ne le montre pas (pilote,
// 25/12/2026).

import 'package:flutter/foundation.dart';

import '../livres/catalogue_tanzil.g.dart';
import '../livres/chargeur_livres.dart';
import '../livres/livre_tranches.dart';
import 'pages_medine.g.dart';
import 'service_coran.dart';

typedef _Verset = ({int sourate, int verset});

/// Le premier verset de chaque page du Mushaf de Medine, de la page 1 (indice 0)
/// a la page 604.
final List<_Verset> _debutsMedine = <_Verset>[
  for (final String dizaine in premiersVersetsDesPagesMedine)
    for (final String premier in dizaine.split(' '))
      if (premier.split(':') case <String>[final String s, final String v])
        (sourate: int.parse(s), verset: int.parse(v)),
];

/// Le premier verset de la page [page] du Mushaf de Medine, sans rien lire ni
/// attendre ; une page hors du Mushaf rend la plus proche.
({int sourate, int verset}) premierVersetDeLaPage(int page) =>
    _debutsMedine[page.clamp(1, _debutsMedine.length) - 1];

/// Vrai quand [a] vient avant [b], ou est lui.
bool _jusqua(_Verset a, _Verset b) =>
    a.sourate < b.sourate || (a.sourate == b.sourate && a.verset <= b.verset);

/// La page du verset [la] dans une pagination : la derniere dont le premier
/// verset ne le depasse pas.
int _pageDans(List<_Verset> debuts, _Verset la) {
  int bas = 0;
  int haut = debuts.length - 1;
  while (bas < haut) {
    final int milieu = (bas + haut + 1) >> 1;
    if (_jusqua(debuts[milieu], la)) {
      bas = milieu;
    } else {
      haut = milieu - 1;
    }
  }
  return bas + 1;
}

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

  /// Le premier verset de chaque page des fichiers : la ou le texte se lit, pas
  /// la ou il se montre.
  final List<({int sourate, int verset})> debutsDesPages;

  /// Le nombre de pages de l'edition.
  int get nombrePages => juzDesPages.length;

  /// La page qui montre le verset [sourate]:[verset], ou `null` quand il
  /// n'existe pas. Se LIT dans la mise en page de Medine, elle ne se calcule
  /// pas.
  int? pageDe(int sourate, int verset) {
    if (sourate < 1 || sourate > sourates.length) return null;
    if (verset < 1 || verset > sourates[sourate - 1].nombreVersets) {
      return null;
    }
    return _pageDans(_debutsMedine, (sourate: sourate, verset: verset));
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

  /// La page [numero], ses versets et son juz, ou `null` hors de l'edition. Leve
  /// `EchecLivre`.
  Future<PageCoran?> page(int numero) async {
    final SommaireTanzil s = await _lecteur.sommaire();
    if (numero < 1 || numero > s.nombrePages) return null;
    final _Verset debut = _debutsMedine[numero - 1];
    final _Verset? apres = _debutsMedine.elementAtOrNull(numero);
    // Son texte est a la meme page des fichiers, et parfois a celle d'a cote.
    final int premiere = _pageDans(s.debutsDesPages, debut);
    int derniere = apres == null
        ? s.nombrePages
        : _pageDans(s.debutsDesPages, apres);
    if (s.debutsDesPages[derniere - 1] == apres) derniere--;
    final List<VersetCoran> versets = <VersetCoran>[
      for (int p = premiere; p <= derniere; p++)
        for (final VersetCoran v in (await _lecteur.tranche(
          p,
        ))!.versetsParPage[p]!)
          if ((sourate: v.sourateNumero, verset: v.numero)
              case final _Verset ici
              when _jusqua(debut, ici) &&
                  (apres == null || !_jusqua(apres, ici)))
            VersetCoran(
              sourateNumero: v.sourateNumero,
              numero: v.numero,
              texte: v.texte,
              pageNumero: numero,
            ),
    ];
    return PageCoran(
      numero: numero,
      versets: List<VersetCoran>.unmodifiable(versets),
      juzNumero: s.juzDesPages[numero - 1],
    );
  }
}
