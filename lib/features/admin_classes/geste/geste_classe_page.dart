// GESTION-CLASSES, CL-E3 : l'entree de la page d'un geste de classe : l'adresse
// `/admin/classes/:groupeId/:geste` lit le dossier de la classe, puis montre le
// geste (`placer`, `retirer`, `enseignant`, `regler`, `creneaux`, `fermer`,
// `date`, `remplacant`). Un geste inconnu ramene au dossier.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes_gestion_eleves.dart';
import 'geste_creer.dart';
import 'gestes_communs.dart';
import 'gestes_dossier.dart';
import 'gestes_reglage.dart';
import 'gestes_seances.dart';

/// La page d'un geste sur une classe.
class GesteClassePage extends StatelessWidget {
  /// Cree la page du [geste] sur la classe [classeId].
  const GesteClassePage({
    required this.classeId,
    required this.geste,
    this.eleve,
    this.report,
    this.seance,
    super.key,
  });

  /// La classe.
  final String classeId;

  /// Le geste (voir [RoutesGestionEleves.gestesClasse]).
  final String geste;

  /// L'eleve vise (placer, retirer).
  final String? eleve;

  /// Le report a dater.
  final String? report;

  /// La seance a remplacer.
  final String? seance;

  @override
  Widget build(BuildContext context) {
    if (!RoutesGestionEleves.gestesClasse.contains(geste)) {
      WidgetsBinding.instance.addPostFrameCallback(
        (Duration _) => context.go(RoutesGestionEleves.classePour(classeId)),
      );
      return const SizedBox.shrink();
    }
    return ChargeurDossierClasse(
      classeId: classeId,
      constructeur: (BuildContext _, d) => switch (geste) {
        'placer' => GestePlacerEleve(dossier: d, eleveId: eleve),
        'retirer' => GesteRetirerEleve(dossier: d, eleveId: eleve ?? ''),
        'enseignant' => GesteChangerEnseignant(dossier: d),
        'regler' => GesteReglerClasse(dossier: d),
        'creneaux' => GesteModifierCreneaux(dossier: d),
        'fermer' => GesteFermerClasse(dossier: d),
        'date' => GesteFixerDate(dossier: d, reportId: report ?? ''),
        _ => GesteDesignerRemplacant(dossier: d, seanceId: seance ?? ''),
      },
    );
  }
}

/// La page « Creer une classe » (origine : a la main), sans dossier a lire.
class GesteCreerClassePage extends StatelessWidget {
  /// Cree la page.
  const GesteCreerClassePage({super.key});

  @override
  Widget build(BuildContext context) => const GesteCreerClasse();
}
