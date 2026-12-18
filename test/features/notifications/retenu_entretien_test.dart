// NOTIF-RETENU (08/11/2026) : la notification « retenu_entretien » est posee a
// l'admission d'une candidature ; elle est lue par l'adaptateur (evenement
// connu), jamais remplacee par la phrase de repli.
//
// H4-BIS (directeur, 18/12/2026 : aucun entretien n'est promis) : elle dit que
// le dossier est accepte. La portee posee par le serveur (migration
// 20261218200000) dit si un moment d'entretien etait vraiment ouvert ; sans
// moment, la verite courte (ce n'est pas un appel automatique) ; sans portee
// (avis d'avant), une phrase vraie dans les deux cas. Jamais « retenu pour un
// entretien », jamais « nous vous écrirons ». Le refus et la pause d'une
// candidature (migration 20261218200100) ont leur phrase, sans motif.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

String _titre(String evenement, [String? portee]) => contenuNotificationPour(
  evenement,
  <String, dynamic>{'portee': ?portee},
).titre;

void main() {
  tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

  test('sans portee : le dossier est accepte, aucune promesse', () {
    final String titre = _titre('retenu_entretien');
    expect(titre, t.notifications.evenements.retenuEntretien);
    expect(titre, contains('Votre dossier est accepté'));
    for (final String promesse in <String>[
      'retenu pour un entretien',
      'écrirons',
      'choisissez',
      'Salle',
    ]) {
      expect(titre, isNot(contains(promesse)), reason: promesse);
    }
    expect(titre, isNot(t.notifications.evenements.inconnu));
  });

  test('sans moment ouvert : la verite courte, sans invitation a choisir', () {
    final String titre = _titre('retenu_entretien', 'sans_moment');
    expect(titre, t.notifications.evenements.retenuEntretienSansMoment);
    expect(titre, contains('pas un appel automatique'));
    expect(titre, isNot(contains('choisissez')));
  });

  test('un moment ouvert : l\'invitation a le choisir', () {
    final String titre = _titre('retenu_entretien', 'moment_ouvert');
    expect(titre, t.notifications.evenements.retenuEntretienMomentOuvert);
    expect(titre, contains('choisissez le moment'));
  });

  test('refus et pause : une phrase sans motif, jamais le repli', () {
    expect(
      _titre('candidature_refusee'),
      t.notifications.evenements.candidatureRefusee,
    );
    expect(
      _titre('candidature_en_pause'),
      t.notifications.evenements.candidatureEnPause,
    );
    for (final String e in <String>[
      'candidature_refusee',
      'candidature_en_pause',
    ]) {
      expect(_titre(e), isNot(t.notifications.evenements.inconnu), reason: e);
      expect(_titre(e), isNot(contains('refus_')), reason: e);
    }
  });

  test('l\'adaptateur lit les trois evenements, jamais le repli', () {
    final List<NotificationTuteur> liste = notificationsDepuis(<dynamic>[
      for (final (String id, String e, String? portee)
          in <(String, String, String?)>[
            ('n-1', 'retenu_entretien', 'sans_moment'),
            ('n-2', 'candidature_refusee', null),
            ('n-3', 'candidature_en_pause', null),
          ])
        <String, dynamic>{
          'id': id,
          'evenement': e,
          'params': <String, dynamic>{'portee': ?portee},
          'destination': '/attente',
          'cree_le': '2030-01-09T18:30:00Z',
          'lu_le': null,
        },
    ], titrePour: contenuNotificationPour);
    expect(liste, hasLength(3));
    expect(liste.map((NotificationTuteur n) => n.titre), <String>[
      t.notifications.evenements.retenuEntretienSansMoment,
      t.notifications.evenements.candidatureRefusee,
      t.notifications.evenements.candidatureEnPause,
    ]);
    expect(
      evenementsNotificationConnus,
      containsAll(<String>[
        'retenu_entretien',
        'candidature_refusee',
        'candidature_en_pause',
      ]),
    );
  });

  test('en arabe : la phrase est dite, sans le francais', () async {
    await LocaleSettings.setLocale(AppLocale.ar);
    final String titre = _titre('retenu_entretien', 'sans_moment');
    expect(titre, contains('قُبل ملفك'));
    expect(titre, isNot(contains('candidature')));
    expect(titre, isNot(contains('اختير طلبك لمقابلة')));
  });
}
