/// « Classes et placement » : ce que la direction regle pour placer un eleve.
/// Les bornes sont celles du serveur (`app_config_placement_bornes`).
library;

import 'package:flutter/widgets.dart';

import '../../core/admin/config_edition.dart';
import '../../core/admin/service_configuration.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../placer/phrases_placer.dart' show dureeMinutes;

/// Les lignes des reglages que le serveur rend ; une cle absente (serveur
/// d'avant) n'a pas de ligne.
List<Widget> lignesReglagesPlacement({
  required Map<String, ValeurConfig> valeurs,
  required String Function(String message) erreurEcriture,
  required VoidCallback onEcrit,
}) {
  final r = t.placer.reglages;
  Widget? minutes(
    String cle,
    String titre,
    String aide, {
    required int min,
    required int max,
    required List<int> proposees,
  }) {
    final int? valeur = valeurs[cle]?.versEntier;
    return valeur == null
        ? null
        : ConfigLigneEntiere(
            key: ValueKey<String>('reglage-$cle'),
            titre: titre,
            description: aide,
            cle: cle,
            valeur: valeur,
            min: min,
            max: max,
            proposition: ReglageEntierPropose(proposees: proposees, max: max),
            aideBornes: LibellesGroupe.insecable(
              r.bornes(min: '$min', max: '$max'),
            ),
            affichage: dureeMinutes,
            champValeur: t.admin.regles.champValeur,
            envoyer: t.admin.regles.envoyer,
            valeurInvalide: t.admin.regles.valeurInvalide,
            erreurEcriture: erreurEcriture,
            onEcrit: onEcrit,
          );
  }

  final bool? avis = valeurs[clePlacementAvis]?.versBooleen;
  return <Widget>[
    if (avis != null)
      ConfigLigneBooleenne(
        key: const ValueKey<String>('reglage-$clePlacementAvis'),
        titre: r.avis,
        description: r.avisAide,
        cle: clePlacementAvis,
        valeur: avis,
        erreurEcriture: erreurEcriture,
        onEcrit: onEcrit,
      ),
    ?minutes(
      clePlacementAttente,
      r.longue,
      r.longueAide,
      min: 5,
      max: 180,
      proposees: const <int>[15, 30, 45, 60],
    ),
    ?minutes(
      clePlacementJournee,
      r.journee,
      r.journeeAide,
      min: 60,
      max: 720,
      proposees: const <int>[180, 240, 360, 480],
    ),
    ?minutes(
      clePlacementEcart,
      r.ecart,
      r.ecartAide,
      min: 15,
      max: 720,
      proposees: const <int>[60, 120, 240, 360],
    ),
  ];
}
