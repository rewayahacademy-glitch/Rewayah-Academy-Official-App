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
  // Une duree, en minutes ou en heures entieres selon le reglage.
  Widget? duree(
    String cle,
    String titre,
    String aide, {
    required int min,
    required int max,
    required List<int> proposees,
    bool heures = false,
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
              heures
                  ? r.bornesHeures(min: '$min', max: '$max')
                  : r.bornes(min: '$min', max: '$max'),
            ),
            affichage: (int v) => dureeMinutes(heures ? v * 60 : v),
            champValeur: t.admin.regles.champValeur,
            envoyer: t.admin.regles.envoyer,
            valeurInvalide: t.admin.regles.valeurInvalide,
            erreurEcriture: erreurEcriture,
            onEcrit: onEcrit,
          );
  }

  Widget? ouiNon(String cle, String titre, String aide) =>
      switch (valeurs[cle]?.versBooleen) {
        null => null,
        final bool valeur => ConfigLigneBooleenne(
          key: ValueKey<String>('reglage-$cle'),
          titre: titre,
          description: aide,
          cle: cle,
          valeur: valeur,
          erreurEcriture: erreurEcriture,
          onEcrit: onEcrit,
        ),
      };

  return <Widget>[
    ?ouiNon(clePlacementAvis, r.avis, r.avisAide),
    ?ouiNon(clePlacementAvisReunion, r.avisReunion, r.avisReunionAide),
    ?ouiNon(clePlacementAutomatique, r.automatique, r.automatiqueAide),
    ?duree(
      clePlacementDelai,
      r.delai,
      r.delaiAide,
      min: 1,
      max: 336,
      proposees: const <int>[12, 24, 48, 72],
      heures: true,
    ),
    ?duree(
      clePlacementReponse,
      r.reponse,
      r.reponseAide,
      min: 1,
      max: 168,
      proposees: const <int>[6, 12, 24, 48],
      heures: true,
    ),
    ?duree(
      clePlacementAttente,
      r.longue,
      r.longueAide,
      min: 5,
      max: 180,
      proposees: const <int>[15, 30, 45, 60],
    ),
    ?duree(
      clePlacementJournee,
      r.journee,
      r.journeeAide,
      min: 60,
      max: 720,
      proposees: const <int>[180, 240, 360, 480],
    ),
    ?duree(
      clePlacementEcart,
      r.ecart,
      r.ecartAide,
      min: 15,
      max: 720,
      proposees: const <int>[60, 120, 240, 360],
    ),
  ];
}
