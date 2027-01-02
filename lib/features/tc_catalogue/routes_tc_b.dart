import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/apprendre/documents_apprendre.dart';
import '../../core/domain/enums.dart';
import '../../core/livres_classe/lettres_du_jeu.dart'
    show leconOuverture, pageLeconOuverture;
import '../../core/livres_classe/livre_classe.dart'
    show AgeLivre, LivreClasse, ReglageLivre;
import '../../core/livres_classe/livre_lu.dart' show LieuLivre;
import '../../core/router/chemin_retour.dart';
import '../../core/router/etat_routeur_sur.dart';
import '../../core/router/go_route_sure.dart';
import '../../core/router/page_differee.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_bibliotheque/capacite_lecture_coran.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart' show lectureProvider;
import '../../core/tc_bibliotheque/ma_lecture.dart' show LectureDe;
import '../livres_classe/jeu_des_lettres_page.dart'
    deferred as d_jeu_des_lettres;
import '../livres_classe/lecteur_livre_page.dart' deferred as d_lecteur_livre;
import '../livres_classe/page_vivante.dart' deferred as d_page_vivante;
import 'bibliotheque_page.dart';
import 'detail_ressource_page.dart';

/// Les chemins de la Bibliotheque, sous le prefixe reserve `/tc/`.
///
/// **Aucun `GoRouter` n'est construit ici.** `tool/verifier_jetons.dart` fait
/// echouer la CI des qu'un second fichier de `lib/` en construit un : le
/// produit n'a qu'un routeur, `lib/core/router/app_router.dart`, et il est
/// PROTECTED. Ce fichier **rend des routes**, Agent Z les monte (decision
/// D-04).
///
/// **Une route ne suffit pas.** `redirection.dart` renvoie toute route hors du
/// prefixe de role vers la racine du role : sans ajustement, ces deux routes
/// seront inatteignables. Et une route sans entree de navigation n'existe pas,
/// or `nav_shell.dart` est plafonne a quatre destinations par assertion.
abstract final class RoutesTcB {
  /// La Bibliotheque.
  static const String bibliotheque = '/tc/bibliotheque';

  /// La fiche d'une ressource.
  static const String ressource = '/tc/bibliotheque/:resourceId';

  /// Le nom du parametre de chemin de [ressource].
  static const String parametreRessource = 'resourceId';

  /// Le nom du parametre de REQUETE qui porte le groupe de contexte.
  ///
  /// Une requete, et non un segment de chemin : [ressource] occupe deja le
  /// segment suivant, et un second segment entrerait en collision avec elle.
  static const String parametreGroupe = 'groupe';

  /// Le chemin de la fiche d'une ressource donnee.
  static String versRessource(String resourceId) => '$bibliotheque/$resourceId';

  /// Le jeu d'un livre, sous l'adresse du livre.
  static const String segmentJeu = 'jouer';

  /// La page vivante d'un livre qui s'ecoute (le Coran avec la voix), sous son
  /// adresse. Celle d'un livre qui se joue est a [segmentJeu].
  static const String segmentEcouter = 'ecouter';

  /// La sourate et le verset ou elle s'ouvre, dans l'adresse.
  static const String parametreSourate = 's';

  /// Le verset, avec [parametreSourate].
  static const String parametreVerset = 'v';

  /// La lecon du jeu (« L2 »), ou le geste ou une lecon jouee s'ouvre (« Les
  /// bras »), dans l'adresse.
  static const String parametreLecon = 'lecon';

  /// La taille choisie dans le livre, dans l'adresse.
  static const String parametreAge = 'age';

  /// L'adresse du jeu d'une lecon, qu'un lien peut ouvrir. Depuis le livre, le
  /// jeu se pose par-dessus : le navigateur garde l'adresse du livre, et
  /// recharger y ramene. Sans [lecon], le jeu s'ouvre la ou la personne en est ;
  /// sans [age], a celui qu'elle a choisi.
  static String versJeu(String resourceId, {String? lecon, AgeLivre? age}) {
    final Map<String, String> demande = <String, String>{
      parametreLecon: ?lecon,
      parametreAge: ?age?.name,
    };
    return Uri(
      path: '${versRessource(resourceId)}/$segmentJeu',
      queryParameters: demande.isEmpty ? null : demande,
    ).toString();
  }

