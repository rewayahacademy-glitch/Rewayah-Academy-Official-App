// S04 (reprise du 10/12/2026, SOURCES-DE-VERITE §3) : UNE seule reponse a
// « ou en est cet eleve dans la salle ? », lue par la scene, le panneau des
// eleves et l'apres-seance. Les ecrans ne la recalculent jamais.
//
// Pendant la seance, la presence LiveKit prime (elle est immediate) ; la vue
// `presence_seance_v`, relue toutes les 20 s, ne dit que si la personne est
// deja entree un jour.

import 'service_presence.dart';

/// Ou en est un eleve dans la salle.
enum EtatEleveEnSalle {
  /// Dans la salle, maintenant.
  enLigne,

  /// Jamais entre : pas encore arrive.
  pasEncoreArrive,

  /// Entre, puis sorti du direct : sa connexion est perdue.
  connexionInterrompue,
}

/// L'etat d'un eleve : [presence] (la vue serveur, ou `null` si elle ne le
/// connait pas) et [estDansLiveKit] (il est dans la salle en direct).
/// Pure, pour les tests.
EtatEleveEnSalle etatEleveEnSalle(
  PresenceParticipant? presence,
  bool estDansLiveKit,
) {
  if (estDansLiveKit) return EtatEleveEnSalle.enLigne;
  if (presence == null) return EtatEleveEnSalle.pasEncoreArrive;
  return switch (presence.etat) {
    EtatPresence.presente ||
    EtatPresence.enRetard ||
    EtatPresence.reconnectee ||
    EtatPresence.deconnectee ||
    EtatPresence.enReconnexion ||
    EtatPresence.sortie => EtatEleveEnSalle.connexionInterrompue,
    _ =>
      presence.entreLe == null
          ? EtatEleveEnSalle.pasEncoreArrive
          : EtatEleveEnSalle.connexionInterrompue,
  };
}

/// S04 : l'etat d'une presence APRES la seance (cahier, apres-seance). Il n'y
/// a plus de direct a consulter : qui est entre au moins une fois n'est plus
/// « pas encore la » (`planifiee`, `enAttente`, `enConnexion` avec une entree
/// enregistree valent `presente`) ; qui n'est jamais entre garde son etat.
/// `inconnu` reste `inconnu` (invariant J3 : ne pas savoir n'est ni une
/// presence ni une absence, et la paie en depend). Tout autre etat est inchange. Meme regle que [etatEleveEnSalle] :
/// une entree enregistree dit que la personne est venue.
EtatPresence etatPresenceApresSeance(EtatPresence etat, {DateTime? entreLe}) {
  if (entreLe == null) return etat;
  return switch (etat) {
    EtatPresence.planifiee ||
    EtatPresence.enAttente ||
    EtatPresence.enConnexion => EtatPresence.presente,
    _ => etat,
  };
}
