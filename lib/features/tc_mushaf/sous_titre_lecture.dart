import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_typography.dart';

/// Sous le titre d'un document ouvert : avec qui on lit (« Avec Aïcha »), puis ou
/// l'on est. La meme dans un livre et dans le Coran : un parent voit pour qui la
/// page avance. Rien a dire : aucune ligne.
class SousTitreDeLecture extends ConsumerWidget {
  /// Cree le sous-titre.
  const SousTitreDeLecture({required this.enfant, this.lieu = '', super.key});

  /// L'enfant avec qui un parent lit ; `null` : la personne connectee. Il se
  /// nomme des que le compte l'a fait.
  final String? enfant;

  /// Ou l'on est.
  final String lieu;

  /// Entre avec qui l'on lit et ou l'on est.
  static const String entre = ' · ';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? enfant = this.enfant;
    final String prenom = enfant == null
        ? ''
        : ref.watch(
            carnetLectureProvider.select(
              (CarnetLecture c) => c.de(enfant).prenom,
            ),
          );
    final String texte = <String>[
      if (prenom.isNotEmpty) t.eleve.accueil.avec(prenom: prenom),
      if (lieu.isNotEmpty) lieu,
    ].join(entre);
    if (texte.isEmpty) return const SizedBox.shrink();
    return TexteSansCoupure(
      texte,
      maxLignes: 2,
      style: AppPalette.of(context).inkMuted.applyTo(
        AppTypography.tabulaire(
          Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
        ),
      ),
    );
  }
}
