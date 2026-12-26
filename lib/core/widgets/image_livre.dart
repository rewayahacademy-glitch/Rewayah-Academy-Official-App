import 'package:flutter/material.dart';

import '../tc_bibliotheque/contenu_arabe.dart';
import '../tc_bibliotheque/couvertures_livres.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_typography.dart';

/// Une image du site (`web/livres/`), decodee a la taille ou elle se montre.
/// Tant qu'elle n'est pas la, ou si elle ne vient pas, rien n'est peint : ce qui
/// est dessous reste.
class ImageDuSite extends StatelessWidget {
  /// Cree l'image.
  const ImageDuSite(this.chemin, {super.key, this.dessus});

  /// Le chemin de l'image, sous `web/livres/`.
  final String chemin;

  /// Ce qui se pose dessus, seulement quand elle est la.
  final Widget Function(BuildContext context, Size carte)? dessus;

  /// L'image lue sur le disque dans les tests (ils n'ont pas de site).
  @visibleForTesting
  static ImageProvider Function(String chemin)? imageDesTests;

  /// La largeur decodee, par paliers : une image fait 900 ou 1500 points de
  /// large, on n'en garde que ce qui se montre. Une couverture de la grille et
  /// la meme dans la liste tombent sur le meme palier : passer de l'une a
  /// l'autre ne la recharge pas.
  @visibleForTesting
  static int palier(double points) => points <= 512
      ? 512
      : points <= 1024
      ? 1024
      : 1500;

  @override
  Widget build(BuildContext context) {
    final Uri? adresse = adresseImageDuSite(chemin);
    final ImageProvider? source =
        imageDesTests?.call(chemin) ??
        (adresse == null ? null : NetworkImage(adresse.toString()));
    if (source == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double densite = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
        return Image(
          image: ResizeImage(source, width: palier(c.maxWidth * densite)),
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
              const SizedBox.shrink(),
          frameBuilder:
              (BuildContext context, Widget image, int? trame, bool _) =>
                  trame == null
                  ? const SizedBox.shrink()
                  : Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        image,
                        ?dessus?.call(context, Size(c.maxWidth, c.maxHeight)),
                      ],
                    ),
        );
      },
    );
  }
}

/// La couverture dessinee et, dans sa bande vide, le nom du livre. Tant que
/// l'image n'est pas la, ou si elle ne vient pas, la couverture par defaut
/// reste, sans nom pose dessus.
class ImageLivre extends StatelessWidget {
  /// Cree l'image du livre.
  const ImageLivre({required this.livre, super.key});

  /// Le livre.
  final CouvertureLivre livre;

  /// En dessous, le nom ferait moins de six points : la bande vide passe pour
  /// un ornement.
  static const double largeurMinimaleDuNom = 110;

  @override
  Widget build(BuildContext context) => ImageDuSite(
    livre.image,
    dessus: (BuildContext context, Size carte) =>
        carte.width < largeurMinimaleDuNom
        ? const SizedBox.shrink()
        : _nom(context, carte.width, carte.height),
  );

  Widget _nom(BuildContext context, double largeur, double hauteur) {
    final AppPalette palette = AppPalette.of(context);
    final AppInkColor encre = livre.bandeClaire
        ? palette.couvertureBandeClaire
        : palette.couvertureNom;
    // La bande est au meme endroit dans les six images, en parts de la carte.
    // Elle ne se retourne pas en arabe : l'image non plus.
    return Positioned.directional(
      textDirection: TextDirection.ltr,
      start: largeur * 0.153,
      width: largeur * 0.694,
      top: hauteur * 0.710,
      height: hauteur * 0.098,
      child: Center(
        // Une seule ligne, toujours : trop long, le nom rapetisse.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            livre.nom,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: encre.applyTo(
              contientArabe(livre.nom)
                  ? AppTypography.document(
                      taille: largeur * 0.056,
                      interligne: 1.5,
                    )
                  : AppTypography.graisse(
                      Theme.of(context).textTheme.titleMedium ??
                          const TextStyle(),
                      FontWeight.w700,
                    ).copyWith(fontSize: largeur * 0.067, height: 1.2),
            ),
          ),
        ),
      ),
    );
  }
}
