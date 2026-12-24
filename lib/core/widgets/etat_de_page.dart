import 'package:flutter/material.dart';

import '../icons/app_icons.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';

/// Un etat qui tient la place d'une page : une icone, un titre, une phrase,
/// une action au plus. Il se reduit d'un bloc quand la place manque (jamais
/// un mot coupe, jamais un debordement).
class EtatDePage extends StatelessWidget {
  /// Cree l'etat.
  const EtatDePage({
    required this.icone,
    required this.titre,
    required this.detail,
    this.action,
    super.key,
  });

  /// L'icone, muette.
  final AppIcon icone;

  /// Ce qui se passe.
  final String titre;

  /// Pourquoi, et quoi faire.
  final String detail;

  /// Le seul geste propose, ou `null`.
  final Widget? action;

  static const double _largeur = 320;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Widget? action = this.action;
    return DecoratedBox(
      decoration: palette.surfaceRaised.decoration(),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: _largeur,
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconTheme(
                      data: IconThemeData(
                        color: palette.surfaceRaised.onBackground,
                        size: AppSpacing.xxl,
                      ),
                      child: ExcludeSemantics(child: Icon(icone.repos)),
                    ),
                    Ecart.vMd,
                    Text(
                      titre,
                      textAlign: TextAlign.center,
                      style: palette.inkStrong.applyTo(
                        textes.titleMedium ?? const TextStyle(),
                      ),
                    ),
                    Ecart.vSm,
                    Text(
                      detail,
                      textAlign: TextAlign.center,
                      style: palette.inkMuted.applyTo(
                        textes.bodyMedium ?? const TextStyle(),
                      ),
                    ),
                    if (action != null) ...<Widget>[Ecart.vLg, action],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
