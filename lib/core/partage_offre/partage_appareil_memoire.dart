import 'dart:typed_data';

import '../telephone/telephone_android.dart';
import 'port_partage_offre.dart';

/// Ailleurs que dans un navigateur ou sur Android : aucun menu de partage. Le
/// bouton « Partager » n'est pas rendu ; l'image s'enregistre et le lien se
/// copie.
class PartageNonPropose implements PortPartageOffre {
  /// Cree le port.
  const PartageNonPropose();

  @override
  NiveauPartage get niveau => NiveauPartage.aucun;

  @override
  Future<IssuePartage> partager({
    required Uint8List png,
    required String nomFichier,
    required String titre,
    required String texte,
    required Uri? lien,
  }) => Future<IssuePartage>.error(const PartageImpossible());
}

/// Le menu de partage d'Android, avec l'image et son texte.
///
/// Android ne dit pas si la personne a ferme le menu sans choisir : l'issue est
/// [IssuePartage.partage] des qu'il s'est ouvert.
class PartageAndroid implements PortPartageOffre {
  /// Cree le port.
  const PartageAndroid();

  @override
  NiveauPartage get niveau => NiveauPartage.image;

  @override
  Future<IssuePartage> partager({
    required Uint8List png,
    required String nomFichier,
    required String titre,
    required String texte,
    required Uri? lien,
  }) async {
    final bool ouvert = await TelephoneAndroid.partager(
      png: png,
      nom: nomFichier,
      texte: lien == null ? texte : texteAvecLien(texte, lien),
    );
    if (!ouvert) throw const PartageImpossible();
    return IssuePartage.partage;
  }
}

/// Le port de cette plateforme.
PortPartageOffre partageAppareil() =>
    TelephoneAndroid.ici ? const PartageAndroid() : const PartageNonPropose();
