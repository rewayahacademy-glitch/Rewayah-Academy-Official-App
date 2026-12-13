// FLUIDITE-REACTIVITE (lot 2, ligne 53 de la carte des consequences,
// 13/12/2026) : le signal « un geste de la gestion des eleves a abouti ».
//
// Leger expres : aucun import d'ecran. Les adaptateurs qui parlent au serveur
// (`appelerGeste`, et les gestes qui ne passent pas par lui) l'emettent sans
// avoir de `Ref` ; le relais monte par l'application (`relaisGestesProvider`,
// `apres_geste.dart`) le recoit et relit, en un seul endroit, toutes les
// listes et tous les compteurs concernes.
library;

import 'package:flutter/foundation.dart';

/// Le nombre de gestes aboutis depuis le lancement : chaque geste l'avance.
final ValueNotifier<int> gestesAboutis = ValueNotifier<int>(0);

/// Dit qu'un geste de la gestion des eleves a abouti (le serveur l'a accepte,
/// ou l'a deja fait). A appeler APRES la reponse, jamais avant.
void signalerGeste() => gestesAboutis.value++;
