import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../i18n/strings.g.dart';
import '../router/historique_navigateur.dart' as historique;
import '../router/reprise_salle_natif.dart'
    if (dart.library.js_interop) '../router/reprise_salle_web.dart'
    as onglet;
import '../router/retour_bureau.dart' show FlecheDePage;
import '../router/routes.dart';

/// Un changement d'espace a annoncer en haut de l'ecran. [ici] est la racine de
/// l'espace ou l'on est, [autre] celle de l'espace quitte (ou refuse), [vers]
/// l'adresse ou ramene « Revenir a ... ».
typedef ChangementDEspace = ({String ici, String autre, Uri vers});

/// RETOUR-FERME-FEUILLE (garde-cap, 12/11/2026) : le retour du NAVIGATEUR
/// ferme d'abord ce qui est pose sur la page sans adresse a lui (une feuille du
/// bas, une boite, un calendrier, une image en grand), au lieu de changer
/// d'onglet dessous.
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
/// - Une surface est A L'ECRAN : elle se ferme (`maybePop`, qui respecte une
///   `PopScope` qui l'interdit), l'onglet ne change pas, et l'adresse
///   courante est republiee dans le navigateur (`replace: false`) : le
///   retour suivant mene a l'onglet precedent.
/// - Aucune surface a l'ecran : rien n'est intercepte, sauf un retour qui
///   changerait de contexte (ci-dessous).
/// - « Avancer » n'est pas un retour : la page d'apres revient, par-dessus le
///   detail que celle-ci montre (`ListeSousDetail`), qu'on retrouve ensuite. Ce
///   qu'un geste y a pose (une boite, un calendrier) part, sans rien retenir.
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
///
/// H19-E (18/12/2026, rapports H19 enseignant S1-1 et S1-3, famille S1-03) :
/// - une adresse VENUE D'AILLEURS (une alerte du telephone touchee alors que
///   l'application est ouverte, un lien colle dans la barre) n'est pas un
///   retour : c'est un geste volontaire. La feuille ouverte se ferme, et le
///   routeur ouvre la cible, dans son espace ([adresseVenueDAilleurs]) ;
/// - un changement d'espace s'annonce ([annoncer], pose par le routeur) :
///   « Vous etes dans ... », avec « Revenir a ... » ; un retour refuse dit la
///   meme chose, au lieu de ne rien faire ;
/// - l'espace retenu ([contexteRetenu]) survit au rechargement de la page,
///   dans le stockage de l'onglet (jamais le serveur) : une page commune
///   ouverte depuis le bureau s'y rouvre.
class RetourFermeFeuille with WidgetsBindingObserver {
  RetourFermeFeuille._();

  /// L'observateur unique.
  static final RetourFermeFeuille instance = RetourFermeFeuille._();

  bool _inscrit = false;

  /// Inscrit l'observateur (sans effet au second appel). A appeler avant
  /// `runApp`, pour passer avant l'observateur du routeur.
  ///
  /// H19-G : installe aussi la touche Echap ([EchapRecule]).
  static void installer() {
    if (instance._inscrit) return;
    instance._inscrit = true;
    WidgetsBinding.instance.addObserver(instance);
    FocusManager.instance.addLateKeyEventHandler(EchapRecule.touche);
  }

  /// Retire l'observateur (tests).
  static void desinstaller() {
    if (!instance._inscrit) return;
    instance._inscrit = false;
    WidgetsBinding.instance.removeObserver(instance);
    FocusManager.instance.removeLateKeyEventHandler(EchapRecule.touche);
  }

  /// Le routeur de l'application, pose a sa creation (`routeurProvider`) : il dit
  /// l'adresse montree et le navigateur qui la porte ; nul : aucune garde de
  /// contexte.
  static GoRouter? Function()? routeur;

  static Uri? get _adresse =>
      routeur?.call()?.routerDelegate.currentConfiguration.uri;

  /// Le dernier contexte montre ([contexteDe]) : une page commune (le
  /// Compte, la recherche) ouverte depuis le bureau reste dans le bureau, un
  /// retour de cette page vers l'espace de l'enseignant change de contexte.
  static String? _dernierContexte;

  /// Vrai quand le stockage de l'onglet a ete lu pour la personne courante.
  static bool _gardeLue = false;

  /// Le contexte montre depuis l'ouverture de l'application (jamais relu du
  /// stockage) : un changement d'espace ne s'annonce qu'entre deux pages vues
  /// dans cette visite, jamais a l'arrivee ni au rechargement.
  static String? _contexteVu;

  /// La derniere adresse vue dans chaque contexte, ou ramene « Revenir a ... ».
  static final Map<String, Uri> _dernieresAdresses = <String, Uri>{};

