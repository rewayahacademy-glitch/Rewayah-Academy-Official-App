/// Une page vivante : un fichier web que l'application sert elle-meme
/// (`web/supports/`), montre dans un de ses ecrans.
///
/// Le Coran avec la voix est la premiere (pilote, 26/12/2026 : « reprendre la
/// page qui marche deja, telle quelle, servie comme fichiers de l'application
/// et ouverte depuis la Bibliotheque »). Sur le site, elle s'ouvre dans un
/// cadre ; dans l'application du telephone, dans sa vue web
/// (`webview_flutter`, deja la pour le controle de connexion). Elle ne recoit
/// que des reglages d'affichage : ni nom, ni compte, ni jeton.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../magasin/version_magasin.dart';
import 'cadre_page_vivante_telephone.dart'
    if (dart.library.js_interop) 'cadre_page_vivante_web.dart';

/// Ce qu'une page vivante dit a l'application.
enum MotPageVivante {
  /// Elle est la : elle montre deja sa barre et son retour.
  arrivee,

  /// La personne veut revenir.
  retour;

  /// Lit le message de la page ; `null` : ce n'est pas un mot connu.
  static MotPageVivante? lire(Object? brut) {
    if (brut is! String) return null;
    try {
      final Object? objet = jsonDecode(brut);
      return objet is Map<String, Object?>
          ? values.asNameMap()[objet['quoi']]
          : null;
    } on FormatException {
      return null;
    }
  }
}

/// Montre une page vivante dans la place qu'on lui donne.
abstract interface class CadrePageVivante {
  /// Ouvre [page], nommee [titre] pour un lecteur d'ecran. Chaque mot connu
  /// qu'elle dit va a [surMot] ; une page qui ne peut pas s'ouvrir appelle
  /// [surAbsente].
  Widget ouvrir({
    required Uri page,
    required String titre,
    required ValueChanged<MotPageVivante> surMot,
    required VoidCallback surAbsente,
  });
}

/// Le cadre de l'appareil ; `null` : il n'en a pas (les essais).
final Provider<CadrePageVivante?> cadrePageVivanteProvider =
    Provider<CadrePageVivante?>((Ref _) => cadreDeLAppareil());

/// L'adresse d'une page vivante : le site ou l'on est ; hors du web,
/// l'adresse servie de l'application.
Uri adressePageVivante(String fichier, Map<String, String> reglages) =>
    Uri.parse(kIsWeb ? Uri.base.origin : VersionMagasin.origine).replace(
      path: '/supports/$fichier',
      queryParameters: reglages.isEmpty ? null : reglages,
    );
