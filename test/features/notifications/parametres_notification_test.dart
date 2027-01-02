// Une phrase de notification qui lit un parametre que la lecture ecarte retombe
// sur sa forme vague, sans que rien ne le dise : la fermeture perdait ses
// dates, le changement d'heure ses horaires, l'invitation dans l'equipe son
// sens (22/12/2026). Ces tests passent par la vraie lecture d'une ligne.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

String _titre(String evenement, Map<String, dynamic> params) =>
    notificationDepuis(<String, dynamic>{
      'id': 'n1',
      'evenement': evenement,
      'params': params,
      'cree_le': '2026-12-22T10:00:00Z',
      'lu_le': null,
      'destination': '/admin',
    }, titrePour: contenuNotificationPour).titre;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('chaque parametre lu par une phrase traverse la lecture', () {
    final String source = File(
      'lib/features/notifications/contenu_notification.dart',
    ).readAsStringSync();
    final Set<String> lus = <String>{
      for (final RegExp forme in <RegExp>[
        RegExp(r"params\['([a-z0-9_]+)'\]"),
        RegExp(r"_texteParam\(\s*params,\s*'([a-z0-9_]+)'"),
        RegExp(r"entier\('([a-z0-9_]+)'\)"),
      ])
        for (final RegExpMatch m in forme.allMatches(source)) m.group(1)!,
    };
    expect(lus.length, greaterThan(40));
    expect(
      lus.difference(<String>{
        ...motsNotification,
        ...nombresNotification,
        ...drapeauxNotification,
        ...formesNotification,
      }),
      isEmpty,
    );
  });

  test('la fin d une seance dit la lecon prete, ou a rattraper ; sans eleve '
      'present, aucun point demande', () {
    final Map<String, String> phrases = <String, String>{
      'prete': t.notifications.evenements.seanceTermineeLecon,
      'a_rattraper': t.notifications.evenements.seanceTermineeRattraper,
    };
    for (final MapEntry<String, String> e in phrases.entries) {
      expect(
        _titre('seance_terminee', <String, dynamic>{
          'portee': 'foyer',
          'lecon': e.key,
        }),
        contains(e.value),
      );
    }
    expect(
      _titre('seance_terminee', <String, dynamic>{
        'portee': 'classe',
        'presents': 1,
        'inscrits': 3,
        'sans_point': true,
      }),
      isNot(contains(t.notifications.evenements.seanceTermineeCahierAttend)),
    );
  });

  test('un eleve a prevenu : son enseignant lit qui, et s il y a cours', () {
    const Map<String, dynamic> params = <String, dynamic>{
      'geste': 'absent',
      'eleve': 'Amina',
      'classe': 'Classe du jasmin',
      'debut_local': '2027-01-03T18:00:00',
    };
    final String avecCours = _titre('eleve_absent_annonce', params);
    expect(avecCours, contains('Amina'));
    expect(
      _titre('eleve_absent_annonce', <String, dynamic>{
        ...params,
        'sans_cours': true,
      }),
      allOf(contains('Classe du jasmin'), isNot(avecCours)),
    );
  });

  test('un rappel de cours dit a chacun le sien, et qui n a pas a venir', () {
    const Map<String, dynamic> cours = <String, dynamic>{
      'classe': 'Classe du jasmin',
      'debut_local': '2027-01-03T18:00:00',
    };
    String lu(String portee, [Map<String, dynamic> plus = const {}]) => _titre(
      'rappel_cours',
      <String, dynamic>{...cours, 'portee': portee, ...plus},
    );
    final String foyer = lu('foyer', <String, dynamic>{
      'eleves': <String>['Amina', 'Bilal'],
    });
    expect(foyer, allOf(contains('Amina'), contains('Bilal')));
    expect(lu('classe'), contains('Classe du jasmin'));
    expect(
      lu('classe', <String, dynamic>{'format': 'individuel'}),
      isNot(contains('Classe du jasmin')),
    );
    expect(lu('soi'), isNot(lu('classe')));
    expect(
      lu('sans_eleve'),
      allOf(contains('Classe du jasmin'), isNot(lu('classe'))),
    );
    expect(
      _titre('rappel_cours', const <String, dynamic>{'portee': 'foyer'}),
      t.notifications.rappelCours.sansDate,
    );
  });

  test('le titulaire a qui son cours est rendu le lit ainsi', () {
    for (final bool rendu in <bool>[true, false]) {
      expect(
        _titre('remplacement_pris', <String, dynamic>{
          'portee': 'remplacant_maintenant',
          if (rendu) 'rendu': true,
        }),
        rendu
            ? t.notifications.evenements.remplacementRendu
            : t.notifications.evenements.remplacementConfieMaintenant,
      );
    }
  });

  test('une fermeture dit ses dates et la premiere seance', () {
    final String titre = _titre('fermeture_annoncee', <String, dynamic>{
      'du': '2026-12-28',
      'au': '2027-01-02',
      'nombre': 3,
      'premiere_jour': '2026-12-28',
      'premiere_heure': '19:00',
    });
    expect(titre, contains('28 décembre'));
    expect(titre, contains('2 janvier'));
    expect(titre, contains('3'));
    expect(titre, contains('19:00'));
  });

  test('un changement d heure dit l heure d avant et celle d apres', () {
    final String titre = _titre('creneau_change', <String, dynamic>{
      'motif': 'changement_heure',
      'date_changement': '2027-03-28',
      'portee': 'foyer',
      'changements': <Map<String, dynamic>>[
        <String, dynamic>{
          'jour_avant': 3,
          'jour_apres': 3,
          'avant': '19:00',
          'apres': '20:00',
        },
      ],
    });
    expect(titre, contains('19:00'));
    expect(titre, contains('20:00'));
  });

  test('une invitation dans l equipe se dit comme une invitation', () {
    expect(
      _titre('capacites_changees', <String, dynamic>{'invitation': true}),
      t.notifications.evenements.invitationEquipe,
    );
  });

  test('un souci de l application dit lequel et combien', () {
    expect(
      _titre('application_souci', <String, dynamic>{
        'sujet': 'courriels',
        'nombre': 4,
      }),
      t.alertesServeur.notifications.souciCourriels(nombre: '4'),
    );
  });

  test('l enseignant sorti de la salle est nomme a la direction', () {
    final String titre = _titre('enseignant_sorti_salle', <String, dynamic>{
      'enseignant': 'Enseignant A',
      'classe': 'An-Nour',
      'session_id': 'x',
    });
    expect(titre, contains('Enseignant A'));
    expect(titre, contains('An-Nour'));
  });

  test('le Studio : quatre phrases, et ses deux pages s ouvrent', () async {
    expect(evenementsNotificationConnus, contains('studio'));
    expect(destinationNotificationAutorisee('/admin/studio'), isTrue);
    expect(destinationNotificationAutorisee('/admin/equipe/studio'), isTrue);
    for (final AppLocale l in AppLocale.values) {
      await LocaleSettings.setLocale(l);
      expect(
        <String>{
          for (final String sujet in <String>[
            'mission',
            'bien',
            'reprendre',
            'laisse',
          ])
            _titre('studio', <String, dynamic>{'sujet': sujet}),
        },
        hasLength(4),
        reason: l.languageCode,
      );
    }
  });

  test('un cours individuel pret se dit comme un cours individuel', () {
    expect(
      _titre('classe_validee', <String, dynamic>{'format': 'individuel'}),
      isNot(_titre('classe_validee', const <String, dynamic>{})),
    );
  });

  test('un identifiant ou une liste d eleves ne traverse jamais', () {
    final Map<String, dynamic> vus = <String, dynamic>{};
    notificationDepuis(
      <String, dynamic>{
        'id': 'n1',
        'evenement': 'classe_supprimee',
        'params': <String, dynamic>{
          'groupe_id': 'g-1',
          'source_id': 's-1',
          'eleves': <String>['e-1'],
          'classe': 'An-Nour',
        },
        'cree_le': '2026-12-22T10:00:00Z',
        'lu_le': null,
        'destination': null,
      },
      titrePour: (String e, Map<String, dynamic> p) {
        vus.addAll(p);
        return const NotificationContenu(titre: 'x');
      },
    );
    expect(vus, <String, dynamic>{'classe': 'An-Nour'});
  });
}
