// Images et coeurs de la messagerie (lot IMAGES-MESSAGERIE, plan du directeur
// du 16/11/2026) : les modeles du client, d'apres le contrat serveur
// `docs/current/IMAGES-MESSAGERIE.md`.
//
// Le client ne voit jamais une cle R2 : il recoit des adresses signees,
// demandees UNE fois par fil ouvert (miniatures) et une fois par image ouverte
// en grand (image complete).

import 'dart:async' show TimeoutException;

import 'package:flutter/foundation.dart';

/// L'etat d'une image de message rendu par le serveur (§4.1).
enum EtatImageMessage {
  /// Depot demande, pas encore confirme (visible de son auteur seulement).
  enAttente,

  /// Confirmee : on la voit.
  confirmee,

  /// Retiree (90 jours passes) ou abandonnee : plus aucune adresse.
  supprimee;

  /// Lit l'etat du serveur ; inconnu : retiree (jamais un cadre vide).
  static EtatImageMessage depuis(Object? valeur) => switch (valeur) {
    'en_attente' => EtatImageMessage.enAttente,
    'confirmee' => EtatImageMessage.confirmee,
    _ => EtatImageMessage.supprimee,
  };
}

/// L'image d'un message : de quoi reserver sa place avant son chargement.
@immutable
class ImageMessage {
  /// Cree l'image.
  const ImageMessage({
    required this.id,
    required this.largeur,
    required this.hauteur,
    this.couleurMoyenne,
    this.etat = EtatImageMessage.confirmee,
  });

  /// Lit l'objet `image` du fil (§4.1) ; `null` si absent ou illisible.
  static ImageMessage? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    final Object? l = json['largeur'];
    final Object? h = json['hauteur'];
    if (id is! String || l is! int || h is! int || l < 1 || h < 1) return null;
    final Object? couleur = json['couleur_moyenne'];
    return ImageMessage(
      id: id,
      largeur: l,
      hauteur: h,
      couleurMoyenne: couleur is String ? couleur : null,
      etat: EtatImageMessage.depuis(json['etat']),
    );
  }

  /// Identifiant de l'image.
  final String id;

  /// Largeur en pixels, apres compression.
  final int largeur;

  /// Hauteur en pixels, apres compression.
  final int hauteur;

  /// `#rrggbb` : le fond peint pendant le chargement ; `null` : aucun.
  final String? couleurMoyenne;

  /// L'etat de l'image.
  final EtatImageMessage etat;

  /// Largeur / hauteur, connu d'avance : la place est reservee.
  double get rapport => largeur / hauteur;
}

/// Une adresse signee d'une image (miniature ou image complete).
@immutable
class AdresseImage {
  /// Cree l'adresse.
  const AdresseImage({required this.url, required this.expireLe, this.octets});

  /// L'adresse `GET` signee.
  final String url;

  /// Les octets deja en memoire (image que l'on vient d'envoyer, demonstration,
  /// tests) : quand ils sont donnes, rien n'est telecharge.
  final Uint8List? octets;

  /// L'instant d'expiration (de la lecture, plus la duree annoncee).
  final DateTime expireLe;
}

/// Les codes de refus d'un depot d'image (§3.4) : le client se regle sur eux,
/// jamais sur la phrase du serveur.
enum RefusImage {
  /// Corps, taille, dimension ou couleur hors bornes.
  demandeInvalide,

  /// Autre chose que JPEG, PNG, WebP.
  typeRefuse,

  /// Image au-dela de 2 Mo.
  imageTropLourde,

  /// Miniature au-dela de 100 Ko.
  miniatureTropLourde,

  /// Pas partie du fil, lecture seule, ou message d'un autre.
  nonAutorise,

  /// Compte eleve de moins de 18 ans.
  mineurRefuse,

  /// 20 images demandees dans l'heure.
  limiteHoraire,

  /// Ce message a deja son image.
  dejaUneImage,

  /// Depot inconnu, confirme, annule ou trop vieux.
  depotIndisponible,

  /// C3 (verification du 04/12, point 2) : abandon refuse, le depot a moins
  /// de 10 minutes a l'horloge de la base (`depot_en_cours`, 409).
  depotEnCours,

  /// Les premiers octets ne sont pas ceux du type annonce.
  contenuDifferent,

  /// Confirmation avant l'arrivee des deux fichiers.
  objetIntrouvable,

  /// R2 ou ses secrets indisponibles.
  stockageIndisponible,

  /// Secret de confirmation absent ou different.
  confirmationIndisponible,

  /// Panne de la base.
  depotImpossible,

  /// Le stockage a refuse le `PUT` (adresse expiree, signature).
  envoiStockage,

  /// Aucune reponse : la seule cause qui soit la connexion.
  reseau,

  /// Source de plus de 15 Mo, ou image impossible a ramener sous les limites.
  imageTropGrosse,

