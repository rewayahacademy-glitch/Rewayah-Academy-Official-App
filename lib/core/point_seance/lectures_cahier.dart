// La derniere lecture de chaque cahier a faire, gardee dans le coffre de
// l'appareil : reseau coupe a la fin du cours, la page s'ouvre quand meme.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../theme/app_delais.dart';
import 'coffre_cahiers.dart';
import 'port_point_seance.dart';

/// Combien de lectures l'appareil garde, les plus recentes.
const int _maximum = 20;

/// Les lectures gardees de la personne connectee. Un coffre muet n'attend
/// jamais : la page se passe de lui.
class LecturesCahier {
  LecturesCahier._(this._rayon);

  final RayonGarde? _rayon;

  /// La derniere lecture de [seanceId], ou `null`.
  Future<PointSeance?> derniere(String seanceId) async {
    final Object? garde = (await _rayon?.lire().timeout(
      AppDelais.coffreAppareil,
      onTimeout: () => const <String, Object?>{},
    ))?[seanceId];
    return garde is Map ? PointSeance.depuisLecture(garde['lecture']) : null;
  }

  /// Garde [point] tant qu'il reste a envoyer ; l'oublie ensuite.
  Future<void> retenir(String seanceId, PointSeance? point) async {
    final RayonGarde? rayon = _rayon;
    if (rayon == null) return;
    if (point == null || !point.tenue || point.envoye || !point.peutEnvoyer) {
      await rayon.ecrire(seanceId, null);
      return;
    }
    await rayon.ecrire(seanceId, <String, Object?>{
      'le': DateTime.now().toUtc().toIso8601String(),
      // Le strict necessaire : ceux dont le point parle, par leur prenom. Les
      // absents se lisent au serveur.
      'lecture': switch (point.lecture) {
        final Map<String, Object?> lu => <String, Object?>{
          ...lu,
        }..remove('hors_point'),
        final Object? lu => lu,
      },
    });
    final List<MapEntry<String, Object?>> tout =
        (await rayon.lire()).entries.toList()
          ..sort((MapEntry<String, Object?> a, MapEntry<String, Object?> b) {
            String le(Object? v) => v is Map ? '${v['le']}' : '';
            return le(b.value).compareTo(le(a.value));
          });
    for (final MapEntry<String, Object?> e in tout.skip(_maximum)) {
      await rayon.ecrire(e.key, null);
    }
  }

  /// La personne se deconnecte : plus rien ne s'ecrit sur l'appareil.
  Future<void> fermer() async => _rayon?.fermer();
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
    unawaited(gardees.retenir(seanceId, point));
    return point;
  } on EchecPointSeance catch (e) {
    if (e.refus != RefusPoint.reseau) rethrow;
    final PointSeance? point = await garde();
    if (point == null) rethrow;
    return point;
  }
}
