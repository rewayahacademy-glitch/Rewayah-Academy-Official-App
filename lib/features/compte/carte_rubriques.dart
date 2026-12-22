import 'package:flutter/material.dart';

import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_elevation.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';

// H12-BIS : la colonne du Compte vit avec la page Compte ; les sous-pages
// l'importent ici comme avant.
export '../../core/widgets/page_compte.dart' show ColonneSousPage;

// Composants du Compte du tuteur (lot E, chantier Tuteur V1).
//
// **Pourquoi ce fichier existe.** Les cartes de « Mon compte » (maquettes V3,
// `mon compte tuteur ... .png`) portent leur en-tete DANS le rectangle :
// medaillon, titre, resume, pastille a droite, puis les rubriques a filets.
// Le composant partage `GroupeReglages` pose son titre AU-DESSUS de la
// surface, sans medaillon ni resume : il ne peut pas rendre ces cartes sans
// un ecart de placement. `lib/core/widgets/` appartient au coordinateur ;
// la demande de l'etendre (`entete`, `corps`) est deposee dans
// `pilotage-tuteur-v1/demandes/E.md`. En attendant, et comme le prevoit la
// regle d'ownership (« un composant utilise par un seul lot vit dans le
// dossier de ce lot »), la carte vit ici, **sur le meme modele de donnees**
// (`LigneRubrique`) et les memes jetons que `GroupeReglages`, pour que sa
// promotion ne change rien a l'ecran.

/// La surface commune des cartes du Compte : `surfaceRaised`, filet de carte,
/// rayon `md`, sans ombre (maquettes V3). Memes jetons que `GroupeReglages`.
class SurfaceCarte extends StatelessWidget {
  /// Cree la surface.
  const SurfaceCarte({required this.child, super.key, this.surface});

  /// Le contenu.
  final Widget child;

  /// La paire de la surface, ou `null` pour la surface elevee. Une seance
  /// annulee prend la surface enfoncee (`surfaceCarteSeance`).
  final AppColorPair? surface;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    // Le filet est repeint AU PREMIER PLAN : le fond d'une rubrique (survol,
    // pression) court d'un bord a l'autre et recouvrait sinon le filet
    // lateral de la carte (planche sombre du 24/09).
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: AppRadius.arrondiMd,
        border: Border.fromBorderSide(palette.contourCarte.asBorderSide()),
      ),
      child: DecoratedBox(
        decoration: AppElevation.avecFilet(
          surface: surface ?? palette.surfaceRaised,
          filet: palette.contourCarte,
          ombre: palette.ombre,
          arrondi: AppRadius.arrondiMd,
        ),
        child: ClipRRect(borderRadius: AppRadius.arrondiMd, child: child),
      ),
    );
  }
}
