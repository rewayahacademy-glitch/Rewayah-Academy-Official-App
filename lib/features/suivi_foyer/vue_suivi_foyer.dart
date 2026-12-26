import 'package:flutter/foundation.dart';

import '../../core/domain/enums.dart';
import '../../core/planning/service_planning.dart';
import '../../core/presence/service_presence.dart';
import '../../core/presence/vue_presence.dart';
import '../../core/suivi/service_suivi.dart';

/// Ce qu'une ligne de suivi raconte du cours, **avant** de raconter quoi que ce
/// soit de l'enfant.
///
/// **Le sort du cours prime sur l'etat de la personne, et c'est la decision de
/// ce lot.** `etat_presence()` ne lit que les evenements de salle : un cours
/// annule, un cours ou l'enseignant ne s'est pas presente, un cours interrompu
/// par une panne n'ont produit aucun evenement, et la fonction en deduit donc
/// ce qu'elle doit en deduire -- « absente ». Affiche tel quel au tuteur, cela
/// dirait « votre enfant etait absent » d'un cours que l'academie n'a pas
/// donne. La donnee n'est pas fausse ; la phrase, elle, le serait.
enum SortDuCours {
  /// Le cours n'aura pas lieu, ou n'a pas eu lieu : annule, tot ou tard.
  annule,

  /// Le cours etait prevu et n'a pas ete donne : enseignant absent, ou panne.
  /// **Ce n'est pas le fait de l'enfant**, et sa presence ne se lit donc pas.
  nonTenu,

  /// Le cours a suivi son cours. C'est ici, et seulement ici, que l'etat de
  /// presence de l'enfant s'affiche.
  tenu,
}

/// Un cours dans l'historique du foyer.
@immutable
class LigneSuivi {
  /// Cree une ligne.
  const LigneSuivi({
    required this.seance,
    required this.sort,
    required this.presence,
    this.mesure,
    this.premieresHeures = false,
  });

  /// La ligne d'un cours fini, a l'instant [maintenant].
  ///
  /// **Fonction pure**, comme `VuePresence.depuis` : le sort du cours et le
  /// rapprochement de sa presence se verifient sans ecran, sans reseau et sans
  /// base. Sans presence lue, la ligne porte l'inconnu, **jamais l'absence**
  /// (invariant J3).
  factory LigneSuivi.depuis(CoursFini cours, {required DateTime maintenant}) =>
      LigneSuivi(
        seance: cours.seance,
        sort: sortDe(cours.seance),
        presence: VuePresence.depuis(
          ligne: cours.presence,
          maintenant: maintenant,
        ),
        mesure: cours.presence,
        premieresHeures: maintenant.isBefore(
          cours.seance.fin.add(delaiVerificationPresence),
        ),
      );

  /// Le cours, tel que `mes_seances_v` l'expose.
  final Seance seance;

  /// Ce que la ligne dit du cours lui-meme.
  final SortDuCours sort;

  /// L'etat de l'enfant sur ce cours.
  ///
  /// Toujours calcule, meme quand [sort] n'est pas [SortDuCours.tenu] : la vue
  /// ne decide pas de l'affichage, elle porte les deux faits et laisse l'ecran
  /// choisir celui qu'il montre. C'est ce qui permet de tester la regle sans
  /// monter d'ecran.
  final VuePresence presence;

  /// La ligne serveur de l'enfant (`presence_seance_v`) : la presence
  /// MESUREE (`presence_temps`, `minutes_connectees`), nulle quand la lecture
  /// a echoue ou que l'enfant n'a pas de ligne.
  final PresenceParticipant? mesure;

  /// Vrai pendant les [delaiVerificationPresence] qui suivent la fin prevue :
  /// le seul moment ou « En cours de verification » a un sens.
  final bool premieresHeures;

  /// Vrai quand l'etat de l'enfant a sa place sur cette ligne.
  bool get montrePresence => sort == SortDuCours.tenu;

  /// Ce que le statut d'une seance dit de son sort.
  ///
  /// **Un statut illisible vaut `tenu`**, et non « non tenu » : `depuisSql`
  /// rend `null` quand la base emet une valeur que cette version ne connait
  /// pas, et se replier sur « le cours n'a pas eu lieu » inventerait un
  /// incident a partir d'une simple ignorance. L'etat de presence, lui, sait
  /// deja dire qu'il ne sait pas.
  @visibleForTesting
  static SortDuCours sortDe(Seance seance) {
    final StatutSeance? statut = seance.statut;
    if (statut?.estAnnulee ?? false) {
      return SortDuCours.annule;
    }
    if (statut == StatutSeance.enseignantAbsent ||
        statut == StatutSeance.incidentTechnique) {
      return SortDuCours.nonTenu;
    }
    return SortDuCours.tenu;
  }
}

/// Combien de temps apres la fin prevue une seance SANS MESURE se dit encore «
/// En cours de verification ».
///
/// La presence est automatique : des que le serveur rend la mesure,
/// l'Historique l'affiche. Sans mesure, la verification ne dure que ces
/// premieres heures ; ensuite, « Presence pas encore connue ». Avant ce lot, la
/// ligne restait en verification pour toujours.
const Duration delaiVerificationPresence = Duration(minutes: 180);
