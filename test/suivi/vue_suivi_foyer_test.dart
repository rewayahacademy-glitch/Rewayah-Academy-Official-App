import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/features/suivi_foyer/vue_suivi_foyer.dart';

/// Le 13 septembre 2026 a 10h30, fige.
final DateTime _maintenant = DateTime(2026, 9, 13, 10, 30);

/// Un cours commence il y a une heure et demie.
Seance _seance({StatutSeance? statut = StatutSeance.terminee}) {
  final DateTime debut = _maintenant.subtract(const Duration(minutes: 90));
  return Seance(
    id: 'a',
    debut: debut,
    fin: debut.add(const Duration(minutes: 60)),
    statut: statut,
    eleveId: 'enf-1',
    elevePrenom: 'Sofia',
    eleveIdentifiant: 'STUD-000001',
    enseignantId: 'ens-1',
    enseignantPrenom: 'Rachid',
    enseignantIdentifiant: 'TEACH-000001',
  );
}

const PresenceParticipant _absente = PresenceParticipant(
  seanceId: 'a',
  profilId: 'enf-1',
  role: 'student',
  prenom: 'Sofia',
  identifiantImmuable: 'STUD-000001',
  etat: EtatPresence.absente,
  consolide: false,
);

void main() {
  group('TUT-06 : le sort du cours prime sur l\'etat de l\'enfant', () {
    test('un cours annule ne dit rien de l\'enfant, meme note absent', () {
      final LigneSuivi ligne = LigneSuivi.depuis(
        CoursFini(
          seance: _seance(statut: StatutSeance.annulee),
          // La base dit « absente », et elle a raison : aucun evenement de
          // salle n'a eu lieu. La phrase, elle, serait fausse.
          presence: _absente,
        ),
        maintenant: _maintenant,
      );

      expect(ligne.sort, SortDuCours.annule);
      expect(ligne.montrePresence, isFalse);
      // L'etat reste porte par la ligne : la vue ne decide pas de l'affichage.
      expect(ligne.presence.etat, EtatPresence.absente);
    });

    test('chaque statut dit le sort du cours', () {
      SortDuCours sort(StatutSeance? s) =>
          LigneSuivi.sortDe(_seance(statut: s));
      // Annulee tardivement compte comme annulee.
      expect(sort(StatutSeance.annuleeTard), SortDuCours.annule);
      // Enseignant absent et panne : des cours non tenus.
      expect(sort(StatutSeance.enseignantAbsent), SortDuCours.nonTenu);
      expect(sort(StatutSeance.incidentTechnique), SortDuCours.nonTenu);
      // Un eleve absent reste un cours tenu : c'est SA presence.
      expect(sort(StatutSeance.eleveAbsent), SortDuCours.tenu);
      // `depuisSql` rend `null` quand la base emet une valeur que cette version
      // ne connait pas : en deduire un incident inventerait un fait.
      expect(sort(null), SortDuCours.tenu);
    });
  });

  test('TUT-06 : invariant J3, un cours sans presence lue dit inconnu, jamais '
      'absence', () {
    for (final bool lue in <bool>[true, false]) {
      final LigneSuivi ligne = LigneSuivi.depuis(
        CoursFini(seance: _seance(), presenceLue: lue),
        maintenant: _maintenant,
      );
      expect(ligne.presence.etat, EtatPresence.inconnu);
      expect(ligne.montrePresence, isTrue);
    }
  });
}
