/// Une seance annulee dit pourquoi, partout.
///
/// Le motif est ecrit sur la seance par le serveur
/// (`sessions.motif_annulation`) et lu par les vues de l'enseignant et de la
/// famille (`mes_seances_enseignant_v`, `mes_seances_v`, colonnes
/// `motif_annulation` et `motif_annulation_code`, migration `20261220400000`)
/// et par la salle (`salle_etat_attente`). Deux formes, la meme regle partout :
///
/// - un **code**, quand l'application a annule elle-meme ou que la classe a ete
/// fermee : l'ecran le dit dans la langue de la personne, et a sa mesure
/// (l'enseignant, la famille, l'enfant de l'Interface guidee, qu'on tutoie et a
/// qui on ne parle jamais d'argent) ;
/// - un **texte libre**, ecrit par la direction (changement d'horaire, ce
/// qu'elle a ajoute a la fermeture d'une classe) : il se lit tel quel, dans sa
/// langue d'origine.
///
/// Sans l'un ni l'autre, l'ecran garde sa phrase « Motif non communiqué ». Rien
/// n'est calcule ici : l'ecran ne fait que choisir la phrase.
library;

import 'package:flutter/foundation.dart';

import '../i18n/isolat_bidi.dart';
import '../i18n/strings.g.dart';

/// Le motif connu d'une annulation, tel que le serveur le nomme.
enum CodeMotifAnnulation {
  /// Aucun eleve de la classe ne pouvait entrer (acces suspendu, H18-BIS).
  accesSuspendu,

  /// La classe n'avait aucun eleve (H18-BIS).
  aucunEleve,

  /// Tous les eleves avaient prevenu de leur absence (01/01/2027).
  absenceAnnoncee,

  /// La classe a ete fermee (fusionnee, scindee, fin...).
  classeFermee,

  /// Le cours individuel est arrete : le meme fait, sans dire « classe ».
  coursArrete;

  /// Le code ecrit par le serveur ; `null` pour une valeur inconnue (un
  /// serveur plus recent) : l'ecran lit alors le texte, s'il y en a un.
  static CodeMotifAnnulation? depuisSql(Object? valeur) => switch (valeur) {
    'acces_suspendu' => CodeMotifAnnulation.accesSuspendu,
    'aucun_eleve' => CodeMotifAnnulation.aucunEleve,
    'absence_annoncee' => CodeMotifAnnulation.absenceAnnoncee,
    'classe_fermee' => CodeMotifAnnulation.classeFermee,
    'cours_arrete' => CodeMotifAnnulation.coursArrete,
    _ => null,
  };
}

/// Qui lit le motif : la phrase change avec la personne, jamais le fait.
enum LecteurMotif {
  /// L'enseignant (titulaire ou remplacant).
  enseignant,

  /// Le tuteur, l'eleve adulte.
  famille,

  /// L'enfant de l'Interface guidee : tutoye, jamais un mot d'argent.
  enfant,
}

/// Le motif d'une seance annulee.
@immutable
class MotifAnnulation {
  /// Cree le motif.
  const MotifAnnulation({this.code, this.texte});

  /// Lit les deux colonnes des vues (ou les deux champs de la salle) ; `null`
  /// quand le serveur ne dit rien.
  static MotifAnnulation? depuis({Object? texte, Object? code}) {
    final CodeMotifAnnulation? c = CodeMotifAnnulation.depuisSql(code);
    final String? brut = texte is String ? texte.trim() : null;
    final String? libre = brut == null || brut.isEmpty ? null : brut;
    if (c == null && libre == null) return null;
    return MotifAnnulation(code: c, texte: libre);
  }

  /// Le code, quand l'application ou la fermeture de la classe a annule.
  final CodeMotifAnnulation? code;

  /// Le texte de la direction, tel qu'elle l'a ecrit.
  final String? texte;

  /// La phrase pour [pour], dans la langue de l'ecran (le texte libre reste
  /// dans sa langue, isole pour ne pas casser une ligne de droite a gauche).
  String phrase({required LecteurMotif pour}) {
    final m = t.etat.motifs;
    final String? libre = texte == null ? null : isolerSens(texte!);
    return switch (code) {
      CodeMotifAnnulation.accesSuspendu => switch (pour) {
        LecteurMotif.enseignant => m.accesSuspenduEnseignant,
        LecteurMotif.famille => m.accesSuspenduFamille,
        LecteurMotif.enfant => m.accesSuspenduEnfant,
      },
      CodeMotifAnnulation.aucunEleve => m.aucunEleve,
      CodeMotifAnnulation.absenceAnnoncee => switch (pour) {
        LecteurMotif.enfant => t.absenceEleve.enfantNeutre,
        _ => t.absenceEleve.pasDeCours,
      },
      CodeMotifAnnulation.classeFermee =>
        libre == null ? m.classeFermee : m.classeFermeeAvec(motif: libre),
      CodeMotifAnnulation.coursArrete =>
        libre == null ? m.coursArrete : m.coursArreteAvec(motif: libre),
      null => libre ?? t.etat.motifNonCommunique,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is MotifAnnulation && other.code == code && other.texte == texte;

  @override
  int get hashCode => Object.hash(code, texte);
}

/// La phrase du motif de [motif] pour [pour], ou « Motif non communiqué ».
String phraseMotifAnnulation(
  MotifAnnulation? motif, {
  required LecteurMotif pour,
}) => motif?.phrase(pour: pour) ?? t.etat.motifNonCommunique;

/// Pourquoi une seance annulee, dit a l'enseignant, la meme regle que la carte
/// d'Aujourd'hui : le motif ecrit sur la seance d'abord ; sans lui, apres son
/// absence sans remplacant ([apresAbsenceSansRemplacant]), « Aucun remplaçant
/// trouvé » suivi de « Séance non facturée » ; sinon « Motif non communiqué ».
/// La page Classe et la salle de l'enseignant la lisent ici, jamais une copie.
({String raison, String? suite}) raisonAnnulationEnseignant(
  MotifAnnulation? motif, {
  required bool apresAbsenceSansRemplacant,
}) {
  if (motif != null) {
    return (raison: motif.phrase(pour: LecteurMotif.enseignant), suite: null);
  }
  if (apresAbsenceSansRemplacant) {
    return (
      raison: t.etat.aucunRemplacantTrouve,
      suite: t.etat.seanceNonFacturee,
    );
  }
  return (raison: t.etat.motifNonCommunique, suite: null);
}

/// La raison et sa suite en une phrase (« … · … »), la forme de
/// `LigneRaisonSeance`, pour un endroit qui n'a qu'une ligne de texte (la salle
/// qui refuse l'entree).
String phraseRaisonEtSuite(({String raison, String? suite}) pourquoi) {
  final String? suite = pourquoi.suite;
  return suite == null || suite.isEmpty
      ? pourquoi.raison
      : t.etat.raisonEtSuite(raison: pourquoi.raison, suite: suite);
}
