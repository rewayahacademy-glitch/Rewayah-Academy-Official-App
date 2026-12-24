// Les compteurs du cahier comptent tout le monde.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart' show StatutSeance;
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/features/cahier/vue_cahier.dart';

void main() {
  test(
    'la somme des compteurs egale le nombre d\'eleves, pour chaque etat',
    () {
      for (final EtatPresence etat in EtatPresence.values) {
        final StatutsCahier s = StatutsCahier.depuis(<ParticipantBrouillon>[
          _participant(etat),
        ]);
        expect(s.total, 1, reason: '$etat');
      }
    },
  );

  test('en attente : « A confirmer 1 », jamais 0/0/0', () {
    final StatutsCahier s = StatutsCahier.depuis(<ParticipantBrouillon>[
      _participant(EtatPresence.enAttente),
    ]);
    expect((s.presents, s.absents, s.enRetard, s.aConfirmer), (0, 0, 0, 1));
  });

  test('entre puis sorti : present, jamais a confirmer ; jamais entre : '
      'a confirmer', () {
    final StatutsCahier entre = StatutsCahier.depuis(<ParticipantBrouillon>[
      _participant(EtatPresence.sortie, entreLe: DateTime(2026, 12, 10, 18)),
    ]);
    expect((entre.presents, entre.aConfirmer), (1, 0));
    final StatutsCahier jamais = StatutsCahier.depuis(<ParticipantBrouillon>[
      _participant(EtatPresence.sortie),
    ]);
    expect((jamais.presents, jamais.aConfirmer), (0, 1));
  });

  group(
    'qui regarder : la presence mesuree decide, une fois la seance finie',
    () {
      VueCahier vue(PresenceParticipant? mesure, EtatPresence etat) =>
          VueCahier.depuis(
            lecture: AsyncData<BrouillonCahier?>(
              _brouillon(<ParticipantBrouillon>[
                _participant(etat, entreLe: _debut),
              ]),
            ),
            mesures: <String, PresenceParticipant>{'e1': ?mesure},
          );

      test('sorti a la fin d un cours normal : rien a regarder', () {
        final VueCahier v = vue(
          _mesure(PresenceTemps.presente),
          EtatPresence.sortie,
        );
        expect(v.exceptions, isEmpty);
        expect(v.toutEstNominal, isTrue);
      });

      test(
        'en retard, en partie, absent : a regarder ; deja corrige ou excuse : '
        'non',
        () {
          for (final (PresenceParticipant m, bool attendu)
              in <(PresenceParticipant, bool)>[
                (_mesure(PresenceTemps.presente, retard: 6), true),
                (_mesure(PresenceTemps.partielle), true),
                (_mesure(PresenceTemps.absente), true),
                (
                  _mesure(PresenceTemps.presente, par: CorrigePar.enseignant),
                  false,
                ),
                (
                  _mesure(PresenceTemps.excusee, par: CorrigePar.direction),
                  false,
                ),
              ]) {
            expect(
              vue(m, EtatPresence.presente).exceptions,
              hasLength(attendu ? 1 : 0),
              reason: '${m.presenceTemps} ${m.retardMinutes} ${m.corrigePar}',
            );
          }
        },
      );

      test('sans mesure : l etat du brouillon, comme avant', () {
        expect(vue(null, EtatPresence.sortie).exceptions, hasLength(1));
        expect(vue(null, EtatPresence.presente).exceptions, isEmpty);
      });

      test('la mesure ne se lit qu apres la fin', () {
        final BrouillonCahier prevue = _brouillon(
          const <ParticipantBrouillon>[],
          statut: StatutSeance.planifiee,
        );
        final BrouillonCahier enCours = _brouillon(
          const <ParticipantBrouillon>[],
          statut: StatutSeance.enCours,
        );
        final DateTime fin = prevue.fin;
        bool finie(BrouillonCahier? b, DateTime m) =>
            VueCahier.seanceFinie(b, m);
        expect(
          finie(prevue, fin.subtract(const Duration(minutes: 1))),
          isFalse,
        );
        expect(finie(prevue, fin), isTrue);
        // Prolongee au-dela de son heure : elle court encore.
        expect(finie(enCours, fin.add(const Duration(minutes: 20))), isFalse);
        expect(finie(null, fin), isFalse);
        // Terminee avant l'heure : elle est finie.
        expect(
          finie(_brouillon(const <ParticipantBrouillon>[]), _debut),
          isTrue,
        );
      });
    },
  );
}

ParticipantBrouillon _participant(EtatPresence etat, {DateTime? entreLe}) =>
    ParticipantBrouillon(
      membre: const MembreSeance(
        studentId: 'e1',
        identifiantImmuable: 'RA-26-0001',
      ),
      presence: etat,
      entreLe: entreLe,
    );

final DateTime _debut = DateTime(2026, 12, 10, 18);

BrouillonCahier _brouillon(
  List<ParticipantBrouillon> participants, {
  StatutSeance statut = StatutSeance.terminee,
}) => BrouillonCahier(
  seanceId: 's1',
  debut: _debut,
  fin: _debut.add(const Duration(hours: 1)),
  statut: statut,
  dureeMinutes: 60,
  minutesInterruption: 0,
  dejaDepose: false,
  participants: participants,
  evenements: const <EvenementSeance>[],
);

PresenceParticipant _mesure(
  PresenceTemps temps, {
  int? retard,
  CorrigePar? par,
}) => PresenceParticipant(
  profilId: 'e1',
  role: 'student',
  prenom: 'Lina',
  identifiantImmuable: 'RA-26-0001',
  etat: EtatPresence.sortie,
  consolide: par != null,
  presenceTemps: temps,
  retardMinutes: retard,
  corrigePar: par,
);