  /// Fichier illisible comme image.
  imageIllisible,

  /// C3 PHOTOS DU CHAT : trop d'images lues par le serveur en secours dans
  /// l'heure pour ce compte (`limite_lecture`, 429).
  limiteLecture;

  /// Le refus que dit le serveur par [code] ; inconnu : [depotImpossible]
  /// (jamais « connexion » pour un refus du serveur).
  static RefusImage depuisCode(Object? code) => switch (code) {
    'demande_invalide' => RefusImage.demandeInvalide,
    'type_refuse' => RefusImage.typeRefuse,
    'image_trop_lourde' => RefusImage.imageTropLourde,
    'miniature_trop_lourde' => RefusImage.miniatureTropLourde,
    'non_autorise' => RefusImage.nonAutorise,
    'mineur_refuse' => RefusImage.mineurRefuse,
    'limite_horaire' => RefusImage.limiteHoraire,
    'deja_une_image' => RefusImage.dejaUneImage,
    'depot_indisponible' => RefusImage.depotIndisponible,
    'depot_en_cours' => RefusImage.depotEnCours,
    'contenu_different' => RefusImage.contenuDifferent,
    'objet_introuvable' => RefusImage.objetIntrouvable,
    'stockage_indisponible' => RefusImage.stockageIndisponible,
    'limite_lecture' => RefusImage.limiteLecture,
    'confirmation_indisponible' ||
    'confirmation_mal_reglee' => RefusImage.confirmationIndisponible,
    _ => RefusImage.depotImpossible,
  };

  /// Vrai quand « Reessayer » peut changer l'issue (panne passagere).
  bool get reessayable => switch (this) {
    reseau ||
    envoiStockage ||
    stockageIndisponible ||
    depotImpossible ||
    objetIntrouvable => true,
    _ => false,
  };
}

/// C3 PHOTOS DU CHAT (revue du 04/12) : vrai pour une panne passagere (reseau,
/// delai depasse, serveur un instant indisponible) : une nouvelle tentative
/// peut changer l'issue, et elle n'est jamais retenue comme un « vide ».
bool erreurPassagereImage(Object erreur) => switch (erreur) {
  TimeoutException() => true,
  EchecImage(:final RefusImage refus) => refus.reessayable,
  _ => false,
};

/// Un depot d'image qui a echoue : [refus] dit pourquoi.
class EchecImage implements Exception {
  /// Cree l'echec.
  const EchecImage(this.refus);

  /// La cause.
  final RefusImage refus;

  @override
  String toString() => 'EchecImage($refus)';
}

/// Une image prete a partir : deja reduite, sans metadonnees, avec sa
/// miniature (voir `compression_image.dart`).
@immutable
class ImagePrete {
  /// Cree l'image prete.
  const ImagePrete({
    required this.octets,
    required this.mime,
    required this.largeur,
    required this.hauteur,
    required this.miniature,
    required this.mimeMiniature,
    this.couleurMoyenne,
  });

  /// L'image compressee.
  final Uint8List octets;

  /// `image/jpeg` ou `image/png`.
  final String mime;

  /// Largeur apres compression.
  final int largeur;

  /// Hauteur apres compression.
  final int hauteur;

  /// La miniature de 320 de cote.
  final Uint8List miniature;

  /// Le type de la miniature.
  final String mimeMiniature;

  /// `#rrggbb`, lue sur la miniature.
  final String? couleurMoyenne;
}

/// Ce qu'un envoi d'image rapporte en route : sa progression (de 0 a 1,
/// appelable comme une fonction), l'identifiant du message des qu'il est cree
/// et celui du depot des qu'il est demande (IMAGES-CORRECTIF : la bulle locale
/// garde l'identifiant du message serveur, et « Supprimer » annule le depot).
class ProgressionImage {
  /// Cree le suivi.
  const ProgressionImage(this._fraction, {this.surMessage, this.surDepot});

  final void Function(double fraction) _fraction;

  /// Appele avec l'identifiant du message serveur, des qu'il existe.
  final void Function(String messageId)? surMessage;

  /// Appele avec l'identifiant du depot, des qu'il est demande.
  final void Function(String imageId)? surDepot;

  /// La fraction envoyee, de 0 a 1.
  void call(double fraction) => _fraction(fraction);

  /// Le message serveur est cree.
  void messageCree(String messageId) => surMessage?.call(messageId);

  /// Le depot de l'image est demande.
  void depotCree(String imageId) => surDepot?.call(imageId);
}

/// L'envoi d'un message avec son image : texte, cle d'idempotence, image prete,
/// progression. Echoue par [EchecImage].
typedef EnvoiImageFil = Future<void> Function(
  String texte,
  String cle,
  ImagePrete image,
  ProgressionImage progression,
);

