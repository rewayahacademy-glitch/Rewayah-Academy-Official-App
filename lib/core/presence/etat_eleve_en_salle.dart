// UNE seule reponse a « ou en est cet eleve dans la salle ? », lue par la
// scene, le panneau des eleves et l'apres-seance. Les ecrans ne la recalculent
// jamais.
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

  /// Parti de lui-meme (« Quitter »), ou par le parent qui a ouvert la salle
  /// pour lui : ce n'est pas une coupure.
  aQuitte,
}

/// L'etat d'un eleve : [presence] (la vue serveur, ou `null` si elle ne le
/// connait pas) et [estDansLiveKit] (il est dans la salle en direct).
/// [dejaVu] : cette salle l'a vu en direct. La vue serveur, relue toutes les
/// 20 s, peut encore l'attendre : il n'est plus « pas encore arrive ». Un depart
/// ne se dit que du serveur ([EtatPresence.sortie]) : d'ici la, sa connexion est
/// perdue, et c'est tout ce qu'on sait. Pure, pour les tests.
EtatEleveEnSalle etatEleveEnSalle(
  PresenceParticipant? presence,
  bool estDansLiveKit, {
  bool dejaVu = false,
}) {
  if (estDansLiveKit) return EtatEleveEnSalle.enLigne;
  final EtatEleveEnSalle jamaisEntre = dejaVu
      ? EtatEleveEnSalle.connexionInterrompue
      : EtatEleveEnSalle.pasEncoreArrive;
  if (presence == null) return jamaisEntre;
  return switch (presence.etat) {
    EtatPresence.presente ||
    EtatPresence.enRetard ||
    EtatPresence.reconnectee ||
    EtatPresence.deconnectee ||
    EtatPresence.enReconnexion => EtatEleveEnSalle.connexionInterrompue,
    EtatPresence.sortie => EtatEleveEnSalle.aQuitte,
    _ =>
      presence.entreLe == null
          ? jamaisEntre
          : EtatEleveEnSalle.connexionInterrompue,
  };
}

/// L'etat d'une presence APRES la seance (cahier, apres-seance). Il n'y a plus
/// de direct a consulter : qui est entre au moins une fois n'est plus « pas
/// encore la » (`planifiee`, `enAttente`, `enConnexion` avec une entree
/// enregistree valent `presente`) ; qui n'est jamais entre garde son etat.
/// `inconnu` reste `inconnu` (invariant J3 : ne pas savoir n'est ni une
/// presence ni une absence, et la paie en depend). Tout autre etat est
/// inchange. Meme regle que [etatEleveEnSalle] : une entree enregistree dit que
/// la personne est venue.
EtatPresence etatPresenceApresSeance(EtatPresence etat, {DateTime? entreLe}) {
  if (entreLe == null) return etat;
  return switch (etat) {
    EtatPresence.planifiee ||
    EtatPresence.enAttente ||
    EtatPresence.enConnexion => EtatPresence.presente,
    _ => etat,
  };
}
