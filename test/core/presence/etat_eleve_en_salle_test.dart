// Une seule reponse a « ou en est cet eleve dans la salle ? ».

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

  test('sorti de lui-meme : il a quitte, sa connexion n\'est pas perdue', () {
    expect(
      etatEleveEnSalle(_ligne(EtatPresence.sortie), false),
      EtatEleveEnSalle.aQuitte,
    );
  });

  // La pastille disait « Parti » deux secondes pendant une simple coupure, le
  // temps de relire le serveur : un depart ne se dit que quand il le dit.
  test('vu dans cette salle, la vue serveur en retard : ni « pas encore '
      'arrive », ni parti', () {
    for (final PresenceParticipant? p in <PresenceParticipant?>[
      null,
      _ligne(EtatPresence.planifiee),
      _ligne(EtatPresence.enConnexion),
    ]) {
      expect(
        etatEleveEnSalle(p, false, dejaVu: true),
        EtatEleveEnSalle.connexionInterrompue,
      );
    }
    expect(
      etatEleveEnSalle(_ligne(EtatPresence.sortie), false, dejaVu: true),
      EtatEleveEnSalle.aQuitte,
    );
    expect(
      etatEleveEnSalle(_ligne(EtatPresence.deconnectee), false, dejaVu: true),
      EtatEleveEnSalle.connexionInterrompue,
    );
  });

  test('entre puis absent du direct : connexion interrompue', () {
    for (final EtatPresence etat in <EtatPresence>[
      EtatPresence.presente,
      EtatPresence.enRetard,
      EtatPresence.reconnectee,
      EtatPresence.deconnectee,
      EtatPresence.enReconnexion,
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
