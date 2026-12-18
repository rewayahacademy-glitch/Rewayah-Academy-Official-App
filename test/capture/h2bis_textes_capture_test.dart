// H2-BIS TEXTES (17/12/2026) : la notification d'avertissement du titulaire
// (« Vous n'êtes pas dans la salle »), vraie aussi quand il sort en cours de
// séance. 390 x 844, FR et AR, vraies polices.
//
// Saute sans CAPTURE_DIR. Usage : CAPTURE_DIR=docs/current/captures/E2E/h2bis-textes \
//   flutter test --no-pub test/capture/h2bis_textes_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';

import 'outil_capture.dart';

void main() {
  group('Capture H2-BIS TEXTES', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    int rang = 0;
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      final String code = langue.languageCode;
      testWidgets('$code : la notification d\'avertissement', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(tester, const Size(390, 844), 2);
        final DateTime maintenant = DateTime(2026, 12, 17, 10);
        final String titre = contenuNotificationPour(
          'remplacement_avertissement',
          const <String, dynamic>{},
        ).titre;
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: SafeArea(
                child: Column(
                  children: <Widget>[
                    LigneNotification(
                      notification: NotificationTuteur(
                        id: 'n1',
                        titre: titre,
                        date: maintenant,
                        lue: false,
                        evenement: 'remplacement_avertissement',
                      ),
                      maintenant: maintenant,
                      onPress: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await stabiliser(tester);
        expect(find.textContaining(titre), findsWidgets);
        rang++;
        debugPrint(
          'PNG ${await capturer(tester, '0${rang}_${code}_390_notification_avertissement')}',
        );
      });
    }
  });
}
