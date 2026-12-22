import 'package:flutter/material.dart';

import '../domain/enums.dart';
import 'app_metriques.dart';
import 'app_palette.dart';
import 'app_theme.dart';

/// Pose la teinte d'un espace sur tout ce qu'il contient, feuilles et menus
/// compris (ils reprennent le theme de la page qui les ouvre).
class ThemeEspace extends StatelessWidget {
  /// Cree le theme de l'espace [teinte].
  const ThemeEspace({required this.teinte, required this.child, super.key});

  /// La teinte de l'espace.
  final TeinteEspace teinte;

  /// L'espace.
  final Widget child;

  static final Map<(TeinteEspace, InterfaceMode, Brightness), ThemeData>
  _themes = <(TeinteEspace, InterfaceMode, Brightness), ThemeData>{};

  @override
  Widget build(BuildContext context) {
    if (teinte == TeinteEspace.academie) return child;
    final ThemeData courant = Theme.of(context);
    final Brightness clarte = courant.brightness;
    final InterfaceMode mode =
        (courant.extension<AppMetriques>()?.estEnfant ?? false)
        ? InterfaceMode.enfant
        : InterfaceMode.standard;
    return Theme(
      data: _themes[(teinte, mode, clarte)] ??= AppTheme.depuis(
        (clarte == Brightness.dark ? AppPalette.sombre() : AppPalette.claire())
            .pourEspace(teinte),
        mode,
        clarte,
      ),
      child: child,
    );
  }
}
