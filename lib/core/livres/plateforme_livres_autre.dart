import 'dart:typed_data';

import 'ressource_livre.dart';

/// Hors navigateur, les fichiers de l'application sont dans le paquet
/// installe : rien a telecharger ni a garder pour eux.
const bool fichiersAppSurLAppareil = true;

/// Hors navigateur, le depot reste en memoire. Les fichiers de l'application
/// sont deja sur l'appareil ; un document de R2 garde sur le disque demandera
/// `path_provider` en dependance directe (`pubspec.yaml`, hors de portee des
/// agents : `docs/current/LIVRES-MOTEUR.md`).
DepotLivres depotLivresDeLaPlateforme() => DepotLivresMemoire();

/// Aucune lecture du mode economie de donnees hors navigateur.
bool economieDeDonnees() => false;

/// Aucun calcul natif hors navigateur : `package:crypto` s'en charge.
Future<String>? empreinteNative(Uint8List octets) => null;
