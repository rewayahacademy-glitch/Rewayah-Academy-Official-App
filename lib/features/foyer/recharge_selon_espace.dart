// H19-F (S1-02, 18/12/2026) : la recharge et son resultat, LA MEME page dans
// les deux espaces qui l'ouvrent.
//
// Le parent qui suit aussi des cours touchait « Recharger » dans ses finances
// d'eleve : la recharge s'ouvrait dans l'espace de la famille, et l'abandon, la
// fin du paiement et « Retour aux soldes » le posaient sur le Foyer. La recharge
// garde maintenant l'espace d'ou elle part : la famille sous
// `/tuteur/foyer/recharge`, l'eleve adulte sous `/eleve/finances/recharge`.
// Une seule page de recharge (`RechargeFoyerPage`) et un seul resultat
// (`ResultatRechargePage`) : seuls l'adresse, la sortie et ce qui se relit
// apres le paiement dependent de l'espace.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/capacites/port_mes_finances.dart'
    show mesFinancesProvider, mesMouvementsProvider;
import '../../core/finance/montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import 'finances_foyer.dart' show financesFoyerProvider;
import 'invitation_conjoint.dart' show RechargeFoyerPage, ResultatRechargePage;

/// L'espace d'ou part une recharge.
enum EspaceRecharge {
  /// L'espace de la famille (`/tuteur/foyer/recharge`).
  famille,

  /// L'espace de l'eleve adulte (`/eleve/finances/recharge`).
  eleveAdulte,
}

/// L'espace de la recharge ouverte a [route] (l'adresse de l'application,
/// `#` compris ou non) : Stripe ramene le payeur dans cet espace.
EspaceRecharge espaceDeLaRecharge(String route) {
  final String chemin = route.split('?').first;
  return chemin == Routes.eleveFinancesRecharge ||
          chemin.startsWith('${Routes.eleveFinancesRecharge}/')
      ? EspaceRecharge.eleveAdulte
      : EspaceRecharge.famille;
}

/// L'adresse du resultat ou le prestataire ramene apres un paiement parti de
/// [route], [marque] a la place de l'identifiant de la commande.
String resultatApresPaiement(String route, String marque) =>
    Routes.resultatRechargePour(
      marque,
      eleve: espaceDeLaRecharge(route) == EspaceRecharge.eleveAdulte,
    );

/// Ou la recharge ramene quand on l'abandonne ou qu'elle est finie.
String sortieRecharge(EspaceRecharge espace, Map<String, String> parametres) =>
    switch (espace) {
      // L'abandon ramene d'ou la recharge est partie : Compte > Paiements
      // (`?depuis=compte`) ou le Foyer.
      EspaceRecharge.famille =>
        parametres['depuis'] == Routes.origineCompte
            ? Routes.compteTuteurSousPage('paiements')
            : Routes.tuteurFoyer,
      // Ses finances d'eleve, d'ou part sa recharge ; jamais l'espace de
      // la famille.
      EspaceRecharge.eleveAdulte => Routes.eleveFinances,
    };

/// Ce que l'espace relit apres un paiement : jamais les soldes d'avant.
void _relireFinances(BuildContext context, EspaceRecharge espace) {
  final ProviderContainer conteneur = ProviderScope.containerOf(
    context,
    listen: false,
  )..invalidate(financesFoyerProvider);
  if (espace == EspaceRecharge.eleveAdulte) {
    conteneur
      ..invalidate(mesFinancesProvider)
      ..invalidate(mesMouvementsProvider);
  }
}

/// La recharge, ouverte a l'adresse de [etat], dans [espace].
class RechargeSelonEspace extends StatelessWidget {
  /// Cree la page.
  const RechargeSelonEspace({
    required this.etat,
    required this.espace,
    super.key,
  });

  /// L'adresse de la recharge.
  final GoRouterState etat;

  /// L'espace qui l'ouvre.
  final EspaceRecharge espace;

  @override
  Widget build(BuildContext context) {
    final Map<String, String> parametres = etat.uri.queryParameters;
    return RechargeFoyerPage(
      // Une autre selection (« Reessayer » apres un echec, FI-8,
      // `&reprise=`) ouvre une recharge neuve. Sous le resultat, l'adresse
      // garde les memes parametres (plus `commande`, ignore ici) : la page et
      // sa commande restent, et le retour du navigateur montre « Suivre le
      // paiement », jamais un second « Payer » (revue FI-8).
      key: ValueKey<String>(Routes.identiteRecharge(parametres)),
      preselection: <String>{
        for (final String id in (parametres['profils'] ?? '').split(','))
          if (id.isNotEmpty) id,
      },
      montantsInitiaux: Routes.montantsDe(parametres['montants']),
      // Dans son espace, l'eleve adulte ne recharge que son profil : aucune
      // finance d'un autre membre n'est lue pour lui (FI-9b), et
      // « Revenir aux paiements du foyer » ne se dit qu'a la famille.
      regularisation: espace == EspaceRecharge.famille,
      libelleRevenirPaiements: espace == EspaceRecharge.eleveAdulte
          ? t.adulte.recharge.revenirMesPaiements
          : null,
      onAbandon: () =>
          GoRouter.of(context).go(sortieRecharge(espace, parametres)),
      // Apres le paiement, l'espace relit ses finances (soldes, etats) au
      // lieu de montrer les anciennes.
      onTerminee: () {
        _relireFinances(context, espace);
        GoRouter.of(context).go(sortieRecharge(espace, parametres));
      },
      // Le paiement rend une commande : son resultat (FI-8), qui relit
      // l'etat, jamais un succes local ; dans le meme espace.
      onPaye: (String commande) => GoRouter.of(context).go(
        Routes.resultatRechargePour(
          commande,
          recharge: parametres,
          eleve: espace == EspaceRecharge.eleveAdulte,
        ),
      ),
    );
  }
}

/// Le resultat d'une recharge (FI-8, huit etats), dans [espace].
class ResultatRechargeSelonEspace extends StatelessWidget {
  /// Cree la page.
  const ResultatRechargeSelonEspace({
    required this.etat,
    required this.espace,
    super.key,
  });

  /// L'adresse du resultat.
  final GoRouterState etat;

  /// L'espace qui l'ouvre.
  final EspaceRecharge espace;

  @override
  Widget build(BuildContext context) {
    final Map<String, String> parametres = etat.uri.queryParameters;
    return ResultatRechargePage(
      commandeId: parametres['commande'] ?? '',
      // « Retour aux soldes » : ses finances sont relues, jamais les soldes
      // d'avant ; la famille revient au Foyer, l'eleve a ses finances.
      onRevenir: () {
        _relireFinances(context, espace);
        GoRouter.of(context).go(
          espace == EspaceRecharge.famille
              ? Routes.tuteurFoyer
              : Routes.eleveFinances,
        );
      },
      onReprendre: (Map<String, Montant> m) => GoRouter.of(context).go(
        Routes.rechargeReprise(
          m,
          commande: parametres['commande'],
          eleve: espace == EspaceRecharge.eleveAdulte,
        ),
      ),
    );
  }
}
