import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/admin/modeles_bibliotheque_admin.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/router/routes.dart';
import '../../../core/tc_bibliotheque/couvertures_livres.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/image_livre.dart';
import '../../../core/widgets/pressable.dart';
import '../../tc_catalogue/vignette_ressource.dart';

/// La petite couverture d'un document, dans la liste de la direction : la meme
/// image que dans la Bibliotheque des familles pour le Coran et les livres de
/// l'academie, l'icone du type pour les autres.
///
/// Toucher la couverture ouvre le livre (directeur, 23/12/2026 : « on clique sur
/// une couverture et c'est ouvert ») ; toucher la ligne ouvre toujours sa fiche.
/// Muette pour un lecteur d'ecran : la fiche a le meme geste, avec son nom.
class PetiteCouverture extends StatelessWidget {
  /// Cree la couverture de [support].
  const PetiteCouverture({required this.support, super.key});

  /// Le document.
  final SupportAdmin support;

  /// La cle de la couverture qui ouvre le document [id].
  static Key cle(String id) => ValueKey<String>('couverture-$id');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final CouvertureLivre? livre = CouvertureLivre.de(
      id: support.id,
      type: support.type,
    );
    final Widget image = SizedBox(
      width: AppTouchTarget.standard,
      height: AppSpacing.respiration,
      child: ClipRRect(
        borderRadius: AppRadius.arrondiXs,
        child: DecoratedBox(
          decoration: palette.surfaceSunken.decoration(),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Center(
                child: IconTheme(
                  data: palette.inkMuted.asIconTheme(size: AppSpacing.xl),
                  child: Icon(VignetteRessource.iconeDe(support.type).repos),
                ),
              ),
              if (livre != null) ImageLivre(livre: livre),
            ],
          ),
        ),
      ),
    );
    final bool coran = support.type == TypeRessource.quran;
    // Un document de type Coran encore en brouillon n'est pas le Moushaf.
    if (livre == null || (coran && !support.publie)) {
      return ExcludeSemantics(child: image);
    }
    return ExcludeSemantics(
      child: Tooltip(
        message: coran
            ? t.tc.bibliotheque.rendu.ouvrirMushaf
            : t.livresClasse.ouvrirLivre,
        child: Pressable(
          key: cle(support.id),
          arrondiFocus: AppRadius.arrondiXs,
          onPress: () => unawaited(
            GoRouter.of(context).push<void>(
              coran
                  ? Routes.tcMushaf
                  : '${Routes.tcBibliotheque}/${support.id}',
            ),
          ),
          child: image,
        ),
      ),
    );
  }
}
