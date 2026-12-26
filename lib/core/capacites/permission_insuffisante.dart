// Une source qui refuse la lecture ou l'action a la personne connectee. Le
// serveur decide ; l'ecran le dit en mots, sans « Reessayer » : recommencer ne
// change rien.

/// Un refus du serveur, traduit pour l'ecran. Le nom compte : la regle commune
/// des relectures (`refusSansRelance`) ne reconnait un refus traduit qu'a lui ;
/// sinon elle le prend pour une panne, et une page deja lue garde ses anciennes
/// lignes apres le retrait du droit. Toute exception qu'une LECTURE leve a la
/// place d'un refus le porte ; un echec du reseau, jamais.
abstract interface class RefusDuServeur implements Exception {}

/// La personne connectee n'a pas la permission de lire ou d'agir.
class PermissionInsuffisante implements RefusDuServeur {
  /// Cree l'exception. [action] est la capacite refusee (trace et tests,
  /// jamais affichee).
  const PermissionInsuffisante(this.action);

  /// La capacite refusee.
  final String action;

  @override
  String toString() => 'PermissionInsuffisante($action)';
}
