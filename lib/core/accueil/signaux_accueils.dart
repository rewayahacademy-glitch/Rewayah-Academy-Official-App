// LUMIERE-ACCUEILS, points 3 et 4 (directeur, 09-10/11/2026 ; arbitrages du
// pilote du 10-11/11/2026) : les signaux de l'« Aujourd'hui » de l'enseignant
// et de l'accueil de la direction, **calcules uniquement depuis des etats que
// le serveur rend**. Aucune lumiere n'est deduite sur l'appareil : ces fonctions
// ne lisent ni l'horloge ni un role, seulement ce que les lectures ont rendu.
//
// Sources (lues par les ecrans, jamais ici) :
// * enseignant :
//   - remplacements : `offres_remplacement()` (DECISION-REMPLACEMENT) -> urgent ;
//   - eleves pas encore entres dans la seance en direct, seuil depasse :
//     `retard_en_direct(uuid)` par le port de H (`retardEnDirectProvider`,
//     LUMIERE 3, arbitrage du pilote du 11/11/2026) -> urgent. Un eleve entre
//     en retard est dans la salle : il n'allume rien. « Excusee » et les
//     derogations de la direction sont exclues par le serveur ;
//   - point ou cahier a remplir : `enseignant_a_terminer_page()` -> a preparer ;
//   - les messages sont hors de ce lot.
// * direction :
//   - signalement prioritaire : `signalements_ouverts_direction()`, gravite
//     urgente -> urgent ;
//   - incidents des 24 h et dossiers a valider : `indicateurs_direction()`
//     (H10-BIS) ; demandes a trancher : le nombre « a traiter » de la page
//     Demandes de creneaux -> a preparer.
//
// L'affichage de la lumiere (composant core `HaloLumiere`, a venir dans la
// 2a-bis de B) choisira le signal dominant : **une seule lumiere en mouvement
// par ecran**, la plus urgente ; les autres restent en lueur fixe ou en
// pastille et mot.
library;

import 'package:flutter/foundation.dart';

import '../admin/service_admin.dart';
import '../alertes/alerte.dart';
import '../widgets/halo_lumiere.dart';

/// Ce que signale une lumiere de l'« Aujourd'hui » de l'enseignant.
enum MotifEnseignant {
  /// Une ou plusieurs offres de remplacement.
  remplacement,

  /// Des eleves pas encore entres dans la seance en direct (LUMIERE 3).
  absents,

  /// Des cahiers de transmission a remplir.
  cahier,
}

/// Ce que signale une lumiere de l'accueil de la direction.
enum MotifDirection {
  /// Un signalement prioritaire (securite d'un enfant).
  signalement,

  /// Des seances en echec ou en absence sur les dernieres 24 heures.
  incidents,

  /// Des dossiers d'identite en attente de validation.
  dossiers,

  /// Des demandes en attente de decision.
  demandes,
}

/// Un signal : sa nature, son motif et le nombre que le serveur a rendu.
@immutable
class SignalAccueil<M extends Enum> {
  /// Cree un signal.
  const SignalAccueil({
    required this.nature,
    required this.motif,
    required this.nombre,
  });

  /// La lumiere du signal (rouge urgent, orange a preparer : `HaloLumiere`).
  final NatureHalo nature;

  /// Ce qu'il signale.
  final M motif;

  /// Le nombre rendu par le serveur (toujours au moins 1).
  final int nombre;

  @override
  bool operator ==(Object other) =>
      other is SignalAccueil<M> &&
      other.nature == nature &&
      other.motif == motif &&
      other.nombre == nombre;

  @override
  int get hashCode => Object.hash(nature, motif, nombre);

  @override
  String toString() => 'SignalAccueil(${nature.name}, ${motif.name}, $nombre)';
}

/// Les signaux de l'« Aujourd'hui » de l'enseignant, dans l'ordre de
/// priorite : les remplacements (urgent), les eleves pas encore entres dans
/// la seance en direct (urgent), puis le cahier (a preparer).
///
/// [elevesPasEntres] est le nombre de lignes rendues par `retard_en_direct`
/// pour la seance en direct ; une lecture illisible ou absente vaut 0.
List<SignalAccueil<MotifEnseignant>> signauxAujourdhui({
  required int offresRemplacement,
  required int cahiersARemplir,
  int elevesPasEntres = 0,
}) => <SignalAccueil<MotifEnseignant>>[
  if (offresRemplacement > 0)
    SignalAccueil<MotifEnseignant>(
      nature: NatureHalo.urgent,
      motif: MotifEnseignant.remplacement,
      nombre: offresRemplacement,
    ),
  if (elevesPasEntres > 0)
    SignalAccueil<MotifEnseignant>(
      nature: NatureHalo.urgent,
      motif: MotifEnseignant.absents,
      nombre: elevesPasEntres,
    ),
  if (cahiersARemplir > 0)
    SignalAccueil<MotifEnseignant>(
      nature: NatureHalo.aPreparer,
      motif: MotifEnseignant.cahier,
      nombre: cahiersARemplir,
    ),
];

/// Les signaux de l'accueil de la direction, dans l'ordre de priorite.
///
/// [alertes] est la liste rendue par `signalements_ouverts_direction()` (ou
/// `null` : illisible, aucun signal invente) ; seules les alertes de gravite
/// urgente allument le rouge. [indicateurs] est la ligne de
/// `indicateurs_direction()`, ou `null` quand elle n'est pas lisible.
///
/// [dossiersAffiches] est le nombre que la case « Dossiers a valider » montre
/// (les personnes de sa file, quand elle est lue) : la lumiere suit le chiffre
/// affiche, jamais un autre compte. Nul : le compteur serveur.
///
/// [demandes] est le nombre de « Demandes à trancher » (H10 : celui de la page
/// qu'elle ouvre) ; nul, il n'allume rien.
List<SignalAccueil<MotifDirection>> signauxDirection({
  required List<Alerte>? alertes,
  required IndicateursAdmin? indicateurs,
  int? dossiersAffiches,
  int? demandes,
}) {
  final int prioritaires = <Alerte>[...?alertes]
      .where((Alerte a) => a.gravite == GraviteAlerte.urgent)
      .length;
  final IndicateursAdmin? i = indicateurs;
  return <SignalAccueil<MotifDirection>>[
    if (prioritaires > 0)
      SignalAccueil<MotifDirection>(
        nature: NatureHalo.urgent,
        motif: MotifDirection.signalement,
        nombre: prioritaires,
      ),
    if (i != null && i.incidents24h > 0)
      SignalAccueil<MotifDirection>(
        nature: NatureHalo.aPreparer,
        motif: MotifDirection.incidents,
        nombre: i.incidents24h,
      ),
    if (i != null && (dossiersAffiches ?? i.dossiersAValider) > 0)
      SignalAccueil<MotifDirection>(
        nature: NatureHalo.aPreparer,
        motif: MotifDirection.dossiers,
        nombre: dossiersAffiches ?? i.dossiersAValider,
      ),
    if (demandes != null && demandes > 0)
      SignalAccueil<MotifDirection>(
        nature: NatureHalo.aPreparer,
        motif: MotifDirection.demandes,
        nombre: demandes,
      ),
  ];
}

/// Le signal qui porte la seule lumiere en mouvement de l'ecran : le premier
/// de la liste (elle est deja dans l'ordre de priorite), ou `null`.
SignalAccueil<M>? signalDominant<M extends Enum>(
  List<SignalAccueil<M>> signaux,
) => signaux.isEmpty ? null : signaux.first;
