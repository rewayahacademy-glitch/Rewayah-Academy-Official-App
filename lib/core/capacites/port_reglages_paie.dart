// Les reglages de la paie que la direction fixe elle-meme (lot REGLAGES-PAIE,
// 11/12/2026). Aujourd'hui un seul : le minimum de versement des gains de
// remplacement (P5 du guide de l'enseignant, migration 20261211261000). Les
// seances de remplacement d'un enseignant s'additionnent ; elles lui sont
// versees quand leur total atteint ce minimum, sinon elles attendent le mois
// suivant. Le serveur garde la lecture et le geste (direction, compte
// valide) ; rien n'est calcule ici.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';
import 'capacite_indisponible.dart';

/// Un minimum deja fixe pour un mois a venir.
@immutable
class MinimumAVenir {
  /// Cree la ligne.
  const MinimumAVenir({required this.moisEffet, required this.montant});

  /// Le premier jour du mois a partir duquel il vaut.
  final DateTime moisEffet;

  /// Le minimum.
  final Montant montant;
}

/// Les reglages de la paie, lus par la direction.
@immutable
class ReglagesPaie {
  /// Cree les reglages.
  const ReglagesPaie({
    required this.moisCourant,
    required this.devise,
    required this.minimumEnVigueur,
    this.minimumDepuis,
    this.minimumsAVenir = const <MinimumAVenir>[],
  });

  /// Le premier jour du mois comptable en cours.
  final DateTime moisCourant;

  /// La devise de la paie du mois en cours.
  final String devise;

  /// Le minimum de versement des remplacements en vigueur ce mois (0 sans
  /// reglage : tout est verse chaque mois).
  final Montant minimumEnVigueur;

  /// Le mois depuis lequel il vaut ; `null` quand il n'a jamais ete fixe.
  final DateTime? minimumDepuis;

  /// Les minimums deja fixes pour un mois a venir, du plus proche au plus
  /// lointain.
  final List<MinimumAVenir> minimumsAVenir;
}

/// Les reglages du point de fin de seance que la direction change
/// (POINT-DE-SEANCE, `point_seance.*` dans `app_config` ; REGLAGES-PAIE
/// point 2, migration 20261211297100).
@immutable
class ReglagesPointSeance {
  /// Cree les reglages.
  const ReglagesPointSeance({
    required this.modifiableHeures,
    required this.aSuiviParSemaine,
    required this.tientLieuDeCahier,
  });

  /// Le delai, en heures, pendant lequel l'enseignant corrige un point
  /// envoye (1 a 168).
  final int modifiableHeures;

  /// Combien de fois par semaine et par etape un « A suivi » laisse par
  /// defaut compte pour une observation « Acquis » (0 a 7).
  final int aSuiviParSemaine;

  /// Vrai : une seance qui a son point n'attend plus son cahier.
  final bool tientLieuDeCahier;

  /// Les bornes du serveur.
  static const int heuresMin = 1;

  /// Une semaine au plus.
  static const int heuresMax = 168;

  /// Sept fois par semaine au plus.
  static const int parSemaineMax = 7;
}

/// La raison d'un refus du serveur, pour une phrase vraie a l'ecran.
enum RefusReglagePaie {
  /// Un mois passe (paie deja calculee) ou un montant hors bornes.
  valeur,

  /// La personne connectee n'est pas la direction.
  droit,
}

/// Un refus du serveur, distinct d'une coupure.
class ReglagePaieRefuse implements Exception {
  /// Cree le refus.
  const ReglagePaieRefuse(this.raison);

  /// La raison.
  final RefusReglagePaie raison;

  @override
  String toString() => 'ReglagePaieRefuse($raison)';
}

/// Les reglages de la paie, cote direction.
abstract interface class PortReglagesPaie {
  /// Les reglages en vigueur et a venir.
  Future<ReglagesPaie> lire();

  /// Fixe le minimum de versement des remplacements a [montantMineur] (unite
  /// mineure) a partir de [mois] (premier jour ; le mois en cours ou un mois
  /// a venir). Rejouer le meme geste rend le meme etat.
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  });

  /// Les reglages du point de fin de seance.
  Future<ReglagesPointSeance> lirePointSeance();

  /// Change les reglages du point de fin de seance ; rend ceux que le
  /// serveur a ecrits.
  Future<ReglagesPointSeance> fixerPointSeance(ReglagesPointSeance reglages);
}

/// **Aucune source serveur** (demonstration, tests) : le bloc n'est pas
/// montre.
class ReglagesPaieIndisponibles implements PortReglagesPaie {
  /// Cree l'implementation.
  const ReglagesPaieIndisponibles();

  static const CapaciteIndisponible _manque = CapaciteIndisponible(
    'REGLAGES-PAIE',
  );

  @override
  Future<ReglagesPaie> lire() => Future<ReglagesPaie>.error(_manque);

  @override
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  }) => Future<void>.error(_manque);

  @override
  Future<ReglagesPointSeance> lirePointSeance() =>
      Future<ReglagesPointSeance>.error(_manque);

  @override
  Future<ReglagesPointSeance> fixerPointSeance(ReglagesPointSeance reglages) =>
      Future<ReglagesPointSeance>.error(_manque);
}

/// Le port des reglages de la paie ; `main.dart` le branche sur Supabase.
final Provider<PortReglagesPaie> portReglagesPaieProvider =
    Provider<PortReglagesPaie>((Ref _) => const ReglagesPaieIndisponibles());

/// Les reglages lus, relus apres chaque geste.
final reglagesPaieProvider = FutureProvider.autoDispose<ReglagesPaie>(
  (Ref ref) => ref.watch(portReglagesPaieProvider).lire(),
);

/// Les reglages du point de fin de seance lus, relus apres chaque geste.
final reglagesPointSeanceProvider =
    FutureProvider.autoDispose<ReglagesPointSeance>(
      (Ref ref) => ref.watch(portReglagesPaieProvider).lirePointSeance(),
    );
