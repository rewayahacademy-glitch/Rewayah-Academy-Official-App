import 'dart:io' show SocketException;
import 'dart:typed_data';

import '../config/env.dart';
import 'ressource_livre.dart';

/// Hors navigateur, les fichiers de l'application sont dans le paquet
/// installe : rien a telecharger ni a garder pour eux.
const bool fichiersAppSurLAppareil = true;

/// Hors navigateur, le depot reste en memoire. Les fichiers de l'application
/// sont deja sur l'appareil ; un document de R2 garde sur le disque demandera
/// `path_provider` en dependance directe (`pubspec.yaml`, hors de portee des
/// agents : `docs/current/LIVRES-MOTEUR.md`).
DepotLivres depotLivresDeLaPlateforme() => DepotLivresMemoire();

/// Hors navigateur, un fichier statique du deploiement web (`livres/...`,
/// lot LIVRES-2) se telecharge depuis le site declare a la compilation
/// (`SITE_URL`, en https). Sans lui, aucune adresse : le livre ne s'ouvre pas
/// et l'ecran propose « Reessayer ». Aucune application installee n'est
/// publiee aujourd'hui (`docs/current/LIVRES-MOTEUR.md`, « D'abord »).
Uri? adresseFichierWeb(String chemin) {
  final Uri? site = Uri.tryParse(Env.siteUrl.trim());
  if (site == null || site.scheme != 'https' || site.host.isEmpty) {
    return null;
  }
  return site.replace(path: '/').resolve(chemin);
}

/// Aucune lecture du mode economie de donnees hors navigateur.
bool economieDeDonnees() => false;

/// Aucun calcul natif hors navigateur : `package:crypto` s'en charge.
Future<String>? empreinteNative(Uint8List octets) => null;

/// CHARGEMENT-CODE-1 : hors navigateur.
const bool estNavigateur = false;

/// CHARGEMENT-CODE-1 : une `SocketException` brute est une coupure prouvee
/// du transport (polices, chargeurs injectes) : le reseau.
bool estCoupure(Object? erreur) => erreur is SocketException;
