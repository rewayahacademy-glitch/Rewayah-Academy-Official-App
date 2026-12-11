/// ABSENCE-PERIODE (11/12/2026) : l'absence annoncee par l'enseignant, avec
/// une date de depart et une date de retour (guide de l'enseignant, partie 6,
/// ligne A3 ; le guide prime, directeur, 11/12/2026).
///
/// Le serveur decide de tout (migration 20261211295000) : le preavis, la duree
/// et l'anticipation permises (lues dans `app_config`, rendues avec la liste),
/// le chevauchement, le moment ou chaque seance entre dans le circuit de
/// remplacement existant, le non-retour. L'application ne calcule rien : elle
/// montre ce que le serveur rend et dit ses refus en mots simples.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendrier/port_calendrier.dart' show jourDepuisSql;

/// Ou en est une periode, d'apres le serveur.
enum EtatAbsencePeriode {
  /// Le depart n'est pas encore arrive : elle peut etre annulee.
  aVenir,

  /// Entre le depart et le retour.
  enCours,

  /// Le jour de retour est passe.
  terminee,

  /// Annulee avant le depart.
  annulee,
}

/// Une Classe que l'enseignant n'a pas reprise a la date de retour.
@immutable
class ClasseNonReprise {
  /// Cree la ligne.
  const ClasseNonReprise({required this.groupeId, required this.classe});

  /// L'identifiant de la Classe.
  final String groupeId;

  /// Son nom ; vide si le serveur ne le dit pas.
  final String classe;
}

/// Une periode d'absence annoncee.
@immutable
class AbsencePeriode {
  /// Cree la periode.
  const AbsencePeriode({
    required this.id,
    required this.depart,
    required this.retour,
    required this.retourInitial,
    required this.etat,
    required this.ecourtee,
    required this.seances,
    required this.seancesDeclarees,
    required this.seancesRemplacees,
    this.enseignant = '',
    this.nonRepris = const <ClasseNonReprise>[],
  });

  /// L'identifiant de la periode.
  final String id;

  /// Le premier jour d'absence.
  final DateTime depart;

  /// Le jour ou l'enseignant reprend ses Classes.
  final DateTime retour;

  /// Le jour de retour annonce d'abord (avant un ecourtement).
  final DateTime retourInitial;

  /// Ou en est la periode.
  final EtatAbsencePeriode etat;

  /// Vrai si le retour a ete avance.
  final bool ecourtee;

  /// Les seances de ses Classes dans la periode.
  final int seances;

  /// Celles deja confiees au remplacement.
  final int seancesDeclarees;

  /// Celles qu'un remplacant a prises.
  final int seancesRemplacees;

  /// Le nom de l'enseignant (lecture de la direction) ; vide sinon.
  final String enseignant;

  /// Les Classes non reprises a la date de retour (lecture de la direction).
  final List<ClasseNonReprise> nonRepris;

  /// Vrai si l'enseignant peut encore l'annuler (avant le depart).
  bool get annulable => etat == EtatAbsencePeriode.aVenir;

  /// Vrai si l'enseignant peut encore avancer son retour.
  bool get ecourtable =>
      etat == EtatAbsencePeriode.aVenir || etat == EtatAbsencePeriode.enCours;
}

/// Les absences de l'enseignant et la regle que le serveur applique.
@immutable
class MesAbsencesPeriode {
  /// Cree la lecture.
  const MesAbsencesPeriode({
    required this.aujourdhui,
    required this.preavisJours,
    required this.dureeMaxJours,
    required this.anticipationMaxJours,
    required this.ouvertureHeures,
    required this.absences,
  });

  /// Le jour d'aujourd'hui dans le fuseau de l'enseignant (dit par le
  /// serveur).
  final DateTime aujourdhui;

  /// Le preavis minimum, en jours.
  final int preavisJours;

  /// La duree maximum d'une periode, en jours.
  final int dureeMaxJours;

  /// L'annonce au plus loin avant le depart, en jours.
  final int anticipationMaxJours;

  /// Combien d'heures avant chaque seance elle part au remplacement.
  final int ouvertureHeures;

