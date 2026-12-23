import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';

/// Le serveur dit toujours le meme etat de l'enseignant.
class FaussePresenceEnseignant implements PortSalleAttente {
  /// Cree la reponse.
  const FaussePresenceEnseignant({required this.present});

  /// L'enseignant est dans la salle.
  final bool present;

  @override
  Future<EtatAttenteSalle> lire(String seanceId) async => EtatAttenteSalle(
    situation: SituationAttente.attenteTitulaire,
    enseignantPresent: present,
    enseignantVenu: present,
  );
}
