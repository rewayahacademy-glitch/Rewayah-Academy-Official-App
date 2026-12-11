import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'garde_fermeture_natif.dart'
    if (dart.library.js_interop) 'garde_fermeture_web.dart'
    as plateforme;

/// SORTIE-SALLE (directeur, 11/11/2026) : fermer ou recharger l'onglet
/// pendant une seance coupe l'appel sans rien dire. Tant qu'un appel est en
/// cours, le navigateur pose donc **sa propre** question de confirmation
/// (`beforeunload`) ; rien d'autre (aucun texte a nous : les navigateurs
/// l'ignorent). Hors navigateur, rien ne se passe.
///
/// La garde suit le controleur de session (`controleurSessionProvider`) :
/// armee quand il tient un appel, desarmee des qu'il le rend (Quitter, fin
/// de seance par le serveur, lien perdu pour de bon). Elle ne depend donc
/// pas de l'ecran de la salle, qui peut etre reduit pendant l'appel.
///
/// Invariant (C6-CHARGEMENT) : seule question `beforeunload` de l'application, sinon l'ecran de mise a jour peut enfermer la personne ; verifie par `test/core/invariant_beforeunload_test.dart`.
abstract final class GardeFermeture {
  static StreamSubscription<bool>? _suivi;
  static bool _armee = false;

  /// Vrai quand la question du navigateur est armee.
  static bool get armee => _armee;

  /// C6-CHARGEMENT (03/12/2026) : previent quand la garde s'arme ou se
  /// desarme ; l'avis de nouvelle version se relit alors (aucune mise a jour
  /// pendant un appel, salle reduite comprise).
  static final ValueNotifier<bool> suivi = ValueNotifier<bool>(false);

  /// Suit [appelEnCours] a partir de [initial] ; remplace un suivi
  /// precedent (une seule garde pour l'application).
  static void suivre(Stream<bool> appelEnCours, {required bool initial}) {
    unawaited(_suivi?.cancel());
    _suivi = appelEnCours.listen(_poser);
    _poser(initial);
  }

  static void _poser(bool appel) {
    if (appel == _armee) return;
    _armee = appel;
    plateforme.poserGardeFermeture(armee: appel);
    _annoncer(appel);
  }

  /// C7-BUGS 1 (reprise du 11/12/2026) : `SallePage.initState` arme la garde
  /// en pleine construction, et ceux qui ecoutent [suivi] (l'avis de version,
  /// pose sous le routeur) se reconstruisent : « setState() called during
  /// build ». La mention est donc rangee apres l'image quand une construction
  /// est en cours ; [armee] et le navigateur, eux, changent tout de suite.
  static void _annoncer(bool appel) {
    SchedulerPhase phase;
    try {
      phase = SchedulerBinding.instance.schedulerPhase;
    } on Object {
      suivi.value = appel;
      return;
    }
    if (phase != SchedulerPhase.persistentCallbacks) {
      suivi.value = appel;
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      suivi.value = _armee;
    });
  }

  /// Desarme et oublie le suivi (tests).
  @visibleForTesting
  static void remettre() {
    unawaited(_suivi?.cancel());
    _suivi = null;
    _poser(false);
  }
}
