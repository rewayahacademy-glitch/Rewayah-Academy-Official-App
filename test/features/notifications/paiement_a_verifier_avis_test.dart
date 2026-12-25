// Les avis d'un paiement a verifier. La famille : ne pas payer une seconde
// fois, sans jamais dire que rien n'est arrive. L'equipe : la direction va au
// dossier, la comptabilite, qui n'y a pas acces, n'y est jamais envoyee.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

String _titre(String evenement, Map<String, dynamic> params) =>
    contenuNotificationPour(evenement, params).titre;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('la famille : deux avis connus, chacun sa phrase, sans argent', () {
    const Map<String, dynamic> params = <String, dynamic>{
      'portee': 'foyer',
      'commande_id': 'c1',
    };
    expect(
      evenementsNotificationConnus,
      containsAll(<String>['paiement_a_verifier', 'paiement_verifie']),
    );
    expect(
      _titre('paiement_a_verifier', params),
      t.notifications.evenements.paiementAVerifier,
    );
    expect(
      _titre('paiement_verifie', params),
      t.notifications.evenements.paiementVerifie,
    );
  });

  test('les trois sujets de l equipe, la comptabilite jamais au dossier', () {
    final Set<String> dites = <String>{};
    for (final String sujet in <String>[
      'paiement_a_verifier',
      'paiement_rendu_et_compte',
      'paiement_rendu_peut_etre_compte',
    ]) {
      final String direction = _titre('application_souci', <String, dynamic>{
        'portee': 'direction',
        'sujet': sujet,
      });
      final String comptable = _titre('application_souci', <String, dynamic>{
        'portee': 'comptable',
        'sujet': sujet,
      });
      expect(direction, contains('dans le dossier'), reason: sujet);
      expect(comptable, isNot(contains('dossier')), reason: sujet);
      dites.addAll(<String>[direction, comptable]);
    }
    expect(dites, hasLength(6));
  });

  test('les destinations sont ouvertes, et celle de la comptabilite est la '
      'sienne', () {
    const String id = 'f6000000-0000-4000-8000-0000000000e2';
    for (final String d in <String>[
      Routes.tuteurFoyerRecharge,
      '/admin/eleves/$id',
      '/admin/familles/$id',
      '/comptable/tresorerie/paiements-familles',
    ]) {
      expect(destinationNotificationAutorisee(d), isTrue, reason: d);
    }
  });
}