  /// L'adresse ou le routeur vient de renvoyer d'un espace a un autre
  /// ([noterRenvoi]) : son arrivee ne s'annonce pas.
  static String? _renvoiVers;

  /// La cle du stockage de l'onglet qui garde l'espace ouvert (S1-3).
  static const String cleGarde = 'rewayah.espace_ouvert';

  /// La personne connectee (`sessionProvider`), posee par le routeur : un
  /// espace garde ne passe jamais d'un compte a l'autre.
  static String? Function()? personne;

  /// Annonce un changement d'espace (avis du haut), pose par le routeur ; nul :
  /// rien n'est annonce.
  static void Function(ChangementDEspace changement)? annoncer;

  /// H19-E (S1-1) : vrai quand l'adresse arrivee du navigateur vient
  /// d'ailleurs, et non d'un retour (sonde de `web/push_client.js`). Les
  /// tests la remplacent.
  @visibleForTesting
  static bool Function(Uri cible) adresseVenueDAilleurs =
      historique.adresseVenueDAilleurs;

  /// Le rang de l'entree courante du navigateur ; `null` hors du web. Remplacable
  /// dans un test.
  @visibleForTesting
  static int? Function() rangCourant = historique.rangDansLeNavigateur;

  /// Le rang de l'entree que l'application montre. Le navigateur donne son retour
  /// et « Avancer » par le meme evenement : seul le rang d'arrivee dit le sens.
  static int? _rangMontre;

  /// Une adresse vient de changer : le routeur la publie a la fin de l'image, et
  /// le navigateur la numerote juste apres.
  static void _noterLeRang() {
    if (rangCourant() == null) return;
    final WidgetsBinding moteur = WidgetsBinding.instance;
    moteur.addPostFrameCallback((Duration _) {
      moteur
        ..addPostFrameCallback((Duration _) => _rangMontre = rangCourant())
        ..scheduleFrame();
    });
  }

  /// Vrai quand le navigateur vient d'avancer. Sans rang connu : faux, la regle
  /// du retour.
  static bool _vientDAvancer() {
    final int? arrivee = rangCourant();
    final int? montre = _rangMontre;
    _rangMontre = arrivee;
    return arrivee != null && montre != null && arrivee > montre;
  }

  /// Avance d'une entree dans l'historique du navigateur (le retour refuse y
  /// ramene) ; `false` hors du web. Remplacable dans un test.
  @visibleForTesting
  static bool Function() avancerHistorique = historique.avancerDansLeNavigateur;

  /// Le contexte retenu : celui de la derniere page d'un contexte montree,
  /// sinon celui garde dans l'onglet pour la meme personne (rechargement),
  /// sinon `null`.
  static String? get contexteRetenu => contexteRetenuPour(personne?.call());

  /// [contexteRetenu] pour la personne [profil] (lue par l'espace ouvert du
  /// compte, qui connait sa session).
  static String? contexteRetenuPour(String? profil) {
    if (_dernierContexte != null || _gardeLue || profil == null) {
      return _dernierContexte;
    }
    _gardeLue = true;
    final String? brut = onglet.lireDansOnglet(cleGarde);
    final int separateur = brut?.indexOf('|') ?? -1;
    if (brut == null || separateur <= 0) return null;
    if (brut.substring(0, separateur) != profil) return null;
    final String contexte = brut.substring(separateur + 1);
    if (!racinesDesContextes.contains(contexte)) return null;
    return _dernierContexte = contexte;
  }

  /// Le contexte de la page montree, sinon le contexte retenu (une page
  /// commune) ; `null` sans routeur.
  static String? get contexteIci {
    final Uri? ici = _adresse;
    if (ici == null) return null;
    return contexteDe(ici.path) ?? contexteRetenu;
  }

  /// Note l'adresse que le routeur vient de montrer (`routeurProvider`, a
  /// chaque changement) : une page d'un contexte en fait le contexte retenu,
  /// une page commune garde celui d'ou l'on vient. H19-E : passer d'un
  /// contexte a un autre s'annonce ; la connexion oublie tout.
  static void noterAdresse(Uri adresse) {
    _noterLeRang();
    if (adresse.path == Routes.connexion ||
        adresse.path.startsWith('${Routes.connexion}/')) {
      _oublierLaVisite();
      return;
    }
    final String? contexte = contexteDe(adresse.path);
    if (contexte == null) return;
    final String? quitte = _contexteVu;
    final bool renvoye = _renvoiVers == adresse.path;
    _renvoiVers = null;
    _dernieresAdresses[contexte] = adresse;
    _contexteVu = contexte;
    _gardeLue = true;
    if (_dernierContexte != contexte) {
      _dernierContexte = contexte;
      final String? qui = personne?.call();
      if (qui != null) onglet.ecrireDansOnglet(cleGarde, '$qui|$contexte');
    }
    if (renvoye || quitte == null || quitte == contexte) return;
    final Uri? retour = _dernieresAdresses[quitte];
    if (retour != null) {
      annoncer?.call((ici: contexte, autre: quitte, vers: retour));
    }
  }

