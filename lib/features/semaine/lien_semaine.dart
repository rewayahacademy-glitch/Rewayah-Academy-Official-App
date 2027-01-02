import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/lien_fleche.dart';

/// Le lien d'un accueil vers « La semaine » : une seule ligne, sous la carte du
/// prochain cours.
class LienSemaine extends StatelessWidget {
  /// Cree le lien vers [chemin].
  const LienSemaine({required this.libelle, required this.chemin, super.key});

  /// « La semaine », « Ma semaine ».
  final String libelle;

  /// L'adresse de la page.
  final String chemin;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: LienFleche(
      libelle: libelle,
      alignerEnDebut: true,
      onPress: () => unawaited(GoRouter.of(context).push<void>(chemin)),
    ),
  );
}
