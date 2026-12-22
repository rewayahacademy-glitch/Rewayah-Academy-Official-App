// La demande de presentation standard d'un eleve mineur a son tuteur.
//
// Aucun serveur ici : la demonstration (`features/demo/doubles_demo.dart`) et
// les tests posent un port neutre simule. Un echec ne dit jamais que la demande
// « n'a pas ete envoyee » : il dit seulement que l'envoi n'a pas ete confirme
// (D5).

/// Le port de la demande de presentation standard.
abstract interface class PortDemandePresentation {
  /// Envoie la demande au tuteur. Une erreur signifie « envoi non confirme ».
  Future<void> demanderPresentationStandard();
}
