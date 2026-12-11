import 'package:flutter/widgets.dart';

import 'mouvement.dart';

/// Changement d'etat fluide (chargement, contenu, erreur) : un fondu court
/// entre deux enfants chaque fois que [etat] change. Duree nulle quand les
/// animations sont reduites.
class BasculeEtat extends StatelessWidget {
  /// Cree la bascule ; [etat] identifie l'etat affiche.
  const BasculeEtat({
    super.key,
    required this.etat,
    required this.child,
    this.duree = Mouvement.moyen,
  });

  /// Identifiant de l'etat courant (une enum, une chaine...).
  final Object etat;

  /// Le contenu de l'etat courant.
  final Widget child;

  /// Duree du fondu.
  final Duration duree;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedSwitcher(
      duration: Mouvement.duree(context, duree),
      switchInCurve: Mouvement.entree,
      switchOutCurve: Mouvement.sortie,
      layoutBuilder: _empiler,
      child: KeyedSubtree(key: ValueKey<Object>(etat), child: child),
    ),
  );

  /// L'etat qui s'en va **ne compte pas dans la hauteur** : il est pose a
  /// la taille de la pile, laisse libre de sa hauteur, et rogne par elle. Avant, la pile
  /// prenait la taille du plus grand des deux pendant le fondu : un squelette
  /// plus haut que le contenu faisait retrecir la page d'un coup a la fin du
  /// fondu, et le defilement sautait (R-35, directeur, 03/12/2026).
  static Widget _empiler(Widget? courant, List<Widget> precedents) => Stack(
    alignment: AlignmentDirectional.topStart,
    children: <Widget>[
      for (final Widget ancien in precedents)
        PositionedDirectional(
          start: 0,
          end: 0,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: OverflowBox(
                alignment: AlignmentDirectional.topStart,
                maxHeight: double.infinity,
                child: ancien,
              ),
            ),
          ),
        ),
      ?courant,
    ],
  );
}
