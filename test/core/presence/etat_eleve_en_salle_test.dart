// S04 : une seule reponse a « ou en est cet eleve dans la salle ? ».

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/presence/etat_eleve_en_salle.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';

PresenceParticipant _ligne(EtatPresence etat, {DateTime? entreLe}) =>
    PresenceParticipant(
      profilId: 'p1',
      role: 'student',
      prenom: 'Eleve',
      identifiantImmuable: 'RA-26-0001',
      etat: etat,
      consolide: false,
      entreLe: entreLe,
    );

void main() {
  final DateTime entre = DateTime.utc(2026, 12, 10, 9);

  test('dans LiveKit : en ligne, quoi que dise la vue serveur', () {
    for (final EtatPresence etat in EtatPresence.values) {
      expect(etatEleveEnSalle(_ligne(etat), true), EtatEleveEnSalle.enLigne);
    }
    expect(etatEleveEnSalle(null, true), EtatEleveEnSalle.enLigne);
  });

  test('jamais entre et absent du direct : pas encore arrive', () {
    expect(etatEleveEnSalle(null, false), EtatEleveEnSalle.pasEncoreArrive);
    for (final EtatPresence etat in <EtatPresence>[
      EtatPresence.planifiee,
      EtatPresence.enAttente,
      EtatPresence.enConnexion,
      EtatPresence.inconnu,
    ]) {
      expect(
        etatEleveEnSalle(_ligne(etat), false),
        EtatEleveEnSalle.pasEncoreArrive,
        reason: '$etat',
      );
    }
  });

  test('entre puis absent du direct : connexion interrompue', () {
    for (final EtatPresence etat in <EtatPresence>[
      EtatPresence.presente,
      EtatPresence.enRetard,
      EtatPresence.reconnectee,
      EtatPresence.deconnectee,
      EtatPresence.enReconnexion,
      EtatPresence.sortie,
    ]) {
      expect(
        etatEleveEnSalle(_ligne(etat), false),
        EtatEleveEnSalle.connexionInterrompue,
        reason: '$etat',
      );
    }
    // Un etat inconnu avec une entree passee reste une connexion perdue.
    expect(
      etatEleveEnSalle(_ligne(EtatPresence.inconnu, entreLe: entre), false),
      EtatEleveEnSalle.connexionInterrompue,
    );
  });
}
