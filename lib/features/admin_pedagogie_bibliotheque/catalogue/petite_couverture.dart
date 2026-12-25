import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/admin/modeles_bibliotheque_admin.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/router/routes.dart';
import '../../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../../core/tc_bibliotheque/couvertures_livres.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/raccourci_tactile.dart';
import '../../tc_catalogue/vignette_ressource.dart';

/// La petite couverture d'un document, dans la liste de la direction : la meme
/// que dans la Bibliotheque des familles.
///
/// Toucher la couverture ouvre le livre (directeur, 23/12/2026 : « on clique sur
/// une couverture et c'est ouvert ») ; toucher la ligne ouvre toujours sa fiche.
/// Un raccourci du doigt et de la souris : le clavier et le lecteur d'ecran, eux,
/// ouvrent la fiche, qui a le meme geste avec son nom.
class PetiteCouverture extends StatelessWidget {
  /// Cree la couverture de [support].
  const PetiteCouverture({required this.support, super.key});

  /// Le document.
  final SupportAdmin support;

  /// La cle de la couverture qui ouvre le document [id].
  static Key cle(String id) => ValueKey<String>('couverture-$id');

  @override
  Widget build(BuildContext context) {
    final CouvertureLivre? livre = CouvertureLivre.de(
      id: support.id,
      type: support.type,
    );
    final Widget image = SizedBox(
      width: AppTouchTarget.standard,
      child: VignetteRessource(
        titre: support.titre,
        couverture: CouvertureRessource(type: support.type),
        livre: livre,
        compacte: true,
      ),
    );
    final bool coran = support.type == TypeRessource.quran;
    // Un document de type Coran encore en brouillon n'est pas le Moushaf.
    if (livre == null || (coran && !support.publie)) {
      return ExcludeSemantics(child: image);
    }
    return Tooltip(
      message: coran
          ? t.tc.bibliotheque.rendu.ouvrirMushaf
          : t.livresClasse.ouvrirLivre,
      excludeFromSemantics: true,
      child: RaccourciTactile(
        key: cle(support.id),
        onPress: () => unawaited(
          GoRouter.of(context).push<void>(
            coran ? Routes.tcMushaf : '${Routes.tcBibliotheque}/${support.id}',
          ),
        ),
        child: image,
      ),
    );
  }
}
