// Rien d'autre n'est tire de la seance : ni indicateur, ni projection (la
// feuille n'en a pas besoin pour le signalement).

import 'package:flutter/widgets.dart';

import '../../core/enseignant/modeles_enseignant.dart';
import '../fiche_groupe/fiche_eleve_enseignant.dart';
import 'vue_seance.dart';

/// L'identifiant d'academie quand il est connu ; sinon (demonstration), le
/// prenom. [seanceId] : la seance, que le signalement emporte ; nul en
/// demonstration, ou aucune seance n'existe.
EleveFiche eleveFicheDepuisSeance(
  EleveSeance eleve,
  VueSeance vue, {
  String? seanceId,
  String? groupeId,
}) {
  final String id = eleve.id ?? eleve.prenom;
  return EleveFiche(
    membre: MembreSeance(
      studentId: id,
      identifiantImmuable: id,
      prenom: eleve.prenom,
    ),
    classe: vue.nomClasse,
    seanceId: seanceId,
    // La Classe de la seance : sans elle, la feuille ne peut rien envoyer
    // (`signalementDisponible`).
    groupeId: groupeId,
  );
}

/// Ouvre « Signaler un besoin » pour un eleve de la seance.
Future<void> signalerDepuisSeance(
  BuildContext context,
  EleveSeance eleve,
  VueSeance vue, {
  String? seanceId,
  String? groupeId,
}) => ouvrirSignalement(
  context,
  eleveFicheDepuisSeance(eleve, vue, seanceId: seanceId, groupeId: groupeId),
);