  /// L'adresse de la page vivante d'un livre, ouverte a une sourate et un
  /// verset. Comme le jeu, elle se pose par-dessus le livre.
  static String versEcouter(
    String resourceId, {
    required AgeLivre age,
    int? sourate,
    int? verset,
  }) => Uri(
    path: '${versRessource(resourceId)}/$segmentEcouter',
    queryParameters: <String, String>{
      if (sourate != null) parametreSourate: '$sourate',
      if (sourate != null && verset != null) parametreVerset: '$verset',
      parametreAge: age.name,
    },
  ).toString();

  /// L'adresse de la Bibliotheque vue depuis l'Espace d'un groupe.
  ///
  /// Ecrite ici pour que l'adresse ne soit jamais composee a la main ailleurs.
  /// Elle passe par [Uri] plutot que par une concatenation : l'encodage du
  /// parametre est alors celui de la bibliotheque standard.
  ///
  /// L'adresse est partageable et survit a un rechargement de page sur le Web,
  /// ce qu'aucune autre forme de passage ne fait.
  ///
  /// `ressources_du_groupe` (migration `0033`) refuse l'appelant qui n'est ni
  /// membre, ni tuteur du foyer, ni enseignant, ni admin du groupe demande.
  ///
  /// Elle ne garantit PAS la visibilite ressource par ressource pour celui qui
  /// passe cette porte. Cette fonction est `security definer`, aucune migration
  /// du depot ne pose `force row level security` : elle s'execute en
  /// proprietaire et contourne donc la RLS de `library_resource`. Son corps ne
  /// filtre que l'appartenance au groupe, jamais `access_policy`, jamais
  /// `app_account_valid()` -- la ou la policy `library_resource_lecture`
  /// (migration `0032`) exige les deux et n'ouvre `enseignant_seul` qu'au
  /// `teacher_id` du groupe. Une migration de correction est ecrite dans un lot
  /// voisin ; tant qu'elle n'est pas appliquee, l'ecart reste ouvert.
  static String avecGroupe(String groupeId) => Uri(
    path: bibliotheque,
    queryParameters: <String, String>{parametreGroupe: groupeId},
  ).toString();
}

/// Les routes de la Bibliotheque.
///
/// Le groupe de contexte vient de l'adresse, par le parametre de requete
/// `?groupe=` (voir [RoutesTcB.avecGroupe]) : c'est la seule forme qui survive
/// a un rechargement de page sur le Web, et elle suffit. Aucun parametre de
/// construction ne la double : il ne serait appele par personne.
///
/// Avec groupe ou sans, c'est la meme Bibliotheque : seule la section
/// « Pour ce groupe » change.
List<RouteBase> routesTcB() => <RouteBase>[
  GoRouteSure(
    path: RoutesTcB.bibliotheque,
    // L'eleve n'a pas cette liste, il a celle d'Apprendre. `redirection.dart`
    // l'y conduit quand il la demande ; ce constructeur couvre le retour depuis
    // une fiche (le systeme depile et retombe ici sans repasser par la
    // redirection).
    builder: (BuildContext context, GoRouterState state) =>
        _ListeOuApprendre(groupeId: _groupeDe(state)),
    routes: <RouteBase>[
      GoRouteSure(
        path: ':${RoutesTcB.parametreRessource}',
        builder: (BuildContext context, GoRouterState state) => _ressource(
          context,
          state.pathParameters[RoutesTcB.parametreRessource] ?? '',
        ),
        routes: <RouteBase>[
          GoRouteSure(
            path: RoutesTcB.segmentJeu,
            builder: (BuildContext context, GoRouterState state) => _jeu(
              context,
              state.pathParameters[RoutesTcB.parametreRessource] ?? '',
              state.uri.queryParameters,
            ),
          ),
          GoRouteSure(
            path: RoutesTcB.segmentEcouter,
            builder: (BuildContext context, GoRouterState state) => _ecouter(
              context,
              state.pathParameters[RoutesTcB.parametreRessource] ?? '',
              state.uri.queryParameters,
            ),
          ),
        ],
      ),
    ],
  ),
];

