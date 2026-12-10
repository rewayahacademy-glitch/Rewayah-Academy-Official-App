// S09 : la coupure de la salle est connue meme quand le serveur n'a pas servi
// `coupure_a` (depassement regle par la direction, lu) ; sans lui, rien n'est
// suppose.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/presence/etat_eleve_en_salle.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart'
    show BornesChrono;
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';

void main() {
  test('S09 : coupure = fin + depassement lu quand le serveur n\'en sert pas', () {
    final DateTime fin = DateTime.utc(2026, 12, 10, 17);
    // finDeSalle lit la fin des bornes du chrono quand l'acces n'en porte pas.
    final BornesChrono bornes = BornesChrono(
      debutUtc: fin.subtract(const Duration(hours: 1)),
      finPrevueUtc: fin,
      depassementMax: const Duration(minutes: 15),
    );
    expect(
      finDeSalle(
        bornes: bornes,
        depassementLu: const Duration(minutes: 15),
      )?.coupureUtc,
      fin.add(const Duration(minutes: 15)),
    );
    expect(finDeSalle(bornes: bornes)?.coupureUtc, isNull);
    final FinDeSalle avec = FinDeSalle(
      finPrevueUtc: fin,
      coupureUtc: fin.add(const Duration(minutes: 15)),
    );
    expect(
      phaseFinSalle(avec, fin.add(const Duration(minutes: 15, seconds: 1))),
      PhaseFinSalle.coupure,
    );
    // Sans coupure connue, jamais de coupure : c'est le defaut corrige.
    expect(
      phaseFinSalle(
        FinDeSalle(finPrevueUtc: fin),
        fin.add(const Duration(minutes: 15, seconds: 1)),
      ),
      PhaseFinSalle.finie,
    );
  });

  test('S04 : apres la seance, une entree enregistree n\'est plus « pas encore la »', () {
    final DateTime entre = DateTime.utc(2026, 12, 10, 16);
    for (final EtatPresence etat in <EtatPresence>[
      EtatPresence.planifiee,
      EtatPresence.enAttente,
      EtatPresence.enConnexion,
    ]) {
      expect(
        etatPresenceApresSeance(etat, entreLe: entre),
        EtatPresence.presente,
        reason: '$etat',
      );
      expect(etatPresenceApresSeance(etat), etat);
    }
    expect(
      etatPresenceApresSeance(EtatPresence.absente, entreLe: entre),
      EtatPresence.absente,
    );
    // Invariant J3 : ne pas savoir n'est ni une presence ni une absence.
    expect(
      etatPresenceApresSeance(EtatPresence.inconnu, entreLe: entre),
      EtatPresence.inconnu,
    );
  });
}
