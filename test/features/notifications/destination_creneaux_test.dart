// CY-E2 (03/12/2026) : une notification des demandes de creneaux ouvre la
// demande elle-meme quand elle n'en concerne qu'une, sinon la page filtree ;
// les nombres de la notification regroupee passent le filtre et donnent la
// phrase avec le nombre ; rien d'autre ne passe.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

const String _page = '/admin/operations/demandes-creneaux';
const String _id = '0b7c4a7e-1f2a-4c3d-9e8f-123456789abc';
const String _autre = '1c8d5b8f-2a3b-4d5e-8f90-23456789abcd';

Map<String, dynamic> _ligne(
  String evenement,
  Map<String, dynamic> params, {
  String destination = _page,
}) => <String, dynamic>{
  'id': 'n-$evenement',
  'evenement': evenement,
  'params': params,
  'destination': destination,
  'cree_le': '2026-12-03T10:00:00Z',
  'lu_le': null,
};

NotificationTuteur _lire(
  String evenement,
  Map<String, dynamic> params, {
  String destination = _page,
}) => notificationDepuis(
  _ligne(evenement, params, destination: destination),
  titrePour: contenuNotificationPour,
);

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('destinationDemandeCreneau', () {
    test('LOT 4 : « la classe peut ouvrir » ouvre le dossier de son '
        'creneau ; une cle illisible garde la vue par creneau', () {
      const String cle = '0123456789abcdef0123456789abcdef';
      expect(
        destinationDemandeCreneau(_page, <String, dynamic>{
          'cle': cle,
          'nb': 4,
        }, 'creneaux_classe_peut_ouvrir'),
        '$_page?vue=par_creneau&creneau=$cle',
      );
      expect(
        destinationDemandeCreneau(_page, <String, dynamic>{
          'cle': '../admin',
        }, 'creneaux_classe_peut_ouvrir'),
        '$_page?vue=par_creneau',
      );
      // La cle ne vaut que pour cet evenement.
      expect(
        destinationDemandeCreneau(_page, <String, dynamic>{
          'cle': cle,
        }, 'creneaux_resume_matin'),
        '$_page?vue=une_par_une&etat=a_traiter',
      );
    });

    test('une seule demande : la demande elle-meme', () {
      expect(
        destinationDemandeCreneau(_page, <String, dynamic>{
          'demande_id': _id,
          'nb': 1,
          'groupe': true,
        }, 'creneaux_nouvelles_demandes'),
        '$_page/$_id',
      );
      // Une notification d'une demande (CY-S1), sans groupe ni nombre.
      expect(
        destinationDemandeCreneau(_page, <String, dynamic>{
          'demande_id': _id,
        }, 'creneaux_demande_attend'),
        '$_page/$_id',
      );
      // CY-S1 : la derniere demande, quand elle est seule.
      expect(
        destinationDemandeCreneau(_page, <String, dynamic>{
          'derniere_id': _id,
          'nb': 1,
        }, 'creneaux_nouvelles_demandes'),
        '$_page/$_id',
      );
    });

    test('plusieurs demandes : la page filtree, jamais une demande au '
        'hasard', () {
      final Map<String, dynamic> groupe = <String, dynamic>{
        'groupe': true,
        'nb': 3,
        'demande_id': _id,
        'derniere_id': _autre,
      };
      expect(
        destinationDemandeCreneau(_page, groupe, 'creneaux_nouvelles_demandes'),
        '$_page?vue=une_par_une&etat=a_traiter',
      );
      expect(
        destinationDemandeCreneau(_page, groupe, 'creneaux_demande_attend'),
        '$_page?vue=une_par_une&etat=a_traiter',
      );
      expect(
        destinationDemandeCreneau(_page, groupe, 'creneaux_resume_matin'),
        '$_page?vue=une_par_une&etat=a_traiter',
      );
      expect(
        destinationDemandeCreneau(_page, groupe, 'creneaux_reponse_famille'),
        '$_page?vue=une_par_une&etat=vivantes',
      );
      expect(
        destinationDemandeCreneau(_page, groupe, 'creneaux_demande_annulee'),
        '$_page?vue=une_par_une&etat=fermee',
      );
      expect(
        destinationDemandeCreneau(_page, groupe, 'creneaux_classe_peut_ouvrir'),
        '$_page?vue=par_creneau',
      );
    });

    test('un identifiant illisible ne devient jamais un chemin', () {
      for (final Object? v in <Object?>[
        '../../admin',
        'abc',
        '$_id/x',
        _id.toUpperCase(),
        42,
        null,
      ]) {
        expect(
          destinationDemandeCreneau(_page, <String, dynamic>{
            'demande_id': v,
            'nb': 1,
          }, 'creneaux_nouvelles_demandes'),
          '$_page?vue=une_par_une&etat=a_traiter',
          reason: '$v',
        );
      }
    });

    test('RESTES-CL R-07a : l\'adresse d\'une demande est admise et inchangee '
        '(notification poussee)', () {
      expect(destinationNotificationAutorisee('$_page/$_id'), isTrue);
      expect(destinationNotificationAutorisee(_page), isTrue);
      for (final String mal in <String>[
        '$_page/pas-un-uuid',
        '$_page/${_id.toUpperCase()}',
        '$_page/$_id/x',
        '$_page/../../admin',
      ]) {
        expect(destinationNotificationAutorisee(mal), isFalse, reason: mal);
      }
      // Une destination deja precise n'est pas retouchee par l'application.
      expect(
        destinationDemandeCreneau('$_page/$_id', <String, dynamic>{
          'nb': 1,
          'derniere_id': _autre,
        }, 'creneaux_nouvelles_demandes'),
        '$_page/$_id',
      );
    });

    test('une autre destination reste la meme', () {
      expect(
        destinationDemandeCreneau('/eleve', <String, dynamic>{
          'demande_id': _id,
          'nb': 1,
        }, 'creneaux_nouvelles_demandes'),
        '/eleve',
      );
      expect(
        destinationDemandeCreneau(null, <String, dynamic>{
          'demande_id': _id,
        }, 'creneaux_nouvelles_demandes'),
        isNull,
      );
    });

    test('la ligne du serveur passe par la meme regle', () {
      expect(
        _lire('creneaux_nouvelles_demandes', <String, dynamic>{
          'groupe': true,
          'nb': 1,
          'demande_id': _id,
        }).destination,
        '$_page/$_id',
      );
      expect(
        _lire('creneaux_nouvelles_demandes', <String, dynamic>{
          'groupe': true,
          'nb': 4,
          'derniere_id': _id,
        }).destination,
        '$_page?vue=une_par_une&etat=a_traiter',
      );
    });
  });

  group('les nombres de la notification regroupee', () {
    final k = t.cy.notifications;

    test('passent le filtre et donnent la phrase avec le nombre', () {
      expect(
        _lire('creneaux_nouvelles_demandes', <String, dynamic>{
          'groupe': true,
          'nb': 3,
        }).titre,
        k.nouvellesDemandes(nb: '3'),
      );
      expect(
        _lire('creneaux_demande_attend', <String, dynamic>{
          'groupe': true,
          'nb': 2,
          'heures': 49,
        }).titre,
        LibellesGroupe.insecable(k.demandesAttendent(nb: '2', heures: '49')),
      );
      expect(
        _lire('creneaux_demande_attend', <String, dynamic>{'nb': 2}).titre,
        k.demandesAttendentSans(nb: '2'),
      );
      expect(
        _lire('creneaux_demande_attend', <String, dynamic>{
          'nb': 1,
          'heures': 49,
        }).titre,
        LibellesGroupe.insecable(k.demandeAttend(heures: '49')),
      );
      expect(
        _lire('creneaux_reponse_famille', <String, dynamic>{
          'groupe': true,
          'nb': 3,
          'acceptees': 2,
          'refusees': 1,
        }).titre,
        k.reponses(nb: '3', acceptees: '2', refusees: '1'),
      );
      expect(
        _lire('creneaux_reponse_famille', <String, dynamic>{'nb': 2}).titre,
        k.reponsesSans(nb: '2'),
      );
      expect(
        _lire('creneaux_reponse_famille', <String, dynamic>{
          'nb': 1,
          'reponse': 'refusee',
        }).titre,
        k.reponseRefusee,
      );
      expect(
        _lire('creneaux_demande_annulee', <String, dynamic>{'nb': 2}).titre,
        k.demandesAnnulees(nb: '2'),
      );
      expect(
        _lire('creneaux_demande_annulee', <String, dynamic>{'nb': 1}).titre,
        k.demandeAnnulee,
      );
      expect(
        _lire('creneaux_resume_matin', <String, dynamic>{
          'a_traiter': 4,
          'nouvelles_24h': 2,
        }).titre,
        k.resumeMatin(aTraiter: '4', nouvelles: '2'),
      );
    });

    test('rien d autre ne passe : ni texte, ni nombre negatif, ni '
        'identifiant', () {
      expect(
        _lire('creneaux_nouvelles_demandes', <String, dynamic>{
          'nb': '3',
        }).titre,
        isNot(contains('3')),
      );
      expect(
        _lire('creneaux_demande_annulee', <String, dynamic>{'nb': -2}).titre,
        k.demandeAnnulee,
      );
      expect(
        _lire('creneaux_reponse_famille', <String, dynamic>{
          'reponse': 'peut-etre',
        }).titre,
        k.reponse,
      );
      final String titre = _lire(
        'creneaux_nouvelles_demandes',
        <String, dynamic>{'nb': 1, 'demande_id': _id, 'derniere_id': _autre},
      ).titre;
      expect(titre, isNot(contains('0b7c')));
      expect(titre, isNot(contains('1c8d')));
    });

    test('l autre creneau propose : des nombres seulement, minutes '
        'comprises', () {
      final String avecMinutes = _lire(
        'creneau_contre_propose',
        <String, dynamic>{
          'creneau': <String, dynamic>{
            'jours': <int>[2, 4],
            'heures_locales': <int>[19, 19],
            'minutes_locales': <int>[30, 30],
            'fuseau': 'Europe/Paris',
          },
        },
        destination: '/tuteur/demandes',
      ).titre;
      expect(avecMinutes, contains('19:30'));
      // Une heure hors bornes : la phrase sans creneau, jamais 25:00.
      expect(
        _lire('creneau_contre_propose', <String, dynamic>{
          'creneau': <String, dynamic>{
            'jours': <int>[2],
            'heures_locales': <int>[25],
          },
        }, destination: '/tuteur/demandes').titre,
        k.contrePropose,
      );
      // Des minutes qui ne se lisent pas : l'heure pleine reste.
      expect(
        _lire('creneau_contre_propose', <String, dynamic>{
          'creneau': <String, dynamic>{
            'jours': <int>[2, 4],
            'heures_locales': <int>[18, 18],
            'minutes_locales': <int>[90, 0],
          },
        }, destination: '/tuteur/demandes').titre,
        contains('18:00'),
      );
    });
  });
}
