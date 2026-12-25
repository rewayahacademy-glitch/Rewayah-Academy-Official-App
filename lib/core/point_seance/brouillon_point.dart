// Ce que l'enseignant a deja touche dans le point de fin de seance, tant que le
// serveur ne l'a pas recu. Garde tout de suite dans le coffre chiffre de
// l'appareil (`coffre_cahiers.dart`) : application fermee au milieu, il
// retrouve ses gestes. La note parle d'un enfant, elle ne s'ecrit jamais en
// clair.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/session_controleur.dart';
import '../session/session_state.dart';
import 'coffre_cahiers.dart';
import 'passage_cahier.dart';
import 'port_point_seance.dart';

/// Le brouillon du point d'une seance : seulement ce que la personne a touche.
@immutable
class BrouillonPoint {
  /// Cree le brouillon.
  const BrouillonPoint({
    required this.correction,
    this.reponses = const <String, ReponsePoint>{},
    this.note,
    this.page,
    this.passages = const <String, List<PassageCahier>>{},
    this.remarques = const <String, Set<RemarquePoint>>{},
    this.confirmes = const <String>{},
    this.ajoutes = const <String>{},
    this.ici,
  });

  /// Les passages poses, par eleve.
  final Map<String, List<PassageCahier>> passages;

  /// Ce qui est a renforcer, par eleve.
  final Map<String, Set<RemarquePoint>> remarques;

  /// Les eleves dont la carte est confirmee.
  final Set<String> confirmes;

  /// Les presents en partie dont l'enseignant a ajoute la carte.
  final Set<String> ajoutes;

  /// La carte ouverte : on y revient. `null` : la premiere.
  final String? ici;

  /// Le brouillon corrige un point deja envoye (jamais remis sur un point
  /// d'un autre etat).
  final bool correction;

  /// Les reponses touchees, par eleve.
  final Map<String, ReponsePoint> reponses;

  /// La note, telle qu'elle est dans le champ ; nulle : pas touchee.
  final String? note;

  /// La page d'arret, telle qu'elle est dans le champ ; nulle : pas touchee.
  final String? page;

  /// Relit un brouillon du coffre, ou `null`.
  static BrouillonPoint? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? reponses = json['reponses'];
    return BrouillonPoint(
      correction: json['correction'] == true,
      reponses: <String, ReponsePoint>{
        if (reponses is Map)
          for (final MapEntry<Object?, Object?> e in reponses.entries)
            '${e.key}': ?ReponsePoint.depuis(e.value),
      },
      note: json['note'] as String?,
      page: json['page'] as String?,
      passages: passagesParEleve(json['passages']),
      remarques: remarquesParEleve(json['remarques']),
      confirmes: _noms(json['confirmes']),
      ajoutes: _noms(json['ajoutes']),
      ici: json['ici'] as String?,
    );
  }

  static Set<String> _noms(Object? json) => <String>{
    if (json is List)
      for (final Object? e in json) '$e',
  };

  /// Le brouillon, pour le coffre.
  Map<String, Object?> versJson() => <String, Object?>{
    'correction': correction,
    'reponses': <String, String>{
      for (final MapEntry<String, ReponsePoint> e in reponses.entries)
        e.key: e.value.code,
    },
    'note': ?note,
    'page': ?page,
    'passages': passagesEnJson(passages),
    'remarques': remarquesEnJson(remarques),
    'confirmes': <String>[...confirmes],
    'ajoutes': <String>[...ajoutes],
    'ici': ?ici,
  };

  /// Rien n'a ete touche.
  bool get vide =>
      reponses.isEmpty &&
      note == null &&
      page == null &&
      passages.isEmpty &&
      remarques.isEmpty &&
      confirmes.isEmpty &&
      ajoutes.isEmpty &&
      ici == null;
}

/// Vrai quand [reponse] peut etre donnee pour [eleve] : l'eleve tire et les
/// autres n'ont pas les memes choix.
bool reponsePermise(ElevePoint eleve, ReponsePoint reponse) => eleve.tire
    ? reponse != ReponsePoint.aSuivi
    : reponse == ReponsePoint.aSuivi || reponse == ReponsePoint.aRenforcer;

