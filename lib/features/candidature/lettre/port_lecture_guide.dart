// C4 CANDIDATS (directeur, 03/12/2026 : « le guide est caché ») : le contrat
// de l'état de lecture du guide de l'enseignant (« Lu » / « Pas encore lu »).
//
// Le serveur seul décide : `public.guide_lecture_etat()` rend l'état du compte
// connecté, `public.marquer_guide_lu()` le pose quand le guide s'ouvre
// (migration `20261210213000_c4_guide_lectures.sql`). Une ouverture n'est
// comptée que si le serveur rend le guide à ce compte (`lire_lettre_candidats`).
//
// Formes JSON, à la lettre :
//   guide_lecture_etat : {"lu": true, "premiere_lecture": "2026-12-03T..."}
//                        {"lu": false, "premiere_lecture": null}
//   marquer_guide_lu   : {"lu": true, "premiere_lecture": "..."}
//                        {"lu": false, "raison": "acces"}
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/capacites/capacite_indisponible.dart';

/// La dépendance que nomme la capacité indisponible.
const String dependanceLectureGuide = 'C4-GUIDE-LECTURES';

/// L'état de lecture du guide pour le compte connecté.
class EtatLectureGuide {
  /// Crée l'état.
  const EtatLectureGuide({required this.lu, this.premiereLecture});

  /// Lit la réponse du serveur ; une forme inattendue lève une
  /// [FormatException].
  factory EtatLectureGuide.depuisJson(Map<String, dynamic> brut) {
    final Object? lu = brut['lu'];
    if (lu is! bool) {
      throw const FormatException('guide : « lu » attendu');
    }
    final Object? premiere = brut['premiere_lecture'];
    return EtatLectureGuide(
      lu: lu,
      premiereLecture: premiere is String ? DateTime.tryParse(premiere) : null,
    );
  }

  /// Vrai quand le guide a été ouvert au moins une fois.
  final bool lu;

  /// La première ouverture, quand elle est connue.
  final DateTime? premiereLecture;
}

/// Le port de l'état de lecture du guide.
abstract interface class PortLectureGuide {
  /// L'état du compte connecté.
  Future<EtatLectureGuide> etat();

  /// Compte une ouverture du guide ; rend l'état qui en résulte.
  Future<EtatLectureGuide> marquerLu();
}

/// Tant que l'adaptateur n'est pas branché : capacité indisponible.
class PortLectureGuideIndisponible implements PortLectureGuide {
  /// Crée le port.
  const PortLectureGuideIndisponible();

  @override
  Future<EtatLectureGuide> etat() => Future<EtatLectureGuide>.error(
    const CapaciteIndisponible(dependanceLectureGuide),
  );

  @override
  Future<EtatLectureGuide> marquerLu() => Future<EtatLectureGuide>.error(
    const CapaciteIndisponible(dependanceLectureGuide),
  );
}

/// Le port en service ; l'adaptateur Supabase remplace la valeur par défaut.
final Provider<PortLectureGuide> portLectureGuideProvider =
    Provider<PortLectureGuide>((Ref _) => const PortLectureGuideIndisponible());

/// L'état de lecture du guide, une lecture par écran (consigne 29).
final FutureProvider<EtatLectureGuide> etatLectureGuideProvider =
    FutureProvider.autoDispose<EtatLectureGuide>(
      (Ref ref) => ref.watch(portLectureGuideProvider).etat(),
      retry: (int retryCount, Object error) => null,
    );