/// La source des adresses d'images d'un fil, donnee a `FilDiscussion` : les
/// miniatures en UNE demande par fil, l'image complete a l'ouverture seulement.
abstract interface class SourceImagesFil {
  /// Les adresses des miniatures du fil, par identifiant d'image : une seule
  /// demande, gardee jusqu'a l'expiration (1 h). Une image retiree n'a pas
  /// d'entree.
  ///
  /// [frais] : ignore ce qui a ete garde et relit le serveur (IMAGES-CORRECTIF :
  /// une image arrivee depuis la derniere lecture n'est pas dans la liste
  /// gardee).
  Future<Map<String, AdresseImage>> miniatures({bool frais = false});

  /// L'adresse de l'image complete [imageId] ; `null` si elle est retiree.
  Future<AdresseImage?> image(String imageId);
}

/// C3 PHOTOS DU CHAT (03/12/2026) : une source qui sait AUSSI rendre les
/// octets d'une image, lus par le serveur, quand le navigateur ne lit pas
/// l'adresse signee (constat du directeur : plus aucune photo ne se peignait).
/// Facultatif, on le teste par `is` : les sources qui ne l'ont pas gardent le
/// comportement d'avant. L'[AdresseImage] rendue porte ses `octets`.
abstract interface class SecoursImagesFil {
  /// Les octets de la miniature [imageId] (regroupes avec ceux des autres
  /// bulles en echec du meme fil) ; `null` si le serveur ne les a pas.
  Future<AdresseImage?> octetsMiniature(String imageId);

  /// Les octets de l'image complete [imageId] ; `null` s'il ne les a pas.
  Future<AdresseImage?> octetsImage(String imageId);

  /// Les octets de la miniature [imageId] deja lus, sans attendre ; `null`
  /// sinon.
  AdresseImage? miniatureGardee(String imageId);
}

/// C3 PHOTOS DU CHAT (revue du 04/12, point 2) : une source qui fait savoir
/// quand de nouveaux octets d'images sont gardes. Une bulle en echec les
/// reprend d'elle-meme (une lecture du serveur reussie apres son echec, ou
/// faite pour une autre bulle). Facultatif, on le teste par `is`.
abstract interface class EcouteImagesFil {
  /// Notifie a chaque image gardee.
  Listenable get octetsArrives;

  /// Les octets gardes de [imageId] : la miniature, sinon l'image complete ;
  /// `null` si rien n'est garde.
  AdresseImage? octetsGardes(String imageId);
}

/// C3 PHOTOS DU CHAT (relecture adverse du 04/12, points 1 et 2) : une
/// source qui sait dater le depot d'une image restee « en attente » et
/// l'abandonner. Facultatif, on le teste par `is`.
abstract interface class DepotsEnAttenteFil {
  /// La date de creation de l'image [imageId] cote serveur (`cree_le`), ou
  /// `null` si elle ne se lit pas.
  Future<DateTime?> creeLe(String imageId);

  /// Verification du 04/12, point 2 : l'instant du SERVEUR (l'ancre lue une
  /// fois, avancee du temps ecoule sur l'appareil), ou `null` sans ancre :
  /// l'abandon n'est alors jamais declare. Jamais l'horloge de l'appareil.
  DateTime? maintenantServeur();

  /// Abandonne le depot de [imageId] et dit ce qu'il est devenu
  /// ([IssueAbandon]). Echoue par [EchecImage] ou un delai depasse.
  Future<IssueAbandon> abandonnerDepot(String imageId);
}

/// C3 (verification du 04/12, point 1) : ce qu'est devenu un depot apres
/// « Supprimer ».
enum IssueAbandon {
  /// Abandonne : le message n'est plus rendu.
  abandonne,

  /// L'image a ete confirmee entre-temps : elle s'affiche.
  confirmee,

  /// L'image est deja retiree, ou son depot a plus d'un jour (la purge de
  /// nuit le retirera) : le message n'est plus montre.
  retiree,
}

/// C3 PHOTOS DU CHAT (revue finale du 04/12, point 4) : une source qui sait
/// abandonner la lecture d'une image complete encore en file d'attente quand
/// la bulle qui l'attendait disparait. Facultatif, on le teste par `is`.
abstract interface class AbandonImagesFil {
  /// La bulle de [imageId] n'attend plus son image complete : si sa lecture
  /// n'est pas encore partie et que personne d'autre ne l'attend, elle est
  /// abandonnee.
  void abandonnerImage(String imageId);
}

/// Le coeur d'un message apres un geste : son compte et si j'ai le mien.
@immutable
class EtatCoeur {
  /// Cree l'etat.
  const EtatCoeur({required this.coeurs, required this.aimeParMoi});

  /// Le nombre de coeurs donnes.
  final int coeurs;

  /// J'ai donne le mien.
  final bool aimeParMoi;
}
