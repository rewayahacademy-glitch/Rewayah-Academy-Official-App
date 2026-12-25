// REMBOURSEMENT (directeur, 24/12/2026) : la demande se lit chez celui qui paie
// et a la direction. Un enfant ne voit jamais d'argent ; un enseignant ne lit ni
// la somme ni la raison. Aucun des deux n'ouvre une page qui les montre, et leur
// application ne les demande meme pas au serveur. Le comptable ne rend rien : le
// serveur le lui ferme, et aucun bouton ne le lui propose.
//
// Ouvrir une page n'ecrit rien : rien ne se rembourse sans le geste de la
// direction, avant comme apres les demandes de remboursement.

import 'package:flutter/material.dart' show Size;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart'
    show RaisonRemboursement;
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/a_valider_page.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/remboursement_direction.dart';

import '../../fixtures/tuteur/faux_capacites.dart' show FauxPaiementsFoyer;
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../admin_finance/a_valider/support_remboursement_direction.dart';
import 'support_remboursement.dart' show AppelRecu, eleveDuCompte;

/// Ce que les pages de l'argent lisent ; tout autre appel ecrirait, ou n'existe
/// pas dans la base d'avant.
const Set<String> _lectures = <String>{
  'finance_validations_lister',
  'remboursement_eleves_remboursables',
  'remboursement_paiements_eleve',
};

/// Rien n'a ete ecrit, ni envoye.
void _rienNeSePasse(ServeurDirection serveur) {
  expect(serveur.appels, isNotEmpty);
  expect(<String>{
    for (final AppelRecu a in serveur.appels)
      if (!_lectures.contains(a.fonction)) a.fonction,
  }, isEmpty);
  expect(serveur.envois, isEmpty);
}

