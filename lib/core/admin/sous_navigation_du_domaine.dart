import 'package:flutter/widgets.dart';

import '../widgets/sous_navigation_domaine.dart';
import 'admin_domaine.dart';
import 'sous_liens_coquille.dart';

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
    this.pageHorsTable,
    super.key,
  });

  /// Le domaine dont la liste est montree.
  final AdminDomaine domaine;

  /// L'adresse de la page courante.
  final String chemin;

  /// LOT 4 quater : la page ouverte quand la table du domaine ne la porte pas
  /// (une file de la page Inscriptions que la barre laterale ne montre pas,
  /// CONTRAT-V1 §4.5 : Acceptees, Retirees, Toutes). Sans panneau (au
  /// telephone), le selecteur la montre a la suite de la table et la nomme,
  /// au lieu de « Sections de la page ». Avec un panneau qui porte toute la
  /// table, rien ne change : la page ne repete pas la navigation. Elle n'est
  /// prise que si son adresse est [chemin] et qu'aucune page de la table n'y
  /// correspond.
  final SousLien? pageHorsTable;

  @override
  Widget build(BuildContext context) {
    final List<SousLien> table = ongletsDuDomaine(domaine);
    final SousLien? ouverte = pageHorsTable;
    final bool ajouter =
        ouverte != null &&
        ouverte.chemin == chemin &&
        sousLienCourant(table, chemin) == null &&
        !SousLiensCoquille.couvre(context, table.map((SousLien l) => l.chemin));
    final List<SousLien> liens = <SousLien>[...table, if (ajouter) ouverte];
    final SousLien? courant = sousLienCourant(liens, chemin);
    return SousNavigationDomaine(
      onglets: liens,
      indexActif: courant == null ? -1 : liens.indexOf(courant),
    );
  }
}
