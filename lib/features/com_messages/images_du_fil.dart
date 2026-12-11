// IMAGES-MESSAGERIE : ce qu'un fil recoit pour les images et les coeurs, tire
// du port des Messages metier. Un seul assemblage, pour tous les ecrans qui
// posent un `FilContextuel`.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/age_eleve.dart';
import 'port_messages_metier.dart';

/// Les adresses d'images d'un fil, lues par le port : les miniatures en UNE
/// demande par fil, l'image complete a l'ouverture.
///
/// C3 PHOTOS DU CHAT (03/12/2026) : elle rend aussi les octets par le serveur
/// quand le port le sait ([OctetsImagesMessages]) ; sinon `null`.
class SourceImagesPort
    implements
        SourceImagesFil,
        SecoursImagesFil,
        EcouteImagesFil,
        AbandonImagesFil,
        DepotsEnAttenteFil {
  /// Cree la source du fil [filId].
  const SourceImagesPort(this._port, this.filId);

  final PortMessagesMetier _port;

  /// Le fil.
  final String filId;

  @override
  Future<Map<String, AdresseImage>> miniatures({bool frais = false}) =>
      _port.urlsMiniatures(filId, frais: frais);

  @override
  Future<AdresseImage?> image(String imageId) => _port.urlImage(filId, imageId);

  @override
  Future<AdresseImage?> octetsMiniature(String imageId) {
    final PortMessagesMetier port = _port;
    return port is OctetsImagesMessages
        ? (port as OctetsImagesMessages).octetsMiniature(filId, imageId)
        : Future<AdresseImage?>.value();
  }

  @override
  AdresseImage? miniatureGardee(String imageId) {
    final PortMessagesMetier port = _port;
    return port is OctetsImagesMessages
        ? (port as OctetsImagesMessages).octetsMiniatureGardes(filId, imageId)
        : null;
  }

  @override
  Listenable get octetsArrives {
    final PortMessagesMetier port = _port;
    return port is OctetsImagesMessages
        ? (port as OctetsImagesMessages).octetsArrives
        : const _Silence();
  }

  @override
  AdresseImage? octetsGardes(String imageId) {
    final PortMessagesMetier port = _port;
    if (port is! OctetsImagesMessages) return null;
    final OctetsImagesMessages o = port as OctetsImagesMessages;
    return o.octetsMiniatureGardes(filId, imageId) ??
        o.octetsImageGardes(filId, imageId);
  }

  @override
  Future<Duration?> ageDepot(String imageId) {
    final PortMessagesMetier port = _port;
    return port is OctetsImagesMessages
        ? (port as OctetsImagesMessages).ageDepotImage(imageId)
        : Future<Duration?>.value();
  }

  @override
  Future<IssueAbandon> abandonnerDepot(String imageId) {
    final PortMessagesMetier port = _port;
    return port is OctetsImagesMessages
        ? (port as OctetsImagesMessages).abandonnerDepotImage(imageId)
        : Future<IssueAbandon>.error(
            const EchecImage(RefusImage.demandeInvalide),
          );
  }

  @override
  void abandonnerImage(String imageId) {
    final PortMessagesMetier port = _port;
    if (port is OctetsImagesMessages) {
      (port as OctetsImagesMessages).abandonnerOctetsImage(filId, imageId);
    }
  }

  @override
  Future<AdresseImage?> octetsImage(String imageId) {
    final PortMessagesMetier port = _port;
    return port is OctetsImagesMessages
        ? (port as OctetsImagesMessages).octetsImage(filId, imageId)
        : Future<AdresseImage?>.value();
  }
}

/// Rien n'arrive jamais (un port sans secours).
class _Silence implements Listenable {
  const _Silence();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

/// Les trois branchements d'un fil : adresses, coeurs, envoi d'une image.
class ImagesDuFil {
  /// Assemble les branchements du fil [filId].
  ImagesDuFil(
    PortMessagesMetier port,
    this.filId, {
    required this.peutJoindre,
  }) : _port = port,
       source = SourceImagesPort(port, filId);

  final PortMessagesMetier _port;

  /// Le fil.
  final String filId;

  /// Faux pour un compte eleve de moins de 18 ans : l'icone n'est pas rendue
  /// (le serveur refuse de toute facon, `mineur_refuse`).
  final bool peutJoindre;

  /// Les adresses des images du fil.
  final SourceImagesFil source;

  /// Pose ou retire mon coeur.
  Future<EtatCoeur> aimer(String messageId, bool aime) =>
      aime ? _port.aimer(messageId) : _port.nePlusAimer(messageId);

  /// Abandonne un depot d'image qui n'ira pas au bout (« Supprimer »), ou
  /// `null` si le compte ne peut pas joindre d'image.
  Future<void> Function(String imageId)? get annuler =>
      !peutJoindre ? null : _port.annulerImage;

  /// L'envoi d'un message avec image, ou `null` si le compte ne peut pas.
  EnvoiImageFil? get envoyer => !peutJoindre
      ? null
      : (
          String texte,
          String cle,
          ImagePrete image,
          ProgressionImage progression,
        ) => _port.envoyerImage(
          filId,
          texte,
          cle,
          image,
          progression: progression,
        );
}

/// Les images et coeurs du fil [filId], pour le compte connecte.
ImagesDuFil imagesDuFil(WidgetRef ref, String filId) => ImagesDuFil(
  ref.read(portMessagesMetierProvider),
  filId,
  peutJoindre: ref.watch(portAgeEleveProvider).ageDeLEleve() != AgeEleve.mineur,
);
