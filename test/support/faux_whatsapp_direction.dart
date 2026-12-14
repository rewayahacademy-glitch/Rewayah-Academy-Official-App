// LOT 5A (14/12/2026) : la fiche WhatsApp que rend le serveur, fixee pour un
// test ou une capture (le composant `LigneWhatsappDirection`).
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// Une source WhatsApp qui rend toujours [fiche] ; les gestes reussissent.
class FauxWhatsappDirection implements PortWhatsappDirection {
  /// Cree la source.
  FauxWhatsappDirection(this.fiche, {this.notifies = 1});

  /// La fiche rendue.
  final FicheWhatsapp fiche;

  /// Le nombre de tuteurs prevenus par « Demander le numero ».
  final int notifies;

  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async => fiche;

  @override
  Future<ReponseGeste> demander(
    String candidatureId, {
    required String cle,
  }) async => ReponseGeste(
    ok: true,
    code: 'fait',
    donnees: <String, Object?>{'notifies': notifies},
  );

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) async => const ReponseGeste(ok: true, code: 'fait');
}
