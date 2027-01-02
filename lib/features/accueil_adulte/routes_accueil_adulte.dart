import 'dart:async';

// Les routes reelles de l'Accueil de l'eleve adulte (DASH-EA-PROD).
//
// **Cette fonction ne construit jamais un `GoRouter`** : elle en rend les
// routes, que `app_router.dart` pose dans la branche Accueil de la coquille
// eleve (la destination « Accueil » reste allumee).
//
// L'eleve adulte est un compte eleve : `/eleve` s'ouvre sur l'Accueil adulte
// quand la capacite [capaciteAccueilAdulteProvider] est servie
// ([redirectionAccueilEleve]), jamais d'apres le role. Avant BR-1, aucune
// source serveur (EA-BR-04) : la capacite reste fausse, `/eleve` ne change
// pas, et `/eleve/adulte` demandee par adresse dit « indisponible » sans rien
// inventer (D10).

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/apprendre/documents_apprendre.dart' show cheminApprendre;
import '../../core/magasin/version_magasin.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/go_route_sure.dart';
import '../../core/router/page_differee.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../attente_classe/suivi_attente_page.dart';
import '../classe_tuteur/travail_classe_page.dart'
    deferred as d_travail_classe_page;
import '../com_messages/non_lus_messages.dart';
import '../com_messages/port_messages_metier.dart' show NonLusFil;
import '../foyer/nos_prix_page.dart';
import '../foyer/recharge_selon_espace.dart';
import '../foyer/routes_n2_foyer_adulte.dart' show RoutesN2;
import '../mon_espace_adulte/mes_finances_page.dart';
import '../parcours_offres/parcours_offres_page.dart'
    deferred as d_parcours_offres_page;
import '../semaine/semaine_page.dart' deferred as d_semaine_page;
import '../suivi_famille/suivi_famille_page.dart';
import '../tc_mes_groupes/routes_tc_a.dart' show preparerSalleEleve;
import 'accueil_adulte_page.dart';
import 'historique_seances_adulte_page.dart'
    deferred as d_historique_seances_adulte_page;
import 'retour_accueil_famille.dart';

const String _cleParcours = 'routes_accueil_adulte.d_parcours_offres_page';
const String _cleSeances =
    'routes_accueil_adulte.d_historique_seances_adulte_page';
const String _cleSemaine = 'routes_accueil_adulte.d_semaine_page';
const String _cleTravail = 'routes_accueil_adulte.d_travail_classe_page';

/// Le parcours, les seances passees et le travail de l'eleve adulte, charges a
/// la demande.
final List<MorceauDiffere> morceauxDifferesAccueilAdulte = <MorceauDiffere>[
  (_cleParcours, d_parcours_offres_page.loadLibrary),
  (_cleSeances, d_historique_seances_adulte_page.loadLibrary),
  (_cleTravail, d_travail_classe_page.loadLibrary),
  (_cleSemaine, d_semaine_page.loadLibrary),
];

/// Ou mene `/eleve` : l'Accueil adulte quand la capacite est servie, sinon
/// rien (l'accueil de l'eleve reste). Fonction pure.
String? redirectionAccueilEleve({required bool capaciteAccueilAdulte}) =>
    capaciteAccueilAdulte ? Routes.eleveAdulte : null;

/// Ou mene une adresse de ses finances : nulle part ailleurs pour le compte «
/// eleve autonome », a l'accueil de l'eleve pour tout autre compte. La capacite
/// decide, jamais le role : un compte eleve sans elle (un enfant) n'y entre
/// pas. Fonction pure.
///
/// Tant que la capacite est en lecture, rien n'est decide : la lecture reveille
/// le routeur.
String? redirectionFinancesAdulte({
  required bool eleveAutonome,
  bool enLecture = false,
}) => eleveAutonome || enLecture ? null : Routes.eleve;

/// Une page d'argent de l'eleve adulte. Tant que le serveur n'a pas dit que ce
/// compte est un eleve adulte, rien n'en est construit, pas meme son titre :
/// un enfant qui tape l'adresse voit une attente neutre, puis son accueil.
class PageArgentAdulte extends ConsumerWidget {
  /// Cree la page.
  const PageArgentAdulte({required this.construire, super.key});

  /// La cle de l'attente.
  static const Key cleAttente = ValueKey<String>('argent-adulte-attente');

  /// La page, construite une fois le compte connu.
  final Widget Function() construire;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(sessionProvider.select((SessionState s) => s.eleveAutonome))
      ? construire()
      : const PageShell(key: cleAttente, child: Skeleton.liste(lignes: 4));
}

