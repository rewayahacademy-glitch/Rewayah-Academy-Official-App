import 'package:flutter/material.dart';

import '../icons/app_icons.dart';
import '../theme/app_metriques.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'pressable.dart';

/// Un signe et son mot : le bouton qui **ouvre un choix juste au-dessous**,
/// sans voile, et le referme.
///
/// Ce qui est choisi se lit sur le bouton, ouvert ou ferme : on n'ouvre pas le
/// choix pour savoir ou l'on en est. Un choix qui se pose par-dessus la page est
/// `MenuFiltre` ou `MenuActions` ; ici, la page reste visible et change pendant
/// qu'on choisit.
///
/// **Contenu centre en largeur et en hauteur** (K-54), que le parent etire le
/// bouton ou non : aucun ecran ne le peint lui-meme (`bouton-recompose`).
/// Ouvert, il porte un filet en plus du fond doux : jamais la couleur seule
/// (invariant J7).
class BoutonDeplier extends StatelessWidget {
  /// Cree le bouton.
  const BoutonDeplier({
    required this.signe,
    required this.libelle,
    required this.ouvert,
    required this.onPress,
    super.key,
    this.nom,
    this.empile = false,
  });

  /// Le dessin de ce qui est choisi. Muet : [libelle] le dit.
  final Widget signe;

  /// Le mot de ce qui est choisi, sur une ligne. `null` : le signe reste seul
  /// (tres grand texte), et [libelle] dit tout.
  final String? nom;

  /// Ce que dit le lecteur d'ecran : ce qui se regle, et ce qui est choisi.
  final String libelle;

  /// Vrai quand le choix est ouvert dessous.
  final bool ouvert;

  /// Vrai pour poser le mot sous le signe, sans fleche : l'en-tete d'un
  /// telephone n'a pas la largeur.
  final bool empile;

  /// Ouvre ou ferme le choix.
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final double cible = AppMetriques.of(context).cibleTactile;
    final Widget? mot = switch (nom) {
      final String n => Text(
        n,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: palette.inkStrong.applyTo(
          (empile ? textes.labelSmall : textes.labelLarge) ?? const TextStyle(),
        ),
      ),
      null => null,
    };
    final Widget contenu = empile
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[signe, ?mot],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              signe,
              if (mot != null) ...<Widget>[Ecart.hSm, Flexible(child: mot)],
              Ecart.hXs,
              IconTheme.merge(
                data: palette.inkMuted.asIconTheme(size: AppSpacing.lg),
                child: Icon(
                  (ouvert ? AppIcons.replierHaut : AppIcons.deplier).repos,
                ),
              ),
            ],
          );
    return Semantics(
      expanded: ouvert,
      child: Pressable.selon(
        onPress: onPress,
        libelleSemantique: libelle,
        arrondiFocus: AppRadius.arrondiMd,
        constructeur: (BuildContext _, EtatPression etat) => ConstrainedBox(
          constraints: BoxConstraints(minWidth: cible, minHeight: cible),
          child: DecoratedBox(
            decoration: ouvert
                ? palette.washAccent.decoration(
                    borderRadius: AppRadius.arrondiMd,
                    side: palette.inkAccent.asBorderSide(),
                  )
                : BoxDecoration(
                    borderRadius: AppRadius.arrondiMd,
                    color: etat.survole || etat.presse
                        ? palette.calqueInteraction(presse: etat.presse)
                        : null,
                  ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              // Le bouton dit deja tout : son mot ne se lit pas deux fois.
              child: ExcludeSemantics(
                child: Center(widthFactor: 1, heightFactor: 1, child: contenu),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
