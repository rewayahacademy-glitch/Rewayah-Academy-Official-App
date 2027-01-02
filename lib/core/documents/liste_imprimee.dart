// Une liste de personnes a imprimer ou a enregistrer : ce que la direction
// voit deja a l'ecran, avec les donnees et le nombre de personnes qu'elle
// choisit. Le serveur note l'impression au journal avant qu'elle parte, et rend
// les moyens de joindre a qui en a le droit.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Les listes de la direction.
enum TypeListe {
  /// Les eleves.
  eleves,

  /// Les enseignants.
  enseignants,

  /// L'equipe de la direction.
  equipe,

  /// Les familles (identifiants de foyer).
  familles,

  /// Les classes.
  classes,

  /// Les paiements des eleves (identifiants de profil).
  paiements,
}

/// Ce qu'on fait de la liste.
enum FormeListe {
  /// Un PDF.
  pdf,

  /// L'imprimante.
  impression,

  /// Un fichier a ouvrir dans un tableur.
  tableau,
}

/// Une donnee que la liste peut montrer, en plus du nom.
@immutable
class DonneeListe {
  /// Cree la donnee.
  const DonneeListe({
    required this.cle,
    required this.titre,
    this.poids = 2,
    this.dOffice = false,
    this.latine = false,
  });

  /// Le courriel, rendu par le serveur.
  static const String courriel = 'courriel';

  /// Le telephone, rendu par le serveur.
  static const String telephone = 'telephone';

  /// Sa cle, notee au journal (`matricule`).
  final String cle;

  /// L'en-tete de sa colonne.
  final String titre;

  /// Sa part de la largeur du tableau.
  final double poids;

  /// Choisie quand la feuille s'ouvre.
  final bool dOffice;

  /// Une suite de chiffres ou de lettres latines, lue de gauche a droite.
  final bool latine;

  /// Vrai si le serveur seul la connait.
  bool get aDemander => cle == courriel || cle == telephone;
}

/// Une personne de la liste.
@immutable
class LigneListe {
  /// Cree la ligne.
  const LigneListe({
    required this.id,
    required this.nom,
    required this.valeurs,
    this.photoDe,
  });

  /// L'identifiant que le serveur attend pour cette liste.
  final String id;

  /// Le nom complet.
  final String nom;

  /// Les donnees par cle ; une cle absente ou vide se lit « - ».
  final Map<String, String> valeurs;

  /// Le profil dont montrer la photo ; `null` sans photo.
  final String? photoDe;

  /// La meme ligne avec [ajouts] en plus.
  LigneListe avec(Map<String, String> ajouts) => LigneListe(
    id: id,
    nom: nom,
    photoDe: photoDe,
    valeurs: <String, String>{...valeurs, ...ajouts},
  );
}

/// D'ou vient la liste que l'ecran propose d'imprimer.
@immutable
class SourceListe {
  /// Cree la source.
  const SourceListe({
    required this.type,
    required this.titre,
    required this.donnees,
    required this.apercu,
    required this.total,
    required this.lire,
    this.precision,
    this.choisis = const <LigneListe>[],
    this.avecPhoto = true,
  });

  /// La liste.
  final TypeListe type;

  /// Son titre sur le papier (« Élèves »).
  final String titre;

  /// Ce que la vue retient (« Sans classe »), sous le titre.
  final String? precision;

  /// Les donnees au choix.
  final List<DonneeListe> donnees;

  /// Les premieres lignes, deja lues, pour l'apercu.
  final List<LigneListe> apercu;

  /// Le nombre de personnes de la vue.
  final int total;

  /// Les personnes cochees dans la liste.
  final List<LigneListe> choisis;

  /// Faux : cette liste ne connait pas les photos.
  final bool avecPhoto;

  /// Lit les [nombre] premieres personnes, dans l'ordre de l'ecran.
  final Future<List<LigneListe>> Function(int nombre) lire;
}

/// Ce que le serveur fait pour une liste.
abstract interface class PortListeImprimee {
  /// Note l'impression de [lignes] au journal, et rend par personne les moyens
  /// de joindre que [donnees] demande. Leve si la personne n'en a pas le droit.
  Future<Map<String, Map<String, String>>> preparer({
    required TypeListe type,
    required List<String> ids,
    required List<String> donnees,
    required FormeListe forme,
  });
}

/// Le port ; `null` tant que le serveur ne le sert pas : aucun lien d'impression.
final Provider<PortListeImprimee?> portListeImprimeeProvider =
    Provider<PortListeImprimee?>((Ref _) => null);

/// Le plus de personnes dans une liste, comme au serveur.
const int plafondListe = 500;

/// Le plus de fiches d'un coup : une page par personne.
const int plafondFiches = 100;

/// Le tableau pour un tableur : UTF-8 avec sa marque (Excel lit alors les
/// accents et l'arabe), point-virgule, guillemets aussi autour d'une virgule
/// (un tableur regle sur la virgule couperait la cellule), et jamais une cellule prise pour une
/// formule.
Uint8List tableauPourTableur(
  List<String> entetes,
  Iterable<List<String>> lignes,
) {
  String cellule(String brut) {
    // `+33…` et `-` ouvrent une formule dans un tableur ; l'espace les garde
    // en texte.
    final String c = RegExp(r'^[=+\-@\t\r]').hasMatch(brut) ? ' $brut' : brut;
    return RegExp(r'[;,"\t\r\n]').hasMatch(c) || c != c.trim()
        ? '"${c.replaceAll('"', '""')}"'
        : c;
  }

  final StringBuffer b = StringBuffer('\uFEFF');
  for (final List<String> l in <List<String>>[entetes, ...lignes]) {
    b
      ..writeAll(l.map(cellule), ';')
      ..write('\r\n');
  }
  return utf8.encode(b.toString());
}
