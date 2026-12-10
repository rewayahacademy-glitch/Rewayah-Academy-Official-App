// S05 : les compteurs du cahier comptent tout le monde.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/features/cahier/vue_cahier.dart';

void main() {
  test('la somme des compteurs egale le nombre d\'eleves, pour chaque etat', () {
    for (final EtatPresence etat in EtatPresence.values) {
      final StatutsCahier s = StatutsCahier.depuis(
        <ParticipantBrouillon>[_participant(etat)],
      );
      expect(s.total, 1, reason: '$etat');
    }
  });

  test('en attente : « A confirmer 1 », jamais 0/0/0', () {
    final StatutsCahier s = StatutsCahier.depuis(
      <ParticipantBrouillon>[_participant(EtatPresence.enAttente)],
    );
    expect((s.presents, s.absents, s.enRetard, s.aConfirmer), (0, 0, 0, 1));
  });
}

ParticipantBrouillon _participant(EtatPresence etat) => ParticipantBrouillon(
  membre: const MembreSeance(
    studentId: 'e1',
    identifiantImmuable: 'RA-26-0001',
  ),
  presence: etat,
);
