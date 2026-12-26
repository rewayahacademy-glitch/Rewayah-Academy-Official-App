import 'package:flutter/foundation.dart';

import 'library_resource.dart';

/// La sorte d'un document, telle qu'on la reconnait : elle choisit la couleur,
/// le cadre et le signe de sa couverture (pilote, 24/12/2026 : « une couleur par
/// type de document plutôt qu'au hasard »).
enum SorteDocument {
  /// Un texte, un PDF, une lecon.
  document,

  /// Une image.
  image,

  /// Un enregistrement.
  audio,

  /// Une video.
  video,

  /// Un lien vers un autre site.
  lien;

  /// La sorte d'une ressource de type [type]. Le Coran a sa propre couverture :
  /// il ne passe pas ici.
  static SorteDocument de(TypeRessource type) => switch (type) {
    TypeRessource.quran ||
    TypeRessource.texteStructure ||
    TypeRessource.pdf ||
    TypeRessource.lecon => document,
    TypeRessource.image => image,
    TypeRessource.audio => audio,
    TypeRessource.video => video,
    TypeRessource.lienExterne => lien,
  };
}

/// Ce qui choisit la couverture d'une ressource : son type. Le Coran et les cinq
/// livres de l'academie ont la leur (`CouvertureLivre`), un document depose avec
/// une image a la sienne ; tout autre document porte le cadre de sa
/// [SorteDocument], avec son titre ecrit dedans. La meme ressource a toujours
/// la meme couverture, sur tous les appareils.
@immutable
class CouvertureRessource {
  /// Cree une couverture.
  const CouvertureRessource({required this.type});

  /// La couverture de [ressource].
  factory CouvertureRessource.pour(LibraryResource ressource) =>
      CouvertureRessource(type: ressource.resourceType);

  /// La couverture du Coran, sans ressource de catalogue (la salle).
  const CouvertureRessource.coran() : type = TypeRessource.quran;

  /// Le type de la ressource.
  final TypeRessource type;
}
