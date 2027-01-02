import 'package:flutter/foundation.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_observation/guardian_session_visit.dart';

/// Ce qu'un compte peut faire devant la porte d'une seance observee.
///
/// **Fonction pure.** Personne n'y choisit de mode : la direction qui veut etre
/// vue, parler ou remplacer l'enseignant rejoint la salle depuis la carte
/// « Cours en direct » (directeur, 01/01/2027) ; cette porte ne sert qu'a
/// regarder.
@immutable
class OptionsEntreeObservation {
  const OptionsEntreeObservation._({required this.intro, this.role});

  /// Les options offertes a une session, selon ses capacites d'observation.
  ///
  /// Une session sans capacite d'observer n'observe pas : ni l'enseignant, qui
  /// est dans la salle, ni l'eleve, ni la comptabilite. Le repli est le plus
  /// ferme, comme celui de `RoleSalle.depuis`.
  factory OptionsEntreeObservation.depuis(SessionState session) {
    if (session.observeEnFamille) {
      return OptionsEntreeObservation._(
        role: RoleObservateur.tuteur,
        intro: t.tc.observation.entree.tuteurIntro,
      );
    }
    if (session.observeEnDirection) {
      return OptionsEntreeObservation._(
        role: RoleObservateur.adminIncognito,
        intro: t.tc.observation.entree.adminIntro,
      );
    }
    if (session.observeEnControle) {
      return OptionsEntreeObservation._(
        role: RoleObservateur.controleur,
        intro: t.tc.observation.entree.controleurIntro,
      );
    }
    return OptionsEntreeObservation._(
      intro: t.tc.observation.entree.roleSansObservation,
    );
  }

  /// Le role d'observation demande. `null` quand ce compte n'observe
  /// aucune seance.
  final RoleObservateur? role;

  /// Ce que l'ecran explique avant l'entree.
  final String intro;

  /// Vrai quand ce compte peut demander a observer.
  bool get observationPossible => role != null;
}
