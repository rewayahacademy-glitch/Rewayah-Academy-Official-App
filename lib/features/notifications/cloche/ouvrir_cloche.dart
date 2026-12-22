// Ouvrir la cloche (CLOCHE-C, decision du directeur du 21/11/2026, regle 1) :
// a 840 points et plus, le panneau ancre de 400 sous la cloche
// (`AppBottomSheet.ouvrirAncre`) ; en dessous, la feuille du bas
// (`AppBottomSheet.ouvrir`, 90 % de la hauteur au plus, poignee, croix).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/i18n/strings.g.dart';
import '../../../core/navigation/retour_ferme_feuille.dart' show espaceAilleurs;
import '../../../core/router/retour_bureau.dart' show cheminAffiche;
import '../../../core/router/routes.dart';
import '../../../core/theme/app_gabarit.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import 'contenu_cloche.dart';

/// La largeur du panneau de la cloche (decision du 21/11, regle 1).
const double largeurPanneauCloche = AppPage.largeurVolet;

/// La cle du panneau d'ordinateur, pour les tests.
const ValueKey<String> clePanneauCloche = ValueKey<String>('cloche-panneau');

/// Ouvre l'objet d'une notification, le meme chemin depuis la cloche et depuis
/// la page Notifications (LG-17) : le retour rend l'endroit d'ou l'on vient.
void ouvrirObjetNotification(GoRouter routeur, String chemin) {
  // H19-E (regle 2, rapports H19 enseignant S1-2, direction S1-1 et S1-2,
  // famille S1-03) : une page d'un autre espace s'ouvre en remplacant,
  // sous la barre de cet espace ; le routeur annonce le changement et
  // propose « Revenir a ... ». Empilee, elle laissait la fleche sans effet.
  if (espaceAilleurs(chemin) != null) {
    routeur.go(chemin);
    return;
  }
  // BUREAU-NAV : dans le bureau, l'objet d'une notification s'empile ;
  // ailleurs, et pour la page complete, il remplace.
  // NAV-FAMILLE-ENSEIGNANT (11/12/2026) : chez le tuteur et l'enseignant,
  // tout s'empile, la page complete comprise : le retour rend la page
  // d'ou l'on a ouvert la cloche.
  // H19-G (direction S2-8) : la direction aussi ; « Tout voir » s'empile
  // et le retour rend la page d'ou l'on a ouvert la cloche. La page deja
  // ouverte ne s'empile pas sur elle-meme.
  final bool empile =
      chemin.startsWith('${Routes.tuteurAccueil}/') ||
      chemin.startsWith('/enseignant/') ||
      chemin.startsWith('${Routes.admin}/');
  final String ici = cheminAffiche(routeur);
  if (empile && chemin != ici) {
    unawaited(routeur.push<void>(chemin));
  } else {
    routeur.go(chemin);
  }
}

/// Ouvre la cloche depuis [contexte], celui du bouton (le panneau s'ancre sous
/// lui). [cheminPage] : la page complete du role, ou nul (le candidat).
Future<void> ouvrirCloche(BuildContext contexte, {String? cheminPage}) {
  final GoRouter? routeur = GoRouter.maybeOf(contexte);
  void aller(String chemin) {
    if (routeur != null) ouvrirObjetNotification(routeur, chemin);
  }

  final double largeur = MediaQuery.sizeOf(contexte).width;
  if (largeur < AppGabarit.seuilEtendu) {
    return AppBottomSheet.ouvrir<void>(
      contexte,
      titre: t.notifications.titre,
      libelleFermer: t.commun.fermer,
      // Le titre, « Tout marquer comme lu » et la croix sur une rangee.
      actionTitre: (BuildContext _) => const ActionToutLireCloche(),
      constructeur: (BuildContext feuille) => ContenuCloche(
        forme: FormeCloche.feuille,
        cheminPage: cheminPage,
        naviguer: (String chemin) {
          Navigator.of(feuille).pop();
          aller(chemin);
        },
      ),
    );
  }

  final RenderBox? boite = contexte.findRenderObject() as RenderBox?;
  final Rect ancre = boite == null || !boite.hasSize
      ? Rect.fromLTWH(largeur - AppSpacing.xxl, 0, 0, AppSpacing.section)
      : boite.localToGlobal(Offset.zero) & boite.size;
  return AppBottomSheet.ouvrirAncre<void>(
    contexte,
    ancre: ancre,
    largeur: largeurPanneauCloche,
    cle: clePanneauCloche,
    constructeur: (BuildContext panneau) => ContenuCloche(
      forme: FormeCloche.panneau,
      cheminPage: cheminPage,
      naviguer: (String chemin) {
        Navigator.of(panneau).pop();
        aller(chemin);
      },
    ),
  );
}
