// H25 (18/12/2026) : ce que l'enseignant lit dans sa cloche apres le
// remplacement. Le remplacant retenu lit le jour et l'heure de la seance qui
// lui est confiee ; un enseignant sans fuseau enregistre lit que l'heure est
// celle de La Mecque. Le vrai ecran `NotificationsPage`, une source simulee ;
// chaque titre est lu par `contenuNotificationPour`, jamais ecrit a la main.
// Donnees de test seulement.
//
// Saute sans CAPTURE_DIR. Usage :
//   CAPTURE_DIR=docs/current/captures/E2E/h25-remplacement-suite \
//     flutter test --no-pub test/capture/h25_remplacant_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';

import 'outil_capture.dart';

NotificationTuteur _notif(
  String id,
  String evenement,
  Map<String, dynamic> params,
  DateTime date,
) => NotificationTuteur(
  id: id,
  titre: contenuNotificationPour(evenement, params).titre,
  date: date,
  lue: false,
  niveau: NiveauAttention.aLire,
  evenement: evenement,
);

class _Source implements PortNotifications {
  @override
  Future<List<NotificationTuteur>> liste() async => <NotificationTuteur>[
    _notif('n-confiee', 'remplacement_pris', const <String, dynamic>{
      'session_id': 's-1',
      'portee': 'remplacant',
      'debut_local': '2026-12-19T19:00:00',
    }, DateTime(2026, 12, 18, 10, 5)),
    _notif('n-confiee-mecque', 'remplacement_pris', const <String, dynamic>{
      'session_id': 's-2',
      'portee': 'remplacant',
      'debut_local': '2026-12-20T19:00:00',
      'heure_mecque': true,
    }, DateTime(2026, 12, 18, 9, 40)),
    _notif('n-proposee-mecque', 'remplacement_propose', const <String, dynamic>{
      'session_id': 's-3',
      'debut_local': '2026-12-21T17:30:00',
      'heure_mecque': true,
    }, DateTime(2026, 12, 18, 9, 10)),
  ];

  @override
  Future<NotificationTuteur?> detail(String id) async => null;
}

void main() {
  group('H25 captures : la cloche du remplacant', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in <Size>[
        const Size(1280, 900),
        const Size(1440, 900),
      ]) {
        final String code = langue.languageCode;
        final int largeur = taille.width.toInt();
        final String nom = 'cloche_remplacant_${largeur}_$code';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                portNotificationsProvider.overrideWithValue(_Source()),
                horsLigneProvider.overrideWith(
                  (Ref ref) => Stream<bool>.value(false),
                ),
              ],
              child: TranslationProvider(
                child: RepaintBoundary(
                  key: cadreCapture,
                  child: Builder(
                    builder: (BuildContext context) => MaterialApp.router(
                      debugShowCheckedModeBanner: false,
                      theme: AppTheme.pour(
                        InterfaceMode.standard,
                        Brightness.light,
                      ),
                      locale: TranslationProvider.of(context).flutterLocale,
                      supportedLocales: AppLocaleUtils.supportedLocales,
                      localizationsDelegates:
                          GlobalMaterialLocalizations.delegates,
                      routerConfig: GoRouter(
                        routes: <RouteBase>[
                          GoRoute(
                            path: '/',
                            builder: (BuildContext _, GoRouterState _) =>
                                const NotificationsPage(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await stabiliser(tester);
          expect(
            find.textContaining(
              code == 'fr' ? 'à La Mecque' : 'مكة المكرمة',
              findRichText: true,
            ),
            findsWidgets,
          );
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, nom)}');
        });
      }
    }
  });
}