  /// Les periodes en cours et a venir, la plus proche d'abord.
  final List<AbsencePeriode> absences;

  /// Le premier jour de depart permis.
  DateTime get premierDepart => aujourdhui.add(Duration(days: preavisJours));

  /// Le dernier jour de depart permis.
  DateTime get dernierDepart =>
      aujourdhui.add(Duration(days: anticipationMaxJours));
}

/// Pourquoi le serveur a refuse un geste.
enum MotifAbsenceRefusee {
  /// Le depart est trop proche.
  preavis,

  /// La periode depasse la duree permise.
  tropLongue,

  /// Le depart est trop loin.
  tropLoin,

  /// Une autre periode couvre deja ces jours.
  chevauchement,

  /// Les dates ne vont pas (retour avant le depart, retour dans le passe).
  dates,

  /// La periode a commence : elle ne s'annule plus.
  commencee,

  /// La periode est finie.
  terminee,

  /// La periode n'existe pas (ou plus) pour cet enseignant.
  introuvable,

  /// La personne connectee ne peut pas faire ce geste.
  nonAutorisee,

  /// Un refus que l'application ne connait pas, ou aucune reponse.
  inconnu,
}

/// Le refus du serveur, en motif ferme.
class AbsenceRefusee implements Exception {
  /// Cree le refus.
  const AbsenceRefusee(this.motif);

  /// Le motif.
  final MotifAbsenceRefusee motif;

  @override
  String toString() => 'AbsenceRefusee(${motif.name})';
}

/// Le motif d'un refus, d'apres le message et le code du serveur. Pure.
MotifAbsenceRefusee motifAbsenceRefusee(String message, {String? code}) =>
    switch (message) {
      'AbsencePreavis' => MotifAbsenceRefusee.preavis,
      'AbsenceTropLongue' => MotifAbsenceRefusee.tropLongue,
      'AbsenceTropLoin' => MotifAbsenceRefusee.tropLoin,
      'AbsenceChevauchement' => MotifAbsenceRefusee.chevauchement,
      'AbsenceDatesInvalides' => MotifAbsenceRefusee.dates,
      'AbsenceCommencee' => MotifAbsenceRefusee.commencee,
      'AbsenceTerminee' => MotifAbsenceRefusee.terminee,
      'AbsenceIntrouvable' => MotifAbsenceRefusee.introuvable,
      'AbsenceNonAutorisee' => MotifAbsenceRefusee.nonAutorisee,
      _ =>
        code == '42501'
            ? MotifAbsenceRefusee.nonAutorisee
            : MotifAbsenceRefusee.inconnu,
    };

EtatAbsencePeriode? _etat(Object? brut) => switch (brut) {
  'a_venir' => EtatAbsencePeriode.aVenir,
  'en_cours' => EtatAbsencePeriode.enCours,
  'terminee' => EtatAbsencePeriode.terminee,
  'annulee' => EtatAbsencePeriode.annulee,
  _ => null,
};

int _entier(Object? brut) => brut is num ? brut.toInt() : 0;

/// Une periode lue dans la reponse du serveur ; `null` si illisible (jamais
/// completee). Pure, pour les tests.
AbsencePeriode? absencePeriodeDepuisJson(Object? brut) {
  if (brut is! Map) return null;
  final DateTime? depart = jourDepuisSql(brut['depart']);
  final DateTime? retour = jourDepuisSql(brut['retour']);
  final EtatAbsencePeriode? etat = _etat(brut['etat']);
  final Object? id = brut['id'];
  if (id is! String || depart == null || retour == null || etat == null) {
    return null;
  }
  final Object? nonRetour = brut['nonRetour'];
  return AbsencePeriode(
    id: id,
    depart: depart,
    retour: retour,
    retourInitial: jourDepuisSql(brut['retourInitial']) ?? retour,
    etat: etat,
    ecourtee: brut['ecourtee'] == true,
    seances: _entier(brut['seances']),
    seancesDeclarees: _entier(brut['seancesDeclarees']),
    seancesRemplacees: _entier(brut['seancesRemplacees']),
    enseignant: '${brut['enseignant'] ?? ''}'.trim(),
    nonRepris: <ClasseNonReprise>[
      for (final Object? n in nonRetour is List ? nonRetour : const <Object?>[])
        if (n is Map && n['groupeId'] is String)
          ClasseNonReprise(
            groupeId: n['groupeId'] as String,
            classe: '${n['classe'] ?? ''}'.trim(),
          ),
    ],
  );
}

