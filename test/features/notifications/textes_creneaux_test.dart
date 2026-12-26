// CY-E1 : le texte de chaque notification des demandes de creneaux (CY-S1),
// sa destination et le geste attendu. Aucun nombre invente : un parametre
// absent donne la phrase sans nombre.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

String _titre(String evenement, Map<String, dynamic> params) =>
    contenuNotificationPour(evenement, params).titre;

void main() {
  final k = t.cy.notifications;

  test('les neuf evenements sont connus', () {
    for (final String e in <String>[
      'creneaux_nouvelles_demandes',
      'creneaux_classe_peut_ouvrir',
      'creneaux_demande_attend',
      'creneaux_resume_matin',
      'creneaux_reponse_famille',
      'creneaux_demande_annulee',
      'demande_prise_en_charge',
      'creneau_contre_propose',
      'places_disponibles',
    ]) {
      expect(evenementsNotificationConnus, contains(e));
      expect(
        _titre(e, <String, dynamic>{}),
        isNot(t.notifications.evenements.inconnu),
      );
    }
  });

  test('direction : regroupee, seuil, attente, resume, reponse, retrait', () {
    expect(
      _titre('creneaux_nouvelles_demandes', <String, dynamic>{'nb': 3}),
      k.nouvellesDemandes(nb: '3'),
    );
    expect(
      _titre('creneaux_nouvelles_demandes', <String, dynamic>{'nb': 1}),
      k.nouvelleDemande,
    );
    expect(
      _titre('creneaux_classe_peut_ouvrir', <String, dynamic>{'nb': 2}),
      k.classePeutOuvrirNb(nb: '2'),
    );
    expect(
      _titre('creneaux_demande_attend', <String, dynamic>{'heures': 49}),
      LibellesGroupe.insecable(k.demandeAttend(heures: '49')),
    );
    expect(
      _titre('creneaux_demande_attend', <String, dynamic>{}),
      k.demandeAttendSans,
    );
    expect(
      _titre('creneaux_resume_matin', <String, dynamic>{
        'a_traiter': 4,
        'nouvelles_24h': 2,
      }),
      k.resumeMatin(aTraiter: '4', nouvelles: '2'),
    );
    // Ligne 24 : le resume parle des eleves a placer et bloques.
    expect(
      _titre('creneaux_resume_matin', <String, dynamic>{
        'a_traiter': 4,
        'nouvelles_24h': 2,
        'eleves': <String, dynamic>{'aPlacer': 7, 'bloques': 1},
      }),
      allOf(contains('7'), contains('4')),
    );
    expect(
      _titre('creneaux_resume_matin', <String, dynamic>{}),
      k.resumeMatinSans,
    );
    expect(
      _titre('creneaux_reponse_famille', <String, dynamic>{
        'reponse': 'acceptee',
      }),
      k.reponseAcceptee,
    );
    expect(
      _titre('creneaux_reponse_famille', <String, dynamic>{
        'reponse': 'refusee',
      }),
      k.reponseRefusee,
    );
    expect(
      _titre('creneaux_demande_annulee', <String, dynamic>{}),
      k.demandeAnnulee,
    );
  });

  test('direction : aucun enseignant actif, des candidats a recevoir', () {
    const String nb = '\u00a0';
    expect(
      _titre('creneaux_nouvelles_demandes', <String, dynamic>{
        'actifs': 0,
        'candidats': 3,
      }),
      'Une nouvelle demande de créneau est à traiter. Aucun enseignant actif '
      'à cette heure$nb: 3${nb}candidats à recevoir.',
    );
    // Le pire cas : personne ne tient le creneau.
    const Map<String, dynamic> personne = <String, dynamic>{
      'actifs': 0,
      'candidats': 0,
    };
    expect(
      _titre('creneaux_nouvelles_demandes', personne),
      endsWith('Aucun enseignant ni candidat à cette heure.'),
    );
    expect(
      _titre('creneaux_classe_peut_ouvrir', <String, dynamic>{
        'nb': 4,
        ...personne,
      }),
      allOf(
        contains('aucun enseignant ni candidat'),
        endsWith('se créer sans enseignant.'),
      ),
    );
    // Le serveur arrete son nombre a 21.
    expect(
      _titre('creneaux_nouvelles_demandes', <String, dynamic>{
        'actifs': 0,
        'candidats': 21,
      }),
      contains('plus de 20 candidats à recevoir'),
    );
    // Un actif, un nombre illisible, ou des demandes regroupees : la phrase
    // d'avant.
    for (final Map<String, dynamic> p in <Map<String, dynamic>>[
      <String, dynamic>{'actifs': 1, 'candidats': 3},
      <String, dynamic>{'candidats': 3},
    ]) {
      expect(_titre('creneaux_nouvelles_demandes', p), k.nouvelleDemande);
    }
    expect(
      _titre('creneaux_nouvelles_demandes', <String, dynamic>{
        'nb': 3,
        'actifs': 0,
        'candidats': 3,
      }),
      k.nouvellesDemandes(nb: '3'),
    );
    expect(
      _titre('creneaux_classe_peut_ouvrir', <String, dynamic>{
        'nb': 4,
        'actifs': 0,
        'candidats': 1,
      }),
      allOf(
        contains('1${nb}candidat à recevoir'),
        isNot(contains('peut ouvrir')),
        endsWith('se créer sans enseignant.'),
      ),
    );
    expect(
      _titre('creneaux_resume_matin', <String, dynamic>{
        'a_traiter': 4,
        'nouvelles_24h': 2,
        'eleves': <String, dynamic>{'aPlacer': 7, 'bloques': 1},
        'creneaux_sans_actif': 2,
      }),
      endsWith('2${nb}créneaux sans enseignant actif.'),
    );
  });

  test('famille : prise en charge, autre creneau, places disponibles', () {
    expect(
      _titre('demande_prise_en_charge', <String, dynamic>{}),
      k.priseEnCharge,
    );
    final String propose = _titre('creneau_contre_propose', <String, dynamic>{
      'creneau': <String, dynamic>{
        'jours': <int>[1, 3, 5],
        'heures_locales': <int>[18, 18, 18],
        'fuseau': 'Europe/Paris',
      },
    });
    expect(propose, contains('18:00'));
    expect(
      _titre('creneau_contre_propose', <String, dynamic>{}),
      k.contrePropose,
    );
    expect(
      _titre('places_disponibles', <String, dynamic>{'prenom': 'Yusuf'}),
      k.placesDisponiblesPour(prenom: 'Yusuf'),
    );
  });

  test('destinations : la page des demandes et la vitrine de l\'enfant', () {
    expect(
      destinationNotificationAutorisee('/admin/operations/demandes-creneaux'),
      isTrue,
    );
    expect(
      destinationNotificationAutorisee(
        '/tuteur/parcours/0b7c4a7e-1f2a-4c3d-9e8f-123456789abc',
      ),
      isTrue,
    );
    expect(destinationNotificationAutorisee('/tuteur/parcours/x'), isFalse);
  });
}
