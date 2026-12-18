// MANQUES-GESTES (14/12/2026) : un faux de la relance de la famille
// (`relance_manques_eleve`, `relancer_famille_manques`). Donnees fictives.
import 'dart:async';

import 'package:rewayah_academy/core/gestion_eleves/corrections_dossier.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// Rend [fiche] a la lecture ; retient chaque relance ; refuse avec
/// [refus] si non nul, sinon rend `notifies`.
class FauxRelanceFamille implements PortRelanceFamille {
  /// Cree le faux.
  FauxRelanceFamille({
    this.fiche = const FicheRelance(
      manques: <ManqueFamille>[ManqueFamille.photo, ManqueFamille.dossier],
      peutRelancer: true,
    ),
    this.refus,
    this.notifies = 1,
  });

  /// Ce que la lecture rend.
  FicheRelance fiche;

  /// Le code d'un refus du serveur, ou `null`.
  final String? refus;

  /// Les personnes prevenues rendues par un geste fait.
  final int notifies;

  /// Les eleves relances, dans l'ordre.
  final List<String> relances = <String>[];

  /// H11-TER : le serveur n'a pas encore repondu a « Relancer » tant que
  /// l'accord attend.
  Completer<void>? accord;

  @override
  Future<FicheRelance> lire(String eleveId) async => fiche;

  @override
  Future<ReponseGeste> relancer(String eleveId, {required String cle}) async {
    relances.add(eleveId);
    await accord?.future;
    if (refus case final String code) throw GesteRefuse(code);
    fiche = FicheRelance(
      manques: fiche.manques,
      derniere: (par: 'Amina K.', le: DateTime.utc(2026, 12, 14, 9)),
      aujourdhui: true,
      raison: RaisonRelance.dejaRelanceeAujourdhui,
    );
    return ReponseGeste(
      ok: true,
      code: 'fait',
      donnees: <String, Object?>{'notifies': notifies},
    );
  }
}
