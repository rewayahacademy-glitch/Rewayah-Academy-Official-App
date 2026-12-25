// Les avis d'un paiement a verifier. La famille : ne pas payer une seconde
// fois, sans jamais dire que rien n'est arrive. L'equipe : la direction va au
// dossier, la comptabilite, qui n'y a pas acces, n'y est jamais envoyee.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

// Par la vraie lecture d'une ligne : une cle qu'elle ecarte n'arrive jamais a la
// phrase.
String _titre(String evenement, Map<String, dynamic> params) =>
    notificationDepuis(<String, dynamic>{
      'id': 'n1',
      'evenement': evenement,
      'params': params,
      'cree_le': '2026-12-25T10:00:00Z',
      'lu_le': null,
      'destination': null,
    }, titrePour: contenuNotificationPour).titre;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('la famille : deux avis connus, chacun sa phrase, sans argent', () {
    const Map<String, dynamic> params = <String, dynamic>{
      'portee': 'foyer',
      'commande_id': 'c1',
    };
    expect(
      evenementsNotificationConnus,
      containsAll(<String>['paiement_a_verifier', 'paiement_verifie']),
    );
    expect(
      _titre('paiement_a_verifier', params),
      t.notifications.evenements.paiementAVerifier,
    );
    // Un serveur qui ne dit pas ou en est la famille : jamais « rien a payer ».
    final v = t.adulte.recharge.situation;
    expect(
      _titre('paiement_verifie', params),
      t.notifications.evenements.paiementVerifie(situation: v.inconnue),
    );
  });

  test('les sujets de l equipe, la comptabilite jamais au dossier', () {
    final Set<String> dites = <String>{};
    for (final String sujet in <String>[
      'paiement_a_verifier',
      'paiement_rendu_et_compte',
      'paiement_rendu_peut_etre_compte',
      'paiement_peut_etre_compte_deux_fois',
      'contestation_sans_reponse',
    ]) {
      final String direction = _titre('application_souci', <String, dynamic>{
        'portee': 'direction',
        'sujet': sujet,
      });
      final String comptable = _titre('application_souci', <String, dynamic>{
        'portee': 'comptable',
        'sujet': sujet,
      });
      expect(direction, contains('dans le dossier'), reason: sujet);
      expect(comptable, isNot(contains('dossier')), reason: sujet);
      dites.addAll(<String>[direction, comptable]);
    }
    expect(dites, hasLength(10));
    expect(
      _titre('application_souci', const <String, dynamic>{
        'portee': 'direction',
        'sujet': 'inconnu',
      }),
      t.alertesServeur.notifications.souci,
    );
  });

  test('verifie : « rien a payer » si le serveur le dit, sinon ce qui reste et '
      'jusqu a quand', () {
    String avis(Map<String, dynamic> p) => _titre('paiement_verifie', p);
    final v = t.adulte.recharge.situation;
    expect(
      avis(const <String, dynamic>{
        'a_jour': true,
        'reste_mineur': 0,
        'frais_mineur': 0,
        'devise': 'USD',
      }),
      contains(v.aJour),
    );
    final String du = avis(const <String, dynamic>{
      'a_jour': false,
      'reste_mineur': 5500,
      'frais_mineur': 1500,
      'devise': 'USD',
      'date_limite': '2027-01-10',
    });
    expect(
      du,
      allOf(
        contains('55'),
        contains('au plus tard le 10 janvier 2027'),
        contains('Frais de famille à payer'),
        isNot(contains(v.aJour)),
      ),
    );
    // Seuls des frais restent : ils n'ont pas de date limite.
    expect(
      avis(const <String, dynamic>{
        'a_jour': false,
        'reste_mineur': 0,
        'frais_mineur': 1500,
        'devise': 'USD',
      }),
      allOf(
        contains('sans date limite'),
        isNot(contains(v.aJour)),
        isNot(contains(v.inconnue)),
      ),
    );
    // Sans date, puis sans somme : la phrase se passe de ce qui manque.
    expect(
      avis(const <String, dynamic>{
        'a_jour': false,
        'reste_mineur': 5500,
        'devise': 'USD',
      }),
      allOf(contains('55'), isNot(contains('au plus tard'))),
    );
    expect(avis(const <String, dynamic>{'a_jour': false}), contains(v.somme));
    // Illisible : rien n'est affirme.
    expect(
      avis(const <String, dynamic>{'a_jour': 'oui', 'reste_mineur': 'x'}),
      contains(v.inconnue),
    );
  });

  test('contestation d un paiement a verifier : aucune somme, la direction au '
      'dossier, la comptabilite jamais', () {
    final e = t.notifications.evenements;
    String avis(
      String ev,
      String portee, [
      Map<String, dynamic> p = const <String, dynamic>{},
    ]) => _titre(ev, <String, dynamic>{
      'portee': portee,
      'a_verifier': true,
      ...p,
    });
    expect(avis('litige_ouvert', 'foyer'), e.litigeOuvertAVerifier);
    expect(avis('litige_ouvert', 'direction'), contains('dossier'));
    expect(avis('litige_clos', 'direction'), contains('dossier'));
    expect(avis('litige_ouvert', 'comptable'), isNot(contains('dossier')));
    expect(avis('litige_clos', 'comptable'), isNot(contains('dossier')));
    expect(
      avis('litige_clos', 'foyer', const <String, dynamic>{'issue': 'gagne'}),
      e.litigeClosGagne,
    );
    expect(
      avis('litige_clos', 'foyer', const <String, dynamic>{'issue': 'perdu'}),
      e.litigeClosAVerifier,
    );
    expect(
      avis('litige_clos', 'foyer', const <String, dynamic>{
        'issue': 'perdu',
        'frais_mineur': 1500,
      }),
      e.litigeClosAVerifierFrais,
    );
    // Un autre paiement garde ses phrases.
    expect(
      _titre('litige_ouvert', const <String, dynamic>{'portee': 'foyer'}),
      e.litigeOuvert,
    );
  });

  test('les destinations sont ouvertes, et celle de la comptabilite est la '
      'sienne', () {
    const String id = 'f6000000-0000-4000-8000-0000000000e2';
    for (final String d in <String>[
      Routes.tuteurFoyerRecharge,
      '/admin/eleves/$id',
      '/admin/familles/$id',
      '/comptable/tresorerie/paiements-familles',
    ]) {
      expect(destinationNotificationAutorisee(d), isTrue, reason: d);
    }
  });
}
