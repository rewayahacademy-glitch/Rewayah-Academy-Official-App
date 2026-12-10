// S04 : dans la salle, « Pas encore la » ne se dit plus de la personne qui y
// est (ni point, ni mot pour le lecteur d'ecran).

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/presence/vue_presence.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/marque_chrono.dart';

VuePresence _vue(EtatPresence etat) => VuePresence.depuis(
  ligne: PresenceParticipant(
    seanceId: 's',
    profilId: 'e1',
    role: 'student',
    prenom: 'Adulte',
    identifiantImmuable: 'RA-26-0001',
    etat: etat,
    consolide: false,
    entreLe: null,
    derniereTraceLe: null,
    debutSeance: DateTime(2026, 12, 10, 18),
  ),
  maintenant: DateTime(2026, 12, 10, 18, 5),
);

void main() {
  test('avant l entree : aucune marque de presence', () {
    for (final EtatPresence e in <EtatPresence>[
      EtatPresence.planifiee,
      EtatPresence.enAttente,
      EtatPresence.enConnexion,
    ]) {
      final List<MarqueChrono> marques = marquesPresence(mienne: _vue(e));
      expect(marques, isEmpty, reason: '$e');
    }
  });

  test('un retard reste dit', () {
    expect(marquesPresence(mienne: _vue(EtatPresence.enRetard)), hasLength(1));
  });
}
