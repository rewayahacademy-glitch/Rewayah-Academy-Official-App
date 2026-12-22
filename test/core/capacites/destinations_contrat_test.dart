// Un contrat a signer : la notification dit avant quand, et ouvre la page du
// contrat.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

void main() {
  test('la phrase porte la date, et reste vraie sans elle', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    expect(
      contenuNotificationPour('contrat_a_signer', const <String, Object?>{
        'avant': '2027-01-05',
      }).titre,
      'Votre contrat est prêt : lisez-le, puis signez-le avant le 5 janvier 2027.',
    );
    expect(
      contenuNotificationPour(
        'contrat_a_signer',
        const <String, Object?>{},
      ).titre,
      t.contrats.notifications.aSignerSansDate,
    );
  });

  test('la page du contrat est une destination permise', () {
    expect(destinationNotificationAutorisee(Routes.compteContrat), isTrue);
    expect(Routes.segmentsCompteTuteur, contains('contrat'));
  });
}
