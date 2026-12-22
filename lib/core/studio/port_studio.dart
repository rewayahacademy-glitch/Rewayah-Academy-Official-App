// Le port du Studio. Le serveur est la barriere : une personne invitee ne lit que
// sa mission, la direction seule confie, suit et repond.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../capacites/capacite_indisponible.dart';
import 'modeles_studio.dart';
import 'studio_supabase.dart';

/// Un refus du serveur sur ce qui vient d'etre envoye (deja repondu, dossier
/// termine, adresse non sure) : rien n'a ete ecrit.
class RefusStudio implements Exception {
  /// Cree le refus.
  const RefusStudio();
}

/// Le Studio.
abstract interface class PortStudio {
  /// Ma mission, ce que j'ai fait, mes taches, le dernier retour.
  Future<MonStudio> lire();

  /// Laisse la direction decider du dossier [candidatureId]. [cle] : rejouer la
  /// meme n'ecrit pas deux fois.
  Future<void> laisser(
    String candidatureId, {
    required String cle,
    String? remarque,
  });

  /// Les aides ajoutees par la direction : celles de ma mission, ou toutes pour
  /// la direction.
  Future<List<RessourceStudio>> ressources();

  /// Ou en est chacun, ce qui est a relire, ce qui est laisse a la direction.
  Future<SuiviStudio> suivre();

  /// Les comptes actifs de l'equipe a qui confier une mission.
  Future<List<({String id, String nom})>> personnes();

  /// Confie [travail] a [profilId], ou change seulement combien.
  Future<void> confier(
    String profilId, {
    required TravailStudio travail,
    required ObjectifStudio objectif,
    required String cle,
  });

  /// Repond sur une decision : bien fait, ou a reprendre avec [raison].
  Future<void> repondre(int evenementId, {required bool bien, String? raison});

  /// Ajoute une aide.
  Future<void> ajouterRessource({
    required NatureRessource nature,
    required String titre,
    required String adresse,
    required String cle,
    TravailStudio? travail,
    String? utilite,
    int? minutes,
  });

  /// Retire une aide.
  Future<void> retirerRessource(String id);
}

/// Le nom de la capacite quand le serveur ne la sert pas encore.
const String dependanceStudio = 'STUDIO';

/// Le Studio de l'application, ou `null` sans serveur.
final Provider<PortStudio?> portStudioProvider = Provider<PortStudio?>((Ref _) {
  try {
    return StudioSupabase(Supabase.instance.client);
  } on Object {
    return null;
  }
});

PortStudio _port(Ref ref) =>
    ref.watch(portStudioProvider) ??
    (throw const CapaciteIndisponible(dependanceStudio));

/// Mon Studio.
final FutureProvider<MonStudio> monStudioProvider =
    FutureProvider.autoDispose<MonStudio>(
      (Ref ref) async => _port(ref).lire(),
      retry: (int _, Object _) => null,
    );

/// Les aides ajoutees par la direction.
final FutureProvider<List<RessourceStudio>> ressourcesStudioProvider =
    FutureProvider.autoDispose<List<RessourceStudio>>(
      (Ref ref) async => _port(ref).ressources(),
      retry: (int _, Object _) => null,
    );

/// Le Studio vu par la direction.
final FutureProvider<SuiviStudio> suiviStudioProvider =
    FutureProvider.autoDispose<SuiviStudio>(
      (Ref ref) async => _port(ref).suivre(),
      retry: (int _, Object _) => null,
    );

/// Les comptes actifs de l'equipe a qui confier une mission.
final FutureProvider<List<({String id, String nom})>> personnesStudioProvider =
    FutureProvider.autoDispose<List<({String id, String nom})>>(
      (Ref ref) async => _port(ref).personnes(),
      retry: (int _, Object _) => null,
    );
