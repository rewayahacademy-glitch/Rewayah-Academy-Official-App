import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/menu_commun.dart';

/// Ce que le menu d'un verset propose (MUSHAF-L19, SPEC §6 : « Toucher un
/// verset le surligne et ouvre un petit menu »).
enum ActionVerset {
  /// Pose (ou retire) un marque-page sur le verset.
  marquePage,

  /// Ouvre la lecture agrandie sur la page du verset.
  agrandir,

  /// Copie la reference (« 40:5 »).
  copier,
}

/// La cle du menu d'un verset (tests, captures).
const Key cleMenuVerset = ValueKey<String>('mushaf-menu-verset');

/// Ouvre le menu du verset [reference] (« 40:5 ») pres de [ancre], le mot
/// touche. [titre] : « Ghafir, verset 5 ». [marque] : vrai quand le verset
/// porte deja un marque-page. Rend l'action choisie, ou `null`.
///
/// Un panneau flottant ancre ([AppBottomSheet.ouvrirAncre]), comme la cloche :
/// la page reste a sa place derriere. Le menu porte le nom du verset : le
/// surlignage n'est pas le seul signe du verset choisi.
Future<ActionVerset?> ouvrirMenuVerset(
  BuildContext context, {
  required String reference,
  required String titre,
  required bool marque,
  required Rect ancre,
}) {
  // Le panneau s'ouvre sous le mot ; sans la place en bas, au-dessus, pour
  // ne jamais etre coupe par le bord de l'ecran.
  final double hauteurEcran = MediaQuery.sizeOf(context).height;
  final double hauteurMenu =
      4 * AppMetriques.of(context).cibleTactile + 3 * AppSpacing.lg;
  final Rect place = ancre.bottom + hauteurMenu > hauteurEcran
      ? Rect.fromLTRB(
          ancre.left,
          ancre.top - hauteurMenu - 2 * AppSpacing.sm,
          ancre.right,
          ancre.top - hauteurMenu - 2 * AppSpacing.sm,
        )
      : ancre;
  return AppBottomSheet.ouvrirAncre<ActionVerset>(
    context,
    ancre: place,
    largeur: largeurMaxiMenu,
    cle: cleMenuVerset,
    constructeur: (BuildContext panneau) => _ContenuMenuVerset(
      titre: titre,
      entrees: <(ActionVerset, String)>[
        (
          ActionVerset.marquePage,
          marque
              ? t.tc.coran.menuVerset.demarquer
              : t.tc.coran.menuVerset.marquer,
        ),
        (ActionVerset.agrandir, t.tc.coran.menuVerset.agrandir),
        (
          ActionVerset.copier,
          t.tc.coran.menuVerset.copier(reference: reference),
        ),
      ],
      onChoix: (ActionVerset a) => Navigator.of(panneau).pop(a),
    ),
  );
}

class _ContenuMenuVerset extends StatelessWidget {
  const _ContenuMenuVerset({
    required this.titre,
    required this.entrees,
    required this.onChoix,
  });

  final String titre;
  final List<(ActionVerset, String)> entrees;
  final void Function(ActionVerset action) onChoix;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: Semantics(
              header: true,
              child: Text(
                titre,
                style: palette.inkMuted.applyTo(
                  textes.labelMedium ?? const TextStyle(),
                ),
              ),
            ),
          ),
          for (final (ActionVerset action, String libelle) in entrees)
            ActionPrincipale(
              libelle: libelle,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: true,
              affleurant: true,
              onPress: () => onChoix(action),
            ),
        ],
      ),
    );
  }
}