/// Les reponses a montrer et a envoyer pour les eleves de [point] : ce que la
/// personne a touche, sinon ce que le serveur rend. Un eleve parti disparait,
/// un eleve ajoute prend le defaut du serveur.
Map<String, ReponsePoint> fusionnerReponses(
  PointSeance point,
  Map<String, ReponsePoint> touchees,
) {
  final Map<String, ReponsePoint> fusion = <String, ReponsePoint>{};
  for (final ElevePoint e in point.eleves) {
    final ReponsePoint? touchee = touchees[e.eleveId];
    final ReponsePoint? retenue = touchee != null && reponsePermise(e, touchee)
        ? touchee
        : e.reponse;
    if (retenue != null) fusion[e.eleveId] = retenue;
  }
  return fusion;
}

/// Les brouillons de la personne connectee, par seance ; un autre compte
/// repart d'une memoire vide.
class BrouillonsPoint extends Notifier<Map<String, BrouillonPoint>> {
  @override
  Map<String, BrouillonPoint> build() {
    final String? profil = ref.watch(
      sessionProvider.select((SessionState s) => s.profileId),
    );
    _touches.clear();
    _rayon = profil == null
        ? null
        : RayonGarde(
            ref.watch(coffreCahiersProvider),
            profil,
            RayonCahier.brouillons,
          );
    final RayonGarde? rayon = _rayon;
    pret = rayon == null ? Future<void>.value() : _reprendre(rayon);
    return const <String, BrouillonPoint>{};
  }

  RayonGarde? _rayon;

  /// Les seances touchees avant la fin de la lecture du coffre : ce que la
  /// personne vient de faire l'emporte.
  final Set<String> _touches = <String>{};

  /// Les gestes gardes sur l'appareil sont relus.
  late Future<void> pret;

  Future<void> _reprendre(RayonGarde rayon) async {
    final Map<String, Object?> lu = await rayon.lire();
    if (!ref.mounted || !identical(rayon, _rayon) || lu.isEmpty) return;
    state = <String, BrouillonPoint>{
      for (final MapEntry<String, Object?> e in lu.entries)
        if (!_touches.contains(e.key))
          e.key: ?BrouillonPoint.depuisJson(e.value),
      ...state,
    };
  }

  void _poser(String seanceId, Map<String, BrouillonPoint> suite) {
    _touches.add(seanceId);
    state = suite;
    // Apres la relecture du coffre : ecrire avant effacerait ce qu'il garde des
    // autres seances.
    final RayonGarde? rayon = _rayon;
    if (rayon == null) return;
    unawaited(
      pret.then((_) {
        if (!ref.mounted || !identical(rayon, _rayon)) return null;
        return rayon.ecrire(<String, Object?>{
          for (final MapEntry<String, BrouillonPoint> e in state.entries)
            e.key: e.value.versJson(),
        });
      }),
    );
  }

  /// Garde [brouillon] pour [seanceId] ; un brouillon vide s'efface.
  void garder(String seanceId, BrouillonPoint brouillon) {
    if (brouillon.vide) {
      effacer(seanceId);
      return;
    }
    _poser(seanceId, <String, BrouillonPoint>{...state, seanceId: brouillon});
  }

  /// Oublie le brouillon de [seanceId] (point recu par le serveur).
  void effacer(String seanceId) {
    _touches.add(seanceId);
    if (!state.containsKey(seanceId)) return;
    _poser(seanceId, <String, BrouillonPoint>{...state}..remove(seanceId));
  }
}

/// Les brouillons des points de fin de seance.
final NotifierProvider<BrouillonsPoint, Map<String, BrouillonPoint>>
brouillonsPointProvider =
    NotifierProvider<BrouillonsPoint, Map<String, BrouillonPoint>>(
      BrouillonsPoint.new,
    );

/// Vrai quand les gestes gardes sur l'appareil sont relus : la page du point
/// attend cette lecture, pour ne jamais s'ouvrir sans eux.
final FutureProvider<bool> brouillonsPretsProvider = FutureProvider<bool>((
  Ref ref,
) async {
  ref.watch(sessionProvider.select((SessionState s) => s.profileId));
  // Le controleur existe avant qu'on lui demande.
  ref.read(brouillonsPointProvider);
  await ref.read(brouillonsPointProvider.notifier).pret;
  return true;
});
