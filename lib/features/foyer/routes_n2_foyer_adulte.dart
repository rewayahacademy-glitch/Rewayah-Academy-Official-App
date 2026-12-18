// Les routes du lot N2 (foyer et eleve adulte, 03/11/2026). Le routeur
// unique (`lib/core/router/app_router.dart`) ne recoit qu'une ligne
// d'inclusion par endroit (G8) :
//   - `routesN2Apprendre()` dans la branche Apprendre de la coquille eleve :
//     Ma classe de l'eleve adulte (E1), la barre allume Apprendre ;
//   - `routesN2Foyer()` sous `/tuteur/foyer` : l'invitation recue (FA2),
//     inviter un second adulte (FA1), la reprise du foyer, cote second adulte
//     et cote titulaire (FA3).
// **Cette fonction ne construit jamais un `GoRouter`.**

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/apprendre/documents_apprendre.dart' show cheminApprendre;
import '../../core/i18n/strings.g.dart';
import '../../core/router/go_route_sure.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../ma_classe_adulte/ma_classe_adulte_page.dart';
import '../tc_mes_groupes/routes_tc_a.dart' show preparerSalleEleve;
import 'invitation_conjoint.dart';
import 'invitation_envoyee.dart';
import 'place_adulte.dart' show AProposForfaitFamillePage, InvitationEnvoyee;
import 'role_foyer.dart';

/// Les adresses du lot N2.
abstract final class RoutesN2 {
  /// Ma classe de l'eleve adulte (E1).
  static const String eleveAdulteClasse = Routes.eleveAdulteClasse;

  /// L'invitation recue par le second adulte (FA2).
  static const String foyerInvitation = '${Routes.tuteurFoyer}/invitation';

  /// Inviter un second adulte (FA1).
  static const String foyerInviter = '${Routes.tuteurFoyer}/inviter';

  /// L'invitation envoyee qui attend sa reponse : renvoyer, annuler
  /// (INVITATION-SECOND-ADULTE, 07/11/2026).
  static const String foyerInvitationEnvoyee =
      '${Routes.tuteurFoyer}/invitation-envoyee';

  /// « A propos du forfait famille » (E6) : une page du routeur, plus une
  /// page poussee a la main (TRANSITIONS, 11/11/2026).
  static const String foyerAProposForfait =
      '${Routes.tuteurFoyer}/a-propos-forfait';

  /// La demande de reprise, cote second adulte (FA3).
  static const String foyerReprise = '${Routes.tuteurFoyer}/reprise';

  /// La demande de reprise, cote titulaire (FA3).
  static const String foyerRepriseTitulaire =
      '${Routes.tuteurFoyer}/reprise/titulaire';
}

/// E1 : Ma classe, dans la branche Apprendre.
List<GoRoute> routesN2Apprendre() => <GoRoute>[
  GoRouteSure(
    path: RoutesN2.eleveAdulteClasse,
    builder: (BuildContext contexte, GoRouterState _) => MaClasseAdultePage(
      onRejoindre: (GroupSummaryVM groupe) =>
          preparerSalleEleve(contexte, groupe),
      onVoirRessources: (String groupeId) =>
          GoRouter.of(contexte).go(cheminApprendre(groupe: groupeId)),
    ),
  ),
];

