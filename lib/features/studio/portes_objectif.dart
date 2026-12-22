import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';

/// L'objectif, une petite porte par travail : pleine quand c'est fait. Au-dela
/// de [_plafond] portes, seul le nombre se lit.
class PortesObjectif extends StatelessWidget {
  /// Cree les portes.
  const PortesObjectif({
    required this.fait,
    required this.objectif,
    required this.libelle,
    this.petites = false,
    this.centrees = false,
    super.key,
  });

  /// Ce qui est fait.
  final int fait;

  /// Ce qui est attendu.
  final int objectif;

  /// Ce que le lecteur d'ecran entend.
  final String libelle;

  /// Petites, sans coche : la semaine.
  final bool petites;

  /// Au milieu de la largeur.
  final bool centrees;

  static const int _plafond = 30;

  @override
  Widget build(BuildContext context) {
    if (objectif <= 0 || objectif > _plafond) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final double largeur = petites ? AppSpacing.md : AppSpacing.xxxl;
    final AppColorPair plein = palette.surfacePrimary;
    final BorderRadius forme = BorderRadius.vertical(
      top: Radius.circular(largeur / 2),
      bottom: Radius.circular(largeur / 8),
    );
    return Semantics(
      label: libelle,
      image: true,
      child: ExcludeSemantics(
        child: Wrap(
          alignment: centrees ? WrapAlignment.center : WrapAlignment.start,
          spacing: petites ? AppSpacing.xs : AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (int i = 0; i < objectif; i++)
              SizedBox(
                width: largeur,
                height: largeur * 1.3,
                child: DecoratedBox(
                  decoration: i < fait
                      ? plein.decoration(borderRadius: forme)
                      : BoxDecoration(
                          borderRadius: forme,
                          border: Border.fromBorderSide(
                            palette.borderResting.asBorderSide(width: 1.5),
                          ),
                        ),
                  child: i < fait && !petites
                      ? Icon(
                          AppIcons.succes.repos,
                          size: AppSpacing.lg,
                          color: plein.onBackground,
                        )
                      : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