/// Les routes : l'Accueil adulte, l'historique de ses seances, le suivi de ses
/// demandes et ses finances.
List<GoRoute> routesAccueilAdulte() => <GoRoute>[
  GoRouteSure(
    path: Routes.eleveAdulte,
    builder: (BuildContext contexte, GoRouterState etat) => Consumer(
      builder: (BuildContext contexte, WidgetRef ref, Widget? _) {
        final List<NonLusFil> nonLus = _conversationsNonLues(ref);
        return AccueilAdultePage(
          messagesNonLus: nonLus.length,
          // Une seule conversation : elle s'empile, et le retour rend
          // l'accueil ; plusieurs : l'onglet Messages.
          onMessages: () {
            final GoRouter routeur = GoRouter.of(contexte);
            if (nonLus.length == 1) {
              unawaited(
                routeur.push<void>(Routes.tuteurFilPour(nonLus.single.filId)),
              );
            } else {
              routeur.go(Routes.tuteurMessages);
            }
          },
          onRejoindre: (GroupSummaryVM groupe) =>
              preparerSalleEleve(contexte, groupe),
          onVoirRessources: (String groupeId) =>
              GoRouter.of(contexte).go(cheminApprendre(groupe: groupeId)),
          onVoirDernieresSeances: () =>
              GoRouter.of(contexte).go(Routes.eleveAdulteSeances),
          // La version des magasins ne montre aucun montant.
          onMesFinances: VersionMagasin.active
              ? null
              : () => GoRouter.of(contexte).go(Routes.eleveFinances),
          // N2 (E1) : Ma classe, dans la branche Apprendre.
          onVoirMaClasse: () =>
              GoRouter.of(contexte).go(RoutesN2.eleveAdulteClasse),
          // « Réviser » ouvre le travail donne lui-meme.
          onVoirTravail: () => unawaited(
            GoRouter.of(contexte).push<void>(Routes.eleveAdulteTravail),
          ),
          // Le retour a l'Accueil famille, pour le tuteur qui suit aussi des
          // cours, et pour le compte « Moi » qui a ajoute un enfant.
          // Entre depuis la famille (`retour`), il y revient, sans que la
          // redirection le renvoie ici.
          onRetourAccueilFamille: _retourFamille(
            contexte,
            montre: ref.watch(retourAccueilFamilleProvider),
            retour: cheminRetourValide(etat.uri.queryParameters['retour']),
          ),
        );
      },
    ),
  ),
  // Son propre parcours, la page du parcours de la famille
  // (`ParcoursOffresPage`), pour lui-meme. `/tuteur/parcours/<id>` est hors du
  // prefixe du role `student` : sans cette entree, l'eleve adulte autonome
  // n'avait aucun chemin vers sa fiche.
  GoRouteSure(
    path: Routes.eleveAdulteParcours,
    builder: (BuildContext contexte, GoRouterState _) => Consumer(
      builder: (BuildContext _, WidgetRef ref, Widget? _) {
        final String eleveId =
            ref.watch(
              sessionProvider.select((SessionState s) => s.profileId),
            ) ??
            '';
        return PageDifferee(
          cle: _cleParcours,
          charger: d_parcours_offres_page.loadLibrary,
          construire: () => d_parcours_offres_page.ParcoursOffresPage(
            eleveId: eleveId,
            soi: true,
          ),
        );
      },
    ),
  ),
  GoRouteSure(
    path: Routes.eleveAdulteSeances,
    builder: (BuildContext contexte, GoRouterState _) => PageDifferee(
      cle: _cleSeances,
      charger: d_historique_seances_adulte_page.loadLibrary,
      construire: () =>
          d_historique_seances_adulte_page.HistoriqueSeancesAdultePage(
            onRetour: () => GoRouter.of(contexte).go(Routes.eleveAdulte),
          ),
    ),
  ),
  // « Ma semaine » ; un enfant en est renvoye a son accueil.
  GoRouteSure(
    path: Routes.eleveAdulteSemaine,
    redirect: (BuildContext contexte, GoRouterState _) =>
        _redirectionFinances(contexte),
    builder: (BuildContext _, GoRouterState _) => PageDifferee(
      cle: _cleSemaine,
      charger: d_semaine_page.loadLibrary,
      construire: () =>
          d_semaine_page.SemainePage(pour: d_semaine_page.PourQui.soi),
    ),
  ),
  GoRouteSure(
    path: Routes.eleveAdulteTravail,
    builder: (BuildContext _, GoRouterState _) => PageDifferee(
      cle: _cleTravail,
      charger: d_travail_classe_page.loadLibrary,
      construire: () => d_travail_classe_page.TravailAdultePage(),
    ),
  ),
  // L'eleve adulte autonome suit lui-meme ses demandes.
  GoRouteSure(
    path: Routes.eleveAdulteDemandes,
    builder: (BuildContext _, GoRouterState _) =>
        const SuiviFamillePage(chemins: CheminsSuivi.adulte),
  ),
  GoRouteSure(
    path: '${Routes.eleveAdulteDemandes}/:demandeId',
    // Un seul ecran de suivi ; l'ancienne frise reste le repli.
    builder: (BuildContext _, GoRouterState etat) => DetailDemandeEntree(
      demandeId: etat.pathParameters['demandeId'] ?? '',
      attente: CheminsAttente.adulte,
      ancien: CheminsSuivi.adulte,
    ),
  ),
  // Le suivi de l'attente de sa classe, cinq etapes.
  GoRouteSure(
    path: '${Routes.eleveAdulteAttente}/:demandeId',
    builder: (BuildContext _, GoRouterState etat) => SuiviAttentePage(
      demandeId: etat.pathParameters['demandeId'] ?? '',
      chemins: CheminsAttente.adulte,
    ),
  ),
  // Ses finances, dans la branche Accueil (la destination reste allumee). La
  // page d'arrivee porte le nom de la carte tapee ; sans source serveur, elle
  // dit que rien n'est encore publie.
  GoRouteSure(
    path: Routes.eleveFinances,
    redirect: (BuildContext contexte, GoRouterState _) =>
        _redirectionFinances(contexte),
    builder: (BuildContext contexte, GoRouterState _) => PageArgentAdulte(
      construire: () => MesFinancesPage(
        // H19-F (S1-05) : ouverte par-dessus son parcours (« Voir les
        // paiements »), la fleche y ramene ; sinon son accueil.
        onRetour: () => retourBureau(contexte, repli: Routes.eleveAdulte),
        // LE moteur de recharge du foyer, son seul profil coche (guide, section 4) :
        // jamais un second centre de paiement. H19-F (S1-02) : la meme page,
        // ouverte dans son espace d'eleve, ou l'abandon et la fin le ramenent.
        onRecharger: (String profilId) =>
            GoRouter.of(contexte)
                .go(Routes.rechargePour(<String>[profilId], eleve: true)),
        onMouvements: () =>
            GoRouter.of(contexte).go(Routes.eleveFinancesMouvements),
        onNosPrix: () => GoRouter.of(contexte).go(Routes.eleveFinancesPrix),
      ),
    ),
    routes: <RouteBase>[
      GoRouteSure(
        path: 'mouvements',
        builder: (BuildContext contexte, GoRouterState _) => PageArgentAdulte(
          construire: () => MesMouvementsPage(
            onRetour: () => GoRouter.of(contexte).go(Routes.eleveFinances),
          ),
        ),
      ),
      GoRouteSure(
        path: 'prix',
        builder: (BuildContext contexte, GoRouterState _) => PageArgentAdulte(
          construire: () => NosPrixPage(
            // Ouverte depuis « Mes paiements » ou depuis le Compte : la fleche
            // ramene la d'ou l'on vient.
            onRetour: () => retourBureau(contexte, repli: Routes.eleveFinances),
          ),
        ),
      ),
      // H19-F (S1-02) : la recharge et son resultat, dans son espace (la
      // meme page que celle de la famille, `recharge_selon_espace.dart`).
      GoRouteSure(
        path: 'recharge',
        builder: (BuildContext _, GoRouterState etat) => PageArgentAdulte(
          construire: () => RechargeSelonEspace(
            etat: etat,
            espace: EspaceRecharge.eleveAdulte,
          ),
        ),
        routes: <RouteBase>[
          GoRouteSure(
            path: 'result',
            builder: (BuildContext _, GoRouterState etat) => PageArgentAdulte(
              construire: () => ResultatRechargeSelonEspace(
                etat: etat,
                espace: EspaceRecharge.eleveAdulte,
              ),
            ),
          ),
        ],
      ),
    ],
  ),
];

