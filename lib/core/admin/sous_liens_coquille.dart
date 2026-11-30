import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'admin_domaine.dart';

/// NAV-SOUS-LIENS (14/11/2026) : la coquille de la direction annonce aux
/// pages les adresses qu'elle montre deja dans son panneau (tablette et
/// ordinateur).
///
/// Une page qui porte une sous-navigation (`SousNavigationDomaine`) la
/// retire quand toutes ses sections sont deja des sous-liens du panneau :
/// sur ordinateur, ni onglets ni menu deroulant de telephone (regle 19 des
/// consignes du directeur, « ces onglets ne sont pas pour le web »). Au
/// telephone, la coquille ne pose rien : la page garde sa sous-navigation.
class SousLiensCoquille extends InheritedWidget {
  /// Annonce [chemins] aux pages posees sous [child].
  const SousLiensCoquille({
    required this.chemins,
    required super.child,
    super.key,
  });

  /// Les adresses des sous-liens montres par le panneau.
  final Set<String> chemins;

  /// Les adresses montrees par le panneau, ou nul hors d'un panneau a
  /// sous-liens (telephone, autres roles).
  static Set<String>? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SousLiensCoquille>()?.chemins;

  /// Vrai quand toutes les adresses de [chemins] sont dans le panneau.
  static bool couvre(BuildContext context, Iterable<String> chemins) {
    final Set<String>? panneau = de(context);
    return panneau != null && chemins.every(panneau.contains);
  }

  @override
  bool updateShouldNotify(SousLiensCoquille oldWidget) =>
      !setEquals(oldWidget.chemins, chemins);
}

/// BE-2b (17/11/2026) : les pages de [chemins] sont les seules que la coquille
/// laisse ouvrir a la personne connectee ; toute sous-navigation retire les
/// autres sections. Posee par la coquille, la ou elle distingue deja le compte
/// (navigation par role, la barriere reste la RLS) : **une page ne lit jamais le
/// role**, elle montre ce que la coquille lui annonce.
class PagesOuvertesCoquille extends InheritedWidget {
  /// Annonce [chemins] aux pages posees sous [child].
  const PagesOuvertesCoquille({
    required this.chemins,
    required super.child,
    super.key,
  });

  /// Les adresses des pages ouvertes.
  final Set<String> chemins;

  /// Les adresses ouvertes, ou nul : rien n'est restreint.
  static Set<String>? de(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<PagesOuvertesCoquille>()
      ?.chemins;

  @override
  bool updateShouldNotify(PagesOuvertesCoquille oldWidget) =>
      !setEquals(oldWidget.chemins, chemins);
}

/// PORTRAIT-LIENS (directeur, 29/11/2026) : au telephone, la coquille de la
/// direction ne montre ni panneau ni rail ; elle annonce aux pages **la table
/// des sous-liens qu'elle montrerait** (la meme que le panneau, avec les memes
/// interrupteurs) et l'adresse courante. `SousNavigationDomaine` la lit : une
/// seule source par coquille, plus une liste d'onglets recopiee page par page
/// (celles-ci divergeaient : Classes sans « Seances reportees », Finance sans
/// ses interrupteurs, Configuration sans la politique KYC).
class SousNavigationCoquille extends InheritedWidget {
  /// Annonce [domaines] et [chemin] aux pages posees sous [child].
  const SousNavigationCoquille({
    required this.domaines,
    required this.chemin,
    required super.child,
    super.key,
  });

  /// Les pages de chaque domaine, comme le panneau les montre.
  final Map<AdminDomaine, List<SousLien>> domaines;

  /// L'adresse de la page courante.
  final String? chemin;

  /// La table, ou nulle hors de la coquille de la direction.
  static SousNavigationCoquille? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SousNavigationCoquille>();

  /// Les pages que le panneau montrerait pour la page courante quand
  /// [onglets] en est une section (au moins une de ses adresses est une page
  /// d'un domaine) ; nulle sinon : une sous-navigation d'un autre niveau (les
  /// fonctions des communications) garde la sienne. Une page qui reunit deux
  /// domaines (Classes montre aussi les pages d'Operations) garde les deux,
  /// dans l'ordre de ses onglets, chacun lu dans la table de la coquille.
  List<SousLien>? domaineDe(
    Iterable<({String libelle, String chemin})> onglets,
  ) {
    final List<List<SousLien>> retenues = <List<SousLien>>[];
    for (final ({String libelle, String chemin}) o in onglets) {
      for (final List<SousLien> liens in domaines.values) {
        if (retenues.any((List<SousLien> r) => identical(r, liens))) continue;
        if (liens.any((SousLien l) => l.chemin == o.chemin)) {
          retenues.add(liens);
        }
      }
    }
    if (retenues.isEmpty) return null;
    final List<SousLien> table = <SousLien>[
      for (final List<SousLien> liens in retenues) ...liens,
    ];
    // L'ordre de la page d'abord (elle suit celui du panneau), puis ce que la
    // table porte et qu'elle ne portait pas (Classes : « Seances reportees »).
    // Une page propre au domaine que la table ne porte pas (la politique de
    // revue KYC de Configuration, que le panneau ne montre pas) reste a sa
    // place dans le menu de la page : le panneau et la page ne se repetent pas.
    final List<SousLien> tout = <SousLien>[];
    for (final ({String libelle, String chemin}) o in onglets) {
      final SousLien? dansTable = table
          .where((SousLien l) => l.chemin == o.chemin)
          .firstOrNull;
      final bool horsTable = !domaines.values.any(
        (List<SousLien> liens) =>
            liens.any((SousLien l) => l.chemin == o.chemin),
      );
      final SousLien? garde = dansTable ?? (horsTable ? o : null);
      if (garde != null && !tout.contains(garde)) tout.add(garde);
    }
    for (final SousLien l in table) {
      if (!tout.contains(l)) tout.add(l);
    }
    return sousLienCourant(tout, chemin) == null ? null : tout;
  }

  @override
  bool updateShouldNotify(SousNavigationCoquille oldWidget) =>
      chemin != oldWidget.chemin || !identical(domaines, oldWidget.domaines);
}
