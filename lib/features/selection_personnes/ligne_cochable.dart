// Une case devant une ligne ou une carte qui n'est pas dans une
// `DataCollection` : la case coche, la ligne s'ouvre, jamais l'une pour l'autre.
library;

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/case_a_cocher.dart';

/// La ligne et sa case.
class LigneCochable extends StatelessWidget {
  /// Cree la ligne. [nom] : « Cocher Amina Diallo », pour le lecteur d'ecran.
  const LigneCochable({
    required this.cochee,
    required this.nom,
    required this.onBasculer,
    required this.child,
    super.key,
  });

  /// Cochee.
  final bool cochee;

  /// Le nom de la personne.
  final String nom;

  /// Coche ou vide.
  final VoidCallback onBasculer;

  /// La ligne, qui garde son propre toucher.
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    // Le fond de la ligne court sous la case, pour un filet de carte egal.
    color: AppPalette.of(context).surfaceRaised.background,
    child: Row(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
          child: CaseACocher(
            valeur: cochee,
            libelle: t.commun.listes.cocherLigne(objet: nom),
            onChange: (bool _) => onBasculer(),
          ),
        ),
        Expanded(child: child),
      ],
    ),
  );
}
