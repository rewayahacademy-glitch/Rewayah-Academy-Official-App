// La fiche d'une personne, prete a dessiner : ce que les lectures ont rendu,
// deja en mots. Une ligne sans donnee n'y entre pas.
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../core/documents/service_papier.dart';

/// Les fiches que l'on sait demander.
enum TypeFiche {
  /// Un eleve (identifiants de profil).
  eleve,

  /// Un enseignant (identifiants de la liste des enseignants, ceux de la
  /// candidature).
  enseignant,

  /// Une famille (identifiants de foyer).
  famille,

  /// Un membre de l'equipe (identifiants de profil).
  equipe,
}

/// Des lignes « intitule, valeur » sous un titre.
@immutable
class BlocFaits {
  /// Cree le bloc.
  const BlocFaits(this.titre, this.lignes);

  /// Les lignes dont la valeur existe.
  factory BlocFaits.sansVides(String titre, List<(String, String?)> lignes) =>
      BlocFaits(titre, <(String, String)>[
        for (final (String k, String? v) in lignes)
          if (v != null && v.trim().isNotEmpty) (k, v.trim()),
      ]);

  /// Le titre.
  final String titre;

  /// Les lignes.
  final List<(String, String)> lignes;
}

/// Un cours de la semaine, dans les deux heures.
@immutable
class CarteCours {
  /// Cree la carte.
  const CarteCours({
    required this.jour,
    required this.heure,
    required this.lieu,
    this.autreHeure,
    this.autreLieu,
  });

  /// Le jour, en toutes lettres.
  final String jour;

  /// La grande heure.
  final String heure;

  /// De qui et d'ou est la grande heure.
  final String lieu;

  /// La meme seance a l'heure de l'autre, quand elle differe.
  final String? autreHeure;

  /// De qui et d'ou est l'autre heure.
  final String? autreLieu;
}

/// Une fiche.
@immutable
class FichePersonne {
  /// Cree la fiche.
  const FichePersonne({
    required this.service,
    required this.nom,
    required this.etiquette,
    this.photo,
    this.ouverture,
    this.sousOuverture,
    this.blocs = const <BlocFaits>[],
    this.titreCours,
    this.cours = const <CarteCours>[],
    this.sansCours,
    this.suivi,
    this.liste,
  });

  /// Le service qui signe.
  final ServicePapier service;

  /// Le nom en grand.
  final String nom;

  /// Le cartouche.
  final String etiquette;

  /// La photo decodee, ou aucune.
  final ui.Image? photo;

  /// La phrase a cote de la photo.
  final String? ouverture;

  /// La petite ligne sous la phrase.
  final String? sousOuverture;

  /// Les colonnes de faits.
  final List<BlocFaits> blocs;

  /// Le titre des cours.
  final String? titreCours;

  /// Les cours de la semaine.
  final List<CarteCours> cours;

  /// La phrase quand il n'y a pas de cours.
  final String? sansCours;

  /// Ou reprendre et quoi reviser, en pleine largeur.
  final BlocFaits? suivi;

  /// Un dernier bloc de lignes (les dernieres seances).
  final BlocFaits? liste;
}
