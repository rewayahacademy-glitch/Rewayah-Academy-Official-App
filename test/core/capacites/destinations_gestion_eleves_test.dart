// Lot 2, ligne 50 de la carte des consequences (13/12/2026) : la liste
// blanche des destinations de notification, cote application, admet
// exactement ce que la contrainte `notifications_destination_check` admet
// pour la gestion des eleves (migration 20261210115500, relue en production
// le 13/12/2026), ni plus ni moins, et chaque destination a sa route.
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';

const String _id = '0b7c4a7e-1f2a-4c3d-9e8f-123456789abc';

void main() {
  test('les pages et dossiers que le serveur admet passent', () {
    for (final String d in <String>[
      '/admin',
      '/admin/inscriptions',
      '/admin/eleves',
      '/admin/familles',
      '/admin/equipe',
      '/admin/equipe/signalements-contact',
      '/admin/inscriptions/INS-2026-0042',
      '/admin/inscriptions/abc_DEF-9',
      '/admin/eleves/$_id',
      '/admin/familles/$_id',
      '/admin/equipe/collaborateurs/$_id',
    ]) {
      expect(destinationNotificationAutorisee(d), isTrue, reason: d);
    }
  });

  test('rien de plus large que le serveur', () {
    for (final String d in <String>[
      '/admin/eleves/pas-un-uuid',
      '/admin/eleves/${_id.toUpperCase()}',
      '/admin/eleves/$_id/autre',
      '/admin/familles/$_id?x=1',
      '/admin/equipe/collaborateurs/pas-un-uuid',
      '/admin/equipe/collaborateurs',
      '/admin/equipe/$_id',
      '/admin/inscriptions/',
      '/admin/inscriptions/a.b',
      '/admin/inscriptions/${'a' * 65}',
      '/admin/inscriptions/ref/autre',
      '/admin/classes/$_id',
      '/admin/eleves/',
      'https://exemple.invalid/admin/eleves/$_id',
    ]) {
      expect(destinationNotificationAutorisee(d), isFalse, reason: d);
    }
  });

  test('chaque forme admise a sa route dans le routeur', () {
    expect(Routes.admin, '/admin');
    expect(RoutesGestionEleves.inscriptions, '/admin/inscriptions');
    expect(RoutesGestionEleves.inscription, '/admin/inscriptions/:reference');
    expect(RoutesGestionEleves.eleves, '/admin/eleves');
    expect(RoutesGestionEleves.eleve, '/admin/eleves/:eleveId');
    expect(RoutesGestionEleves.familles, '/admin/familles');
    expect(RoutesGestionEleves.famille, '/admin/familles/:foyerId');
    expect(RoutesGestionEleves.equipe, '/admin/equipe');
    expect(
      RoutesGestionEleves.collaborateur,
      '/admin/equipe/collaborateurs/:profilId',
    );
    expect(
      RoutesGestionEleves.contactsMasques,
      '/admin/equipe/signalements-contact',
    );
  });
}
