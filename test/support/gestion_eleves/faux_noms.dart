import 'dart:async';

import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_noms.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// Un faux des noms a verifier.
class FauxNomsAVerifier implements PortNomsAVerifier {
  /// Cree le faux.
  FauxNomsAVerifier([this.lignes = const <LigneNomAVerifier>[]]);

  /// Les lignes servies.
  List<LigneNomAVerifier> lignes;

  /// Fige la lecture tant qu'elle n'est pas completee.
  Completer<void>? retenue;

  /// Une erreur a lever a la lecture.
  Exception? erreurLecture;

  /// Le refus a lever au geste.
  Exception? refus;

  /// Les corrections recues : profil, prenom, nom, motif, cle.
  final List<Map<String, String>> corrections = <Map<String, String>>[];

  @override
  Future<PageCurseur<LigneNomAVerifier>> lister({
    String? curseur,
    int taille = 50,
  }) async {
    await retenue?.future;
    if (erreurLecture != null) throw erreurLecture!;
    final int debut = int.tryParse(curseur ?? '') ?? 0;
    final List<LigneNomAVerifier> page = lignes
        .skip(debut)
        .take(taille)
        .toList(growable: false);
    final int suite = debut + page.length;
    return PageCurseur<LigneNomAVerifier>(
      lignes: page,
      total: lignes.length,
      suivant: suite < lignes.length ? '$suite' : null,
      taille: taille,
    );
  }

  @override
  Future<ReponseGeste> corriger({
    required String profil,
    required String prenom,
    required String nom,
    required String motif,
    required String cle,
  }) async {
    if (refus != null) throw refus!;
    corrections.add(<String, String>{
      'profil': profil,
      'prenom': prenom,
      'nom': nom,
      'motif': motif,
      'cle': cle,
    });
    return const ReponseGeste(ok: true, code: 'fait');
  }
}
