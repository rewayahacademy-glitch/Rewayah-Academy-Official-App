import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/scheduler.dart';

/// Ce que le prechargement a decide.
enum DecisionPrechargement {
  /// Les ressources sont pretes.
  fait,

  /// Deja fait pendant cette visite.
  dejaFait,

  /// Le premier ecran n'est pas encore affiche : rien ne part.
  avantPremierEcran,

  /// Un appel video est en cours : rien ne part, relance plus tard.
  appelEnCours,

  /// L'appareil est hors ligne : relance plus tard.
  horsLigne,

  /// L'appareil demande d'economiser les donnees : rien ne part pendant cette
  /// visite, le chargement se fera a la demande.
  economieDonnees,

  /// Le chargement a echoue : relance plus tard.
  echec,
}

DateTime? _premierEcran;

/// Note que le premier ecran est affiche (`main.dart`, apres la premiere
/// image). Avant, aucun prechargement ne part.
void signalerPremierEcran([DateTime? quand]) =>
    _premierEcran ??= quand ?? DateTime.now();

/// Oublie le premier ecran (tests).
@visibleForTesting
void oublierPremierEcran() => _premierEcran = null;

/// Le prechargement « au bon moment » du moteur des livres (lot LIVRES-1,
/// directeur, 30/11/2026) : avant une seance prevue (Journee de
/// l'enseignant, accueil de l'eleve), en tache de fond, quand l'appareil est
/// libre.
///
/// Jamais avant le premier ecran, ni avant [delaiApresPremierEcran] (les
/// lectures de l'ecran passent d'abord). Jamais pendant un appel video, ni
/// hors ligne : relance toutes les [relance], [relancesMax] fois au plus.
/// Jamais en mode economie de donnees : la ressource se chargera a la demande.
class PrechargementLivres {
  /// Cree le prechargement.
  PrechargementLivres({
    required this._precharger,
    required this._appelEnCours,
    required this._horsLigne,
    required this._economieDonnees,
    DateTime? Function()? premierEcran,
    DateTime Function()? horloge,
    Future<void> Function()? attendreLibre,
    Timer Function(Duration, void Function())? planifier,
    this.delaiApresPremierEcran = const Duration(seconds: 8),
    this.relance = const Duration(minutes: 1),
    this.relancesMax = 30,
  }) : _lirePremierEcran = premierEcran ?? (() => _premierEcran),
       _horloge = horloge ?? DateTime.now,
       _attendreLibre = attendreLibre ?? _appareilLibre,
       _planifier = planifier ?? Timer.new;

  final Future<bool> Function() _precharger;
  final bool Function() _appelEnCours;
  final bool Function() _horsLigne;
  final bool Function() _economieDonnees;
  final DateTime? Function() _lirePremierEcran;
  final DateTime Function() _horloge;
  final Future<void> Function() _attendreLibre;
  final Timer Function(Duration, void Function()) _planifier;

  /// L'attente apres le premier ecran.
  final Duration delaiApresPremierEcran;

  /// L'attente entre deux essais refuses (appel, hors ligne, echec).
  final Duration relance;

  /// Le nombre d'essais refuses au plus pendant une visite.
  final int relancesMax;

  bool _fait = false;
  bool _enCours = false;
  bool _abandon = false;
  int _relances = 0;
  Timer? _minuteur;

  /// Vrai quand un essai est planifie.
  bool get planifie => _minuteur != null;

  /// Demande un prechargement avant une seance prevue. Sans effet avant le
  /// premier ecran (donc dans les tests), apres un prechargement reussi, en
  /// mode economie de donnees, ou quand un essai est deja planifie.
  void avantSeance() {
    if (_fait || _abandon || _enCours || _minuteur != null) return;
    final DateTime? debut = _lirePremierEcran();
    if (debut == null) return;
    final Duration reste = debut
        .add(delaiApresPremierEcran)
        .difference(_horloge());
    _minuteur = _planifier(reste.isNegative ? Duration.zero : reste, _essai);
  }

  void _essai() {
    _minuteur = null;
    unawaited(tenter());
  }

  /// Un essai : attend que l'appareil soit libre, verifie chaque condition,
  /// puis precharge.
  Future<DecisionPrechargement> tenter() async {
    if (_fait || _enCours) return DecisionPrechargement.dejaFait;
    if (_lirePremierEcran() == null) {
      return DecisionPrechargement.avantPremierEcran;
    }
    _enCours = true;
    try {
      await _attendreLibre();
      if (_economieDonnees()) {
        _abandon = true;
        return DecisionPrechargement.economieDonnees;
      }
      if (_appelEnCours()) {
        _relancer();
        return DecisionPrechargement.appelEnCours;
      }
      if (_horsLigne()) {
        _relancer();
        return DecisionPrechargement.horsLigne;
      }
      if (await _precharger()) {
        _fait = true;
        return DecisionPrechargement.fait;
      }
      _relancer();
      return DecisionPrechargement.echec;
    } finally {
      _enCours = false;
    }
  }

  void _relancer() {
    if (_relances >= relancesMax || _minuteur != null) return;
    _relances++;
    _minuteur = _planifier(relance, _essai);
  }

  /// Annule l'essai planifie.
  void arreter() {
    _minuteur?.cancel();
    _minuteur = null;
  }

  /// Attend un moment ou Flutter n'anime rien (tache de priorite `idle`).
  static Future<void> _appareilLibre() =>
      SchedulerBinding.instance.scheduleTask<void>(() {}, Priority.idle);
}
