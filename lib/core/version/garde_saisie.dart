import 'dart:async';

import 'package:flutter/foundation.dart';

/// C6-CHARGEMENT, revue finale (04/12/2026) : une saisie qu'un rechargement
/// perdrait est ouverte (le cahier de transmission, base de la paie de
/// l'enseignant). La page qui la porte arme la garde tant qu'elle est montee
/// ([armer], puis la fonction rendue a sa sortie) ; l'avis de nouvelle
/// version ne se montre pas et la mise a jour au retour ne se fait pas
/// (`seanceEnCours`).
///
/// Une garde posee par la page, et non lue dans l'adresse : ouvert par
/// `GoRouter.push` depuis la Journee, le cahier laisse l'adresse de base
/// (`/enseignant/journee`) dans la configuration du routeur.
abstract final class GardeSaisie {
  static int _ouvertes = 0;

  /// Vrai tant qu'au moins une saisie gardee est ouverte.
  static bool get armee => _ouvertes > 0;

  /// Previent quand la garde s'arme ou se desarme. La notification part
  /// apres l'image en cours : la garde s'arme dans `initState` et se desarme
  /// dans `dispose`, ou aucun widget ne peut se reconstruire.
  static final ValueNotifier<bool> suivi = ValueNotifier<bool>(false);

  /// Arme la garde ; rend de quoi la desarmer (une seule fois).
  static void Function() armer() {
    _ouvertes++;
    _prevenir();
    bool rendue = false;
    return () {
      if (rendue) return;
      rendue = true;
      _ouvertes--;
      _prevenir();
    };
  }

  static void _prevenir() =>
      scheduleMicrotask(() => suivi.value = _ouvertes > 0);

  /// Oublie toute saisie ouverte (tests).
  @visibleForTesting
  static void remettre() {
    _ouvertes = 0;
    suivi.value = false;
  }
}
