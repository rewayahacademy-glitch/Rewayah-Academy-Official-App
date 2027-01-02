// Une reponse a toucher, la meme dans tous les jeux de lettres.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/pressable.dart';

final RegExp _yaFinal = RegExp(r'ي[\u064b-\u0652]*(\s|$)');

/// Le texte arabe d'un jeu : la police du Coran, ses voyelles entieres.
TextStyle arabeDuJeu(
  double taille,
  Color couleur,
  String texte, {
  double hauteur = 1.75,
}) => AppTypography.livreClasse(
  // La police du Coran ecrit le ya seul, ou a la fin, sans ses deux points :
  // qui apprend ses lettres les cherche.
  famille: _yaFinal.hasMatch(texte)
      ? AppFontFamily.arabeDocument
      : AppFontFamily.arabeMushaf,
  taille: taille,
  graisse: 400,
  couleur: couleur,
).copyWith(height: hauteur);

/// Une reponse : grande comme un doigt d'enfant le demande.
class ReponseDuJeu extends StatelessWidget {
  /// Cree la reponse.
  const ReponseDuJeu({
    required this.texte,
    required this.nom,
    required this.nomVisible,
    required this.rangee,
    required this.montree,
    required this.refus,
    required this.palette,
    required this.onPress,
    super.key,
    this.dessin,
  });

  /// Un dessin, a la place du texte.
  final Widget? dessin;

  /// Ce qui s'y lit.
  final String texte;

  /// Ce qu'un lecteur d'ecran en dit.
  final String nom;

  /// Vrai quand la lettre est trouvee : son nom s'ecrit dessous.
  final bool nomVisible;

  /// Vrai quand elle est partie dans le mot.
  final bool rangee;

  /// Vrai quand on la montre.
  final bool montree;

  /// Change a chaque erreur : elle fait non de la tete.
  final int refus;

  /// Les couleurs.
  final AppPaletteJeu palette;

  /// Un toucher.
  final VoidCallback? onPress;

  @override
  Widget build(BuildContext context) {
    final AppColorPair paire = montree ? palette.khadija : palette.ciel;
    final Color encre = paire.onBackground;
    final Widget carte = AnimatedContainer(
      duration: AppMouvement.duree(context, AppMouvement.apparition),
      decoration: BoxDecoration(
        color: montree
            ? paire.background
            : palette.ciel.onBackground.withValues(alpha: 0.13),
        borderRadius: AppRadius.arrondiLg,
      ),
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        children: <Widget>[
          Expanded(
            child:
                dessin ??
                FittedBox(
                  child: Text(
                    texte,
                    textDirection: TextDirection.rtl,
                    textScaler: TextScaler.noScaling,
                    maxLines: 1,
                    style: arabeDuJeu(100, encre, texte, hauteur: 1.65),
                  ),
                ),
          ),
          if (nomVisible)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  nom,
                  maxLines: 1,
                  style: AppTypography.nomDeLettre(taille: 26, couleur: encre),
                ),
              ),
            ),
        ],
      ),
    );
    return AnimatedOpacity(
      opacity: rangee ? 0 : 1,
      duration: AppMouvement.duree(context, AppMouvement.apparition),
      child: TweenAnimationBuilder<double>(
        key: ValueKey<int>(refus),
        tween: Tween<double>(begin: 0, end: 1),
        duration: refus == 0
            ? Duration.zero
            : AppMouvement.duree(context, AppMouvement.jeuRefus),
        builder: (BuildContext context, double k, Widget? enfant) =>
            Transform.translate(
              offset: Offset(
                refus == 0 ? 0 : math.sin(k * math.pi * 5) * 9 * (1 - k),
                0,
              ),
              child: enfant,
            ),
        child: rangee
            ? carte
            : Pressable(
                onPress: onPress,
                libelleSemantique: nom,
                arrondiFocus: AppRadius.arrondiLg,
                child: ExcludeSemantics(child: carte),
              ),
      ),
    );
  }
}
