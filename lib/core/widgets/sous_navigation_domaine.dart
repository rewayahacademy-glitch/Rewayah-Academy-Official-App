import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../admin/admin_domaine.dart' show SousLien, sousLienCourant;
import '../admin/sous_liens_coquille.dart';
import '../fraicheur/avis_flottant.dart' show RepereNavigationHaut;
import '../i18n/strings.g.dart';
import 'controle_segmente.dart';
import 'selecteur_section.dart';

/// La sous-navigation d'un domaine admin qui a plusieurs fonctions pairs.
///
/// **Premier domaine a en avoir besoin : Pedagogie**, avec ses cinq
/// fonctions (Diagnostics, Progression, Evaluations, Programmes, Qualite).
/// Configuration en a trois ou quatre, Personnes et Securite et audit deux.
///
/// Se pose dans `PageShell.entete` -- « ce qui suit immediatement le titre
/// et ne defile pas ». Chaque section est une **route distincte**, pas un
/// panneau local : le choix passe par `GoRouter`, meme mecanique que
/// `_CoquilleAdmin.aller()` (`core/router/app_router.dart`).
///
/// **Ce n'est plus une rangee d'onglets qui defile** (revue du directeur,
/// 01/10/2026, ONGLETS-1) : le rendu est celui de [SelecteurSection], qui
/// choisit selon le nombre de sections et la largeur entre un controle
/// segmente (quatre au plus sur telephone, ou en ligne sur grand ecran) et un
/// menu deroulant qui affiche la section courante. Aucun defilement
/// horizontal, aucun onglet cache hors de la vue.
class SousNavigationDomaine extends StatelessWidget {
  /// Cree la sous-navigation.
  const SousNavigationDomaine({
    required this.onglets,
    required this.indexActif,
    this.menuAuContenu = false,
    super.key,
  });

  /// Cree la sous-navigation depuis des onglets deja filtres et l'index de
  /// l'actif dans cette liste (PORTS-COMPTABLE : `ongletsComptableOuverts`).
  SousNavigationDomaine.depuis(
    ({List<({String libelle, String chemin})> onglets, int indexActif})
    ouverts, {
    this.menuAuContenu = false,
    super.key,
  }) : onglets = ouverts.onglets,
       indexActif = ouverts.indexActif;

  /// Opt-in : en menu, la largeur de son contenu (`SelecteurSection`).
  final bool menuAuContenu;

  /// Les fonctions du domaine, dans l'ordre d'affichage impose.
  final List<({String libelle, String chemin})> onglets;

  /// L'index de l'ecran courant dans [onglets].
  final int indexActif;

  @override
  Widget build(BuildContext context) {
    // PORTS-COMPTABLE : quand les onglets sans serveur sont retires, il peut
    // n'en rester qu'un ; une sous-navigation d'un seul onglet n'en est pas
    // une, elle n'est pas montree.
    // BE-2b : la coquille peut ne laisser ouvertes que certaines pages (un
    // compte a portee restreinte) ; les autres sections ne sont pas montrees.
    // PORTRAIT-LIENS (29/11/2026) : au telephone, la coquille annonce la table
    // des pages du domaine, la meme que celle du panneau ; elle prime sur la
    // liste que la page recopie (une seule source par coquille).
    final SousNavigationCoquille? coquille = SousNavigationCoquille.de(context);
    final List<SousLien>? duDomaine = coquille?.domaineDe(onglets);
    final SousLien? courantDuDomaine = duDomaine == null
        ? null
        : sousLienCourant(duDomaine, coquille!.chemin);
    final List<({String libelle, String chemin})> liste = duDomaine ?? onglets;
    final int actif = duDomaine == null
        ? indexActif
        : (courantDuDomaine == null ? -1 : duDomaine.indexOf(courantDuDomaine));
    final Set<String>? ouvertes = PagesOuvertesCoquille.de(context);
    if (ouvertes != null) {
      final String? courant = actif >= 0 && actif < liste.length
          ? liste[actif].chemin
          : null;
      final List<({String libelle, String chemin})> gardes =
          <({String libelle, String chemin})>[
            for (final ({String libelle, String chemin}) o in liste)
              if (ouvertes.contains(o.chemin)) o,
          ];
      return _SousNavigation(
        onglets: gardes,
        indexActif: courant == null
            ? -1
            : gardes.indexWhere(
                (({String libelle, String chemin}) o) => o.chemin == courant,
              ),
        menuAuContenu: menuAuContenu,
      );
    }
    return _SousNavigation(
      onglets: liste,
      indexActif: actif,
      menuAuContenu: menuAuContenu,
    );
  }
}

/// Le rendu de la sous-navigation, une fois les sections retenues.
class _SousNavigation extends StatelessWidget {
  const _SousNavigation({
    required this.onglets,
    required this.indexActif,
    required this.menuAuContenu,
  });

  final List<({String libelle, String chemin})> onglets;
  final int indexActif;
  final bool menuAuContenu;

  @override
  Widget build(BuildContext context) {
    if (onglets.length < 2) {
      return const SizedBox.shrink();
    }
    // NAV-SOUS-LIENS (14/11/2026) : sur tablette et ordinateur, quand le
    // panneau de la direction montre deja chacune de ces pages en sous-lien,
    // la page ne repete pas la navigation en onglets ou en menu deroulant.
    if (SousLiensCoquille.couvre(
      context,
      onglets.map((({String libelle, String chemin}) o) => o.chemin),
    )) {
      return const SizedBox.shrink();
    }
    // LOT 4 : l'avis en haut se pose sous cette navigation, sans la masquer.
    return RepereNavigationHaut(
      child: SelecteurSection<int>(
        libelle: t.commun.sections.page,
        menuAuContenu: menuAuContenu,
        valeur: indexActif,
        sections: <Segment<int>>[
          for (int i = 0; i < onglets.length; i++)
            Segment<int>(valeur: i, libelle: onglets[i].libelle),
        ],
        onChange: (int index) {
          if (index == indexActif) return;
          GoRouter.of(context).go(onglets[index].chemin);
        },
      ),
    );
  }
}
