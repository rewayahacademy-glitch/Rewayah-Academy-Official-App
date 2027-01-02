// La seule lecture de l'etat du routeur (adresse, parametres, `extra`) permise
// dans lib/, sans risque de boucle infinie.
//
// `GoRouterState.of` (go_router 18.0.1, state.dart:132) remonte de navigateur
// en navigateur dans une boucle `while (true)`. Quand la route du widget n'est
// pas une page du routeur (une feuille du bas, un dialogue, une
// `MaterialPageRoute` poussee par `Navigator.push`), il remonte au navigateur
// de la coquille ; si la page de ce navigateur n'a pas d'etat associe,
// `Navigator.maybeOf(contexte du navigateur)` lui rend le MEME navigateur et la
// boucle ne finit jamais : rien n'est leve, aucun gestionnaire ne le voit,
// l'onglet gele puis le navigateur le tue. Un `try` autour n'y change rien.
//
// Le meme gel attend une page du routeur qui s'en va (un renvoi, un retour
// avant la fin du chargement) et se redessine sans avoir jamais lu son etat :
// go_router l'a deja oubliee.
//
// [etatRouteurSur] n'appelle donc `GoRouterState.of` que pour une page presente
// dans la configuration du routeur : elle est trouvee au premier tour, sans
// remontee. Une page qui s'en va garde le dernier etat qu'elle a lu. Pour tout
// le reste (feuille, dialogue, page poussee), il rend l'etat de la page du
// dessus (`GoRouter.state`), lu directement.
//
// Un test de garde (test/core/router/etat_routeur_sur_test.dart) interdit tout
// autre appel de `GoRouterState.of` dans lib/.

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Le dernier etat lu par chaque page, pour celle qui s'en va.
final Expando<GoRouterState> _dernierEtat = Expando<GoRouterState>();

/// Vrai quand la page de cle [cle] est dans [correspondances].
bool _presente(List<RouteMatchBase> correspondances, LocalKey? cle) =>
    correspondances.any(
      (RouteMatchBase m) =>
          m.pageKey == cle ||
          (m is ShellRouteMatch && _presente(m.matches, cle)),
    );

/// L'etat du routeur pour [context], ou `null` hors du routeur. Jamais de
/// boucle : voir l'en-tete du fichier.
GoRouterState? etatRouteurSur(BuildContext context) {
  final GoRouter? routeur = GoRouter.maybeOf(context);
  if (routeur == null) return null;
  final ModalRoute<Object?>? route = ModalRoute.of(context);
  final List<RouteMatchBase> pages =
      routeur.routerDelegate.currentConfiguration.matches;
  if (route?.settings case final Page<Object?> page) {
    if (_presente(pages, page.key)) {
      try {
        return _dernierEtat[route!] = GoRouterState.of(context);
      } on GoError {
        return null;
      }
    }
    final GoRouterState? dernier = _dernierEtat[route!];
    if (dernier != null) return dernier;
  }
  // Feuille du bas, dialogue, page poussee hors du routeur, page qui s'en va :
  // l'etat de la page du dessus, sans remontee.
  return pages.isEmpty ? null : routeur.state;
}

/// L'adresse de [context] ([etatRouteurSur]), ou `null` hors du routeur.
Uri? adresseRouteurSur(BuildContext context) => etatRouteurSur(context)?.uri;

/// Un parametre de requete de l'adresse de [context], ou `null`.
String? parametreRouteurSur(BuildContext context, String cle) =>
    adresseRouteurSur(context)?.queryParameters[cle];
