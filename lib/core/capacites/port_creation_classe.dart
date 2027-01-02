import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../admin/service_groupes.dart';
import '../planning/service_planning.dart' show Creneau;
import 'creation_classe_supabase.dart';
import 'port_enseignants_classe.dart' show GenreClasse;

/// Le fuseau que le serveur retient quand on ne lui en transmet aucun :
/// Europe/Paris. Le formulaire l'affiche tel quel tant que l'adaptateur ne
/// transmet pas le fuseau ([PortCreationClasse.retientFuseau] faux).
const String fuseauServeurParDefaut = 'Europe/Paris';

/// La creation d'une classe.
///
/// L'ecran demande tout ; l'adaptateur dit ce qu'il retient vraiment, et l'ecran
/// le dit a son tour (aucune simulation d'enregistrement).
abstract interface class PortCreationClasse {
  /// Vrai quand le genre est enregistre avec la classe.
  bool get retientGenre;

  /// Vrai quand le fuseau du creneau est transmis au serveur.
  bool get retientFuseau;

  /// Vrai quand la classe peut naitre sans enseignant : elle attend alors le
  /// sien (etat serveur `en_attente_enseignant`), sans seance ni facture avant
  /// son affectation.
  bool get accepteSansEnseignant;

  /// Cree la classe et rend son identifiant. [creneau] est le premier creneau
  /// de la semaine (l'ancre) ; [autresCreneaux], les suivants. [durees] : la
  /// duree en minutes de chaque creneau, dans l'ordre ([creneau] puis
  /// [autresCreneaux]) ; nulle ou absente, la duree de la classe. [teacherId]
  /// nul : une classe sans enseignant, que seul un adaptateur qui l'accepte
  /// ([accepteSansEnseignant]) recoit.
  Future<String> creer({
    required String? teacherId,
    required TypePublicGroupe type,
    required GenreClasse genre,
    required String libelle,
    required Creneau creneau,
    required int seuilMax,
    List<Creneau> autresCreneaux = const <Creneau>[],
    List<int?> durees = const <int?>[],
  });
}

/// La creation employee par l'application : `creer_classe_creneaux_admin`, qui
/// retient le genre, le fuseau et tous les creneaux.
final Provider<PortCreationClasse> portCreationClasseProvider =
    Provider<PortCreationClasse>(
      (Ref ref) => CreationClasseSupabase(Supabase.instance.client),
    );
