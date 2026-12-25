// La derniere lecture de chaque cahier a faire, gardee dans le coffre de
// l'appareil : reseau coupe a la fin du cours, la page s'ouvre quand meme.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import 'coffre_cahiers.dart';
import 'port_point_seance.dart';

/// Combien de lectures l'appareil garde, les plus recentes.
const int _maximum = 20;

/// Les lectures gardees de la personne connectee.
class LecturesCahier {
  LecturesCahier._(this._rayon);

  final RayonGarde? _rayon;
  Map<String, Object?>? _tout;

  Future<Map<String, Object?>> _lire() async =>
      _tout ??= await _rayon?.lire() ?? <String, Object?>{};

  /// La derniere lecture de [seanceId], ou `null`.
  Future<PointSeance?> derniere(String seanceId) async =>
      PointSeance.depuisLecture((await _lire())[seanceId]);

  /// Garde [point] tant qu'il reste a envoyer ; l'oublie ensuite.
  Future<void> retenir(String seanceId, PointSeance? point) async {
    final Map<String, Object?> tout = await _lire();
    final bool avant = tout.remove(seanceId) != null;
    if (point != null && point.tenue && !point.envoye && point.peutEnvoyer) {
      tout[seanceId] = point.lecture;
      while (tout.length > _maximum) {
        tout.remove(tout.keys.first);
      }
    } else if (!avant) {
      return;
    }
    await _rayon?.ecrire(Map<String, Object?>.of(tout));
  }
}

/// Les lectures gardees ; un autre compte repart de rien.
final Provider<LecturesCahier> lecturesCahierProvider =
    Provider<LecturesCahier>((Ref ref) {
      final String? profil = ref.watch(
        sessionProvider.select((SessionState s) => s.profileId),
      );
      return LecturesCahier._(
        profil == null
            ? null
            : RayonGarde(
                ref.watch(coffreCahiersProvider),
                profil,
                RayonCahier.lectures,
              ),
      );
    });

/// Lit la page de [seanceId] au serveur ; quand il ne repond pas, rend la
/// derniere lecture gardee, relue au retour du reseau.
Future<PointSeance?> lirePointGarde(
  Ref ref,
  PortPointSeance port,
  String seanceId,
) async {
  final LecturesCahier gardees = ref.watch(lecturesCahierProvider);
  bool attend = false;
  Future<PointSeance?> garde() async {
    final PointSeance? point = await gardees.derniere(seanceId);
    // Rien de garde : la page dit qu'elle attend, et s'ouvre seule au retour.
    if (ref.mounted && !attend) {
      attend = true;
      ref.listen<AsyncValue<bool>>(horsLigneProvider, (
        AsyncValue<bool>? avant,
        AsyncValue<bool> apres,
      ) {
        if ((avant?.value ?? false) && !(apres.value ?? false)) {
          ref.invalidateSelf();
        }
      });
    }
    return point;
  }

  // Sans reseau connu, la lecture gardee s'ouvre sans attendre une panne.
  if (ref.read(horsLigneProvider).value ?? false) {
    final PointSeance? point = await garde();
    if (point != null) return point;
  }
  try {
    final PointSeance? point = await port.lire(seanceId);
    await gardees.retenir(seanceId, point);
    return point;
  } on EchecPointSeance catch (e) {
    if (e.refus != RefusPoint.reseau) rethrow;
    final PointSeance? point = await garde();
    if (point == null) rethrow;
    return point;
  }
}
