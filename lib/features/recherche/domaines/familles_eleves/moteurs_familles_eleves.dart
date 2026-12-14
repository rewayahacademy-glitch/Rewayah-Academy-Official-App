import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/capacites/port_acces_foyer.dart';
import '../../../../core/capacites/port_classes_foyer.dart';
import '../../../../core/gestion_eleves/port_eleves.dart';
import '../../../../core/recherche/port_recherche.dart';
import 'moteur_personnes.dart';
import 'port_resolution_ra.dart';

/// Les moteurs du domaine « familles, eleves et identifiant RA exact »
/// (RECH-D2), branches sur les ports que l'application lit deja et sur le
/// port de resolution d'un RA exact.
///
/// **A ne poser que dans une demonstration ou une fois le serveur la** :
/// `moteursRechercheProvider` reste vide en production. Aucun registre local
/// d'identifiants n'existe.
///
/// [sourcesReelles] (production, LOT 3B ligne 49) : la direction cherche
/// aussi par nom, telephone, e-mail et matricule, par `lister_eleves`.
List<MoteurRechercheDomaine> moteursFamillesEleves(
  Ref ref, {
  bool sourcesReelles = false,
}) => <MoteurRechercheDomaine>[
  MoteurPersonnesFoyer(
    foyer: ref.watch(portAccesFoyerProvider),
    classes: ref.watch(portClassesFoyerProvider),
    resolutionRa: ref.watch(portResolutionRaProvider),
    elevesDirection: sourcesReelles ? () => ref.read(portElevesProvider) : null,
  ),
];