/// Ouvre [page] sur le vrai routeur, chez une personne de role [role], et rend
/// l'adresse ou elle se trouve.
Future<String> _ouvrir(
  WidgetTester tester,
  ServeurDirection serveur,
  AppRole role,
  String page, {
  Size taille = const Size(390, 844),
}) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    null,
    taille: taille,
    source: FausseSourceSession(sessionActive(role)),
    surcharges: <Override>[
      ...serveur.surcharges(),
      portPaiementsFoyerProvider.overrideWithValue(
        FauxPaiementsFoyer(
          paiements: <PaiementFoyer>[
            PaiementFoyer(
              id: '200',
              montantMineur: 5500,
              devise: 'USD',
              statutServeur: 'confirme',
              date: DateTime.utc(2026, 12, 3),
              justificatifDisponible: false,
            ),
          ],
        ),
      ),
    ],
  );
  routeur.go(page);
  await stabiliser(tester);
  return lieu(routeur);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final (AppRole role, String espace) in <(AppRole, String)>[
    (AppRole.student, Routes.eleve),
    (AppRole.teacher, '/enseignant'),
  ]) {
    for (final String page in <String>[
      Routes.compteTuteurSousPage('paiements'),
      Routes.tuteurFoyer,
      Routes.ficheEleveSousPage(eleveDuCompte, 'mouvements'),
      Routes.eleveFinancesMouvements,
      Routes.adminFinanceAValider,
      Routes.adminFinancePaiements,
    ]) {
      testWidgets('${role.name} : $page reste ferme, et rien n est demande', (
        WidgetTester tester,
      ) async {
        final ServeurDirection serveur = ServeurDirection();
        final String ici = await _ouvrir(tester, serveur, role, page);
        expect(ici, startsWith(espace));
        expect(ici, isNot(page));
        expect(serveur.appels, isEmpty);
        expect(find.textContaining('emboursement'), findsNothing);
      });
    }
  }

  // Le temoin : les memes pages, chez ceux qui les ont, les demandent bien.
  for (final (AppRole role, String page, String lu)
      in <(AppRole, String, String)>[
        (
          AppRole.guardian,
          Routes.compteTuteurSousPage('paiements'),
          'mes_demandes_remboursement',
        ),
        (
          AppRole.admin,
          Routes.adminFinanceAValider,
          'finance_validations_lister',
        ),
      ]) {
    testWidgets('${role.name} : $page s ouvre et lit les demandes', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = ServeurDirection();
      expect(await _ouvrir(tester, serveur, role, page), page);
      expect(serveur.recus(lu), isNotEmpty);
    });
  }

  const Size bureau = Size(1440, 2400);

  // Ces ecrans se publient avant la base qui connait les demandes : ce qu'elle
  // ne tiendrait pas encore ne se montre pas.
  group('la direction, sur la base d avant', () {
    testWidgets('« A valider » : rien a decider, aucune erreur', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = ServeurDirection()..baseDAvant = true;
      const String page = Routes.adminFinanceAValider;
      expect(
        await _ouvrir(tester, serveur, AppRole.admin, page, taille: bureau),
        page,
      );
      expect(find.byKey(AValiderBloc.cleVide), findsOneWidget);
      expect(find.byType(CarteDemandeValidation), findsNothing);
      _rienNeSePasse(serveur);
    });

    testWidgets(
      '« Paiements » : « Rembourser », comme avant, et rien de plus',
      (WidgetTester tester) async {
        final ServeurDirection serveur = ServeurDirection()..baseDAvant = true;
        // Cette base ne nomme pas le paiement.
        final Map<String, dynamic> paiement = paiementDansLeDelai();
        (paiement['detail'] as Map<String, dynamic>).remove('paiement_id');
        serveur.paiementsDAvant = <Object?>[paiement];
        const String page = Routes.adminFinancePaiements;
        expect(
          await _ouvrir(tester, serveur, AppRole.admin, page, taille: bureau),
          page,
        );
        final d = t.remboursement.direction;
        expect(find.text(d.aTraiter), findsNothing);
        expect(find.text(d.listeIllisible), findsNothing);
        expect(find.byType(CarteDemandeValidation), findsNothing);

        await tester.tap(
          find.byKey(PaiementsBloc.cleMenuEleve(eleveRembourse)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.admin.finance.pai.rembourser).last);
        await tester.pumpAndSettle();
        expect(find.byType(FeuilleRemboursement), findsOneWidget);
        expect(find.byKey(FeuilleRemboursement.cleConfirmer), findsOneWidget);
        expect(find.text(d.rendre.question), findsNothing);
        for (final RaisonRemboursement r in RaisonRemboursement.values) {
          expect(find.byKey(FeuilleRemboursement.cleRaison(r)), findsNothing);
        }
        expect(find.byKey(FeuilleRemboursement.clePlusAnciens), findsNothing);
        expect(find.byKey(FeuilleRemboursement.cleVoirDemande), findsNothing);
        await tester.tap(find.text(t.admin.finance.pai.annuler));
        await tester.pumpAndSettle();
        // Ouvrir, lire, fermer : rien ne se rembourse sans son geste.
        _rienNeSePasse(serveur);
      },
    );
  });

  for (final bool avant in <bool>[true, false]) {
    testWidgets('le comptable, ${avant ? 'sur la base d avant' : 'ensuite'} : '
        'aucun « Rembourser », aucune erreur', (WidgetTester tester) async {
      final ServeurDirection serveur = ServeurDirection()
        ..comptable = true
        ..baseDAvant = avant;
      const String page = Routes.comptablePaiementsFamilles;
      expect(
        await _ouvrir(
          tester,
          serveur,
          AppRole.accountant,
          page,
          taille: bureau,
        ),
        page,
      );
      final d = t.remboursement.direction;
      expect(find.byKey(PaiementsBloc.cleEleve(eleveRembourse)), findsOne);
      expect(
        find.byKey(PaiementsBloc.cleMenuEleve(eleveRembourse)),
        findsNothing,
      );
      expect(find.text(t.admin.finance.pai.rembourser), findsNothing);
      expect(find.text(d.aTraiter), findsNothing);
      expect(find.text(d.listeIllisible), findsNothing);
      _rienNeSePasse(serveur);
    });
  }
}
