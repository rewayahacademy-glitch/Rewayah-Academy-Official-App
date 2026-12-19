import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'etat_routeur_sur.dart';
import 'fil_ariane.dart';
import 'historique_navigateur.dart';
import 'routes.dart';

/// Recule dans l'historique du navigateur ; `false` hors du web, ou quand rien
/// de l'application ne precede la page (lien direct). Remplacable dans un
/// test, qui n'a pas de navigateur.
@visibleForTesting
bool Function() reculerHistorique = reculerDansLeNavigateur;

/// H19-G : recule d'un pas dans l'historique du navigateur, comme son bouton
/// de retour ; `false` quand ce n'est pas possible (hors du web, premiere page
/// de l'application dans l'onglet). Pour une page ouverte par un `go` qui
/// sait que la page d'avant est celle d'ou l'on vient (une conversation
/// ouverte depuis sa liste).
bool reculerDUnPas() => reculerHistorique();

/// Le retour du bureau (fleche de la coquille, touche retour du systeme) :
/// la page empilee se retire ; sinon le parent logique ([retourLogiqueBureau]).
///
/// NAV-FAMILLE-ENSEIGNANT (11/12/2026) : le meme retour pour toutes les
/// coquilles (tuteur, enseignant), lu sur le plan du role. [repli] : le
/// parent que la page connait mieux que l'arbre des adresses (la Classe d'une
/// sous-page de Classe), pris quand il n'y a rien a depiler.
///
/// H19-G (19/12/2026, contrat de navigation §4 : « ce qu'on vient de fermer
/// ne se rouvre jamais par un geste de retour ») : c'est LE retour de toute
/// fleche, de tout role. Quand le navigateur ne peut pas reculer (hors du web,
/// ou la page est la premiere de l'application dans l'onglet : lien direct,
/// alerte qui ouvre l'application), la page se retire ou le parent s'ouvre
/// A LA PLACE de l'entree de la page fermee ([sansEntreeNouvelle]) : le retour
/// du navigateur ne peut plus la rouvrir.
void retourBureau(BuildContext context, {String? repli}) {
  final GoRouter? routeur = GoRouter.maybeOf(context);
  if (routeur == null) return;
  if (routeur.canPop()) {
    // Etape (f) : dans un navigateur, la fleche fait ce que fait son bouton
    // de retour (elle recule dans l'historique), sinon l'entree de la page
    // fermee reste et le retour du navigateur la rouvre.
    if (reculerHistorique()) return;
    sansEntreeNouvelle(context, routeur.pop);
    return;
  }
  final String? cible =
      repli ??
      retourLogiqueBureau(
        adresse:
            adresseRouteurSur(context) ??
            routeur.routerDelegate.currentConfiguration.uri,
        plan: ContexteFilAriane.de(context),
      );
  if (cible != null) sansEntreeNouvelle(context, () => routeur.go(cible));
}

/// H19-G : fait [geste] (un `go`, un `replace`, un `pop`) sans ecrire
/// d'entree nouvelle dans l'historique du navigateur : l'adresse nouvelle
/// prend la place de la courante (`Router.neglect`). Pour un retour qui ne
/// peut pas reculer (la page fermee ne se rouvre pas par le retour du
/// navigateur), et pour ce qui change sur place sans descendre : un onglet
/// d'une fiche, un filtre, l'enfant choisi (contrat de navigation §5 :
/// « remplacer, seulement pour changer de rubrique »). Hors de tout routeur
/// (un test d'ecran seul) : [geste] tel quel.
void sansEntreeNouvelle(BuildContext context, VoidCallback geste) {
  if (Router.maybeOf<Object?>(context) == null) {
    geste();
    return;
  }
  Router.neglect(context, geste);
}

/// H19-G : le chemin de la page affichee, celle du dessus de la pile. Une
/// page empilee (`push`) n'ecrit pas son adresse dans la configuration de
/// base du routeur : `currentConfiguration.uri` reste celle d'en dessous.
/// Sert a ne jamais empiler une page sur elle-meme.
String cheminAffiche(GoRouter routeur) {
  final RouteMatchList config = routeur.routerDelegate.currentConfiguration;
  final RouteMatch? dessus = config.lastOrNull;
  return dessus is ImperativeRouteMatch
      ? dessus.matches.uri.path
      : config.uri.path;
}

/// H19-G : la page affichee a ete empilee (`push`) : la retirer ramene a la
/// page d'ou l'on vient. Une page ouverte par un `go` sous une adresse
/// parente (la recharge sous le Foyer) se retirerait vers ce parent, qui
/// n'est pas toujours la page d'ou l'on vient (Compte > Paiements).
bool pageEmpilee(GoRouter routeur) =>
    routeur.routerDelegate.currentConfiguration.lastOrNull
        is ImperativeRouteMatch;

/// H19-G (contrat de navigation §4 : « le glissement depuis le bord et la
/// fleche font exactement la meme chose » ; famille S2-16, enseignant S2-7) :
/// la fleche de la page affichee, lue par le geste du bord, la touche Echap
/// et la touche retour du systeme. Chaque `PageShell` y inscrit la fleche
/// qu'il montre ; la coquille appelle celle de la page a l'ecran, et le
/// retour commun ([retourBureau]) seulement quand la page n'en montre pas.
abstract final class FlecheDePage {
  static final List<FlecheInscrite> _pile = <FlecheInscrite>[];

  /// Le nombre de fleches inscrites (tests).
  @visibleForTesting
  static int get nombre => _pile.length;

