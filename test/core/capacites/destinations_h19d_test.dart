// H19-D (18/12/2026, migration 20261219900000) : un remboursement ou un litige
// ouvre les paiements de la famille (le tuteur) ou « Mes mouvements » (l'eleve
// adulte) ; la direction ouvre l'onglet Paiements de la Finance. La liste
// blanche de l'application admet ces pages, comme la contrainte
// `notifications_destination_check`, et chacune a sa route.
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/router/routes.dart';

void main() {
  test('les pages des remboursements passent la liste blanche', () {
    for (final String d in <String>[
      '/tuteur/compte/paiements',
      '/eleve/finances/mouvements',
      '/admin/finance/paiements',
    ]) {
      expect(destinationNotificationAutorisee(d), isTrue, reason: d);
    }
  });

  test('rien de plus large', () {
    for (final String d in <String>[
      '/tuteur/compte/paiements/x',
      '/tuteur/compte',
      '/eleve/finances/mouvements?x=1',
      '/eleve/finances/prix',
    ]) {
      expect(destinationNotificationAutorisee(d), isFalse, reason: d);
    }
  });

  test('chaque page a sa route', () {
    expect(
      Routes.compteTuteurSousPage('paiements'),
      '/tuteur/compte/paiements',
    );
    expect(Routes.segmentsCompteTuteur, contains('paiements'));
    expect(Routes.eleveFinancesMouvements, '/eleve/finances/mouvements');
    expect(Routes.adminFinancePaiements, '/admin/finance/paiements');
  });
}
