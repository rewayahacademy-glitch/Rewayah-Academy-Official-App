import 'package:flutter/foundation.dart';

/// Ce qu'une personne repond au micro-feedback.
///
/// **Trois choix, un tap, termine** (spec section 12.1). Il n'y a pas de
/// quatrieme valeur, pas de note sur cinq, pas d'etoiles : une echelle plus fine
/// inviterait a comparer des enseignants entre eux, ce que la decision `D-17`
/// interdit explicitement.
enum ReponseFeedback {
  /// « Difficile ».
  difficile('difficile'),

  /// « Bien ».
  bien('bien'),

  /// « Tres bien ».
  tresBien('tres_bien');

  const ReponseFeedback(this.valeurSql);

  /// La valeur telle qu'elle est attendue en base.
  final String valeurSql;

  /// Lit une reponse depuis sa valeur SQL.
  ///
  /// Rend `null` sur valeur inconnue : **jamais de repli silencieux** sur
  /// « Bien », qui gonflerait une tendance avec des reponses illisibles.
  static ReponseFeedback? depuisSql(String? valeur) {
    for (final ReponseFeedback reponse in ReponseFeedback.values) {
      if (reponse.valeurSql == valeur) {
        return reponse;
      }
    }
    return null;
  }
}

/// La tendance agregee d'un groupe, telle que l'enseignant peut la lire.
///
/// **La seule lecture ouverte a l'enseignant.** Il n'existe volontairement
/// aucune methode qui rende la liste des feedbacks : la protection ne tient pas
/// par un ecran qui s'abstiendrait d'afficher, elle tient parce que la surface
/// n'expose rien d'autre que cet agregat.
///
/// Sous le seuil, [repartition] vaut `null` et **rien n'est montre**. Un
/// pourcentage calcule sur deux reponses n'est pas une tendance, c'est une
/// anecdote a laquelle une carriere ne doit pas se suspendre.
@immutable
class TendanceFeedback {
  /// Cree une tendance.
  const TendanceFeedback({
    required this.groupeId,
    required this.nombreEchantillons,
    required this.seuilMinimum,
    required this.visibleParEnseignant,
    this.repartition,
  }) : assert(
         visibleParEnseignant || repartition == null,
         'sous le seuil, aucune repartition ne sort',
       );

  /// Calcule la tendance d'un groupe a partir des reponses collectees.
  ///
  /// Fonction pure : aucun reseau, aucune horloge. Elle se teste sans base, et
  /// c'est ce qui permet de prouver que le seuil tient.
  factory TendanceFeedback.depuis({
    required String groupeId,
    required List<ReponseFeedback> reponses,
    required int seuilMinimum,
  }) {
    final int total = reponses.length;
    final bool visible = total >= seuilMinimum && total > 0;
    if (!visible) {
      return TendanceFeedback(
        groupeId: groupeId,
        nombreEchantillons: total,
        seuilMinimum: seuilMinimum,
        visibleParEnseignant: false,
      );
    }

    final Map<ReponseFeedback, int> comptes = <ReponseFeedback, int>{
      for (final ReponseFeedback valeur in ReponseFeedback.values) valeur: 0,
    };
    for (final ReponseFeedback reponse in reponses) {
      comptes[reponse] = comptes[reponse]! + 1;
    }

    return TendanceFeedback(
      groupeId: groupeId,
      nombreEchantillons: total,
      seuilMinimum: seuilMinimum,
      visibleParEnseignant: true,
      repartition: <ReponseFeedback, double>{
        for (final MapEntry<ReponseFeedback, int> ligne in comptes.entries)
          ligne.key: ligne.value / total,
      },
    );
  }

  /// Le groupe concerne.
  final String groupeId;

  /// Le nombre de reponses collectees.
  final int nombreEchantillons;

  /// En dessous, rien n'est montre a l'enseignant.
  final int seuilMinimum;

  /// Vrai quand le seuil est atteint.
  final bool visibleParEnseignant;

  /// La repartition, en parts de 1. `null` tant que le seuil n'est pas atteint.
  final Map<ReponseFeedback, double>? repartition;
}
