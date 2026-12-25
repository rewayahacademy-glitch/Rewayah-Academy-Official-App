// H19-F (S1-02) : le parent qui suit aussi des cours recharge depuis ses
// paiements d'eleve SANS quitter son espace. Avant ce lot, « Recharger »
// ouvrait la recharge de la famille (`/tuteur/foyer/recharge`), et l'abandon,
// la fin du paiement et « Retour aux soldes » le posaient sur le Foyer de la
// famille. Une seule page de recharge : la meme, a une adresse de l'eleve.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_mes_finances.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/suivi_paiement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/features/demo/finance_demo.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart'
    show RechargeFoyerPage, ResultatRechargePage;
import 'package:rewayah_academy/features/foyer/recharge_selon_espace.dart';
import 'package:rewayah_academy/features/mon_espace_adulte/mes_finances_page.dart';

import '../../router/support_routeur.dart' show lieu, stabiliser;
import 'support_accueil_adulte_route.dart';

final FinancesProfil _moi = DonneesFinanceDemo.financesAdulte(
  profilId: 'p-guardian',
  prenom: 'Karim',
);

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await stabiliser(tester);
}

String _chemin(GoRouter routeur) => Uri.parse(lieu(routeur)).path;

void main() {
  group('la recharge parle de l espace d ou elle part', () {
    test('l adresse de retour du prestataire garde l espace', () {
      expect(
        espaceDeLaRecharge('${Routes.eleveFinancesRecharge}?profils=a'),
        EspaceRecharge.eleveAdulte,
      );
      expect(
        espaceDeLaRecharge(Routes.eleveFinancesRechargeResultat),
        EspaceRecharge.eleveAdulte,
      );
      expect(
        espaceDeLaRecharge('${Routes.tuteurFoyerRecharge}?profils=a'),
        EspaceRecharge.famille,
      );
      expect(espaceDeLaRecharge(''), EspaceRecharge.famille);
      expect(espaceDeLaRecharge(Routes.eleveFinances), EspaceRecharge.famille);
      expect(
        Uri.parse(
          resultatApresPaiement(
            '${Routes.eleveFinancesRecharge}?profils=a',
            'COMMANDE_ID',
          ),
        ).path,
        Routes.eleveFinancesRechargeResultat,
      );
      expect(
        Uri.parse(
          resultatApresPaiement(Routes.tuteurFoyerRecharge, 'COMMANDE_ID'),
        ).path,
        Routes.tuteurFoyerRechargeResultat,
      );
    });
  });

  testWidgets('« Recharger » ouvre la recharge dans son espace d eleve ; '
      'l abandon ramene a ses paiements', (WidgetTester tester) async {
    final GoRouter routeur = await monterAccueilAdulteReel(
      tester,
      surcharges: <Override>[
        ...surchargesAccueilAdulte(),
        portMesFinancesProvider.overrideWithValue(MesFinancesDemo(_moi)),
        portRechargeFoyerProvider.overrideWithValue(RechargeAdulteDemo(_moi)),
      ],
      depart: Routes.eleveFinances,
    );
    expect(find.byType(MesFinancesPage), findsOneWidget);
    await _toucher(tester, find.byKey(FinancesElevePage.rechargerKey));

    expect(_chemin(routeur), Routes.eleveFinancesRecharge);
    final RechargeFoyerPage page = tester.widget<RechargeFoyerPage>(
      find.byType(RechargeFoyerPage),
    );
    expect(page.preselection, <String>{_moi.profilId});
    // Son seul profil : aucune finance d'un autre membre lue.
    expect(page.regularisation, isFalse);
    expect(page.libelleRevenirPaiements, t.adulte.recharge.revenirMesPaiements);
    // La barre reste celle de l'eleve, destination Accueil allumee.
    expect(tester.widget<NavShell>(find.byType(NavShell)).indexActif, 0);

    await _toucher(tester, find.byType(DisqueRetour).first);
    expect(_chemin(routeur), Routes.eleveFinances);
    expect(find.byType(MesFinancesPage), findsOneWidget);
  });

  testWidgets('le resultat d une recharge de l eleve ramene a ses paiements', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await monterAccueilAdulteReel(
      tester,
      surcharges: <Override>[
        ...surchargesAccueilAdulte(),
        portMesFinancesProvider.overrideWithValue(MesFinancesDemo(_moi)),
        portRechargeFoyerProvider.overrideWithValue(
          const RechargeFoyerFinanceDemo(),
        ),
      ],
      depart: Routes.resultatRechargePour(
        DonneesFinanceDemo.commandeDemo(EtatPaiement.annule),
        eleve: true,
      ),
    );
    expect(_chemin(routeur), Routes.eleveFinancesRechargeResultat);
    expect(find.byType(ResultatRechargePage), findsOneWidget);
    await _toucher(tester, find.byKey(ResultatRechargePage.revenirKey));
    expect(_chemin(routeur), Routes.eleveFinances);
    expect(find.byType(MesFinancesPage), findsOneWidget);
  });
}
