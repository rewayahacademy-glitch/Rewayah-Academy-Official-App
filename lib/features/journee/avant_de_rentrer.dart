// Ce que l'enseignant relit avant d'entrer : ou la Classe reprend, et combien
// d'eleves il attend. Le meme bloc sur la carte d'Aujourd'hui et sur la page «
// Avant la classe » : une seule facon de le dire.

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/setting_row.dart';
import '../fiche_groupe/preparation_seance.dart' show PreparationSeance;

/// Combien d'eleves, au singulier ou au pluriel.
String effectifLisible(int nombre) => nombre == 1
    ? t.enseignant.journee.effectifUn
    : t.enseignant.journee.effectif(nombre: nombre);

/// Ce que la preparation dit de la prochaine seance, en lignes (position de
/// reprise, support prevu, objectif), ou `null` quand rien n'est renseigne :
/// un bloc sans contenu ne se rend pas.
String? textePrevu(PreparationSeance preparation) {
  final List<String> lignes = <String>[
    if (preparation.positionReprise?.trim().isNotEmpty ?? false)
      preparation.positionReprise!.trim()
    else if (preparation.pageReprise != null)
      t.cahierC1.onReprendPage(page: preparation.pageReprise!),
    if (preparation.supportPrevu?.trim().isNotEmpty ?? false)
      preparation.supportPrevu!.trim(),
    if (preparation.objectif?.trim().isNotEmpty ?? false)
      preparation.objectif!.trim(),
  ];
  return lignes.isEmpty ? null : lignes.join('\n');
}

/// « Avant de rentrer » : ce qu'il faut savoir avant d'entrer en salle, avec
/// seulement ce que le serveur sait (ce qui est prevu, les eleves attendus).
/// Pleine largeur de la carte, une ligne par chose (icone, titre, precision)
/// separees par un filet fin (maquette Aujourd'hui). Le test de la camera et du
/// micro attend le lot C1 : aucune ligne n'est inventee a sa place.
class AvantDeRentrer extends StatelessWidget {
  /// Cree le bloc.
  const AvantDeRentrer({required this.effectif, this.prevu, super.key});

  /// Combien d'eleves sont attendus, en mots ([effectifLisible]).
  final String effectif;

  /// Ou la Classe reprend ([textePrevu]), ou `null`.
  final String? prevu;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Column(
      key: const ValueKey<String>('journee-avant-de-rentrer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            t.enseignant.journee.avantDeRentrer,
            style: palette.inkStrong.applyTo(
              textes.titleSmall ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vSm,
        if (prevu != null) ...<Widget>[
          _information(
            t.enseignant.journee.cePrevu,
            prevu!,
            AppIcons.objectifs,
          ),
          Ecart.vSm,
          const FiletCarte(),
          Ecart.vSm,
        ],
        _information(t.enseignant.journee.eleves, effectif, AppIcons.eleves),
      ],
    );
  }

  /// Une ligne a lire, sans aucun geste : le lecteur d'ecran la dit, sans
  /// l'annoncer comme une commande grisee.
  Widget _information(String titre, String detail, AppIcon icone) => Semantics(
    label: '$titre, $detail',
    excludeSemantics: true,
    child: SettingRow(
      nue: true,
      icon: icone,
      title: titre,
      description: detail,
    ),
  );
}
