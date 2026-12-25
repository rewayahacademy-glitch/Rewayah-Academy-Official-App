// Les avis d'un cours individuel (pilote, 24/12/2026) : jamais « classe » ;
// l'enseignant lit avec qui, quels jours et a quelle heure chez lui.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../capture/outil_capture.dart';
import 'support_cloche.dart';

/// La ligne telle que le serveur l'ecrit, passee par l'adaptateur (qui ecarte
/// tout parametre inconnu).
NotificationTuteur _lire(String evenement, Map<String, Object?> params) =>
    notificationDepuis(<String, dynamic>{
      'id': 'n1',
      'evenement': evenement,
      'params': <String, dynamic>{'format': 'individuel', ...params},
      'destination': '/enseignant/classes',
      'cree_le': '2026-11-21T19:15:00Z',
      'lu_le': null,
    }, titrePour: contenuNotificationPour);

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test("l'enseignant : le cours, l'eleve, les jours et l'heure", () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    final NotificationTuteur n = _lire('enseignant_affecte', <String, Object?>{
      'portee': 'classe',
      'eleve_prenom': 'Khadija',
      'creneau': <String, Object?>{
        'jours': <int>[1, 3, 5],
        'heures_locales': <int>[17, 17, 17],
        'minutes_locales': <int>[30, 30, 30],
      },
    });
    expect(n.titre, 'Un cours individuel vous est confié.');
    final String texte = n.texte!.replaceAll('\u00a0', ' ');
    expect(texte, contains(isolerSens('Khadija')));
    expect(texte, contains('Lundi, mercredi'));
    expect(texte, endsWith('17:30'));
    // Rien devant la phrase : « individuel » se lit au telephone.
    expect(n.type, TypeNotification.autre);
  });

  test('sans eleve ou sans horaire : rien n est invente', () {
    expect(
      _lire('enseignant_affecte', const <String, Object?>{
        'portee': 'classe',
      }).texte,
      isNull,
    );
  });

  for (final AppLocale langue in <AppLocale>[
    AppLocale.fr,
    AppLocale.en,
    AppLocale.ar,
  ]) {
    test(
      '${langue.languageCode} : jamais « classe », une phrase a chacun',
      () async {
        await LocaleSettings.setLocale(langue);
        final RegExp classe = RegExp(
          r'classe|\bclass\b|فصل',
          caseSensitive: false,
        );
        for (final String evenement in <String>[
          'enseignant_affecte',
          'enseignant_change',
          'eleve_inscrit',
          'eleve_retire',
          'creneau_change',
          'classe_supprimee',
        ]) {
          for (final String portee in <String>['soi', 'foyer', 'classe']) {
            final String titre = _lire(evenement, <String, Object?>{
              'portee': portee,
            }).titre;
            expect(titre, isNot(matches(classe)), reason: '$evenement $portee');
            expect(titre, isNot(t.notifications.evenements.inconnu));
          }
        }
      },
    );
  }

  group('Captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (AppLocale langue, Size taille) in <(AppLocale, Size)>[
      (AppLocale.fr, const Size(390, 844)),
      (AppLocale.en, const Size(390, 844)),
      (AppLocale.ar, const Size(390, 844)),
      (AppLocale.fr, const Size(1440, 900)),
    ]) {
      final String nom =
          'avis-enseignant-${langue.languageCode}-${taille.width.toInt()}';
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await monterCloche(
          tester,
          port: FauxNotifsCloche(<NotificationTuteur>[
            _lire('enseignant_affecte', const <String, Object?>{
              'portee': 'classe',
              'eleve_prenom': 'Khadija',
              'creneau': <String, Object?>{
                'jours': <int>[1, 3, 5],
                'heures_locales': <int>[17, 17, 17],
                'minutes_locales': <int>[30, 30, 30],
              },
            }),
          ]),
          source: FausseSourceAnnonces(<AnnonceCloche>[]),
          taille: taille,
        );
        await ouvrirLaCloche(tester);
        await pas(tester);
        await capturerVue(tester, nom);
      });
    }
  });
}
