// COURS-INDIVIDUEL (directeur, 22/12/2026 : le prix du cours individuel « doit
// être un réglage accessible proche de chaque classe concernée, par défaut
// 79 $ hors taxe », par mois). Le serveur garde le prix de chaque cours, sa
// date d'effet et la part de l'enseignant (migration 20261222500000) ; rien
// n'est calcule ici.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../admin/service_groupes.dart' show TypePublicGroupe;
import '../finance/montant.dart';
import '../planning/service_planning.dart' show Creneau;
import 'capacite_indisponible.dart';
import 'cours_individuel_supabase.dart';
import 'port_enseignants_classe.dart' show GenreClasse;

/// Les valeurs de depart d'un nouveau cours individuel.
@immutable
class DepartCoursIndividuel {
  /// Cree les valeurs.
  const DepartCoursIndividuel({
    required this.prix,
    required this.dureeMinutes,
    required this.seancesParSemaine,
    this.prixAdulte,
  });

  /// Le prix par mois d'un enfant, hors taxes.
  final Montant prix;

  /// Celui d'un adulte ; nul sur un serveur qui n'a qu'un prix.
  final Montant? prixAdulte;

  /// Le prix de depart selon le public du cours.
  Montant prixPour(TypePublicGroupe type) =>
      type == TypePublicGroupe.adulte ? prixAdulte ?? prix : prix;

  /// La duree d'une seance.
  final int dureeMinutes;

  /// Le nombre de seances par semaine.
  final int seancesParSemaine;
}

/// Un cours individuel tel que le serveur le tient.
@immutable
class CoursIndividuel {
  /// Cree le cours.
  const CoursIndividuel({
    required this.prix,
    required this.effetLe,
    this.enseignantHeure,
    this.suivant,
    this.pageOuverte = false,
  });

  /// Le prix du mois en cours, hors taxes.
  final Montant prix;

  /// Le mois a partir duquel un prix change maintenant s'appliquerait. Nul :
  /// apres le premier mois de cours, dont nul ne connait encore la date.
  final DateTime? effetLe;

  /// Vrai quand [effetLe] attend la fin des mois d'une page de paiement que la
  /// famille a ouverte au prix actuel.
  final bool pageOuverte;

  /// Ce que l'enseignant recoit pour une heure donnee ; nul sans creneau.
  final Montant? enseignantHeure;

  /// Le prix deja fixe pour un mois a venir ; `des` nul : apres le premier mois
  /// de cours.
  final ({Montant prix, DateTime? des})? suivant;

  /// Vrai quand poser de nouveau le prix deja fixe le ferait partir plus tot (la
  /// page de paiement qui le repoussait a expire).
  bool get peutAvancer => switch ((effetLe, suivant)) {
    (final DateTime effet, final s?) => s.des?.isAfter(effet) ?? true,
    _ => false,
  };
}

/// Le serveur a refuse le prix (hors de 10 a 1 000, en unites de la devise).
class PrixCoursRefuse implements Exception {
  /// Cree le refus.
  const PrixCoursRefuse();
}

/// Les cours individuels, geres par la direction.
abstract interface class PortCoursIndividuel {
  /// Les valeurs de depart ; [CapaciteIndisponible] sur un serveur qui ne
  /// connait pas encore les cours individuels.
  Future<DepartCoursIndividuel> depart();

  /// Le cours, ou nul quand la classe est une classe de groupe.
  Future<CoursIndividuel?> lire(String classeId);

  /// Fixe le prix d'un cours et rend le cours tel qu'il est ecrit.
  Future<CoursIndividuel> fixerPrix(String classeId, Montant prix);

  /// Cree le cours et rend l'identifiant de sa classe.
  Future<String> creer({
    required String? teacherId,
    required TypePublicGroupe type,
    required GenreClasse genre,
    required List<Creneau> creneaux,
    required List<int?> durees,
    required Montant prix,
  });
}

class _CoursIndividuelIndisponible implements PortCoursIndividuel {
  const _CoursIndividuelIndisponible();

  Never _refuser() => throw const CapaciteIndisponible(dependanceIndividuel);

  @override
  Future<DepartCoursIndividuel> depart() async => _refuser();

  @override
  Future<CoursIndividuel?> lire(String classeId) async => _refuser();

  @override
  Future<CoursIndividuel> fixerPrix(String classeId, Montant prix) async =>
      _refuser();

  @override
  Future<String> creer({
    required String? teacherId,
    required TypePublicGroupe type,
    required GenreClasse genre,
    required List<Creneau> creneaux,
    required List<int?> durees,
    required Montant prix,
  }) async => _refuser();
}

/// Les cours individuels de l'application.
final Provider<PortCoursIndividuel> portCoursIndividuelProvider =
    Provider<PortCoursIndividuel>((Ref ref) {
      try {
        return CoursIndividuelSupabase(Supabase.instance.client);
      } on Object {
        return const _CoursIndividuelIndisponible();
      }
    });

/// Les valeurs de depart ; nulles quand le cours individuel ne se propose pas
/// (serveur d'avant la migration, lecture en echec) : le formulaire reste
/// celui d'une classe de groupe.
final departCoursIndividuelProvider =
    FutureProvider.autoDispose<DepartCoursIndividuel?>((Ref ref) async {
      try {
        return await ref.watch(portCoursIndividuelProvider).depart();
      } on Object {
        return null;
      }
    });

/// Un cours individuel ; nul pour une classe de groupe, ou quand le serveur
/// reserve ce prix a la direction (un collaborateur ne voit pas la ligne).
final coursIndividuelProvider = FutureProvider.autoDispose
    .family<CoursIndividuel?, String>((Ref ref, String classeId) async {
      try {
        return await ref.watch(portCoursIndividuelProvider).lire(classeId);
      } on CapaciteIndisponible {
        return null;
      } on PostgrestException catch (e) {
        if (e.code == '42501') return null;
        rethrow;
      }
    });
