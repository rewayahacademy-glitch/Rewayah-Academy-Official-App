// LE catalogue des papiers (EXPORTABLES-2027-01-02, « un seul corps ») : par
// sujet, les papiers que la feuille « Exporter » sait faire et ceux qui ne sont
// pas encore faits. Aucun ecran ne dresse sa propre liste.
library;

import '../../core/documents/service_papier.dart';
import '../../core/i18n/strings.g.dart';

/// De qui ou de quoi l'on exporte.
enum SujetExport {
  /// Des eleves (identifiants de profil).
  eleve,

  /// Des enseignants (identifiants de candidature).
  enseignant,

  /// Des candidats (identifiants de candidature).
  candidat,

  /// Des familles (identifiants de foyer).
  famille,

  /// Des classes (identifiants de groupe).
  classe,

  /// Des membres de l'equipe (identifiants de profil).
  equipe,

  /// Des lignes de paiement.
  paiement,
}

/// Les papiers que la feuille sait faire.
enum PapierExport {
  /// La fiche complete d'un eleve.
  ficheEleve(SujetExport.eleve, ServicePapier.planification),

  /// L'emploi du temps d'un eleve.
  emploiEleve(SujetExport.eleve, ServicePapier.planification),

  /// « Votre enseignant », pour la famille.
  votreEnseignant(SujetExport.eleve, ServicePapier.planification),

  /// « Votre nouvel eleve », pour l'enseignant.
  nouvelEleve(SujetExport.eleve, ServicePapier.planification),

  /// La fiche complete d'un enseignant.
  ficheEnseignant(SujetExport.enseignant, ServicePapier.enseignants),

  /// L'emploi du temps d'un enseignant.
  emploiEnseignant(SujetExport.enseignant, ServicePapier.enseignants);

  const PapierExport(this.sujet, this.service);

  /// Son sujet.
  final SujetExport sujet;

  /// Le service qui le signe.
  final ServicePapier service;

  /// Les papiers faits pour [s], dans l'ordre du catalogue.
  static List<PapierExport> pour(SujetExport s) => <PapierExport>[
    for (final PapierExport p in values)
      if (p.sujet == s) p,
  ];

  /// Son nom dans la langue de [t].
  String nom(Traductions t) {
    final n = t.exporter.papier;
    return switch (this) {
      PapierExport.ficheEleve => n.ficheComplete,
      PapierExport.emploiEleve => n.emploi,
      PapierExport.votreEnseignant => n.votreEnseignant,
      PapierExport.nouvelEleve => n.nouvelEleve,
      PapierExport.ficheEnseignant => n.ficheComplete,
      PapierExport.emploiEnseignant => n.emploi,
    };
  }
}

/// Les papiers du catalogue qui ne sont pas encore faits, pour [s] : la
/// feuille le dit au lieu de les taire.
List<String> papiersAVenir(Traductions t, SujetExport s) {
  final n = t.exporter.aVenir;
  return switch (s) {
    SujetExport.eleve => <String>[n.suivi],
    SujetExport.enseignant => <String>[n.documentsEnseignant],
    SujetExport.candidat => <String>[n.dossierCandidature],
    SujetExport.famille => <String>[n.famille],
    SujetExport.classe => <String>[n.classe],
    SujetExport.equipe => <String>[n.membre],
    SujetExport.paiement => <String>[n.paiements],
  };
}
