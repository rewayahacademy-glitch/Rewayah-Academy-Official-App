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

import '../i18n/strings.g.dart';
import '../magasin/version_magasin.dart';
import '../widgets/halo_compte.dart';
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

/// Ce que le cadre fait faire a sa page quand la salle s'ouvre ou se ferme : sa
/// fleche de retour s'allume comme celle de l'application (`DisqueRetour`), avec
/// la meme couleur, la meme pastille et le meme nom lu. La page n'a rien a
/// savoir : un texte constant, et elle ne recoit que ce nom et cette couleur.
String gesteSalleOuverte(BuildContext context) {
  final EtatHaloCompte? salle = SalleOuverteSurLaPage.de(context);
  final String vert = cssDe(
    (salle?.couleurs ?? NatureHalo.salle.couleurs).pastille.background,
  );
  final String clair = cssDe(
    (salle?.couleurs ?? NatureHalo.salle.couleurs).pastille.onBackground,
  );
  final String nom = jsonEncode(
    salle?.nomAccessible(t.commun.entete.retour) ?? '',
  );
  return '(function(la,nom){'
      "var b=document.getElementById('retour'),"
      "p=document.getElementById('salle-ouverte');"
      'if(!b)return;'
      "if(b.dataset.nom===undefined)b.dataset.nom=b.getAttribute('aria-label')||'';"
      "b.setAttribute('aria-label',la?nom:b.dataset.nom);"
      "b.style.position='relative';"
      "b.style.boxShadow=la?'0 0 0 2px $vert,0 0 12px 3px $vert':'';"
      'if(!la){if(p)p.remove();return}if(p)return;'
      "p=document.createElement('span');p.id='salle-ouverte';"
      "p.style.cssText='position:absolute;inset-inline-end:-4px;bottom:-4px;"
      'width:20px;height:20px;border-radius:50%;display:grid;'
      "place-items:center;background:$vert;color:$clair';"
      'p.innerHTML=\'<svg viewBox="0 0 24 24" aria-hidden="true" '
      'style="width:13px;height:13px;fill:currentColor;stroke:none">'
      '<path d="M3 7.5A2.5 2.5 0 0 1 5.5 5h7A2.5 2.5 0 0 1 15 7.5v9'
      'a2.5 2.5 0 0 1-2.5 2.5h-7A2.5 2.5 0 0 1 3 16.5Z'
      'M16.5 10.1 21 7.5v9l-4.5-2.6Z"/></svg>\';'
      'b.append(p)})(${salle != null},$nom)';
}

/// [couleur] telle qu'une page web l'ecrit.
@visibleForTesting
String cssDe(Color couleur) =>
    '#${(couleur.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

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
