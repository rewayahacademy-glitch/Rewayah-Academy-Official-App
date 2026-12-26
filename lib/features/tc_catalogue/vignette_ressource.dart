import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../core/tc_bibliotheque/couvertures_livres.dart';
import '../../core/tc_bibliotheque/vignettes_ressource.dart';
import '../../core/theme/app_radius.dart';
import '../../core/widgets/couverture_support.dart';

/// La couverture d'une ressource : celle de `CouvertureSupport`, et par-dessus
/// l'image deposee par la direction, quand il y en a une (BIBLIOTHEQUE-UNE).
/// Tant qu'elle ne vient pas, ou si elle echoue, la couverture reste.
///
/// Elle est decorative : le titre, le type et l'etat hors ligne sont lus a cote
/// par la carte.
class VignetteRessource extends StatelessWidget {
  /// Cree une vignette.
  const VignetteRessource({
    required this.titre,
    required this.couverture,
    super.key,
    this.image,
    this.livre,
    this.compacte = false,
    this.arrondi,
  });

  /// Le titre, dans la langue de la personne : ecrit sur la couverture d'un
  /// document qui n'a pas d'image.
  final String titre;

  /// Ce qui choisit la couverture.
  final CouvertureRessource couverture;

  /// L'image deposee, fournie par l'appelant ([ImageVignetteDeposee]).
  final Widget? image;

  /// Le livre de l'academie, quand c'en est un.
  final CouvertureLivre? livre;

  /// Vrai dans une liste dense : les coins sont plus serres.
  final bool compacte;

  /// L'arrondi des coins ; `null` : celui d'une couverture.
  final BorderRadius? arrondi;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: CouvertureSupport.rapport,
    child: ClipRRect(
      borderRadius:
          arrondi ?? (compacte ? AppRadius.arrondiXs : AppRadius.arrondiMd),
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CouvertureSupport(
              titre: titre,
              couverture: couverture,
              livre: livre,
              aSonImage: image != null,
            ),
            ?image,
          ],
        ),
      ),
    ),
  );
}

/// La vignette deposee d'un document : l'URL signee est demandee au serveur
/// (`vignetteUrlProvider`, un seul appel regroupe pour toutes les cartes d'un
/// ecran). Tant qu'elle ne vient pas, ou si elle echoue, rien n'est peint : la
/// couverture par defaut, dessous, reste visible.
class ImageVignetteDeposee extends ConsumerWidget {
  /// Cree l'image de la vignette de [resourceId].
  const ImageVignetteDeposee({required this.resourceId, super.key});

  /// Le document dont on montre la vignette.
  final String resourceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Uri? url = ref.watch(vignetteUrlProvider(resourceId)).value;
    if (url == null) return const SizedBox.shrink();
    return Image.network(
      url.toString(),
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
          const SizedBox.shrink(),
    );
  }
}
