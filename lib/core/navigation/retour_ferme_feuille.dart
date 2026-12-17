import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../router/routes.dart';

/// RETOUR-FERME-FEUILLE (garde-cap, 12/11/2026) : le retour du NAVIGATEUR
/// ferme d'abord la feuille du bas ouverte, au lieu de changer d'onglet.
///
/// Le retour Android le fait deja : `GoRouterDelegate.popRoute` appelle
/// `maybePop` sur le navigateur de l'onglet, ou vit la feuille. Le retour du
/// navigateur web, lui, arrive comme une nouvelle adresse
/// (`pushRouteInformation`) : le routeur changeait d'onglet et la feuille
/// restait montee, hors scene, dans l'onglet quitte.
///
/// [RetourFermeFeuille] est un observateur du binding inscrit AVANT le
/// routeur (`lib/main.dart`, avant `runApp`) : il voit la nouvelle adresse
/// le premier. Seuls les retours et avances du navigateur passent par la ;
/// un `go` ou un `push` de l'application ne passe jamais par le binding, les
/// liens d'une feuille ne sont donc pas touches.
///
/// - Une feuille est A L'ECRAN : elle se ferme (`maybePop`, qui respecte une
///   `PopScope` qui l'interdit), l'onglet ne change pas, et l'adresse
///   courante est republiee dans le navigateur (`replace: false`) : le
///   retour suivant mene a l'onglet precedent.
/// - Aucune feuille a l'ecran : rien n'est intercepte, sauf un retour qui
///   changerait de contexte (ci-dessous).
///
/// H5-H6 (17/12/2026, STU-3 et FAM-6 ; arbitrage du pilote, 00-LIRE-D-ABORD
/// §5.5 : « Le retour ne change jamais de contexte (profil, Studio) : on change
/// de contexte par le selecteur, au meme endroit partout (le cercle Compte),
/// qui ecrit le nom du contexte cible ») : un retour du navigateur qui menerait
/// d'un contexte a un autre (le bureau de la direction et l'espace de
/// l'enseignant, l'accueil de la famille et l'espace de l'eleve, voir
/// [contexteDe]) est consomme : la page reste, et l'adresse courante remplace
/// dans le navigateur l'entree quittee (`replace: true`). Sur le web seulement
/// ([gardeContextes]) : ailleurs, une adresse poussee est un lien profond, pas
/// un retour.
class RetourFermeFeuille with WidgetsBindingObserver {
  RetourFermeFeuille._();

  /// L'observateur unique.
  static final RetourFermeFeuille instance = RetourFermeFeuille._();

  bool _inscrit = false;

  /// Inscrit l'observateur (sans effet au second appel). A appeler avant
  /// `runApp`, pour passer avant l'observateur du routeur.
  static void installer() {
    if (instance._inscrit) return;
    instance._inscrit = true;
    WidgetsBinding.instance.addObserver(instance);
  }

  /// Retire l'observateur (tests).
  static void desinstaller() {
    if (!instance._inscrit) return;
    instance._inscrit = false;
    WidgetsBinding.instance.removeObserver(instance);
  }

  /// L'adresse que l'application montre, posee par le routeur a sa creation
  /// (`routeurProvider`) ; nulle : aucune garde de contexte.
  static Uri? Function()? adresseCourante;

  /// Le dernier contexte montre ([contexteDe]) : une page commune (le
  /// Compte, la recherche) ouverte depuis le bureau reste dans le bureau, un
  /// retour de cette page vers l'espace de l'enseignant change de contexte.
  static String? _dernierContexte;

  /// Note l'adresse que le routeur vient de montrer (`routeurProvider`, a
  /// chaque changement) : une page d'un contexte en fait le contexte retenu,
  /// une page commune garde celui d'ou l'on vient.
  static void noterAdresse(Uri adresse) {
    final String? contexte = contexteDe(adresse.path);
    if (contexte != null) _dernierContexte = contexte;
  }

  /// L'enfant choisi sur l'accueil de la famille (`selectionEleveProvider`),
  /// pose par le routeur ; nul : aucun.
  static String? Function()? enfantChoisi;

  /// Oublie l'adresse et le contexte (routeur detruit : deconnexion, tests).
  static void oublier() {
    adresseCourante = null;
    enfantChoisi = null;
    _dernierContexte = null;
  }

  /// Vrai quand la garde des contextes agit : sur le web, ou le retour du
  /// navigateur arrive ici. Les tests la forcent.
  @visibleForTesting
  static bool gardeContextes = kIsWeb;

  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    if (await FeuillesOuvertes.fermerFeuilleVisible()) return true;
    return _garderLeContexte(routeInformation.uri);
  }

  bool _garderLeContexte(Uri cible) {
    final Uri? ici = adresseCourante?.call();
    if (!gardeContextes || ici == null) return false;
    if (!retourChangeDeContexte(
          depuis: ici.path,
          vers: cible.path,
          contexteRetenu: _dernierContexte,
        ) &&
        !retourChangeDEnfant(cible: cible, choisi: enfantChoisi?.call())) {
      return false;
    }
    unawaited(SystemNavigator.routeInformationUpdated(uri: ici, replace: true));
    return true;
  }
}

