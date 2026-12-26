// SOURATES : l'enseignant valide la sourate sur la page de la Classe. Les 17 sourates des
// bases de chaque eleve d'une Classe, avec celles deja validees, lues au
// serveur (`sourates_bases_classe`, migration 20261122900000). La liste et son
// ordre d'etude viennent du serveur (source unique) : rien n'est ecrit ici.
//
// Sans branchement (tests, demonstration), le port ne lit rien : la page ne
// propose aucune sourate, jamais une liste supposee.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/coran/noms_sourates.dart';

/// Une sourate des bases pour un eleve.
@immutable
class SourateBases {
  /// Cree la sourate.
  const SourateBases({
    required this.ordre,
    required this.numero,
    required this.validee,
  });

  /// Son rang dans l'ordre d'etude (1 a 17).
  final int ordre;

  /// Son numero dans le Coran.
  final int numero;

  /// Son nom, dans la langue de l'application.
  String get nom => nomDeSourate(numero);

  /// Vrai quand elle est deja validee : elle ne se coche plus.
  final bool validee;
}

/// Les sourates des eleves d'une Classe, cote serveur.
abstract interface class PortSouratesClasse {
  /// Les 17 sourates des bases de chaque eleve actif de [groupeId], dans
  /// l'ordre d'etude, par `studentId`.
  Future<Map<String, List<SourateBases>>> souratesDeLaClasse(String groupeId);

  /// Les sourates validees de [groupeId] que la personne connectee peut
  /// retirer, par `studentId` puis numero, avec leur limite (`null` : sans
  /// limite). Le serveur seul en decide (`sourates_retirables_classe`,
  /// migration 20261123820000).
  Future<Map<String, Map<int, DateTime?>>> souratesRetirables(String groupeId);

  /// Valide la sourate [numero] pour [eleveId]. Leve [ValidationSourateRefusee]
  /// quand le serveur refuse : cette personne n'a pas encore tenu de seance de la
  /// Classe avec cet eleve.
  Future<void> valider({
    required String groupeId,
    required String eleveId,
    required int numero,
  });

  /// Retire la sourate [numero] des sourates validees de [eleveId]. Leve
  /// [RetraitSourateRefuse] quand le serveur refuse (delai passe, autre
  /// auteur) ; toute autre erreur remonte telle quelle.
  Future<void> retirer({
    required String eleveId,
    required int numero,
    String? motif,
  });
}

/// Le serveur refuse la validation (42501).
class ValidationSourateRefusee implements Exception {
  /// Cree le refus.
  const ValidationSourateRefusee();
}

/// Le serveur refuse le retrait (42501) : le delai de 24 heures est passe, ou
/// la personne n'est pas l'auteur de la validation.
class RetraitSourateRefuse implements Exception {
  /// Cree le refus.
  const RetraitSourateRefuse();
}

/// Le port sans serveur : rien a lire.
class SouratesClasseAbsentes implements PortSouratesClasse {
  /// Cree le port.
  const SouratesClasseAbsentes();

  @override
  Future<Map<String, List<SourateBases>>> souratesDeLaClasse(
    String groupeId,
  ) async => const <String, List<SourateBases>>{};

  @override
  Future<Map<String, Map<int, DateTime?>>> souratesRetirables(
    String groupeId,
  ) async => const <String, Map<int, DateTime?>>{};

  @override
  Future<void> valider({
    required String groupeId,
    required String eleveId,
    required int numero,
  }) async => throw const ValidationSourateRefusee();

  @override
  Future<void> retirer({
    required String eleveId,
    required int numero,
    String? motif,
  }) async => throw const RetraitSourateRefuse();
}

/// Les sourates retirables lues dans la reponse de
/// `sourates_retirables_classe` ; les lignes illisibles sont ecartees.
Map<String, Map<int, DateTime?>> retirablesDepuisReponse(Object? brut) {
  if (brut is! List) return const <String, Map<int, DateTime?>>{};
  final Map<String, Map<int, DateTime?>> parEleve =
      <String, Map<int, DateTime?>>{};
  for (final Object? ligne in brut) {
    if (ligne is! Map) continue;
    final Object? id = ligne['student_id'];
    final Object? numero = ligne['numero'];
    if (id is! String || numero is! num) continue;
    final Object? jusqua = ligne['retirable_jusqua'];
    parEleve.putIfAbsent(id, () => <int, DateTime?>{})[numero.toInt()] =
        jusqua is String ? DateTime.tryParse(jusqua) : null;
  }
  return parEleve;
}

/// Les sourates lues dans la reponse de `sourates_bases_classe`, par
/// `studentId`, dans l'ordre d'etude ; les lignes illisibles sont ecartees.
Map<String, List<SourateBases>> souratesDepuisReponse(Object? brut) {
  if (brut is! List) return const <String, List<SourateBases>>{};
  final Map<String, List<SourateBases>> parEleve =
      <String, List<SourateBases>>{};
  for (final Object? ligne in brut) {
    if (ligne is! Map) continue;
    final Object? id = ligne['student_id'];
    final Object? ordre = ligne['ordre'];
    final Object? numero = ligne['numero'];
    if (id is! String || ordre is! num || numero is! num) continue;
    parEleve
        .putIfAbsent(id, () => <SourateBases>[])
        .add(
          SourateBases(
            ordre: ordre.toInt(),
            numero: numero.toInt(),
            validee: ligne['validee'] == true,
          ),
        );
  }
  for (final List<SourateBases> l in parEleve.values) {
    l.sort((SourateBases a, SourateBases b) => a.ordre.compareTo(b.ordre));
  }
  return parEleve;
}

/// Le port employe. L'application reelle le surcharge par l'adaptateur
/// Supabase (`main.dart`).
final Provider<PortSouratesClasse> portSouratesClasseProvider =
    Provider<PortSouratesClasse>((Ref _) => const SouratesClasseAbsentes());

/// Les sourates des eleves d'une Classe, par `groupeId`.
final FutureProviderFamily<Map<String, List<SourateBases>>, String>
souratesClasseProvider =
    FutureProvider.family<Map<String, List<SourateBases>>, String>(
      (Ref ref, String groupeId) =>
          ref.watch(portSouratesClasseProvider).souratesDeLaClasse(groupeId),
      retry: (int _, Object _) => null,
    );

/// Les sourates que la personne connectee peut retirer dans une Classe, par
/// `groupeId`.
final FutureProviderFamily<Map<String, Map<int, DateTime?>>, String>
souratesRetirablesProvider =
    FutureProvider.family<Map<String, Map<int, DateTime?>>, String>(
      (Ref ref, String groupeId) =>
          ref.watch(portSouratesClasseProvider).souratesRetirables(groupeId),
      retry: (int _, Object _) => null,
    );
