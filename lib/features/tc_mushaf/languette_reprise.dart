import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/lien_fleche.dart';

/// Une languette de reprise, sur une ligne : « Revenir page 30 » et une croix.
/// Elle propose, elle ne teleporte pas ; la croix la ferme tout de suite. La meme
/// dans le Coran et dans un livre.
class LanguetteReprise extends StatelessWidget {
  /// Cree la languette.
  const LanguetteReprise({
    required this.cle,
    required this.libelle,
    required this.libelleFermer,
    required this.onPress,
    required this.onFermer,
    super.key,
  });

  /// La cle du lien.
  final Key cle;

  /// Ou elle ramene.
  final String libelle;

  /// Ce que dit la croix a un lecteur d'ecran.
  final String libelleFermer;

  /// Y va.
  final VoidCallback onPress;

  /// La ferme.
  final VoidCallback onFermer;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair surface = palette.surfaceRaised;

    return DecoratedBox(
      decoration: surface.decoration(
        borderRadius: AppRadius.arrondiFull,
        side: palette.borderResting.asBorderSide(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: LienFleche(key: cle, libelle: libelle, onPress: onPress),
          ),
          BoutonIcone(
            icone: AppIcons.fermer,
            libelle: libelleFermer,
            onPress: onFermer,
          ),
        ],
      ),
    );
  }
}
