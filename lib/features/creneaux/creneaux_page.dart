import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/page_shell.dart';
import 'plages_disponibilite.dart';

/// La section « Classes disponibles », ou `null`.
///
/// **`null` tant qu'aucun serveur ne la nourrit** : la section n'est pas
/// rendue, plutot que d'afficher un vide qui mentirait. Seule la demonstration
/// (`/demo/enseignant`) la fournit, depuis
/// `features/demo/classes_disponibles_demo.dart` : l'ecran ne depend d'aucun
/// type de la demonstration.
final Provider<Widget?> sectionClassesDisponiblesProvider = Provider<Widget?>(
  (Ref ref) => null,
);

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
    final Widget classes =
        ref.watch(sectionClassesDisponiblesProvider) ?? const SizedBox.shrink();

    return PageShell(
      // Le titre concorde avec la destination de la coquille.
      titre: t.nav.enseignant.creneaux,
      // Une pose du Compte ; le retour rend la page d'ou l'on vient, sinon le
      // Compte.
      onRetour: () => retourBureau(context, repli: Routes.enseignantProfil),
      child: gabarit == Gabarit.desktop
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Expanded(child: heures),
                Ecart.hXxl,
                Expanded(child: classes),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[heures, Ecart.vXxl, classes],
            ),
    );
  }
}
