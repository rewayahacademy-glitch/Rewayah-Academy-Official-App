// Ce que l'enseignant a deja touche dans le point de fin de seance, tant que le
// serveur ne l'a pas recu. Garde dans la memoire de l'application, comme les
// brouillons de messages : la note parle d'un enfant, elle ne s'ecrit pas en
// clair dans le stockage de l'appareil.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/session_controleur.dart';
import '../session/session_state.dart';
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
  });

  /// Le brouillon corrige un point deja envoye (jamais remis sur un point
  /// d'un autre etat).
  final bool correction;

  /// Les reponses touchees, par eleve.
  final Map<String, ReponsePoint> reponses;

  /// La note, telle qu'elle est dans le champ ; nulle : pas touchee.
  final String? note;

  /// La page d'arret, telle qu'elle est dans le champ ; nulle : pas touchee.
  final String? page;

  /// Rien n'a ete touche.
  bool get vide => reponses.isEmpty && note == null && page == null;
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
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    return const <String, BrouillonPoint>{};
  }

  /// Garde [brouillon] pour [seanceId] ; un brouillon vide s'efface.
  void garder(String seanceId, BrouillonPoint brouillon) {
    if (brouillon.vide) {
      effacer(seanceId);
      return;
    }
    state = <String, BrouillonPoint>{...state, seanceId: brouillon};
  }

  /// Oublie le brouillon de [seanceId] (point recu par le serveur).
  void effacer(String seanceId) {
    if (!state.containsKey(seanceId)) return;
    state = <String, BrouillonPoint>{...state}..remove(seanceId);
  }
}

/// Les brouillons des points de fin de seance.
final NotifierProvider<BrouillonsPoint, Map<String, BrouillonPoint>>
brouillonsPointProvider =
    NotifierProvider<BrouillonsPoint, Map<String, BrouillonPoint>>(
      BrouillonsPoint.new,
    );
