import 'package:flutter/widgets.dart';

import '../widgets/sous_navigation_domaine.dart';
import 'admin_domaine.dart';

/// La sous-navigation d'une page d'un domaine de la direction, lue dans la
/// meme liste que le panneau lateral (`sousLiensAdmin()[domaine]`) : une seule
/// source, pour le telephone en portrait (sans panneau) comme pour le reste.
///
/// [chemin] est l'adresse de la page qui la pose ; une page qui n'est pas dans
/// la liste du domaine (une page ouverte depuis une autre) n'allume rien.
class SousNavigationDuDomaine extends StatelessWidget {
  /// Cree la sous-navigation de [domaine] pour la page [chemin].
  const SousNavigationDuDomaine({
    required this.domaine,
    required this.chemin,
    super.key,
  });

  /// Le domaine dont la liste est montree.
  final AdminDomaine domaine;

  /// L'adresse de la page courante.
  final String chemin;

  @override
  Widget build(BuildContext context) {
    final List<SousLien> liens = ongletsDuDomaine(domaine);
    final SousLien? courant = sousLienCourant(liens, chemin);
    return SousNavigationDomaine(
      onglets: liens,
      indexActif: courant == null ? -1 : liens.indexOf(courant),
    );
  }
}
