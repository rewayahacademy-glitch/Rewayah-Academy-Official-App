// Une seance finie se lit par sa presence consolidee, avec la meme phrase
// partout. Les lignes sont celles que le serveur rend vraiment
// (`presence_seance_v`, `historique_seances_eleve`, `mes_seances_v`) : une fois
// l'eleve sorti, `etat` vaut « sortie » ou « deconnectee », jamais « en_retard ».

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/presence/presence_finie.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/suivi_foyer/filtres_historique.dart';
import 'package:rewayah_academy/features/suivi_foyer/vue_suivi_foyer.dart';

Map<String, Object?> _seance() => <String, Object?>{
  'session_id': 's1',
  'started_at': '2026-12-23T18:00:00+00:00',
  'ended_at': '2026-12-23T19:00:00+00:00',
  'status': 'ended',
  'student_id': 'e1',
  'student_first_name': 'Mariam',
  'student_immutable_id': 'RA-26-0001',
  'teacher_id': 'p1',
  'teacher_first_name': 'Idris',
  'teacher_immutable_id': 'RA-26-0002',
  'groupe_id': 'g1',
  'groupe_libelle': 'An-Nour',
  'prayer_pause_minutes': 0,
};

Map<String, Object?> _presence({
  required String etat,
  required String temps,
  int minutes = 52,
  int? retard,
  String? corrigePar,
}) => <String, Object?>{
  'session_id': 's1',
  'profile_id': 'e1',
  'role': 'student',
  'prenom': 'Mariam',
  'identifiant_immuable': 'RA-26-0001',
  'etat': etat,
  'entre_le': '2026-12-23T18:06:00+00:00',
  'derniere_trace_le': '2026-12-23T18:58:00+00:00',
  'consolide': false,
  'started_at': '2026-12-23T18:00:00+00:00',
  'minutes_connectees': minutes,
  'minutes_prevues': 60,
  'presence_temps': temps,
  'retard_minutes': retard,
  'corrige_par': corrigePar,
};

LigneSuivi _suivi(Map<String, Object?> presence, {DateTime? maintenant}) =>
    LigneSuivi.depuis(
      CoursFini(
        seance: Seance.depuisJson(_seance()),
        presence: PresenceParticipant.depuisJson(presence),
      ),
      maintenant: maintenant ?? DateTime.utc(2026, 12, 24, 8),
    );

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('une correction se lit par l\'etat corrige et par qui l\'a corrige', () {
    final LigneSuivi cahier = _suivi(
      _presence(
        etat: 'corrigee_manuel',
        temps: 'presente',
        minutes: 0,
        corrigePar: 'enseignant',
      ),
    );
    expect(libelleStatut(cahier), 'Présence');
    expect(statutDe(cahier).ton, TonEtat.succes);
    expect(correctionDe(cahier), "corrigé par l'enseignant");
    expect(presenceMesuree(cahier), isFalse);
    final LigneSuivi excuse = _suivi(
      _presence(etat: 'excusee', temps: 'excusee', corrigePar: 'direction'),
    );
    expect(libelleStatut(excuse), 'Absence excusée');
    expect(correctionDe(excuse), 'corrigé par la direction');
    expect(
      correctionDe(_suivi(_presence(etat: 'sortie', temps: 'presente'))),
      isNull,
    );
  });

  test('la seance porte sa classe : `groupe_id` est lu', () {
    expect(Seance.depuisJson(_seance()).groupeId, 'g1');
  });

  for (final (
        String cas,
        String etat,
        String temps,
        int minutes,
        int? retard,
        String phrase,
        TonEtat ton,
      )
      in <(String, String, String, int, int?, String, TonEtat)>[
        (
          'sorti par « Quitter »',
          'sortie',
          'presente',
          58,
          null,
          'Présence',
          TonEtat.succes,
        ),
        (
          'coupe a la fermeture de la salle',
          'deconnectee',
          'presente',
          58,
          null,
          'Présence',
          TonEtat.succes,
        ),
        (
          'arrive a 6 minutes, sorti',
          'sortie',
          'presente',
          52,
          6,
          'Retard 6 min',
          TonEtat.avertissement,
        ),
        (
          'moins de la moitie du cours',
          'deconnectee',
          'partielle',
          23,
          null,
          'Présence partielle · 23 min',
          TonEtat.avertissement,
        ),
        (
          'jamais entre',
          'absente',
          'absente',
          0,
          null,
          'Absence',
          TonEtat.alerte,
        ),
        (
          'absence annoncee, personne n a corrige',
          'excusee',
          'excusee',
          0,
          null,
          'Absent, prévenu',
          TonEtat.neutre,
        ),
      ]) {
    test('$cas : « $phrase », la meme partout', () {
      final Map<String, Object?> brute = _presence(
        etat: etat,
        temps: temps,
        minutes: minutes,
        retard: retard,
      );
      final PresenceParticipant ligne = PresenceParticipant.depuisJson(brute);
      String simple(String s) => s.replaceAll('\u00a0', ' ');

      // L'Historique du parent et le suivi de l'eleve.
      final LigneSuivi historique = _suivi(
        brute,
        maintenant: DateTime.utc(2026, 12, 23, 20),
      );
      expect(simple(libelleStatut(historique)), phrase);
      expect(statutDe(historique).ton, ton);

      // L'Accueil du parent et le cahier.
      final StatutHistorique fini = statutPresenceFinie(
        ligne,
        etat: ligne.etat,
        premieresHeures: true,
      );
      expect(simple(libellePresenceFinie(fini, ligne)), phrase);

      // L'historique lu par l'enseignant et la direction.
      final SeancePassee passee = HistoriqueSeances.depuisLecture(
        <String, Object?>{
          'seances': <Object?>[
            <String, Object?>{
              'session_id': 's1',
              'debut': '2026-12-23T18:00:00+00:00',
              'presence': temps,
              'minutes_connectees': minutes,
              'retard_minutes': ?retard,
              'point': false,
            },
          ],
        },
      )!.seances.single;
      expect(
        simple(
          phrasePresenceFinie(
            PresenceTemps.values.byName(passee.presence.name),
            retardMinutes: passee.retardMinutes,
            minutesConnectees: passee.minutesConnectees,
          )!,
        ),
        phrase,
      );
    });
  }
}
