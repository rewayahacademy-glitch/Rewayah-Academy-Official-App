// GESTION-CLASSES, CL-E3 : ce que le dossier garde de l'ancienne fiche, parce
// qu'aucun geste de CL-S3 ne le remplace : la fusion de classes, le transfert
// d'un eleve vers une classe parallele, l'historique des mouvements
// (`admin_fusion`) et l'observation de la classe (`FeuilleObservationGroupe`).
// Ils gardent leurs feuilles tant que leurs gestes n'ont pas leur page
// (CL-S4 : changer de classe, scinder). Chaque entree n'existe que si la
// capacite l'ouvre.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/port_classes_admin.dart' show ClasseListee;
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/lecture_classes.dart'
    show relireListesClasses;
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/menu_actions.dart';
import '../admin_fusion/feuilles_fusion.dart';
import '../admin_groupes/feuille_observation_groupe.dart';
import 'libelles_classes.dart';
import 'ligne_vers_classe.dart';

/// Les entrees de fusion, de transfert et d'historique (R9, R10) : rendues
/// seulement si la personne peut les faire.
List<EntreeAction> entreesFusionClasse(BuildContext context, ClasseListee c) =>
    <EntreeAction>[
      if (c.peutFusionner)
        EntreeAction(
          libelle: t.admin.fusion.actionFusionner,
          onChoix: () => unawaited(ouvrirFusion(context, c)),
        ),
      if (c.peutTransferer)
        EntreeAction(
          libelle: t.admin.fusion.actionTransferer,
          onChoix: () => unawaited(ouvrirTransfert(context, c)),
        ),
      if (c.peutFusionner || c.peutTransferer)
        EntreeAction(
          libelle: t.admin.fusion.actionHistorique,
          onChoix: () => unawaited(ouvrirHistorique(context, c)),
        ),
    ];

/// L'observation de la classe (qui regarde, depuis quand) : sa feuille.
void ouvrirObservationClasse(
  BuildContext context,
  WidgetRef ref,
  LigneClasse c,
  VoidCallback apres,
) {
  AppBottomSheet.ouvrir<void>(
    context,
    titre: t.admin.groupes.observationTitre(libelle: nomDeClasse(c)),
    constructeur: (BuildContext _) =>
        FeuilleObservationGroupe(groupeId: c.id, onEnregistre: apres),
  );
}

/// Les gestes du menu d'une ligne de la liste : chacun ouvre sa page (jamais
/// une fenetre), dans l'ordre du dossier, « Fermer » en dernier. Une entree
/// n'existe que si une capacite l'ouvre ; le serveur reste la barriere.
List<EntreeAction> entreesGestesLigne(
  BuildContext context,
  WidgetRef ref,
  LigneClasse c,
  CapacitesDirection capacites,
) {
  void aller(String geste) => unawaited(
    context.push<void>(RoutesGestionEleves.classeGestePour(c.id, geste)),
  );
  final bool gerer = capacites.a(CapaciteDirection.classesGerer);
  return <EntreeAction>[
    if (capacites.a(CapaciteDirection.classesPlacer))
      EntreeAction(
        libelle: t.ge.classes.geste.placer.titre,
        onChoix: () => aller('placer'),
      ),
    if (gerer) ...<EntreeAction>[
      EntreeAction(
        libelle: c.enseignant == null
            ? t.ge.classes.geste.enseignant.titrePremier
            : t.ge.classes.geste.enseignant.titre,
        onChoix: () => aller('enseignant'),
      ),
      EntreeAction(
        libelle: t.ge.classes.geste.regler.titre,
        onChoix: () => aller('regler'),
      ),
      EntreeAction(
        libelle: t.ge.classes.geste.creneaux.titre,
        onChoix: () => aller('creneaux'),
      ),
    ],
    EntreeAction(
      libelle: t.admin.groupes.actionObservation,
      onChoix: () => ouvrirObservationClasse(
        context,
        ref,
        c,
        () => relireListesClasses(ref),
      ),
    ),
    ...entreesFusionClasse(context, classeListeDeLigne(c, capacites)),
    if (gerer)
      EntreeAction(
        libelle: t.ge.classes.geste.fermer.titre,
        destructif: true,
        onChoix: () => aller('fermer'),
      ),
  ];
}