/// Les racines des contextes de l'application : le bureau de la direction
/// (`/admin`, la direction ou un collaborateur), l'espace de l'enseignant, du
/// comptable, du controleur, l'accueil de la famille et l'espace de l'eleve.
/// Une page hors de ces racines (le Compte, la salle, la recherche, la
/// connexion) n'appartient a aucun contexte : on y entre et on en revient
/// librement.
const List<String> racinesDesContextes = <String>[
  Routes.admin,
  '/enseignant',
  Routes.comptable,
  Routes.controleur,
  Routes.tuteurAccueil,
  Routes.eleve,
];

/// La racine du contexte de [chemin], ou `null` pour une page commune.
String? contexteDe(String chemin) {
  final int fin = chemin.indexOf(RegExp('[?#]'));
  final String page = fin == -1 ? chemin : chemin.substring(0, fin);
  for (final String racine in racinesDesContextes) {
    if (page == racine || page.startsWith('$racine/')) return racine;
  }
  return null;
}

/// Vrai quand passer de [depuis] a [vers] changerait de contexte. Une page
/// commune ([depuis] hors de tout contexte) est dans [contexteRetenu], celui
/// d'ou l'on y est venu ; aller VERS une page commune ne change jamais de
/// contexte.
bool retourChangeDeContexte({
  required String depuis,
  required String vers,
  String? contexteRetenu,
}) {
  final String? avant = contexteDe(depuis) ?? contexteRetenu;
  final String? apres = contexteDe(vers);
  return avant != null && apres != null && avant != apres;
}

/// Vrai quand revenir a [cible] changerait l'enfant choisi sur l'accueil de
/// la famille : son adresse porte l'enfant (`?eleve=`, NAV-FAMILLE-ENSEIGNANT)
/// et ce n'est pas celui que la famille regarde ([choisi]). Le selecteur des
/// profils remplace l'adresse, mais le navigateur en garde une entree par
/// enfant : sans cette garde, le retour changeait de profil (FAM-6).
bool retourChangeDEnfant({required Uri cible, required String? choisi}) {
  final String? enfant = cible.queryParameters['eleve'];
  return choisi != null &&
      enfant != null &&
      enfant != choisi &&
      cible.path == Routes.tuteurAccueil;
}

/// Le registre des feuilles du bas ouvertes, chacune avec son contexte et
/// sa presence a l'ecran. Une feuille y entre a son premier cadre et en sort
/// a son demontage, quel que soit le chemin de fermeture (bouton, voile,
/// glissement, navigateur retire) : le registre ne fuit pas.
abstract final class FeuillesOuvertes {
  static final List<FeuilleInscrite> _pile = <FeuilleInscrite>[];

  /// Le nombre de feuilles inscrites (tests).
  static int get nombre => _pile.length;

  /// Inscrit une feuille ; la retirer par [FeuilleInscrite.retirer].
  static FeuilleInscrite inscrire({
    required BuildContext Function() contexte,
    required bool Function() enScene,
  }) {
    final FeuilleInscrite f = FeuilleInscrite._(contexte, enScene);
    _pile.add(f);
    return f;
  }

  /// Ferme la feuille du dessus si elle est a l'ecran. Vrai quand une
  /// feuille etait a l'ecran : le retour est alors consomme, meme si la
  /// feuille interdit sa fermeture (comme un retour Android).
  static Future<bool> fermerFeuilleVisible() async {
    FeuilleInscrite? visible;
    for (final FeuilleInscrite f in _pile.reversed) {
      if (f._enScene()) {
        visible = f;
        break;
      }
    }
    if (visible == null) return false;
    final BuildContext contexte = visible._contexte();
    if (!contexte.mounted) return false;
    final NavigatorState navigateur = Navigator.of(contexte);
    final Uri? adresse = GoRouter.maybeOf(contexte)
        ?.routerDelegate
        .currentConfiguration
        .uri;
    await navigateur.maybePop();
    // La barre d'adresse a deja recule : on y remet l'adresse courante, en
    // nouvelle entree, pour que le retour suivant mene a l'onglet precedent.
    if (adresse != null) {
      unawaited(
        SystemNavigator.routeInformationUpdated(uri: adresse, replace: false),
      );
    }
    return true;
  }
}

/// Une feuille inscrite dans [FeuillesOuvertes].
class FeuilleInscrite {
  FeuilleInscrite._(this._contexte, this._enScene);

  final BuildContext Function() _contexte;
  final bool Function() _enScene;

  /// Retire la feuille du registre (sans effet au second appel).
  void retirer() => FeuillesOuvertes._pile.remove(this);
}
