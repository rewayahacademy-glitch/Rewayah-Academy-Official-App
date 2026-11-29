// V1-E-ELEVES-FAMILLES-B : les mots du dossier de l'eleve (`ge.eleves.*`).
// Un code que l'application ne connait pas se lit « Autre critere » ou
// « Autre geste » : jamais le code brut, jamais une phrase inventee.
library;

import '../../../core/gestion_eleves/modeles_personnes.dart';
import '../../../core/gestion_eleves/reponse_geste.dart' show phraseDeCle;
import '../../../core/i18n/strings.g.dart';

/// `HORAIRE_IDENTIQUE` ou `meme_langue` vers `horaireIdentique`, `memeLangue`.
String cleCamel(String code) {
  final List<String> mots = code
      .toLowerCase()
      .split('_')
      .where((String m) => m.isNotEmpty)
      .toList();
  if (mots.isEmpty) return '';
  return mots.first +
      mots
          .skip(1)
          .map((String m) => m[0].toUpperCase() + m.substring(1))
          .join();
}

/// Le nom d'une phase.
String libellePhase(PhaseEleve p) {
  final k = t.ge.eleves.phases;
  return switch (p) {
    PhaseEleve.accepteSansClasse => k.accepteSansClasse,
    PhaseEleve.enClasse => k.enClasse,
    PhaseEleve.enPause => k.enPause,
    PhaseEleve.suspendu => k.suspendu,
    PhaseEleve.parti => k.parti,
    PhaseEleve.inconnue => k.accepteSansClasse,
  };
}

/// Le nom d'un signal ; `null` pour un signal reserve a la vague 2 (jamais
/// rendu par le serveur en vague 1) : on n'affiche pas ce qu'on ne sait pas
/// dire.
String? libelleSignal(SignalEleve s) {
  final k = t.ge.eleves.signaux;
  return switch (s) {
    SignalEleve.paiementRetard => k.paiementRetard,
    SignalEleve.photoManquante => k.photoManquante,
    SignalEleve.dossierIncomplet => k.dossierIncomplet,
    SignalEleve.signalementOuvert => k.signalementOuvert,
    SignalEleve.demandeFamille => k.demandeFamille,
    SignalEleve.departPrevu => k.departPrevu,
    SignalEleve.inconnu => k.inconnu,
    _ => null,
  };
}

/// La phrase d'une raison de conseil.
String libelleRaison(String code) =>
    phraseDeCle(
      t,
      'ge.eleves.dossier.raisons.${cleCamel(code)}',
      const <String, Object?>{},
    ) ??
    t.ge.eleves.dossier.raisons.autre;

/// Le nom d'un geste du journal.
String libelleGeste(String geste) =>
    phraseDeCle(
      t,
      'ge.eleves.dossier.journal.gestes.${cleCamel(geste)}',
      const <String, Object?>{},
    ) ??
    t.ge.eleves.dossier.journal.gestes.autre;
