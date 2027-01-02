// Le service qui signe un papier : un seul endroit, l'enum et ses libelles
// (modele final choisi par le directeur, 02/01/2027).
library;

import '../i18n/strings.g.dart';

/// Les services de l'academie qui delivrent des papiers.
enum ServicePapier {
  /// Fiches d'eleve, emplois du temps d'eleve, listes d'appel, evaluations,
  /// fiche de l'affectation.
  planification,

  /// Fiches, emplois du temps et attestations d'enseignant.
  enseignants,

  /// Bienvenue, fiche de famille, carte, certificat d'inscription.
  admissions,

  /// Recus, factures, releves.
  finance,

  /// Contrats, lettres, equipe.
  direction;

  /// Le nom du service dans la langue de [t].
  String nom(Traductions t) {
    final s = t.papiers.service;
    return switch (this) {
      ServicePapier.planification => s.planification,
      ServicePapier.enseignants => s.enseignants,
      ServicePapier.admissions => s.admissions,
      ServicePapier.finance => s.finance,
      ServicePapier.direction => s.direction,
    };
  }
}
