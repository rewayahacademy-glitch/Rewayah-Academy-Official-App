// L'Historique du controleur en demonstration : les trois rapports de
// `DonneesControleurDemo.rapports`, completes de leurs faits, observation et
// complements, en memoire. L'ajout d'un complement reste en memoire : rien ne
// part (K-28).

import 'package:rewayah_academy/core/mouvement/mouvement.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart'
    show TitreEnseignant;
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/features/controleur/compte_rendu_controle.dart';
import 'package:rewayah_academy/features/controleur/historique_controleur.dart';
import 'package:rewayah_academy/features/controleur/observation_controle.dart';

import 'classe_demo.dart';
import 'controleur_demo.dart';

/// Le port de demonstration : la lecture repond apres un court delai.
class HistoriqueDemo implements PortHistorique {
  /// Cree le port.
  HistoriqueDemo();

  final Map<String, List<ComplementRapport>> _ajoutes =
      <String, List<ComplementRapport>>{};

  @override
  Future<PageRapports> rapports(
    FiltreRapports filtre, {
    String? curseur,
  }) async {
    await Future<void>.delayed(Mouvement.maximum);
    return PageRapports.enMemoire(
      <RapportControle>[
        for (final RapportControleurDemo r in DonneesControleurDemo.rapports)
          (_ajoutes[r.id] ?? const <ComplementRapport>[]).fold(
            _rapport(r),
            (RapportControle v, ComplementRapport c) => v.avecComplement(c),
          ),
      ],
      filtre,
      curseur: curseur,
    );
  }

  /// Le complement de demonstration : date de l'instant, rien ne part.
  @override
  Future<ComplementRapport> ajouterComplement(
    String rapportId, {
    required String texte,
    String? motif,
  }) async {
    await Future<void>.delayed(Mouvement.maximum);
    final ComplementRapport ajoute = ComplementRapport(
      date: DateTime.now(),
      texte: texte,
      motif: motif,
    );
    (_ajoutes[rapportId] ??= <ComplementRapport>[]).add(ajoute);
    return ajoute;
  }

  static RapportControle _rapport(RapportControleurDemo r) {
    final String titre = switch (r.titreEnseignant) {
      TitreEnseignant.sayyid => LibellesGroupe.sayyid,
      TitreEnseignant.sayyida => LibellesGroupe.sayyida,
      TitreEnseignant.direction => '',
    };
    final StatutRapport statut = switch (r.statut) {
      StatutRapportDemo.envoye => StatutRapport.envoye,
      StatutRapportDemo.complementAjoute => StatutRapport.complementAjoute,
      StatutRapportDemo.aTerminer => StatutRapport.aTerminer,
    };
    final String enseignant = '$titre ${r.enseignant}';
    return switch (r.id) {
      // Al-Badr, 24/09 : une observation « A suivre », puis un complement.
      'demo-rapport-0924' => RapportControle(
        id: r.id,
        missionId: r.missionId,
        classe: r.classe,
        enseignant: enseignant,
        paysEnseignant: DonneesClasseDemo.enseignant.pays,
        debut: r.date,
        dureeObservee: r.dureeObservee,
        statut: statut,
        faits: _faits(DonneesControleurDemo.faitsSeanceFinie),
        choix: ChoixCompteRendu.ajouterObservation,
        observation: const ObservationControle(
          important: false,
          nature: NatureObservation.aSuivre,
          domaine: DomaineObservation.respectCadre,
          personne: PersonneConcernee.enseignant,
          texte: 'La séance a commencé avec huit minutes de retard.',
        ),
        presents: <String>[
          prenomEtInitiale('Bilal', 'K'),
          prenomEtInitiale('Hafsa', 'D'),
          prenomEtInitiale('Ilyas', 'M'),
          prenomEtInitiale('Sara', 'T'),
        ],
        complements: <ComplementRapport>[
          ComplementRapport(
            date: DateTime(2026, 9, 24, 17, 55),
            texte:
                "Le retard venait d'une coupure de connexion de "
                "l'enseignant, rétablie à 17 h 08.",
          ),
        ],
      ),
      // An-Nour, 21/09 : rien a signaler.
      'demo-rapport-0921' => RapportControle(
        id: r.id,
        missionId: r.missionId,
        classe: r.classe,
        enseignant: enseignant,
        paysEnseignant: DonneesClasseDemo.enseignant.pays,
        debut: r.date,
        dureeObservee: r.dureeObservee,
        statut: statut,
        faits: FaitsVisite(
          debutPrevu: DateTime(2026, 9, 21, 18),
          finPrevue: DateTime(2026, 9, 21, 18, 45),
          debutReel: DateTime(2026, 9, 21, 18),
          finReelle: DateTime(2026, 9, 21, 18, 44),
          participantsAttendus: 3,
          participantsPresents: 3,
          reconnexions: 0,
        ),
        choix: ChoixCompteRendu.rienASignaler,
        // Le roster d'An-Nour, au meme format que la liste de l'observation.
        presents: <String>[
          for (final String p in DonneesControleurDemo.roster)
            prenomEtInitiale(p, DonneesControleurDemo.initialesNom[p]),
        ]..sort(),
      ),
      // A terminer : pas de detail, la ligne reprend le compte rendu.
      _ => RapportControle(
        id: r.id,
        missionId: r.missionId,
        seanceId: 'demo-seance-${r.id}',
        classe: r.classe,
        enseignant: enseignant,
        paysEnseignant: DonneesClasseDemo.enseignant.pays,
        debut: r.date,
        dureeObservee: r.dureeObservee,
        statut: statut,
      ),
    };
  }

  static FaitsVisite _faits(FaitsAutomatiquesDemo f) => FaitsVisite(
    debutPrevu: f.debutPrevu,
    finPrevue: f.debutPrevu.add(f.dureePrevue),
    debutReel: f.debutReel,
    finReelle: f.finReelle,
    participantsAttendus: f.participantsAttendus,
    participantsPresents: f.participantsPresents,
    reconnexions: f.reconnexions,
  );
}
