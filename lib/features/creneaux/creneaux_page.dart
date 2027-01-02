import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/page_shell.dart';
import 'plages_disponibilite.dart';

/// **L'ancien modele est retire de l'ecran** : plus d'onglet « Eleves en
/// attente », plus de « Prendre {jour} a {heure} ». Le serveur n'est pas
/// touche.
///
/// **Hebdomadaire, sans date** (E15) : aucun « 16 sept. », aucune navigation de
/// semaine.
///
/// Mobile : une colonne, les heures puis « Classes disponibles ». Bureau : deux
/// colonnes, le planning hebdomadaire et les Classes.
class CreneauxPage extends ConsumerWidget {
  /// Cree l'ecran des disponibilites.
  const CreneauxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Gabarit gabarit = AppGabarit.de(context);
    // Le titre de la page dit deja « Disponibilites » : pas de sous-titre « Mes
    // disponibilites » qui le repete.
    const Widget heures = PlagesDisponibilite();

    return PageShell(
      // Le titre concorde avec la destination de la coquille.
      titre: t.nav.enseignant.creneaux,
      // Une pose du Compte ; le retour rend la page d'ou l'on vient, sinon le
      // Compte.
      onRetour: () => retourBureau(context, repli: Routes.enseignantProfil),
      child: gabarit == Gabarit.desktop
          ? const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: heures),
                Ecart.hXxl,
                // Une moitie de la page : une liste d'heures ne s'etire pas sur
                // tout l'ordinateur.
                Expanded(child: SizedBox.shrink()),
              ],
            )
          : const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[heures, Ecart.vXxl],
            ),
    );
  }
}
