// C3 PHOTOS DU CHAT (revue du 03/12/2026) : la trace d'un envoi de photo.
//
// Fait de production : depuis le 01/12 (07:24 UTC), aucune demande de depot
// d'image n'atteint le serveur, et aucun message « [image] » n'est cree. Si
// une photo a ete tentee, l'envoi s'est arrete dans l'application AVANT la
// creation du message : au choix de la photo ou a sa preparation. Rien dans
// le code ne l'explique (chemin inchange depuis le 16/11, meme code qui a
// envoye la photo du 01/12). Cette trace designera l'etape la prochaine fois.
//
// Aucune donnee personnelle : le NOM de l'etape et la CLASSE de l'erreur,
// jamais un texte, une taille exacte, un identifiant ni une adresse.

import 'dart:async' show TimeoutException;

import 'package:flutter/services.dart' show PlatformException;
import 'package:http/http.dart' as http;

import '../capacites/capacite_indisponible.dart';
import '../observabilite/journal_dev.dart';
import '../observabilite/supervision.dart';
import '../widgets/fil_discussion.dart'
    show EnvoiCoupe, EnvoiNonConfirme, EnvoiRefuse;
import 'image_message.dart';

/// Les etapes d'un envoi de photo, dans l'ordre.
enum EtapeEnvoiImage {
  /// Le selecteur du systeme est ouvert.
  choix,

  /// La photo est reduite sur l'appareil.
  preparation,

  /// Le message est cree sur le serveur.
  message,

  /// Le depot est demande (`message-image-depot`, `demander`).
  demandeDepot,

  /// L'image part vers le stockage.
  depotImage,

  /// La miniature part vers le stockage.
  depotMiniature,

  /// Le depot est confirme.
  confirmation,
}

/// La classe d'une erreur, sans son texte (les noms de classe sont reduits
/// dans le code du navigateur : on les nomme ici).
String classeErreurEnvoi(Object erreur) => switch (erreur) {
  final EchecImage e => 'EchecImage.${e.refus.name}',
  // Le code du systeme (`photo_access_denied`, `already_active`...), jamais
  // son message.
  final PlatformException e => 'PlatformException:${codeSur(e.code)}',
  EnvoiRefuse() => 'EnvoiRefuse',
  EnvoiNonConfirme() => 'EnvoiNonConfirme',
  EnvoiCoupe() => 'EnvoiCoupe',
  CapaciteIndisponible() => 'CapaciteIndisponible',
  TimeoutException() => 'Timeout',
  http.ClientException() => 'ClientException',
  FormatException() => 'FormatException',
  StateError() => 'StateError',
  ArgumentError() => 'ArgumentError',
  UnsupportedError() => 'UnsupportedError',
  Exception() => 'Exception',
  Error() => 'Error',
  _ => 'autre',
};

/// Un code court sans donnee personnelle (lettres, chiffres, `_`, `-`, `.`,
/// 40 au plus), sinon `autre`.
String codeSur(String code) =>
    RegExp(r'^[A-Za-z0-9_.-]{1,40}$').hasMatch(code) ? code : 'autre';

/// Vrai quand le selecteur a echoue parce que l'acces aux photos ou a
/// l'appareil photo est refuse (codes de `image_picker`).
bool accesPhotosRefuse(Object erreur) =>
    erreur is PlatformException &&
    (erreur.code.contains('denied') ||
        erreur.code.contains('access') ||
        erreur.code.contains('permission'));

/// Une etape commence : une miette, qui accompagnera la prochaine erreur.
void debutEtapeEnvoiImage(EtapeEnvoiImage etape) {
  journalDev('[images-envoi] debut ${etape.name}');
  Supervision.miette(categorie: 'photos-chat', message: 'envoi:${etape.name}');
}

/// L'envoi est fini : une miette.
void finEnvoiImage() {
  journalDev('[images-envoi] fin');
  Supervision.miette(categorie: 'photos-chat', message: 'envoi:fin');
}

/// L'envoi s'arrete a [etape] : un avertissement envoye tout de suite, avec
/// l'etape et la classe de l'erreur seulement. Le choix annule par la
/// personne n'en est pas un.
void echecEtapeEnvoiImage(EtapeEnvoiImage etape, Object erreur) {
  final String classe = classeErreurEnvoi(erreur);
  journalDev('[images-envoi] arret a ${etape.name} : $classe');
  Supervision.signaler(
    categorie: 'photos-chat',
    message: 'envoi de photo arrete',
    donnees: <String, Object?>{'etape': etape.name, 'classe': classe},
  );
}