  /// Le routeur dit chaque decision de sa redirection ([demande], et [vers]
  /// l'adresse ou il renvoie, ou `null`). Un renvoi d'un espace a un autre
  /// n'est pas un geste de la personne : l'arrivee a [vers] ne s'annonce pas.
  /// Une autre demande efface ce renvoi (la chaine de redirection redemande
  /// d'abord [vers] lui-meme).
  static void noterRenvoi({required Uri demande, required String? vers}) {
    final String? cible = vers == null ? null : Uri.tryParse(vers)?.path;
    if (cible != null && contexteDe(cible) != contexteDe(demande.path)) {
      _renvoiVers = cible;
      return;
    }
    if (_renvoiVers != demande.path) _renvoiVers = null;
  }

  /// L'enfant choisi sur l'accueil de la famille (`selectionEleveProvider`),
  /// pose par le routeur ; nul : aucun.
  static String? Function()? enfantChoisi;

  /// Oublie le routeur et le contexte (routeur detruit : deconnexion, tests).
  static void oublier() {
    routeur = null;
    enfantChoisi = null;
    personne = null;
    annoncer = null;
    _oublierLaVisite();
  }

  static void _oublierLaVisite() {
    _dernierContexte = null;
    _renvoiVers = null;
    _gardeLue = false;
    _contexteVu = null;
    _rangMontre = null;
    _dernieresAdresses.clear();
    onglet.ecrireDansOnglet(cleGarde, null);
  }

  /// Vrai quand la garde des contextes agit : sur le web, ou le retour du
  /// navigateur arrive ici. Les tests la forcent.
  @visibleForTesting
  static bool gardeContextes = kIsWeb;

  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    // H19-E (S1-1) : lue avant toute attente, la sonde ne vaut que pour
    // cette arrivee. Une alerte touchee ouvre sa cible, feuille ouverte ou
    // non, dans l'espace de la cible : le routeur l'ouvre (`go`).
    final bool avance = _vientDAvancer();
    if (adresseVenueDAilleurs(routeInformation.uri)) {
      await FeuillesOuvertes.quitterLaPage();
      return false;
    }
    if (avance) {
      await FeuillesOuvertes.quitterLaPage(details: false);
    } else if (await FeuillesOuvertes.fermerFeuilleVisible()) {
      return true;
    }
    return _garderLeContexte(routeInformation.uri);
  }

  bool _garderLeContexte(Uri cible) {
    final Uri? ici = _adresse;
    if (!gardeContextes || ici == null) return false;
    final String? retenu = contexteRetenu;
    final bool autreContexte = retourChangeDeContexte(
      depuis: ici.path,
      vers: cible.path,
      contexteRetenu: retenu,
    );
    if (!autreContexte &&
        !retourChangeDEnfant(cible: cible, choisi: enfantChoisi?.call())) {
      return false;
    }
    // H19-G (enseignant S3-4) : le navigateur a deja recule d'une entree ; on
    // l'y ramene (il avance d'une entree) au lieu de reecrire l'entree
    // d'avant : l'historique ne raccourcit plus a chaque appui refuse.
    // Repli (navigateur qui ne peut pas avancer) : l'entree d'avant porte
    // l'adresse courante, comme avant.
    if (!avancerHistorique()) {
      unawaited(
        SystemNavigator.routeInformationUpdated(uri: ici, replace: true),
      );
    }
    // H19-E (S3-4) : le retour refuse ne se tait plus : l'avis du haut dit
    // ou l'on est et porte le geste volontaire qui mene a l'autre espace.
    final String? depuis = contexteDe(ici.path) ?? retenu;
    final String? vers = contexteDe(cible.path);
    if (autreContexte && depuis != null && vers != null) {
      annoncer?.call((ici: depuis, autre: vers, vers: cible));
    }
    return true;
  }
}

/// Sur ordinateur, Echap fait ce que fait la fleche de la page affichee
/// ([FlecheDePage]) : la page empilee se ferme et celle d'avant revient a sa
/// place. Echap n'agit que si rien d'autre ne l'a pris (une boite, une feuille,
/// un volet qui a le focus le gardent pour eux ; l'avis du haut le prend en
/// premier, [prendre]), jamais dans un champ de saisie (ce qui est tape ne se
/// perd pas), et jamais sans fleche affichee.
abstract final class EchapRecule {
  static KeyEvent? _pris;

