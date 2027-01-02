/// Le modele d'affichage de la planche de documents, a part du catalogue.
///
/// La planche s'ecrit contre ce petit modele, a part du catalogue, que remplit
/// un adaptateur ([documentsApprendreProvider]). **Un champ absent reste
/// absent** : pas de description inventee, pas de vignette inventee (la
/// couverture par defaut vient du type), pas de prix (aucun mot d'argent dans
/// ce modele).
library;

import 'package:flutter/widgets.dart';

import '../tc_bibliotheque/couverture_ressource.dart';
import '../tc_bibliotheque/couvertures_livres.dart' show MotsDocument;
import '../widgets/status_pill.dart' show TonEtat;

/// Les types que l'eleve peut filtrer (charte, partie 11 : document, audio,
/// video, lien externe). Le Coran, une image, une lecon sont des documents.
enum TypeDocumentPlanche {
  /// Un document : le Coran, un livre, une page, une lecon, une image.
  document,

  /// Un enregistrement audio.
  audio,

  /// Une video.
  video,

  /// Un lien externe : une petite carte avec sa description.
  lienExterne,

  /// Un jeu de l'application, tire d'un livre de l'academie.
  jeu,
}

/// Les rayons de la Bibliotheque (charte, partie 11).
enum RayonPlanche {
  /// Tout en haut, seulement quand l'eleve vient de sa classe (`?groupe=`) :
  /// « Pour cette classe », les documents epingles ou assignes a cette classe.
  /// Disparait quand elle n'en a aucun.
  pourCetteClasse,

  /// En haut : « Documents des cours », fournis par l'academie, sans limite
  /// de nombre. Le Coran en est un.
  documentsDesCours,

  /// « Jeux » : chacun a sa carte, a part du livre dont il vient (directeur,
  /// 02/01/2027). Disparait quand la personne n'en a aucun.
  jeux,

  /// En bas : « Pour aller plus loin ». Rien n'y est vendu : apres ses
  /// documents, les emplacements des livres a venir, sans prix ni date.
  pourAllerPlusLoin,
}

/// Ce qui se passe quand on ouvre un document.
@immutable
sealed class OuvertureDocument {
  const OuvertureDocument();
}

/// S'ouvre dans l'application, par une adresse du routeur (la fiche d'un
/// document, le lecteur du Coran).
@immutable
class OuvrirDansLApplication extends OuvertureDocument {
  /// Cree l'ouverture.
  const OuvrirDansLApplication(
    this.chemin, {
    this.version,
    this.pardessus = false,
  });

  /// Vrai pour un jeu : il se pose par-dessus l'ecran ouvert, et son retour y
  /// ramene, a la meme place.
  final bool pardessus;

  /// La version lue d'un seul toucher ; `null` quand le document s'ouvre par
  /// [chemin] (le Coran, une image, un lien qui quitte l'application).
  final String? version;

  /// L'adresse du routeur.
  final String chemin;
}

/// Un livre a venir : rien ne s'ouvre, un appui dit « Bientôt ».
@immutable
class Bientot extends OuvertureDocument {
  /// Cree l'ouverture.
  const Bientot();
}

/// L'etat hors ligne d'un document, tel que le dit la Bibliotheque une : un
/// mot ([libelle]) et un ton, jamais une couleur seule.
@immutable
class HorsLigneDocument {
  /// Cree l'etat.
  const HorsLigneDocument({required this.libelle, required this.ton});

  /// Le mot (« Téléchargé »).
  final String libelle;

  /// Son ton.
  final TonEtat ton;
}

/// Un document de la planche.
@immutable
class DocumentPlanche {
  /// Cree un document.
  const DocumentPlanche({
    required this.id,
    required this.titre,
    required this.type,
    required this.rayon,
    required this.ouverture,
    this.description,
    this.vignette,
    this.couverture,
    this.aVignetteDeposee = false,
    this.horsLigne,
    this.raisonIndisponible,
    this.motsDeLApplication = false,
    this.lecture,
  });

  /// Son identifiant, stable (cle des widgets et des tests).
  final String id;

  /// Son titre.
  final String titre;

  /// Sa description, ou `null` : jamais inventee.
  final String? description;

  /// Vrai quand le titre et la description sont ecrits par l'application, dans
  /// la langue de la personne : ils gardent la police et le sens de
  /// l'interface. Faux : c'est le contenu du document.
  final bool motsDeLApplication;

  /// Son type.
  final TypeDocumentPlanche type;

  /// Son rayon.
  final RayonPlanche rayon;

  /// Ce qui se passe quand on l'ouvre.
  final OuvertureDocument ouverture;

  /// La vignette COMPLETE, posee par l'appelant : couverture par defaut et
  /// image deposee par-dessus. `null` : la vignette par defaut du type.
  final Widget? vignette;

  /// Vrai quand la direction a depose une vignette pour ce document (le
  /// manifeste le dit ; l'image se demande au serveur, par l'appelant).
  final bool aVignetteDeposee;

  /// L'etat hors ligne d'un document que la personne a gardé sur l'appareil
  /// (telecharge, en cours, en cache), ou `null` : rien a dire.
  final HorsLigneDocument? horsLigne;

  /// Ou l'on en est dans ce document (« Page 12 sur 139 »), ou `null` : il n'est
  /// pas commence, ou l'on ne sait pas le dire.
  final String? lecture;

  /// Pourquoi le document ne s'ouvre pas maintenant, en une phrase ; `null` :
  /// il s'ouvre.
  final String? raisonIndisponible;

  /// Ce document avec ses mots dans la langue de la personne, sa vignette
  /// complete, son etat hors ligne, ou l'on en est, et ce qui l'empeche de
  /// s'ouvrir.
  DocumentPlanche avec({
    MotsDocument? mots,
    Widget? vignette,
    HorsLigneDocument? horsLigne,
    String? raisonIndisponible,
    String? lecture,
  }) => DocumentPlanche(
    id: id,
    titre: mots?.titre ?? titre,
    type: type,
    rayon: rayon,
    ouverture: ouverture,
    description: mots == null ? description : mots.description,
    motsDeLApplication: mots?.deLApplication ?? motsDeLApplication,
    vignette: vignette ?? this.vignette,
    couverture: couverture,
    aVignetteDeposee: aVignetteDeposee,
    horsLigne: horsLigne ?? this.horsLigne,
    raisonIndisponible: raisonIndisponible ?? this.raisonIndisponible,
    lecture: lecture ?? this.lecture,
  );

  /// La couverture calculee d'un document, pour la vignette par defaut d'un
  /// livre (le Coran garde la sienne). `null` : la vignette par defaut du type
  /// sans couverture de livre.
  final CouvertureRessource? couverture;
}