/// La page d'un document. Un livre de classe s'ouvre aussitot, a la derniere
/// page lue, sans fiche entre sa couverture et son texte (directeur,
/// 23/12/2026 : « normalement on clique sur une couverture et c'est ouvert ») ;
/// tout autre document garde sa fiche.
Widget _ressource(BuildContext context, String resourceId) {
  final LivreClasse? livre = LivreClasse.deRessource(resourceId);
  if (livre == null) return DetailRessourcePage(resourceId: resourceId);
  return PageDifferee(
    cle: 'routes_tc_b.d_lecteur_livre',
    charger: d_lecteur_livre.loadLibrary,
    construire: () => d_lecteur_livre.LecteurLivrePage(
      key: ValueKey<LivreClasse>(livre),
      livre: livre,
      onRetour: () => _retourDuLivre(context),
      onJouer: livre == LivreClasse.apprendre || livre.seJoue
          ? (String lecon, AgeLivre age) => unawaited(
              GoRouter.of(context).push(
                RoutesTcB.versJeu(
                  resourceId,
                  // Les premieres pages menent au jeu, pas a une lecon.
                  lecon: lecon == leconOuverture ? null : lecon,
                  age: age,
                ),
              ),
            )
          : null,
      onEcouter: !livre.sEcoute
          ? null
          : (LieuLivre lieu, AgeLivre age) => unawaited(
              GoRouter.of(context).push(
                RoutesTcB.versEcouter(
                  resourceId,
                  age: age,
                  sourate: lieu.chapitre,
                  verset: lieu.debut,
                ),
              ),
            ),
    ),
  );
}

/// Le jeu d'« Apprendre a lire », ou la lecon jouee d'un livre dessine. Un livre
/// qui n'a ni l'un ni l'autre montre ses pages.
Widget _jeu(
  BuildContext context,
  String resourceId,
  Map<String, String> adresse,
) {
  final LivreClasse? livre = LivreClasse.deRessource(resourceId);
  final String? lecon = adresse[RoutesTcB.parametreLecon];
  if (livre != null && livre.seJoue) {
    return _pageVivante(context, livre, adresse, <String, String>{
      if (lecon != null && lecon.isNotEmpty) 'moment': lecon,
    });
  }
  if (livre != LivreClasse.apprendre) return _ressource(context, resourceId);
  if (lecon == leconOuverture) {
    return _pageVivante(
      context,
      LivreClasse.apprendre,
      adresse,
      const <String, String>{},
      lecon: pageLeconOuverture,
    );
  }
  return PageDifferee(
    cle: 'routes_tc_b.d_jeu_des_lettres',
    charger: d_jeu_des_lettres.loadLibrary,
    construire: () => d_jeu_des_lettres.JeuDesLettresPage(
      age: AgeLivre.depuis(adresse[RoutesTcB.parametreAge]),
      lecon: lecon,
      onLecon: (AgeLivre age) => unawaited(
        GoRouter.of(
          context,
        ).push(RoutesTcB.versJeu(resourceId, lecon: leconOuverture, age: age)),
      ),
      onRetour: () =>
          retourBureau(context, repli: RoutesTcB.versRessource(resourceId)),
    ),
  );
}

/// La page vivante d'un livre qui s'ecoute. Un autre livre montre ses pages.
Widget _ecouter(
  BuildContext context,
  String resourceId,
  Map<String, String> adresse,
) {
  final LivreClasse? livre = LivreClasse.deRessource(resourceId);
  if (livre == null || !livre.sEcoute) return _ressource(context, resourceId);
  return _pageVivante(context, livre, adresse, <String, String>{
    for (final String k in <String>[
      RoutesTcB.parametreSourate,
      RoutesTcB.parametreVerset,
    ])
      if (int.tryParse(adresse[k] ?? '') case final int n) k: '$n',
  });
}

/// L'ecran qui ouvre la page vivante de [livre] a [endroit], a la taille que dit
/// l'[adresse].
Widget _pageVivante(
  BuildContext context,
  LivreClasse livre,
  Map<String, String> adresse,
  Map<String, String> endroit, {
  String? lecon,
}) => PageDifferee(
  cle: 'routes_tc_b.d_page_vivante',
  charger: d_page_vivante.loadLibrary,
  construire: () => d_page_vivante.PageVivanteLivre(
    livre: livre,
    age:
        AgeLivre.depuis(adresse[RoutesTcB.parametreAge]) ?? _ageChoisi(context),
    endroit: endroit,
    lecon: lecon,
    onRetour: () => retourBureau(
      context,
      repli: RoutesTcB.versRessource(livre.ressourceId),
    ),
  ),
);

