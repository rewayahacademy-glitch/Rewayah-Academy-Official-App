// ADULTE-FICHE (14/12/2026) : la relance « ce qui manque » (`famille_manques`)
// recue par l'eleve relance lui-meme (`portee` « soi », posee par le serveur,
// migration 20261214800000) : sa propre phrase, a la deuxieme personne, sans
// son prenom, qui nomme le bouton de son accueil (« Personnaliser le
// parcours ») ; destination `/eleve`. Jamais de texte « photo » pour soi. Le
// tuteur (`foyer`) garde la phrase d'avant. Donnees de test seulement.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

Map<String, dynamic> _ligne({
  required String portee,
  required List<String> manques,
  required String destination,
}) => <String, dynamic>{
  'id': 'n-$portee',
  'evenement': 'famille_manques',
  'params': <String, dynamic>{
    'portee': portee,
    'prenom': 'Mamadou',
    'manques': manques,
    'source_id': 'famille_manques:e-1:2030-01-09',
  },
  'destination': destination,
  'cree_le': '2030-01-09T18:30:00Z',
  'lu_le': null,
};

void main() {
  tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

  test('soi : sa propre phrase, sans son prenom, le bouton nomme', () {
    final String titre = contenuNotificationPour(
      'famille_manques',
      const <String, dynamic>{
        'portee': 'soi',
        'prenom': 'Mamadou',
        'manques': <String>['dossier'],
      },
    ).titre;
    expect(titre, t.notifications.evenements.familleDossierSoi);
    expect(titre, isNot(contains('Mamadou')));
    expect(titre, contains(t.parcours.commencer));
  });

  test('soi sans fiche a finir : jamais un texte photo invente', () {
    expect(
      texteFamilleManques(const <String, dynamic>{
        'portee': 'soi',
        'manques': <String>['photo'],
      }),
      t.notifications.evenements.inconnu,
    );
  });

  test('foyer : la phrase du tuteur, avec le prenom, inchangee', () {
    expect(
      texteFamilleManques(const <String, dynamic>{
        'portee': 'foyer',
        'prenom': 'Mamadou',
        'manques': <String>['dossier'],
      }),
      t.notifications.evenements.familleDossier(
        dePrenom: deDevant(
          'Mamadou',
          cle: 'notifications.evenements.familleDossier',
        ),
      ),
    );
  });

  test('l\'adaptateur garde la destination de son accueil', () {
    final List<NotificationTuteur> liste = notificationsDepuis(<dynamic>[
      _ligne(
        portee: 'soi',
        manques: <String>['dossier'],
        destination: '/eleve',
      ),
    ], titrePour: contenuNotificationPour);
    expect(liste, hasLength(1));
    expect(liste.single.titre, t.notifications.evenements.familleDossierSoi);
    expect(liste.single.destination, '/eleve');
  });

  test(
    'l\'adaptateur garde `manques` (mots fermes) : le tuteur lit sa phrase',
    () {
      final List<NotificationTuteur> liste = notificationsDepuis(<dynamic>[
        _ligne(
          portee: 'foyer',
          manques: <String>['photo', 'dossier', 'texte libre'],
          destination: '/tuteur',
        ),
      ], titrePour: contenuNotificationPour);
      expect(
        liste.single.titre,
        t.notifications.evenements.famillePhotoDossier(
          dePrenom: deDevant(
            'Mamadou',
            cle: 'notifications.evenements.famillePhotoDossier',
          ),
        ),
      );
      expect(liste.single.titre, isNot(contains('texte libre')));
      expect(liste.single.destination, '/tuteur');
    },
  );

  test('en arabe et en anglais : la phrase a soi existe', () async {
    for (final AppLocale langue in <AppLocale>[AppLocale.ar, AppLocale.en]) {
      await LocaleSettings.setLocale(langue);
      final String titre = texteFamilleManques(const <String, dynamic>{
        'portee': 'soi',
        'manques': <String>['dossier'],
      });
      expect(titre, t.notifications.evenements.familleDossierSoi);
      expect(titre, contains(t.parcours.commencer));
    }
  });
}