  /// Inscrit la fleche d'une page ; la retirer par [FlecheInscrite.retirer].
  static FlecheInscrite inscrire({
    required BuildContext Function() contexte,
    required VoidCallback? Function() fleche,
  }) {
    final FlecheInscrite f = FlecheInscrite._(contexte, fleche);
    _pile.add(f);
    return f;
  }

  /// La fleche de la page a l'ecran, ou `null` : aucune page n'en montre, ou
  /// une surface (boite, feuille) est posee au-dessus d'elle.
  static VoidCallback? affichee() {
    for (final FlecheInscrite f in _pile.reversed) {
      final BuildContext contexte = f._contexte();
      if (!contexte.mounted || !aLEcran(contexte)) continue;
      return f._fleche();
    }
    return null;
  }

  /// Vrai quand la page de [contexte] est a l'ecran : sa route, et chaque
  /// route qui la porte (la coquille dans le navigateur racine), est au
  /// sommet de son navigateur, et son onglet est celui qu'on voit (un
  /// onglet cache de la coquille ne bat pas : `TickerMode`).
  static bool aLEcran(BuildContext contexte) {
    if (!TickerMode.getValuesNotifier(contexte).value.enabled) return false;
    BuildContext? ici = contexte;
    while (ici != null && ici.mounted) {
      final ModalRoute<Object?>? route = ModalRoute.of(ici);
      if (route == null) return true;
      if (!route.isCurrent) return false;
      ici = route.navigator?.context;
    }
    return true;
  }
}

/// Une fleche inscrite dans [FlecheDePage].
class FlecheInscrite {
  FlecheInscrite._(this._contexte, this._fleche);

  final BuildContext Function() _contexte;
  final VoidCallback? Function() _fleche;

  /// Retire la fleche du registre (sans effet au second appel).
  void retirer() => FlecheDePage._pile.remove(this);
}

/// BUREAU-NAV (contrat de navigation du 20/11/2026, §4 et §5) : ou mene le
/// retour du bureau quand il n'y a **rien a depiler** (lien direct,
/// rechargement, page ouverte par la barre laterale).
///
/// Quand un ecran a ete empile (`push`), le retour le retire simplement : la
/// page d'en dessous revient avec son adresse, donc ses filtres. Cette
/// fonction ne sert qu'apres un rechargement ou un lien direct : la pile est
/// alors reconstruite par l'arbre (le parent logique), jamais dans le vide.
///
/// - Une page de detail (`/admin/personnes/candidatures/CAND-…`) : sa liste.
///   Quand l'adresse porte la file d'ou l'on vient (`depuis=liste`, BE-SUIVANT),
///   la liste rouvre avec ce filtre et ce tri ; `depuis=enseignants` (H19-G,
///   S3-1) : la liste des enseignants.
/// - Une page plus profonde qu'un onglet : son parent nomme dans l'arbre.
/// - La racine d'une rubrique, ou un onglet de la barre laterale : l'Accueil.
/// - L'Accueil : `null`, il n'y a pas de retour.
///
/// Hors de la direction (le tuteur, l'enseignant), l'Accueil est celui du
/// plan du role, et une page sous une destination revient a cette
/// destination (`/tuteur/foyer/x/finances` : le Foyer, branche rangee dans
/// Compte depuis ONGLETS-FAMILLE).
String? retourLogiqueBureau({required Uri adresse, PlanFil? plan}) {
  final String page = _sansBarreFinale(adresse.path);
  final String accueil = plan?.accueil.chemin ?? Routes.admin;
  if (page.isEmpty || page == accueil) return null;

  const String candidatures = Routes.adminPersonnesCandidatures;
  if (page.startsWith('$candidatures/') &&
      page != Routes.adminPersonnesCreneauxEntretien) {
    // H19-G (S3-1) : un dossier ouvert depuis la liste des enseignants
    // revient a cette liste, meme apres un rechargement.
    if (adresse.queryParameters['depuis'] == Routes.origineEnseignants) {
      return Routes.adminPersonnesEnseignants;
    }
    final Map<String, String> file = <String, String>{
      if (adresse.queryParameters['depuis'] == 'liste')
        ...adresse.queryParameters,
    }..remove('depuis');
    return file.isEmpty
        ? candidatures
        : Uri(path: candidatures, queryParameters: file).toString();
  }

  if (plan == null) return accueil;
  // ONGLETS-FAMILLE : le Foyer est range sous Compte ; le retour de sa racine
  // mene au parent, Compte (contrat de navigation), pas a l'Accueil.
  if (page == Routes.tuteurFoyer &&
      plan.racines.containsKey(Routes.tuteurCompte)) {
    return Routes.tuteurCompte;
  }
  final List<SegmentFil> ancetres = ancetresFil(plan: plan, chemin: page);
  // Un seul ancetre : la page est un onglet de sa rubrique (ou la rubrique
  // elle-meme) ; la racine d'une rubrique mene a l'Accueil (§4, point 4).
  // Hors de la direction, une destination n'a pas d'onglets : la page qui
  // n'en est pas une revient a sa destination.
  if (ancetres.length <= 1) {
    if (accueil == Routes.admin ||
        ancetres.isEmpty ||
        plan.racines.containsKey(page)) {
      return accueil;
    }
    return ancetres.single.chemin ?? accueil;
  }
  return ancetres.last.chemin ?? accueil;
}

String _sansBarreFinale(String chemin) =>
    chemin.length > 1 && chemin.endsWith('/')
    ? chemin.substring(0, chemin.length - 1)
    : chemin;