/// FA1 a FA3 : les sous-routes du Foyer (chemins relatifs a `/tuteur/foyer`).
List<GoRoute> routesN2Foyer() => <GoRoute>[
  GoRouteSure(
    path: 'invitation',
    builder: (BuildContext contexte, GoRouterState _) {
      void foyer() => GoRouter.of(contexte).go(Routes.tuteurFoyer);
      return InvitationRecuePage(
        onRetour: () => retourBureau(contexte, repli: Routes.tuteurFoyer),
        // Le bouton mene au Foyer et le dit (MON-ESPACE-ADULTE-SUPPR).
        libelleSuite: t.parcours.retourFoyer,
        onSuite: (EtatInvitationRecue _) => foyer(),
        onRetourApresReponse: (EtatInvitationRecue _) => foyer(),
      );
    },
  ),
  GoRouteSure(
    path: 'inviter',
    builder: (BuildContext _, GoRouterState _) => const _InviterDepuisFoyer(),
  ),
  GoRouteSure(
    path: 'invitation-envoyee',
    builder: (BuildContext _, GoRouterState _) =>
        const _InvitationEnvoyeeDepuisFoyer(),
  ),
  GoRouteSure(
    path: 'a-propos-forfait',
    builder: (BuildContext contexte, GoRouterState _) =>
        AProposForfaitFamillePage(
          onRetour: () => retourBureau(contexte, repli: Routes.tuteurFoyer),
        ),
  ),
  GoRouteSure(
    path: 'reprise',
    builder: (BuildContext contexte, GoRouterState _) => RepriseFoyerPage(
      onRetour: () => retourBureau(contexte, repli: Routes.tuteurFoyer),
      // L'etat se relit sur la page meme : la demande deposee s'y lit.
      onDeposee: () {},
    ),
    routes: <GoRoute>[
      GoRouteSure(
        path: 'titulaire',
        builder: (BuildContext contexte, GoRouterState _) =>
            RepriseTitulairePage(
              onRetour: () => retourBureau(contexte, repli: Routes.tuteurFoyer),
              // Le refus se relit sur la page meme.
              onRefusee: () {},
            ),
      ),
    ],
  ),
];

/// « Inviter un second adulte » depuis le Foyer : la place offerte suit le
/// genre enregistre du titulaire (`mon_role_foyer()`), forme neutre sinon.
class _InviterDepuisFoyer extends ConsumerWidget {
  const _InviterDepuisFoyer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RoleFoyerLu? lu = ref.watch(roleFoyerProvider).value;
    void foyer() => GoRouter.of(context).go(Routes.tuteurFoyer);
    return InviterConjointPage(
      placeFeminine: lu?.placeFeminine,
      depuisFoyer: true,
      onAbandon: foyer,
      onTerminee: () {
        // La ligne « Invitation envoyee » du Foyer se relit.
        ref.invalidate(invitationEnvoyeeProvider);
        foyer();
      },
    );
  }
}

/// L'invitation envoyee, depuis le Foyer : adresse, echeance, « Renvoyer
/// l'invitation » et « Annuler l'invitation ». Sans invitation en attente
/// (acceptee, annulee, expiree entre-temps), l'etat le dit.
class _InvitationEnvoyeeDepuisFoyer extends ConsumerWidget {
  const _InvitationEnvoyeeDepuisFoyer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void foyer() => GoRouter.of(context).go(Routes.tuteurFoyer);
    final AsyncValue<InvitationEnAttente?> lue = ref.watch(
      invitationEnvoyeeProvider,
    );
    Widget page(Widget contenu) => PageShell(
      titre: t.adulte.famille.place.invitationEnvoyee,
      onRetour: () => retourBureau(context, repli: Routes.tuteurFoyer),
      child: contenu,
    );
    return switch (lue) {
      AsyncData<InvitationEnAttente?>(:final InvitationEnAttente? value)
          when value != null =>
        InvitationEnvoyeePage(
          invitation: InvitationEnvoyee(courriel: value.courriel),
          attente: value,
          onRetour: () => retourBureau(context, repli: Routes.tuteurFoyer),
          onAnnulee: () {
            ref.invalidate(invitationEnvoyeeProvider);
            foyer();
          },
        ),
      AsyncData<InvitationEnAttente?>() => page(
        EtatSysteme(
          nature: NatureEtat.ressourceExpiree,
          titre: t.adulte.invitation.renvoiPerimee,
        ),
      ),
      AsyncError<InvitationEnAttente?>() => page(
        EtatSysteme(
          nature: NatureEtat.echecServeur,
          onAction: () => ref.invalidate(invitationEnvoyeeProvider),
        ),
      ),
      _ => page(const Skeleton.liste(lignes: 2)),
    };
  }
}
