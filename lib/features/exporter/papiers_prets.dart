// Ce que la feuille « Exporter » sait sortir : des papiers prets, chacun avec
// ses pages a composer dans la langue choisie, et des liens vers les papiers
// qui ont deja leur page.
library;

import 'package:flutter/widgets.dart';

import '../../core/documents/service_papier.dart';
import '../../core/i18n/strings.g.dart';

/// Les pages d'un papier : chacune se compose quand on la peint, dans la langue
/// du moment.
typedef PagesPapier = List<Widget Function()>;

/// Un papier pret a sortir.
@immutable
class PapierPret {
  /// Cree le papier.
  const PapierPret({
    required this.cle,
    required this.nom,
    required this.service,
    required this.preparer,
  });

  /// Son nom de fichier et de cle.
  final String cle;

  /// Son nom dans la langue du moment.
  final String Function(Traductions t) nom;

  /// Le service qui le signe.
  final ServicePapier service;

  /// Lit ce qu'il faut et rend les pages ; leve si rien ne peut sortir.
  final Future<PagesPapier> Function() preparer;
}

/// Un papier qui a deja sa page : la feuille y mene.
typedef LienPapier = ({String cle, String libelle, VoidCallback ouvrir});

/// Un papier qui ne peut pas sortir, avec la raison dans la langue de
/// l'ecran.
class PapierImpossible implements Exception {
  /// Cree.
  const PapierImpossible(this.raison);

  /// La raison.
  final String Function() raison;
}
