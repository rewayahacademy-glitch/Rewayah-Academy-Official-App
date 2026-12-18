// H1-TER (18/12/2026) : un remboursement refuse par Stripe apres son envoi
// (migration 20261218720000_h1ter_remboursement_echoue.sql). La direction lit,
// dans sa notification « A faire », la cause donnee par Stripe ; sans cause, la
// phrase generale. Captures : la cloche du harnais (comme GUIDE-PRIME), 390 x
// 844 clair et 1440 x 900 sombre, francais et arabe, vraies polices.
//
// Captures sautees sans CAPTURE_DIR. Usage : CAPTURE_DIR=docs/current/captures/E2E/h1-ter \
//   flutter test --no-pub test/features/notifications/h1_ter_remboursement_echec_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../capture/outil_capture.dart';
import 'support_cloche.dart';

String _titre(Map<String, dynamic> params) => contenuNotificationPour(
  'remboursement_echec',
  <String, dynamic>{'portee': 'direction', ...params},
).titre;

List<NotificationTuteur> _notifs() => <NotificationTuteur>[
  NotificationTuteur(
    id: 'h1t-1',
    titre: _titre(const <String, dynamic>{
      'cause': 'expired_or_canceled_card',
      'montant_mineur': 3000,
      'devise': 'USD',
    }),
    date: instantCloche.subtract(const Duration(minutes: 8)),
    lue: false,
    gesteEnAttente: true,
    evenement: 'remboursement_echec',
  ),
  NotificationTuteur(
    id: 'h1t-2',
    titre: _titre(const <String, dynamic>{'cause': 'lost_or_stolen_card'}),
    date: instantCloche.subtract(const Duration(hours: 3)),
    lue: false,
    gesteEnAttente: true,
    evenement: 'remboursement_echec',
  ),
  NotificationTuteur(
    id: 'h1t-3',
    titre: _titre(const <String, dynamic>{}),
    date: instantCloche.subtract(const Duration(days: 1)),
    gesteEnAttente: true,
    evenement: 'remboursement_echec',
  ),
];

void main() {
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  test('la cause est dite en mots simples, jamais le code de Stripe', () async {
    await LocaleSettings.setLocale(AppLocale.fr);
    expect(
      _titre(const <String, dynamic>{'cause': 'expired_or_canceled_card'}),
      "Carte expirée ou annulée\u00a0: un remboursement n'a pas abouti.",
    );
    for (final String cause in <String>[
      'lost_or_stolen_card',
      'expired_or_canceled_card',
      'charge_for_pending_refund_disputed',
      'insufficient_funds',
      'declined',
      'merchant_request',
      'canceled',
      'unknown',
    ]) {
      for (final AppLocale langue in <AppLocale>[
        AppLocale.fr,
        AppLocale.en,
        AppLocale.ar,
      ]) {
        await LocaleSettings.setLocale(langue);
        final String s = _titre(<String, dynamic>{'cause': cause});
        // Un code a tiret bas ne se lit jamais (« declined » est aussi un mot
        // anglais).
        if (cause.contains('_')) {
          expect(s, isNot(contains(cause)), reason: '$cause, $langue');
        }
        expect(s, isNot(contains('\u2014')), reason: 'tiret long, $langue');
      }
    }
  });

  test('en arabe, ni « ردّ » ni code de Stripe', () async {
    await LocaleSettings.setLocale(AppLocale.ar);
    final List<String> textes = <String>[
      for (final String cause in <String>[
        'lost_or_stolen_card',
        'expired_or_canceled_card',
        'charge_for_pending_refund_disputed',
        'insufficient_funds',
        'declined',
        'merchant_request',
      ])
        _titre(<String, dynamic>{'cause': cause}),
      t.ficheEleve.mouvements.suiviRemboursement.echec(montant: '30 USD'),
    ];
    for (final String s in textes) {
      expect(s, isNot(contains('ردّ')));
    }
    expect(
      t.ficheEleve.mouvements.suiviRemboursement.echec(montant: '30 USD'),
      contains('\u206830 USD\u2069'),
    );
  });

  test(
    'la famille lit que l academie s en occupe (jamais « Echec »)',
    () async {
      await LocaleSettings.setLocale(AppLocale.fr);
      final String s = t.ficheEleve.mouvements.suiviRemboursement.echec(
        montant: '30,00 \$',
      );
      expect(
        s,
        "Le remboursement de 30,00 \$ n'a pas abouti\u00a0; l'académie s'en "
        'occupe.',
      );
      expect(s.toLowerCase(), isNot(contains('échec')));
    },
  );

  group('Captures H1-TER, direction', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final (Size taille, ThemeMode theme, String suffixe) cas
          in <(Size, ThemeMode, String)>[
            (const Size(390, 844), ThemeMode.light, 'clair'),
            (const Size(1440, 900), ThemeMode.dark, 'sombre'),
          ]) {
        final String nom =
            'h1ter_notification_direction_${langue.languageCode}_'
            '${cas.$1.width.toInt()}x${cas.$1.height.toInt()}_${cas.$3}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await monterCloche(
            tester,
            port: FauxNotifsCloche(_notifs()),
            source: FausseSourceAnnonces(<AnnonceCloche>[]),
            taille: cas.$1,
            theme: cas.$2,
          );
          await ouvrirLaCloche(tester);
          await pas(tester);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    }
  });
}
