// GUIDE-PRIME (11/12/2026) : le guide de l'enseignant prime (directeur,
// 11/12/2026). Les trois notifications du lot (migration
// 20261211212000_guide_prime_assiduite.sql) : l'avertissement d'assiduite a
// l'enseignant, la classe a confier a un autre et l'enseignant sorti de la
// salle, a la direction. Les textes ne disent que ce que le serveur a ecrit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../capture/outil_capture.dart';
import 'support_cloche.dart';

String _titre(String evenement, Map<String, dynamic> params) =>
    contenuNotificationPour(evenement, params).titre;

List<NotificationTuteur> _notifs() => <NotificationTuteur>[
  NotificationTuteur(
    id: 'g1',
    titre: _titre('assiduite_avertissement', <String, dynamic>{
      'portee': 'soi',
      'rang': 1,
      'max': 2,
    }),
    date: instantCloche.subtract(const Duration(minutes: 12)),
    lue: false,
    evenement: 'assiduite_avertissement',
  ),
  NotificationTuteur(
    id: 'g2',
    titre: _titre('assiduite_classe_a_retirer', <String, dynamic>{
      'portee': 'direction',
      'enseignant': 'Enseignant A',
      'classe': 'An-Nour',
    }),
    date: instantCloche.subtract(const Duration(hours: 2)),
    lue: false,
    evenement: 'assiduite_classe_a_retirer',
  ),
  NotificationTuteur(
    id: 'g3',
    titre: _titre('enseignant_sorti_salle', <String, dynamic>{
      'portee': 'direction',
      'enseignant': 'Enseignant B',
      'classe': 'Al-Fajr',
    }),
    date: instantCloche.subtract(const Duration(days: 1)),
    evenement: 'enseignant_sorti_salle',
  ),
];

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('les trois evenements sont connus (aucun titre de repli)', () {
    expect(
      evenementsNotificationConnus,
      containsAll(<String>[
        'assiduite_avertissement',
        'assiduite_classe_a_retirer',
        'enseignant_sorti_salle',
      ]),
    );
  });

  test('avertissement : le rang et le nombre quand le serveur les donne, '
      'la phrase generale sinon', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    expect(
      _titre('assiduite_avertissement', <String, dynamic>{'rang': 2, 'max': 2}),
      'Avertissement 2 sur 2 : vous avez été remplacé sans avoir '
      'prévenu. Si cela continue, la classe passera à un autre enseignant.',
    );
    expect(
      _titre('assiduite_avertissement', <String, dynamic>{}),
      t.guidePrime.notifications.avertissement,
    );
    expect(
      _titre('assiduite_avertissement', <String, dynamic>{'rang': 0, 'max': 2}),
      t.guidePrime.notifications.avertissement,
    );
  });

  test('direction : nommee avec l enseignant et la classe, generale sinon', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    expect(
      _titre('enseignant_sorti_salle', <String, dynamic>{
        'enseignant': 'Enseignant B',
        'classe': 'Al-Fajr',
      }),
      'Enseignant B est sorti de la salle pendant le cours de la classe '
      'Al-Fajr.',
    );
    expect(
      _titre('enseignant_sorti_salle', <String, dynamic>{'classe': 'Al-Fajr'}),
      t.guidePrime.notifications.enseignantSorti,
    );
    expect(
      _titre('assiduite_classe_a_retirer', <String, dynamic>{
        'enseignant': '',
        'classe': 'An-Nour',
      }),
      t.guidePrime.notifications.classeARetirer,
    );
  });

  test('en arabe, les noms sont isoles (U+2068, U+2069)', () async {
    await LocaleSettings.setLocale(AppLocale.ar);
    final String s = _titre('assiduite_classe_a_retirer', <String, dynamic>{
      'enseignant': 'Enseignant A',
      'classe': 'An-Nour',
    });
    expect(s, contains('\u2068Enseignant A\u2069'));
    expect(s, contains('\u2068An-Nour\u2069'));
  });

  group('Captures GUIDE-PRIME', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.ar,
      AppLocale.en,
    ]) {
      for (final (Size taille, ThemeMode theme, String suffixe) cas
          in <(Size, ThemeMode, String)>[
            (const Size(390, 844), ThemeMode.light, 'clair'),
            (const Size(1440, 900), ThemeMode.dark, 'sombre'),
          ]) {
        final String nom =
            'guide_prime_notifications_${langue.languageCode}_'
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
