// CLOCHE-CONTRAT (25/12/2026) : la ligne « Votre contrat est pret » de la
// cloche, a 390 et a 320, dans les trois langues : la date limite se lit sans
// ouvrir. La ligne vient de la vraie lecture d'un evenement du serveur.
//
//   CAPTURE_DIR=docs/current/captures/E2E/cloche-contrat \
//     flutter test test/capture/cloche_contrat_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../features/notifications/support_cloche.dart';
import 'outil_capture.dart';

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('CLOCHE-CONTRAT captures', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.ar,
      AppLocale.en,
    ]) {
      for (final double largeur in <double>[390, 320]) {
        final String nom = '${langue.languageCode}-${largeur.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await monterCloche(
            tester,
            taille: Size(largeur, 700),
            densite: 2,
            port: FauxNotifsCloche(<NotificationTuteur>[
              notificationDepuis(<String, dynamic>{
                'id': 'n1',
                'evenement': 'contrat_a_signer',
                'params': const <String, dynamic>{
                  'sorte': 'teacher_service_contract',
                  'avant': '2027-09-30',
                },
                'cree_le': '2026-11-21T18:30:00Z',
                'lu_le': null,
                'destination': Routes.compteContrat,
              }, titrePour: contenuNotificationPour),
            ]),
            source: FausseSourceAnnonces(const <AnnonceCloche>[]),
          );
          await ouvrirLaCloche(tester);
          await capturer(tester, nom);
        });
      }
    }
  });
}
