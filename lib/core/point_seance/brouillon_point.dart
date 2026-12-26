// Ce que l'enseignant a deja touche dans le point de fin de seance, tant que le
// serveur ne l'a pas recu. Garde tout de suite sur l'appareil
// (`coffre_cahiers.dart`) : application fermee au milieu, il retrouve ses
// gestes.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../theme/app_delais.dart';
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
    this.passages = const <String, List<PassageCahier>>{},
    this.remarques = const <String, Set<RemarquePoint>>{},
    this.confirmes = const <String>{},
    this.ajoutes = const <String>{},
    this.ici,
    this.deCote,
    this.miennes = false,
  });

  /// L'autre version des reponses, quand le serveur a refuse celles d'ici : la
  /// page en montre une, celle-ci attend. Rien ne se perd sans le dire.
  final BrouillonPoint? deCote;

  /// Avec [deCote], vrai : ce brouillon porte les reponses refusees, et
  /// [deCote] ce que la personne a change sur le point enregistre.
  final bool miennes;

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
      passages: passagesParEleve(json['passages']),
      remarques: remarquesParEleve(json['remarques']),
      confirmes: _noms(json['confirmes']),
      ajoutes: _noms(json['ajoutes']),
      ici: json['ici'] as String?,
      deCote: depuisJson(json['de_cote']),
      miennes: json['miennes'] == true,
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
    'passages': passagesEnJson(passages),
    'remarques': remarquesEnJson(remarques),
    'confirmes': <String>[...confirmes],
    'ajoutes': <String>[...ajoutes],
    'ici': ?ici,
    'de_cote': ?deCote?.versJson(),
    if (miennes) 'miennes': true,
  };

  /// Rien n'a ete touche.
  bool get vide =>
      !repond && confirmes.isEmpty && ici == null && deCote == null;

  /// Porte quelque chose a envoyer, au-dela d'une carte ouverte.
  bool get repond =>
      reponses.isNotEmpty ||
      (note ?? '').isNotEmpty ||
      passages.isNotEmpty ||
      remarques.isNotEmpty ||
      ajoutes.isNotEmpty;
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
    final RayonGarde? rayon = _rayon = profil == null
        ? null
        : RayonGarde(
            ref.watch(coffreCahiersProvider),
            profil,
            RayonCahier.brouillons,
            surEcriture: ref.read(pasGardesProvider.notifier).noter,
          );
    // Un coffre muet n'empeche pas la page de s'ouvrir ; s'il repond plus tard,
    // ce qu'il garde des seances pas encore touchees revient.
    pret = rayon == null
        ? Future<void>.value()
        : _reprendre(rayon).timeout(AppDelais.coffreAppareil, onTimeout: () {});
    return const <String, BrouillonPoint>{};
  }

  RayonGarde? _rayon;

  /// Les seances touchees : ce que la personne vient de faire l'emporte sur ce
  /// que le coffre rend ensuite.
  final Set<String> _touches = <String>{};

  /// Les gestes gardes sur l'appareil sont relus, ou le coffre se tait.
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

  /// Garde [brouillon] pour [seanceId] ; un brouillon vide s'efface. Une
  /// correction le reste : un point recu ne redevient jamais a envoyer. Rend
  /// vrai quand l'appareil l'a ecrit.
  Future<bool> garder(String seanceId, BrouillonPoint brouillon) {
    if (brouillon.vide) return effacer(seanceId);
    final BrouillonPoint garde =
        brouillon.correction || !(state[seanceId]?.correction ?? false)
        ? brouillon
        : BrouillonPoint(
            correction: true,
            reponses: brouillon.reponses,
            note: brouillon.note,
            passages: brouillon.passages,
            remarques: brouillon.remarques,
            confirmes: brouillon.confirmes,
            ajoutes: brouillon.ajoutes,
            ici: brouillon.ici,
            deCote: brouillon.deCote,
            miennes: brouillon.miennes,
          );
    _touches.add(seanceId);
    state = <String, BrouillonPoint>{...state, seanceId: garde};
    return _rayon?.ecrire(seanceId, garde.versJson()) ??
        Future<bool>.value(false);
  }

  /// Oublie le brouillon de [seanceId] (point recu par le serveur).
  Future<bool> effacer(String seanceId) {
    _touches.add(seanceId);
    if (state.containsKey(seanceId)) {
      state = <String, BrouillonPoint>{...state}..remove(seanceId);
    }
    return _rayon?.ecrire(seanceId, null) ?? Future<bool>.value(false);
  }

  /// Le cahier [parti] porte ces gestes : ils n'ont plus a etre gardes ici.
  /// Ce que la personne a change depuis reste sur sa page ; si le serveur l'a
  /// [recu], c'est desormais une correction.
  void reprisPar(String seanceId, BrouillonPoint parti, {required bool recu}) {
    final BrouillonPoint? b = state[seanceId];
    if (b == null) return;
    final bool change =
        (b.note != null && b.note!.trim() != parti.note) ||
        b.reponses.entries.any(
          (MapEntry<String, ReponsePoint> e) =>
              parti.reponses[e.key] != e.value,
        ) ||
        // Un passage sans fin ne part pas : il ne compte pas.
        b.passages.entries.any(
          (MapEntry<String, List<PassageCahier>> e) => !listEquals(
            passagesComplets(e.value),
            parti.passages[e.key] ?? const <PassageCahier>[],
          ),
        ) ||
        b.remarques.entries.any(
          (MapEntry<String, Set<RemarquePoint>> e) =>
              parti.reponses[e.key] == ReponsePoint.aRenforcer &&
              !setEquals(e.value, parti.remarques[e.key]),
        );
    if (!change) {
      unawaited(effacer(seanceId));
    } else {
      unawaited(_reprendreAvec(seanceId, parti, correction: recu));
    }
  }

  /// Le serveur refuse [parti] : il a deja un point, ou le delai est passe. Ce
  /// qui est saisi ici se met de cote, la page montre ce que le serveur a. Rend
  /// vrai quand c'est garde.
  Future<bool> mettreDeCote(
    String seanceId,
    BrouillonPoint parti, {
    required bool correction,
  }) => garder(
    seanceId,
    BrouillonPoint(
      correction: correction,
      deCote: _avec(seanceId, parti, correction: correction),
    ),
  );

  Future<bool> _reprendreAvec(
    String seanceId,
    BrouillonPoint parti, {
    required bool correction,
  }) => garder(seanceId, _avec(seanceId, parti, correction: correction));

  /// Les gestes de [parti], recouverts par ceux que la personne a repris.
  BrouillonPoint _avec(
    String seanceId,
    BrouillonPoint parti, {
    required bool correction,
  }) {
    final BrouillonPoint? b = state[seanceId];
    return BrouillonPoint(
      correction: correction || (b?.correction ?? false),
      reponses: <String, ReponsePoint>{...parti.reponses, ...?b?.reponses},
      note: b?.note ?? parti.note,
      passages: <String, List<PassageCahier>>{
        ...parti.passages,
        ...?b?.passages,
      },
      remarques: <String, Set<RemarquePoint>>{
        ...parti.remarques,
        ...?b?.remarques,
      },
      confirmes: b?.confirmes ?? parti.confirmes,
      ajoutes: <String>{...parti.ajoutes, ...?b?.ajoutes},
      ici: b?.ici,
    );
  }

  /// La personne se deconnecte : plus rien ne s'ecrit sur l'appareil.
  Future<void> fermer() async => _rayon?.fermer();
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
