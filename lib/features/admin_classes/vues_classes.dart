// Les morceaux de la page Classes qui se montrent plusieurs fois (liste,
// projection, apercu) : les pastilles de signaux et de phase, l'horaire.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_classes.dart';

/// Les signaux montres d'une ligne : [max] pastilles, puis « +n ».
class PastillesSignaux extends StatelessWidget {
  /// Cree les pastilles.
  const PastillesSignaux({required this.classe, this.max = 3, super.key});

  /// La ligne.
  final LigneClasse classe;

  /// Le nombre de pastilles montrees avant « +n ».
  final int max;

  @override
  Widget build(BuildContext context) {
    final List<SignalDit> tous = signauxDeClasse(classe);
    final List<SignalDit> vus = tous.take(max).toList();
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final SignalDit s in vus)
          StatusPill(libelle: s.libelle, ton: s.ton),
        if (tous.length > vus.length)
          Text(
            '+${tous.length - vus.length}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
      ],
    );
  }
}

/// La phase d'une classe, en pastille.
class PastillePhase extends StatelessWidget {
  /// Cree la pastille.
  const PastillePhase({required this.phase, super.key});

  /// La phase.
  final PhaseClasse phase;

  @override
  Widget build(BuildContext context) => StatusPill(
    libelle: libellePhaseClasse(phase),
    ton: tonPhaseClasse(phase),
  );
}

/// L'horaire d'une ligne, a l'heure de la personne, puis a celle de La Mecque :
/// une ligne par creneau. Une classe fermee n'en a plus.
String horaireDeClasse(LigneClasse c, Map<String, FuseauVu?> fuseaux) => c
    .creneaux
    .map(
      (CreneauLigneClasse k) => enTeteArabe(
        libelleCreneauLu(fuseaux, (
          jour: k.jour.clamp(1, 7),
          heure: k.heure,
          fuseau: c.fuseau,
        ), minute: k.minute),
      ),
    )
    .join('\n');

/// Les fuseaux d'une liste de lignes, lus pour la personne : a appeler dans
/// `build`.
Map<String, FuseauVu?> fuseauxDesLignes(
  WidgetRef ref,
  Iterable<LigneClasse> lignes,
) => fuseauxDesCreneaux(ref, lignes.map((LigneClasse c) => c.fuseau));
