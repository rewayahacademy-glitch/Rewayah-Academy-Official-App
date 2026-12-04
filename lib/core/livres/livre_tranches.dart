import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../observabilite/journal_dev.dart';
import 'chargeur_livres.dart';
import 'ressource_livre.dart';

/// Un livre decoupe en tranches de pages (lot LIVRES-2, directeur,
/// 30/11/2026 : « il va y avoir d'autres livres dans l'app [...] telecharger
/// tout cela sur l'appareil du user, mais au bon moment »).
///
/// Un sommaire (ce qu'il faut savoir sans lire les pages : sourates, juz,
/// noms) et des tranches de [pagesParTranche] pages, chacune un fichier
/// statique versionne par son empreinte (`web/livres/`). Ouvrir une page
/// demande son sommaire et sa tranche, jamais le livre entier ; le reste se
/// telecharge en tache de fond, au bon moment ([LecteurLivre.toutPrecharger]).
/// Les catalogues sont generes : `catalogue_tanzil.g.dart`,
/// `catalogue_madina15.g.dart`.
@immutable
class LivreTranches {
  /// Cree le livre.
  const LivreTranches({
    required this.id,
    required this.nombrePages,
    required this.pagesParTranche,
    required this.sommaire,
    required this.tranches,
  });

  /// L'identite du livre (`tanzil`, `madina15`).
  final String id;

  /// Le nombre de pages.
  final int nombrePages;

  /// Le nombre de pages d'une tranche (la derniere peut en avoir moins).
  final int pagesParTranche;

  /// Le sommaire.
  final RessourceLivre sommaire;

  /// Les tranches, de la premiere page a la derniere.
  final List<RessourceLivre> tranches;

  /// L'indice de la tranche qui porte [page], ou `null` hors du livre.
  int? indiceDe(int page) =>
      page < 1 || page > nombrePages ? null : (page - 1) ~/ pagesParTranche;

  /// La premiere page de la tranche [indice].
  int premierePage(int indice) => indice * pagesParTranche + 1;

  /// Toutes ses ressources, le sommaire d'abord.
  List<RessourceLivre> get ressources => <RessourceLivre>[
    sommaire,
    ...tranches,
  ];

  /// Ce qu'il pese en tout, en octets non compresses.
  int get taille =>
      ressources.fold<int>(0, (int t, RessourceLivre r) => t + r.taille);
}

/// Ce qui a deja ete lu et decode, pour tout le processus, par cle de version
/// ([RessourceLivre.cle]) : une tranche n'est decodee qu'une fois par visite,
/// quel que soit l'ecran qui la demande. Lu avant tout futur (sous
/// `flutter test`, un futur ne d'une autre zone ne se resout pas dans
/// l'horloge simulee d'un test).
final Map<String, Object> _decodes = <String, Object>{};

/// Lit un livre en tranches : le sommaire et la tranche d'une page, a la
/// demande, par le chargeur du moteur (garde sur l'appareil, verifie, hors
/// ligne compris). [S] est le sommaire decode, [T] une tranche decodee.
///
/// Aucune lecture de la base de donnees.
class LecteurLivre<S extends Object, T extends Object> {
  /// Cree le lecteur de [livre].
  LecteurLivre({
    required this.livre,
    required this._chargeur,
    required this._lireSommaire,
    required this._lireTranche,
  });

  /// Le livre lu.
  final LivreTranches livre;

  final ChargeurLivres _chargeur;
  final S Function(Map<String, Object?> json) _lireSommaire;
  final T Function(Map<String, Object?> json, int premierePage) _lireTranche;

  /// Les lectures en vol, avec l'epoque du chargeur qui les a lancees : apres
  /// un `relancer` (« Reessayer »), une lecture d'une epoque passee n'est
  /// plus partagee.
  final Map<String, ({int epoque, Future<Object> futur})> _enVol =
      <String, ({int epoque, Future<Object> futur})>{};

  /// Le sommaire. Leve [EchecLivre].
  Future<S> sommaire() => _lire<S>(livre.sommaire, _lireSommaire);

  /// La tranche qui porte [page], ou `null` hors du livre. Leve [EchecLivre].
  Future<T?> tranche(int page) async {
    final int? indice = livre.indiceDe(page);
    if (indice == null) return null;
    return _lire<T>(
      livre.tranches[indice],
      (Map<String, Object?> j) => _lireTranche(j, livre.premierePage(indice)),
    );
  }

  /// Vrai quand la tranche de [page] est deja decodee : elle se lit sans
  /// attendre.
  bool estPrete(int page) {
    final int? indice = livre.indiceDe(page);
    return indice != null && _decodes.containsKey(livre.tranches[indice].cle);
  }

  /// Telecharge et garde sur l'appareil tout le livre ([prechargerLivre]).
  Future<bool> toutPrecharger() => prechargerLivre(_chargeur, livre);

  Future<R> _lire<R extends Object>(
    RessourceLivre r,
    R Function(Map<String, Object?> json) decoder,
  ) async {
    final Object? deja = _decodes[r.cle];
    if (deja != null) return deja as R;
    final ({int epoque, Future<Object> futur})? enVol = _enVol[r.cle];
    final Future<Object> futur;
    if (enVol != null && enVol.epoque == _chargeur.epoque) {
      futur = enVol.futur;
    } else {
      late final Future<Object> neuf;
      neuf = _chargerEtDecoder(r, decoder).whenComplete(() {
        // Un bloc, pas une fleche. Ne retire que sa propre entree.
        if (identical(_enVol[r.cle]?.futur, neuf)) _enVol.remove(r.cle);
      });
      _enVol[r.cle] = (epoque: _chargeur.epoque, futur: neuf);
      futur = neuf;
    }
    return await futur as R;
  }

  Future<Object> _chargerEtDecoder(
    RessourceLivre r,
    Object Function(Map<String, Object?> json) decoder,
  ) async {
    final Uint8List octets = await _chargeur.obtenir(r);
    final Object decode;
    try {
      decode = decoder(jsonDecode(utf8.decode(octets)) as Map<String, Object?>);
    } on Object catch (erreur) {
      throw EchecLivre(
        MotifEchecLivre.integrite,
        '${r.id} illisible : $erreur',
      );
    }
    _decodes[r.cle] = decode;
    return decode;
  }
}

/// Telecharge et garde sur l'appareil tout [livre] (sommaire et tranches),
/// sans rien decoder : la suite des pages s'ouvrira sans reseau. Une tranche
/// deja lue pendant la visite est sautee ; une tranche deja gardee est
/// seulement relue sur l'appareil et verifiee. Quatre fichiers a la fois au
/// plus, pour ne jamais occuper tout le reseau. Ne leve jamais : vrai quand
/// tout est garde.
Future<bool> prechargerLivre(
  ChargeurLivres chargeur,
  LivreTranches livre,
) async {
  final List<RessourceLivre> reste = <RessourceLivre>[
    for (final RessourceLivre r in livre.ressources)
      if (!_decodes.containsKey(r.cle)) r,
  ];
  bool tout = true;
  for (int i = 0; i < reste.length; i += 4) {
    final List<bool> faits = await Future.wait(<Future<bool>>[
      for (final RessourceLivre r in reste.skip(i).take(4))
        chargeur.obtenir(r).then((Uint8List _) => true, onError: _echoue),
    ]);
    tout = tout && faits.every((bool f) => f);
  }
  return tout;
}

bool _echoue(Object erreur) {
  journalDev('Livre non precharge : $erreur');
  return false;
}

/// Oublie ce qui a ete decode (tests).
@visibleForTesting
void oublierLivresDecodes() => _decodes.clear();
