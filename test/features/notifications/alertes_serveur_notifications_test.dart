// Deux alertes nouvelles a la direction, posees par le serveur seul. Le
// versement de paie manquant le 3 du mois (P9 du guide de l'enseignant) et la
// garantie d'une demande de creneau a rembourser (VT-PAIEMENT). La sortie d'un
// enseignant dont l'application est tuee reprend `enseignant_sorti_salle`. Les
// textes ne disent que ce que le serveur a ecrit.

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
    id: 's0',
    titre: _titre('application_souci', <String, dynamic>{
      'portee': 'direction',
      'sujet': 'courriels',
      'nombre': 4,
    }),
    date: instantCloche.subtract(const Duration(minutes: 2)),
    lue: false,
    evenement: 'application_souci',
  ),
  NotificationTuteur(
    id: 's1',
    titre: _titre('paie_versement_manquant', <String, dynamic>{
      'portee': 'direction',
      'mois': '2026-11',
      'nombre': 1,
      'enseignant': 'Enseignant A',
    }),
    date: instantCloche.subtract(const Duration(minutes: 8)),
    lue: false,
    evenement: 'paie_versement_manquant',
  ),
  NotificationTuteur(
    id: 's2',
    titre: _titre('remboursement_du', <String, dynamic>{
      'portee': 'direction',
      'motif': 'delai_depasse',
    }),
    date: instantCloche.subtract(const Duration(hours: 1)),
    lue: false,
    evenement: 'remboursement_du',
  ),
  NotificationTuteur(
    id: 's3',
    titre: _titre('enseignant_sorti_salle', <String, dynamic>{
      'portee': 'direction',
      'enseignant': 'Enseignant B',
      'classe': 'Al-Fajr',
      'detectee_par': 'serveur',
    }),
    date: instantCloche.subtract(const Duration(hours: 3)),
    evenement: 'enseignant_sorti_salle',
  ),
];

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('les deux evenements sont connus, leur ecran est atteignable', () {
    expect(
      evenementsNotificationConnus,
      containsAll(<String>['paie_versement_manquant', 'remboursement_du']),
    );
    expect(destinationNotificationAutorisee('/admin/finance/paiements'), true);
    expect(
      destinationNotificationAutorisee('/admin/operations/planning'),
      true,
    );
  });

  test(
    'un souci de l application dit lequel, et mene a une page ouverte',
    () async {
      expect(evenementsNotificationConnus, contains('application_souci'));
      expect(destinationNotificationAutorisee('/admin'), true);
      for (final AppLocale l in AppLocale.values) {
        await LocaleSettings.setLocale(l);
        final Set<String> titres = <String>{
          for (final String sujet in <String>[
            'taches',
            'courriels',
            'paiements',
            'notifications',
            'visio',
            'inconnu',
          ])
            _titre('application_souci', <String, dynamic>{
              'portee': 'direction',
              'sujet': sujet,
              'nombre': 72,
            }),
        };
        expect(titres, hasLength(6), reason: l.languageCode);
        expect(
          titres.where((String x) => x.contains('72')),
          hasLength(3),
          reason: l.languageCode,
        );
      }
    },
  );

  test('versement manquant : le nom pour un enseignant, le nombre sinon, '
      'la phrase generale quand le mois ne se lit pas', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    final String un = _titre('paie_versement_manquant', <String, dynamic>{
      'mois': '2026-12',
      'nombre': 1,
      'enseignant': 'Enseignant A',
    });
    expect(un, contains('Enseignant A'));
    expect(un, contains('2026'));
    expect(un, contains('au plus tard le 5'));
    final String deux = _titre('paie_versement_manquant', <String, dynamic>{
      'mois': '2026-11',
      'nombre': 2,
    });
    expect(deux, contains('2 enseignants'));
    expect(
      _titre('paie_versement_manquant', <String, dynamic>{'nombre': 2}),
      t.alertesServeur.notifications.versementManquant,
    );
    expect(
      _titre('paie_versement_manquant', <String, dynamic>{
        'mois': '2026-12',
        'nombre': 1,
      }),
      t.alertesServeur.notifications.versementManquant,
    );
  });

  test('remboursement du : le delai depasse a sa phrase', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    expect(
      _titre('remboursement_du', <String, dynamic>{'motif': 'delai_depasse'}),
      t.alertesServeur.notifications.remboursementDuDelai,
    );
    expect(
      _titre('remboursement_du', <String, dynamic>{'motif': 'retrait_famille'}),
      t.alertesServeur.notifications.remboursementDu,
    );
  });

  test('la sortie vue par le serveur se lit comme celle de l application', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    expect(
      _titre('enseignant_sorti_salle', <String, dynamic>{
        'enseignant': 'Enseignant B',
        'classe': 'Al-Fajr',
        'detectee_par': 'serveur',
      }),
      'Enseignant B est sorti de la salle pendant le cours de la classe '
      'Al-Fajr.',
    );
  });

  test(
    'en arabe et en anglais, aucun texte vide ; noms isoles en arabe',
    () async {
      for (final AppLocale langue in <AppLocale>[AppLocale.ar, AppLocale.en]) {
        await LocaleSettings.setLocale(langue);
        final String s = _titre('paie_versement_manquant', <String, dynamic>{
          'mois': '2026-12',
          'nombre': 1,
          'enseignant': 'Enseignant A',
        });
        expect(s, isNotEmpty);
        if (langue == AppLocale.ar) {
          expect(s, contains('\u2068Enseignant A\u2069'));
        }
        expect(_titre('remboursement_du', <String, dynamic>{}), isNotEmpty);
      }
    },
  );

  group('Captures ALERTES-SERVEUR', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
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
            'alertes_serveur_${langue.languageCode}_'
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
