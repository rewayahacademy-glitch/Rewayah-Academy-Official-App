import 'dart:io' show SocketException;
import 'dart:typed_data';

import '../config/env.dart';
import '../magasin/version_magasin.dart';
import 'ressource_livre.dart';

/// Hors navigateur, les fichiers de l'application sont dans le paquet
/// installe : rien a telecharger ni a garder pour eux.
const bool fichiersAppSurLAppareil = true;

/// Hors navigateur, le depot reste en memoire. Les fichiers de l'application
/// sont deja sur l'appareil ; un document de R2 garde sur le disque demandera
/// `path_provider` en dependance directe.
DepotLivres depotLivresDeLaPlateforme() => DepotLivresMemoire();

/// Hors navigateur, un fichier statique du deploiement web se telecharge depuis
/// le site declare a la compilation (`SITE_URL`, en https). L'application d'un
/// magasin les prend, sans reglage, la ou l'application web les sert
/// (MAGASINS-1223) : un reglage oublie fermerait le Coran. Ailleurs, sans
/// adresse, le livre ne s'ouvre pas et l'ecran propose « Reessayer ».
Uri? adresseFichierWeb(String chemin) {
  final String regle = Env.siteUrl.trim();
  final Uri? site = Uri.tryParse(
    regle.isEmpty && VersionMagasin.active ? VersionMagasin.origine : regle,
  );
  if (site == null || site.scheme != 'https' || site.host.isEmpty) {
    return null;
  }
  return site.replace(path: '/').resolve(chemin);
}

/// Aucune lecture du mode economie de donnees hors navigateur.
bool economieDeDonnees() => false;

/// Aucun calcul natif hors navigateur : `package:crypto` s'en charge.
Future<String>? empreinteNative(Uint8List octets) => null;

const bool estNavigateur = false;

/// Une `SocketException` brute est une coupure prouvee du transport (polices,
/// chargeurs injectes) : le reseau.
bool estCoupure(Object? erreur) => erreur is SocketException;
