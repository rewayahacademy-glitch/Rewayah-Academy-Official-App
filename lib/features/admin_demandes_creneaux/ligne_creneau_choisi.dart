// Le jour et l'heure choisis par la famille, la meme ligne partout ou la
// direction decide (directeur, 31/12/2026) : liste des eleves, apercu, dossier,
// inscriptions, placement.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/gestion_eleves/creneaux_choisis.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart' show fuseauxDesCreneaux;
import 'libelles_demandes_creneaux.dart' show creneauDeuxHeures;

/// « Creneau choisi : lundi a 10:00 chez la famille », puis l'heure de La
/// Mecque. Rien tant qu'il n'y a pas de demande en cours.
class LigneCreneauChoisi extends ConsumerWidget {
  /// Cree la ligne de [eleveId] ; [prenom] quand plusieurs se suivent.
  const LigneCreneauChoisi({
    required this.eleveId,
    this.prenom,
    this.style,
    this.haut = 0,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// Son prenom, quand la ligne ne suit pas deja son nom.
  final String? prenom;

  /// Le style du texte voisin.
  final TextStyle? style;

  /// L'espace au-dessus, pose seulement quand la ligne se montre.
  final double haut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CreneauChoisi? c = ref.watch(creneauChoisiProvider(eleveId)).value;
    if (c == null) return const SizedBox.shrink();
    fuseauxDesCreneaux(ref, <String>[?c.fuseau]);
    final String creneau = creneauDeuxHeures(c.creneaux, c.fuseau);
    final String? qui = prenom;
    return Padding(
      padding: EdgeInsets.only(top: haut),
      child: TexteSansCoupure(
        qui == null
            ? t.cy.creneauChoisi(creneau: creneau)
            : t.cy.creneauChoisiDe(prenom: qui, creneau: creneau),
        key: ValueKey<String>('creneau-choisi-$eleveId'),
        style: style,
      ),
    );
  }
}
