// REMBOURSEMENT (directeur, 24/12/2026) : la demande se lit chez celui qui paie
// et a la direction. Un enfant ne voit jamais d'argent ; un enseignant ne lit ni
// la somme ni la raison. Aucun des deux n'ouvre une page qui les montre, et leur
// application ne les demande meme pas au serveur.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';

import '../../fixtures/tuteur/faux_capacites.dart' show FauxPaiementsFoyer;
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../admin_finance/a_valider/support_remboursement_direction.dart';
import 'support_remboursement.dart' show eleveDuCompte;

/// Ouvre [page] sur le vrai routeur, chez une personne de role [role], et rend
/// l'adresse ou elle se trouve.
Future<String> _ouvrir(
  WidgetTester tester,
  ServeurDirection serveur,
  AppRole role,
  String page,
) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    null,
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
}