  /// Une couche plus haute que la page (l'avis du haut, la sortie du Focus
  /// du Studio) a pris cet appui : la page ne recule pas en plus.
  static void prendre(KeyEvent evenement) => _pris = evenement;

  /// Lu apres l'arbre du focus (`FocusManager.addLateKeyEventHandler`).
  static KeyEventResult touche(KeyEvent evenement) {
    if (evenement is! KeyDownEvent ||
        evenement.logicalKey != LogicalKeyboardKey.escape ||
        identical(evenement, _pris)) {
      return KeyEventResult.ignored;
    }
    final BuildContext? focus = FocusManager.instance.primaryFocus?.context;
    if (focus != null &&
        (focus.widget is EditableText ||
            focus.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return KeyEventResult.ignored;
    }
    final VoidCallback? fleche = FlecheDePage.affichee();
    if (fleche == null) return KeyEventResult.ignored;
    fleche();
    return KeyEventResult.handled;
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
  // Partage : la direction qui a donne le cours ecrit son point sans quitter
  // son bureau.
  if (Routes.estPointSeance(page)) return null;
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

/// Vrai quand revenir a [cible] changerait l'enfant choisi sur l'accueil de la
/// famille : son adresse porte l'enfant et ce n'est pas celui que la famille
/// regarde ([choisi]). Le selecteur des profils remplace l'adresse, mais le
/// navigateur en garde une entree par enfant : sans cette garde, le retour
/// changeait de profil.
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
/// glissement, navigateur retire) : le registre ne fuit pas. Le detail qu'une
/// liste ouvre sur sa propre page (`ListeSousDetail`) y entre aussi : il n'a pas
/// d'adresse, et le retour du navigateur quitterait la page.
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

  /// Ferme la surface du dessus : une feuille inscrite, ou ce qu'un geste a pose
  /// sur la page sans adresse. Vrai quand il y en avait une a l'ecran : le retour
  /// est alors consomme, meme si elle interdit sa fermeture (comme un retour
  /// Android).
  ///
  /// [republier] faux (une adresse venue d'ailleurs, H19-E) : la nouvelle
  /// adresse est celle a ouvrir, rien n'est remis dans le navigateur.
  static Future<bool> fermerFeuilleVisible({bool republier = true}) async {
    final NavigatorState? navigateur = _aReculer();
    if (navigateur == null) return false;
    final Uri? adresse = GoRouter.maybeOf(navigateur.context)
        ?.routerDelegate
        .currentConfiguration
        .uri;
    await navigateur.maybePop();
    // La barre d'adresse a deja recule : on y remet l'adresse courante, en
    // nouvelle entree, pour que le retour suivant mene a l'onglet precedent.
    if (republier && adresse != null) {
      unawaited(
        SystemNavigator.routeInformationUpdated(uri: adresse, replace: false),
      );
    }
    return true;
  }

  /// Une autre page s'ouvre (« Avancer », une adresse venue d'ailleurs) : ce qu'un
  /// geste a pose sur celle-ci part, sans animation. Dans un onglet quitte, une
  /// sortie animee s'arreterait en route et se verrait au retour. Une surface qui
  /// interdit sa fermeture reste. [details] vrai : sans rien par-dessus, le detail
  /// ouvert sur la page se referme aussi.
  static Future<void> quitterLaPage({bool details = true}) async {
    NavigatorState? navigateur = _surfaceSansAdresse();
    if (navigateur == null) {
      if (details) await fermerFeuilleVisible(republier: false);
      return;
    }
    while (navigateur != null) {
      final Route<Object?> dessus = _dessus(navigateur)!;
      if (dessus.popDisposition != RoutePopDisposition.pop) {
        await navigateur.maybePop();
        return;
      }
      navigateur.removeRoute(dessus);
      navigateur = _surfaceSansAdresse();
    }
  }

  /// Le navigateur qui porte la surface du dessus ; `null` quand la page n'a rien
  /// par-dessus elle.
  static NavigatorState? _aReculer() {
    for (final FeuilleInscrite f in _pile.reversed) {
      if (!f._enScene()) continue;
      final BuildContext contexte = f._contexte();
      return contexte.mounted ? _duDessus(Navigator.of(contexte)) : null;
    }
    return _surfaceSansAdresse();
  }

  /// Le navigateur dont la route du dessus n'est pas une page du routeur, de la
  /// racine a l'onglet montre : une boite, un calendrier, une image en grand.
  static NavigatorState? _surfaceSansAdresse() {
    final GoRouterDelegate? pages = RetourFermeFeuille.routeur
        ?.call()
        ?.routerDelegate;
    NavigatorState? navigateur = pages?.navigatorKey.currentState;
    RouteMatchBase? page = pages?.currentConfiguration.matches.lastOrNull;
    while (navigateur != null) {
      final Route<Object?>? dessus = _dessus(navigateur);
      if (dessus == null) return null;
      if (dessus.settings is! Page<Object?>) return navigateur;
      if (page is! ShellRouteMatch) return null;
      navigateur = page.navigatorKey.currentState;
      page = page.matches.lastOrNull;
    }
    return null;
  }

  /// La route du dessus de [navigateur].
  static Route<Object?>? _dessus(NavigatorState navigateur) {
    Route<Object?>? dessus;
    navigateur.popUntil((Route<Object?> route) {
      dessus = route;
      return true;
    });
    return dessus;
  }

  /// Le navigateur a reculer : [navigateur], ou un plus haut quand une boite (une
  /// confirmation, sur ordinateur) y couvre la page. Elle se ferme la premiere.
  static NavigatorState _duDessus(NavigatorState navigateur) {
    NavigatorState dessus = navigateur;
    ModalRoute<Object?>? page = ModalRoute.of(navigateur.context);
    while (page != null) {
      final NavigatorState? plusHaut = page.navigator;
      if (plusHaut == null) break;
      if (!page.isCurrent) dessus = plusHaut;
      page = ModalRoute.of(plusHaut.context);
    }
    return dessus;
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

// Les mots d'un changement d'espace, une seule fois pour tous les ecrans, a
// cote des contextes qu'ils nomment ([racinesDesContextes]) : le bureau de la
// direction, l'espace enseignant, comptable, de controle, l'espace de la
// famille et l'espace eleve.
//
// La regle : le retour ne change jamais d'espace ; un geste volontaire qui
// ouvre une page d'un autre espace l'ouvre en remplacant, et le routeur
// l'annonce en haut (« Vous etes dans ... », « Revenir a ... ») ; une ligne qui
// mene ailleurs le dit sur son libelle (« Ouvrir dans ... »).

/// « Vous etes dans ... » pour l'espace de racine [racine], ou `null` pour
/// une racine inconnue.
String? vousEtesDans(String racine) => switch (racine) {
  Routes.admin => t.nav.espaces.dans.bureau,
  '/enseignant' => t.nav.espaces.dans.enseignant,
  Routes.comptable => t.nav.espaces.dans.comptable,
  Routes.controleur => t.nav.espaces.dans.controle,
  Routes.tuteurAccueil => t.nav.espaces.dans.famille,
  Routes.eleve => t.nav.espaces.dans.eleve,
  _ => null,
};

/// « Revenir a ... » pour l'espace de racine [racine], ou `null`.
String? revenirA(String racine) => switch (racine) {
  Routes.admin => t.nav.espaces.revenir.bureau,
  '/enseignant' => t.nav.espaces.revenir.enseignant,
  Routes.comptable => t.nav.espaces.revenir.comptable,
  Routes.controleur => t.nav.espaces.revenir.controle,
  Routes.tuteurAccueil => t.nav.espaces.revenir.famille,
  Routes.eleve => t.nav.espaces.revenir.eleve,
  _ => null,
};

/// « Ouvrir dans ... » pour l'espace de racine [racine], ou `null`.
String? ouvrirDans(String racine) => switch (racine) {
  Routes.admin => t.nav.espaces.ouvrir.bureau,
  '/enseignant' => t.nav.espaces.ouvrir.enseignant,
  Routes.comptable => t.nav.espaces.ouvrir.comptable,
  Routes.controleur => t.nav.espaces.ouvrir.controle,
  Routes.tuteurAccueil => t.nav.espaces.ouvrir.famille,
  Routes.eleve => t.nav.espaces.ouvrir.eleve,
  _ => null,
};

/// La racine de l'espace ou [chemin] mene, quand ce n'est pas celui ou l'on
/// est ; `null` quand [chemin] reste dans l'espace courant ou mene a une
/// page commune (le Compte, la salle, la recherche), ou quand l'espace
/// courant n'est pas connu (aucun routeur : un test d'ecran seul).
String? espaceAilleurs(String chemin) {
  final String? cible = contexteDe(chemin);
  final String? ici = RetourFermeFeuille.contexteIci;
  if (cible == null || ici == null || cible == ici) return null;
  return ouvrirDans(cible) == null ? null : cible;
}
