// Toucher la couverture d'un document l'ouvre (directeur, 23/12/2026 : « on
// clique sur une couverture et c'est ouvert »).
//
// Un seul chemin pour la Bibliotheque de l'enseignant et celle de l'eleve. Ce
// qui ne peut pas s'ouvrir d'un toucher rend « faux » : l'ecran montre alors la
// page du document, qui dit pourquoi et propose le geste suivant. C'est aussi
// la que tombe un document que le serveur refuse (droit absent, support payant
// non achete) : aucun document ne s'ouvre sans son accord.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reseau/service_reseau.dart';
import '../tc_telechargement/port_telechargement.dart';
import 'donnees_catalogue.dart' show portTelechargementProvider;
import 'library_resource.dart';
import 'ouvreur_onglet.dart';

/// Vrai pour un document qui a son lecteur dans l'application (un livre de
/// classe) : son adresse l'ouvre tout de suite, sans fichier ni nouvel onglet.
/// Aucun aujourd'hui ; le lot qui livre un lecteur le declare ici.
final Provider<bool Function(String resourceId)> aSonLecteurProvider =
    Provider<bool Function(String)>(
      (Ref _) =>
          (String _) => false,
    );

/// Vrai pour un type qui se lit par un lien de lecture court. Une image se lit
/// sur la page du document ; un lien externe et une video demandent d'abord
/// l'accord de quitter l'application : tous passent par cette page.
bool lisibleParLien(TypeRessource type) => switch (type) {
  TypeRessource.pdf ||
  TypeRessource.texteStructure ||
  TypeRessource.lecon ||
  TypeRessource.audio => true,
  TypeRessource.quran ||
  TypeRessource.image ||
  TypeRessource.video ||
  TypeRessource.lienExterne => false,
};

/// Ouvre la version [versionId] dans un nouvel onglet ; faux quand elle ne
/// s'est pas ouverte (la page du document prend la suite).
Future<bool> ouvrirVersion(WidgetRef ref, String versionId) async {
  final OuvreurOnglet? ouvreur = ref.read(ouvreurOngletProvider);
  final PortTelechargement port = ref.read(portTelechargementProvider);
  if (ouvreur == null || !port.lienLectureServi) return false;
  if (ref.read(horsLigneProvider).value ?? false) return false;
  // Sous le doigt, avant toute attente.
  final OngletEnAttente? onglet = ref.read(ongletEnAttenteProvider)();
  try {
    final Uri lien = await port.lienLecture(versionId);
    if (onglet == null) return ouvreur(lien);
    onglet.mener(lien);
    return true;
  } on Object {
    onglet?.fermer();
    return false;
  }
}
