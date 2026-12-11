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
import '../../core/widgets/bouton_icone.dart';

/// La pastille « Activer le son ».
class AvisSonMuet extends StatelessWidget {
  /// Cree l'avis.
  const AvisSonMuet({required this.onPress, super.key});

  /// Relance le son (un geste de la personne).
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: palette.surfaceWarning.decoration(
        borderRadius: BorderRadius.circular(AppSpacing.xxl),
      ),
      child: BoutonIcone(
        forme: FormeBoutonIcone.nue,
        icone: AppIcons.avertissement,
        libelle: t.salle.activerSon,
        infobulle: t.salle.sonBloque,
        onPress: onPress,
      ),
    );
  }
}
