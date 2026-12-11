// SALLE-1B (T01) : l'avis du son, petit et hors du texte.
//
// Il ne se montre que si le son recu est REELLEMENT muet apres un toucher
// (`SonRecuBloque`, mesure sur les elements audio du navigateur). Une pastille
// d'icone seule : ni phrase de plusieurs lignes, ni carte sur la page. Le
// toucher relance le son ; l'avis part des qu'il passe.

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/pressable.dart';

/// La pastille « Activer le son ».
class AvisSonMuet extends StatelessWidget {
  /// Cree l'avis.
  const AvisSonMuet({required this.onPress, super.key});

  /// Relance le son (un geste de la personne).
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Color encre = palette.surfaceWarning.onBackground;
    // SALLE-1E (20) : un haut-parleur barre, pas un triangle sans mot ; la
    // phrase se lit a l'infobulle et au lecteur d'ecran, et le toucher
    // relance le son.
    return DecoratedBox(
      decoration: palette.surfaceWarning.decoration(
        borderRadius: BorderRadius.circular(AppSpacing.xxl),
      ),
      child: Tooltip(
        message: t.salle.sonBloque,
        child: Pressable(
          libelleSemantique: t.salle.activerSon,
          onPress: onPress,
          child: SizedBox.square(
            dimension: AppTouchTarget.standard,
            child: Center(
              child: CustomPaint(
                foregroundPainter: _Barre(encre),
                child: Icon(
                  AppIcons.audio.repos,
                  size: AppSpacing.xl,
                  color: encre,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La barre oblique qui coupe le haut-parleur.
class _Barre extends CustomPainter {
  const _Barre(this.couleur);

  final Color couleur;

  @override
  void paint(Canvas canvas, Size taille) {
    final Paint trait = Paint()
      ..color = couleur
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(taille.width * 0.12, taille.height * 0.12),
      Offset(taille.width * 0.88, taille.height * 0.88),
      trait,
    );
  }

  @override
  bool shouldRepaint(_Barre ancien) => ancien.couleur != couleur;
}