String? _redirectionFinances(BuildContext contexte) {
  final SessionState session = ProviderScope.containerOf(
    contexte,
    listen: false,
  ).read(sessionProvider);
  return redirectionFinancesAdulte(
    eleveAutonome: session.eleveAutonome,
    enLecture: session.eleveAdulteInconnu,
  );
}

/// Le retour de l'espace de l'eleve vers la famille : l'adresse d'origine quand
/// l'espace la porte, sinon l'Accueil famille, toujours marquee comme un retour
/// volontaire.
VoidCallback? _retourFamille(
  BuildContext contexte, {
  required bool montre,
  required String? retour,
}) {
  if (!montre && retour == null) return null;
  return () => GoRouter.of(contexte).go(
    retour == null || retour == Routes.tuteurAccueil
        ? Routes.familleDepuisEspaceEleve
        : retour,
  );
}

/// Les conversations non lues de l'adulte qui tient un foyer : ses messages
/// vivent dans l'espace de la famille. Un compte d'eleve sans foyer n'en a pas.
List<NonLusFil> _conversationsNonLues(WidgetRef ref) =>
    ref.watch(sessionProvider.select((SessionState s) => s.aUnFoyer))
    ? ref.watch(nonLusFilsProvider).value ?? const <NonLusFil>[]
    : const <NonLusFil>[];
