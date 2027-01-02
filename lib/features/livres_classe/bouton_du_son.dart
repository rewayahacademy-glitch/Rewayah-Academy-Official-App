import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bouton_icone.dart';
import 'plan_points.dart';
import 'voix_du_jeu.dart';

/// « Couper le son », en face du retour : la meme place dans les trois jeux, et
/// dans les lecons jouees. Il coupe tout, tout de suite.
class BoutonDuSon extends StatelessWidget {
  /// Cree le bouton.
  const BoutonDuSon({required this.voix, required this.plan, super.key});

  /// La cle du bouton.
  static const Key cle = ValueKey<String>('jeu-son');

  /// La place qu'il prend au bout de la barre.
  static const double place = AppTouchTarget.standard + AppSpacing.md;

  /// La voix du jeu.
  final VoixDuJeu voix;

  /// Le plan de l'ecran.
  final PlanPoints plan;

  @override
  Widget build(BuildContext context) => PositionedDirectional(
    end: AppSpacing.md,
    top: 0,
    height: plan.barre,
    child: Center(
      child: ListenableBuilder(
        listenable: voix,
        builder: (BuildContext context, Widget? _) => voix.sansBruit
            // Chez l'enseignant, micro ouvert : la classe entend, pas lui.
            ? const SizedBox.shrink()
            : BoutonIcone(
                key: cle,
                icone: voix.coupe ? AppIcons.sonCoupe : AppIcons.audio,
                libelle: voix.coupe
                    ? t.livresClasse.jeuLettres.remettreSon
                    : t.livresClasse.jeuLettres.couperSon,
                forme: FormeBoutonIcone.disque,
                onPress: voix.basculer,
              ),
      ),
    ),
  );
}