/// Les periodes d'une liste rendue par le serveur ; une ligne illisible est
/// ecartee. Pure.
List<AbsencePeriode> absencesPeriodeDepuisJson(Object? brut) =>
    <AbsencePeriode>[
      for (final Object? a in brut is List ? brut : const <Object?>[])
        ?absencePeriodeDepuisJson(a),
    ];

/// La lecture de l'enseignant (`mes_absences_periode`) ; `null` si illisible.
/// Pure.
MesAbsencesPeriode? mesAbsencesPeriodeDepuisJson(Object? brut) {
  if (brut is! Map) return null;
  final DateTime? aujourdhui = jourDepuisSql(brut['aujourdhui']);
  if (aujourdhui == null) return null;
  return MesAbsencesPeriode(
    aujourdhui: aujourdhui,
    preavisJours: _entier(brut['preavisJours']),
    dureeMaxJours: _entier(brut['dureeMaxJours']),
    anticipationMaxJours: _entier(brut['anticipationMaxJours']),
    ouvertureHeures: _entier(brut['ouvertureHeures']),
    absences: absencesPeriodeDepuisJson(brut['absences']),
  );
}

/// Le port de l'enseignant.
abstract interface class PortAbsencesPeriode {
  /// Ses periodes en cours et a venir, et la regle.
  Future<MesAbsencesPeriode> lire();

  /// Annonce une absence de [depart] a [retour] (le jour ou il reprend).
  /// [cle] rend l'envoi rejouable. Leve [AbsenceRefusee] sur un refus.
  Future<void> declarer({
    required DateTime depart,
    required DateTime retour,
    required String cle,
  });

  /// Avance le retour de la periode [id] a [retour]. Leve [AbsenceRefusee].
  Future<void> ecourter({required String id, required DateTime retour});

  /// Annule la periode [id], avant le depart. Leve [AbsenceRefusee].
  Future<void> annuler(String id);
}

/// Le port de la direction : les absences en cours, a venir, et les Classes
/// non reprises.
abstract interface class PortAbsencesDirection {
  /// La liste (200 au plus), les non-retours d'abord.
  Future<List<AbsencePeriode>> lister();
}

/// Le port de l'enseignant : absent tant que `main.dart` ne le pose pas.
final Provider<PortAbsencesPeriode?> portAbsencesPeriodeProvider =
    Provider<PortAbsencesPeriode?>((Ref _) => null);

/// Le port de la direction : absent tant que `main.dart` ne le pose pas ;
/// sans lui, la section n'est pas montree.
final Provider<PortAbsencesDirection?> portAbsencesDirectionProvider =
    Provider<PortAbsencesDirection?>((Ref _) => null);

/// Les absences de l'enseignant ; `null` sans port.
final FutureProvider<MesAbsencesPeriode?> mesAbsencesPeriodeProvider =
    FutureProvider<MesAbsencesPeriode?>((Ref ref) {
      final PortAbsencesPeriode? port = ref.watch(portAbsencesPeriodeProvider);
      if (port == null) return Future<MesAbsencesPeriode?>.value();
      return port.lire();
    }, retry: (int _, Object _) => null);

/// Les absences vues par la direction ; `null` sans port.
final FutureProvider<List<AbsencePeriode>?> absencesDirectionProvider =
    FutureProvider<List<AbsencePeriode>?>((Ref ref) {
      final PortAbsencesDirection? port = ref.watch(
        portAbsencesDirectionProvider,
      );
      if (port == null) return Future<List<AbsencePeriode>?>.value();
      return port.lister();
    }, retry: (int _, Object _) => null);
