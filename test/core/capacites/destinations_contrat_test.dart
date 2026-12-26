// Un contrat a signer : la notification dit avant quand, et ouvre la page du
// contrat.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

void main() {
  // Par la vraie lecture d'une ligne : un parametre ecarte rendrait la phrase
  // vague sans que rien ne le dise.
  test('la phrase porte la date, et reste vraie sans elle', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    String titre(Map<String, dynamic> params) =>
        notificationDepuis(<String, dynamic>{
          'id': 'n1',
          'evenement': 'contrat_a_signer',
          'params': params,
          'cree_le': '2026-12-22T10:00:00Z',
          'lu_le': null,
          'destination': Routes.compteContrat,
        }, titrePour: contenuNotificationPour).titre;
    expect(
      titre(<String, dynamic>{
        'sorte': 'teacher_service_contract',
        'avant': '2027-01-05',
      }),
      'Signez votre contrat avant le 5 janvier 2027.',
    );
    expect(
      titre(const <String, dynamic>{}),
      t.contrats.notifications.aSignerSansDate,
    );
  });

  test('aucun mot de rangement ne passe devant la phrase', () {
    // « Decision sur un dossier : Votre contrat est pret » etait faux.
    expect(
      notificationDepuis(const <String, dynamic>{
        'id': 'n1',
        'evenement': 'contrat_a_signer',
        'params': <String, dynamic>{},
        'cree_le': '2026-12-22T10:00:00Z',
      }, titrePour: contenuNotificationPour).type,
      TypeNotification.autre,
    );
  });

  test('la page du contrat est une destination permise', () {
    expect(destinationNotificationAutorisee(Routes.compteContrat), isTrue);
    expect(Routes.segmentsCompteTuteur, contains('contrat'));
  });
}