/// L'age de qui ouvre une page vivante sans passer par son livre.
AgeLivre _ageChoisi(BuildContext context) {
  final LectureDe lecture = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(lectureProvider);
  return ReglageLivre.ageDe(mode: lecture.mode, profil: lecture.age);
}

/// Le retour d'un livre, comme celui d'une fiche : l'ecran que l'adresse
/// demande (`?retour=`, la bibliotheque d'une classe), sinon l'ecran d'en
/// dessous, sinon la Bibliotheque de la personne.
void _retourDuLivre(BuildContext context) {
  final String? retour = cheminRetourValide(
    adresseRouteurSur(context)?.queryParameters['retour'],
  );
  if (retour != null) return GoRouter.of(context).go(retour);
  final String bibliotheque = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(cheminBibliothequeProvider);
  final GoRouter routeur = GoRouter.of(context);
  // Sous un livre ouvert par son adresse, il y a la Bibliotheque de
  // l'application : la direction n'y entre pas, elle finissait a son accueil.
  if (bibliotheque != RoutesTcB.bibliotheque &&
      routeur.routerDelegate.currentConfiguration.lastOrNull
          is! ImperativeRouteMatch) {
    return sansEntreeNouvelle(context, () => routeur.go(bibliotheque));
  }
  retourBureau(context, repli: bibliotheque);
}

/// Le lecteur des livres et leur jeu, charges a la demande.
final List<MorceauDiffere> morceauxDifferesTcB = <MorceauDiffere>[
  ('routes_tc_b.d_lecteur_livre', d_lecteur_livre.loadLibrary),
  ('routes_tc_b.d_jeu_des_lettres', d_jeu_des_lettres.loadLibrary),
  ('routes_tc_b.d_page_vivante', d_page_vivante.loadLibrary),
];

/// Le groupe porte par l'adresse, ou `null` quand elle n'en porte pas.
///
/// Une valeur vide ou blanche vaut absence : une adresse tapee a moitie
/// (`?groupe=`) doit ouvrir la Bibliotheque generale, jamais demander au
/// serveur les ressources d'un groupe dont l'identifiant est la chaine vide.
String? _groupeDe(GoRouterState etat) {
  final String? brut = etat.uri.queryParameters[RoutesTcB.parametreGroupe];
  final String? propre = brut?.trim();
  return (propre == null || propre.isEmpty) ? null : propre;
}

/// La liste d'origine pour l'enseignant et le tuteur ; pour l'eleve, un renvoi
/// vers Apprendre (qui garde la classe d'ou il vient).
class _ListeOuApprendre extends ConsumerStatefulWidget {
  const _ListeOuApprendre({required this.groupeId});

  final String? groupeId;

  @override
  ConsumerState<_ListeOuApprendre> createState() => _ListeOuApprendreEtat();
}

class _ListeOuApprendreEtat extends ConsumerState<_ListeOuApprendre> {
  bool _renvoye = false;

  @override
  Widget build(BuildContext context) {
    // Une session illisible (ecran monte sans source de session : test,
    // galerie) garde la liste d'origine.
    bool eleve;
    try {
      eleve = ref.watch(sessionProvider).role == AppRole.student;
    } on Object {
      eleve = false;
    }
    if (!eleve) {
      return BibliothequePage(groupeId: widget.groupeId);
    }
    // Sous une fiche, cette page n'est pas l'ecran courant : elle attend. Elle
    // renvoie quand la fiche se depile et qu'elle redevient l'ecran courant
    // (`ModalRoute` previent ses dependants du changement).
    final bool courant = ModalRoute.of(context)?.isCurrent ?? true;
    if (!courant) {
      _renvoye = false;
      return const SizedBox.shrink();
    }
    if (!_renvoye) {
      _renvoye = true;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) {
          GoRouter.of(context).go(cheminApprendre(groupe: widget.groupeId));
        }
      });
    }
    return const SizedBox.shrink();
  }
}
