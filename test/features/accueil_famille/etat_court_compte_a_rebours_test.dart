// Le libelle court du selecteur du tuteur dit les jours au-dela du jour, jamais
// « 116 h ».

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';

import '../../fixtures/tuteur/faux_seances_famille.dart';

void main() {
  String etatCourt(Duration avant) => AffichageSeance.depuis(
    seanceFictive(debutUtc: instantServeurFige.add(avant)),
    maintenantServeurUtc: instantServeurFige,
  ).etatCourt;

  // Du 21 septembre au 26 : cinq jours au calendrier.
  test('a plus de 48 h : en jours', () {
    expect(
      etatCourt(const Duration(hours: 116, minutes: 52)),
      LibellesGroupe.insecable(t.tuteur.accueil.etatCourt.dansJours(jours: 5)),
    );
  });

  // 26/12/2026 : « Dans 2 j » sous le prenom, « dans 3 jours » sur la carte.
  test('un seul compte : les jours du calendrier, a l heure affichee, sous le '
      'prenom comme sur la carte', () {
    for (final int heures in <int>[30, 44, 52, 68, 76, 116]) {
      final DateTime debut = instantServeurFige.add(Duration(hours: heures));
      final AffichageSeance a = AffichageSeance.depuis(
        seanceFictive(debutUtc: debut),
        maintenantServeurUtc: instantServeurFige,
      );
      final int jours = LibellesGroupe.joursCivils(
        chezMoi(instantServeurFige),
        chezMoi(debut),
      );
      expect(
        a.etatCourt,
        LibellesGroupe.insecable(
          jours == 1
              ? t.tc.groupe.temps.demainA(heure: a.heure)
              : t.tuteur.accueil.etatCourt.dansJours(jours: jours),
        ),
        reason: '$heures h',
      );
      expect(
        a.ligneEtat,
        LibellesGroupe.insecable(
          jours == 1
              ? t.tc.groupe.temps.demainA(heure: a.heure)
              : t.tc.groupe.temps.dansJours(jours: jours),
        ),
        reason: '$heures h',
      );
    }
  });

  test('dans l heure et dans la journee : inchange', () {
    expect(
      etatCourt(const Duration(hours: 3, minutes: 5)),
      LibellesGroupe.insecable(
        t.tuteur.accueil.etatCourt.dansHeures(heures: 3, minutes: '05'),
      ),
    );
    expect(
      etatCourt(const Duration(minutes: 25)),
      LibellesGroupe.insecable(
        t.tuteur.accueil.etatCourt.dansMinutes(minutes: 25),
      ),
    );
  });
}
