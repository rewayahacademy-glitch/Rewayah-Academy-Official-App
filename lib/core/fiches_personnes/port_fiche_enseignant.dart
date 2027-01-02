// La fiche imprimable d'un enseignant, lue par la direction
// (`fiche_enseignant_direction`, migration 20261226402600). Lecture seule.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';

/// Un creneau d'une classe, dans le fuseau de la classe.
typedef CreneauEnseignant = ({int jour, int heure, int minute, int? duree});

/// Une classe de l'enseignant.
typedef ClasseEnseignant = ({
  String id,
  String libelle,
  String fuseau,
  int eleves,
  List<CreneauEnseignant> creneaux,
});

/// Ce que la direction lit d'un enseignant pour sa fiche.
@immutable
class DonneesEnseignant {
  /// Cree les donnees.
  const DonneesEnseignant({
    required this.profilId,
    this.reference,
    this.prenom,
    this.nom,
    this.genre,
    this.fuseau,
    this.mot,
    this.paysOrigine,
    this.paysResidence,
    this.langues = const <String>[],
    this.memorisation,
    this.riwayat = const <String>[],
    this.classes = const <ClasseEnseignant>[],
  });

  /// Lit la reponse ; nul sans compte.
  static DonneesEnseignant? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['profilId'];
    if (id is! String) return null;
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    int? n(Object? v) => v is num ? v.toInt() : null;
    List<String> mots(Object? v) => <String>[
      if (v is List)
        for (final Object? m in v)
          if (m is String) m,
    ];
    return DonneesEnseignant(
      profilId: id,
      reference: s(json['reference']),
      prenom: s(json['prenom']),
      nom: s(json['nom']),
      genre: s(json['genre']),
      fuseau: s(json['fuseau']),
      mot: s(json['mot']),
      paysOrigine: s(json['paysOrigine']),
      paysResidence: s(json['paysResidence']),
      langues: mots(json['langues']),
      memorisation: s(json['memorisation']),
      riwayat: mots(json['riwayat']),
      classes: <ClasseEnseignant>[
        if (json['classes'] is List)
          for (final Object? c in json['classes'] as List<Object?>)
            if (c is Map && c['id'] is String)
              (
                id: c['id'] as String,
                libelle: s(c['libelle']) ?? '',
                fuseau: s(c['fuseau']) ?? '',
                eleves: n(c['eleves']) ?? 0,
                creneaux: <CreneauEnseignant>[
                  if (c['creneaux'] is List)
                    for (final Object? k in c['creneaux'] as List<Object?>)
                      if (k is Map &&
                          n(k['jour']) != null &&
                          n(k['heure']) != null)
                        (
                          jour: n(k['jour'])!,
                          heure: n(k['heure'])!,
                          minute: n(k['minute']) ?? 0,
                          duree: n(k['duree']),
                        ),
                ],
              ),
      ],
    );
  }

  /// Le compte.
  final String profilId;

  /// La reference du dossier.
  final String? reference;

  /// Le prenom.
  final String? prenom;

  /// Le nom.
  final String? nom;

  /// `female` ou `male`.
  final String? genre;

  /// Le fuseau IANA de l'enseignant.
  final String? fuseau;

  /// Son mot de presentation aux familles.
  final String? mot;

  /// Code ISO du pays d'origine.
  final String? paysOrigine;

  /// Code ISO du pays de residence.
  final String? paysResidence;

  /// Codes des langues.
  final List<String> langues;

  /// Code de la memorisation declaree.
  final String? memorisation;

  /// Codes des lectures declarees.
  final List<String> riwayat;

  /// Les classes en cours.
  final List<ClasseEnseignant> classes;
}

/// Le serveur n'a pas encore la fonction : la migration n'est pas installee.
class FicheEnseignantPasInstallee implements Exception {
  /// Cree.
  const FicheEnseignantPasInstallee();
}

/// La lecture de la fiche.
abstract interface class PortFicheEnseignant {
  /// La fiche de la candidature [candidatureId] ; nul si elle n'a pas de compte
  /// enseignant lisible.
  Future<DonneesEnseignant?> lire(String candidatureId);
}

class _Absent implements PortFicheEnseignant {
  const _Absent();

  @override
  Future<DonneesEnseignant?> lire(String candidatureId) async =>
      throw const FicheEnseignantPasInstallee();
}

class _Supabase implements PortFicheEnseignant {
  const _Supabase(this._client);

  final SupabaseClient _client;

  @override
  Future<DonneesEnseignant?> lire(String candidatureId) async {
    try {
      return DonneesEnseignant.depuisJson(
        await _client.rpc<Object?>(
          'fiche_enseignant_direction',
          params: <String, dynamic>{'p_candidature': candidatureId},
        ),
      );
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const FicheEnseignantPasInstallee();
      }
      rethrow;
    }
  }
}

/// Le port employe par l'application.
final Provider<PortFicheEnseignant> portFicheEnseignantProvider =
    Provider<PortFicheEnseignant>((Ref ref) {
      if (Env.playgroundActif) return const _Absent();
      try {
        return _Supabase(Supabase.instance.client);
      } on Object {
        return const _Absent();
      }
    });
