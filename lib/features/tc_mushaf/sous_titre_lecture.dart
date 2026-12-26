import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_typography.dart';

/// Sous le titre d'un document ouvert : avec qui on lit (« Avec Aïcha »), puis ou
/// l'on est. La meme dans un livre et dans le Coran : un parent voit pour qui la
/// page avance. Une ligne, toujours, pour que la page ne bouge pas quand on la
/// tourne (pilote, 25/12/2026) ; rien a dire : aucune ligne.
class SousTitreDeLecture extends ConsumerWidget {
  /// Cree le sous-titre.
  const SousTitreDeLecture({
    required this.enfant,
    this.lieux = const <String>[],
    this.annonce = false,
    super.key,
  });

  /// L'enfant avec qui un parent lit ; `null` : la personne connectee. Il se
  /// nomme des que le compte l'a fait.
  final String? enfant;

  /// Ou l'on est, du plus complet au plus court : la ligne montre le premier qui
  /// y tient, le lecteur d'ecran lit le plus complet. Un lieu vide garde sa
  /// ligne : la page n'est pas encore lue.
  final List<String> lieux;

  /// Vrai : la lecture d'ecran dit chaque page tournee. La rangee sous la page le
  /// fait, quand elle est la.
  final bool annonce;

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
    final String avec = prenom.isEmpty
        ? ''
        : t.eleve.accueil.avec(prenom: prenom);
    final List<String> textes = <String>[
      for (final String lieu in lieux)
        <String>[
          if (avec.isNotEmpty) avec,
          if (lieu.isNotEmpty) lieu,
        ].join(entre),
      if (avec.isNotEmpty) avec,
    ];
    if (textes.isEmpty) return const SizedBox.shrink();
    final TextStyle style = AppPalette.of(context).inkMuted.applyTo(
      AppTypography.tabulaire(
        Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
      ),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final TextScaler echelle = MediaQuery.textScalerOf(context);
        // Ses espaces rendus insecables, le texte se mesure comme un seul mot.
        bool tient(String texte) =>
            largeurMotLePlusLong(
              context,
              texte.replaceAll(' ', '\u00A0'),
              style,
              echelle,
            ) <=
            c.maxWidth;
        return Semantics(
          label: textes.first,
          liveRegion: annonce,
          excludeSemantics: true,
          // La hauteur d'une ligne, meme quand un nom long se reduit un peu.
          child: SizedBox(
            height: echelle.scale(style.fontSize!) * style.height!,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TexteSansCoupure(
                textes.firstWhere(tient, orElse: () => textes.last),
                maxLignes: 1,
                plancher: echelleMinimaleLisible,
                lignesAbrege: 1,
                style: style,
              ),
            ),
          ),
        );
      },
    );
  }
}
