// S08 (directeur, 10/12/2026) : a fin + delai de fermeture + 1 s, aucun bouton
// d'acces a la classe n'est actif, meme quand le statut serveur dit encore
// « en cours » (une fermeture serveur qui tarde ne garde rien ouvert).

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/cta_seance.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/tc_horloge/fenetre_seance.dart';

void main() {
  final DateTime debut = DateTime.utc(2026, 12, 10, 16);
  final DateTime fin = DateTime.utc(2026, 12, 10, 17);
  const Duration fenetreAcces = Duration(minutes: 20);
  const Duration grace = Duration(minutes: 15);
  final FenetreSeance fenetre = FenetreSeance(
    debutUtc: debut,
    finPrevueUtc: fin,
    fenetreAcces: fenetreAcces,
    graceApresFin: grace,
  );
  final DateTime apres = fin.add(grace).add(const Duration(seconds: 1));
  final DateTime pendant = fin.add(grace).subtract(const Duration(minutes: 1));

  test('la fenetre : terminee apres fin + delai, statut ouvert ou non', () {
    for (final bool? ouverte in <bool?>[true, false, null]) {
      expect(
        fenetre.phaseA(apres, seanceOuverte: ouverte),
        PhaseSeance.terminee,
        reason: 'ouverte=$ouverte',
      );
      expect(fenetre.rejoindreOuvertA(apres, seanceOuverte: ouverte), isFalse);
    }
    // Dans le delai, une seance encore ouverte reste prolongee (regle inchangee).
    expect(fenetre.phaseA(pendant, seanceOuverte: true), PhaseSeance.prolongee);
    expect(fenetre.rejoindreOuvertA(pendant, seanceOuverte: true), isTrue);
  });

  test('le bouton de l\'enseignant (cta) : plus « Rejoindre »', () {
    for (final StatutSeance statut in <StatutSeance>[
      StatutSeance.enCours,
      StatutSeance.planifiee,
    ]) {
      final CtaSeance cta = ctaSeance(
        maintenant: apres,
        debut: debut,
        fin: fin,
        cahierDepose: false,
        fenetreAcces: fenetreAcces,
        graceApresFin: grace,
        statut: statut,
      );
      expect(cta.etat, isNot(EtatCtaSeance.rejoindre), reason: '$statut');
      expect(cta.enDirect, isFalse);
    }
    expect(
      ctaSeance(
        maintenant: pendant,
        debut: debut,
        fin: fin,
        cahierDepose: false,
        fenetreAcces: fenetreAcces,
        graceApresFin: grace,
        statut: StatutSeance.enCours,
      ).etat,
      EtatCtaSeance.rejoindre,
    );
  });

  test('le bouton de la famille : seance terminee', () {
    final SeanceFamille seance = SeanceFamille(
      seanceId: 's1',
      eleveId: 'e1',
      debutUtc: debut,
      finPrevueUtc: fin,
      enseignant: const EnseignantSeance(prenom: 'Amina'),
      statutServeur: StatutSeance.enCours,
      fenetre: fenetre,
    );
    expect(
      etatSeanceFamille(seance, maintenantServeurUtc: apres),
      EtatSeanceFamille.terminee,
    );
    expect(
      etatSeanceFamille(
        seance,
        maintenantServeurUtc: apres,
        seanceOuverteServeur: true,
      ),
      EtatSeanceFamille.terminee,
    );
  });
}
