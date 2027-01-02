/// Le suivi des cours en direct, econome : une lecture entiere, puis seulement
/// les cours qui changent.
///
/// - un signal arrive : une seconde d'attente (les rafales se groupent), puis
///   la relecture de ce seul cours ;
/// - le serveur dit l'instant ou l'heure seule changera un cours
///   ([CoursDirect.prochainChangement]) : il est relu a cet instant ;
/// - un filet relit tout chaque minute, et toutes les dix secondes quand le
///   canal des signaux est coupe.
///
/// Ecran cache : `fluxQuandVue` rend l'abonnement, rien n'est lu.
library;

import 'dart:async';
import 'dart:math' as math;

import 'cours_direct.dart';

/// Les durees du suivi.
abstract final class CadenceCoursDirect {
  /// Le temps qu'une rafale de signaux se groupe.
  static const Duration rafale = Duration(seconds: 1);

  /// La relecture entiere, quand les signaux arrivent.
  static const Duration filet = Duration(minutes: 1);

  /// La relecture entiere, quand ils n'arrivent pas.
  static const Duration sansSignal = Duration(seconds: 10);

  /// Au-dela, une lecture entiere coute moins que les lectures une a une.
  static const int lecturesSeules = 5;
}

/// Le plus grave d'abord ; a gravite egale, le plus ancien : l'ordre du serveur
/// (20261227100420), refait quand un seul cours est relu.
int parGravite(CoursDirect a, CoursDirect b) {
  int urgence(CoursDirect c) => !c.commence
      ? 0
      : c.present
      ? 1
      : c.elevesPresents > 0
      ? 3
      : 2;
  for (final int n in <int>[
    (b.probleme?.code.rang ?? 0) - (a.probleme?.code.rang ?? 0),
    urgence(b) - urgence(a),
    (a.probleme?.depuis ?? a.debut).compareTo(b.probleme?.depuis ?? b.debut),
    a.debut.compareTo(b.debut),
  ]) {
    if (n != 0) return n;
  }
  return a.seanceId.compareTo(b.seanceId);
}

/// Suit les cours d'un port, tant qu'on l'ecoute. Un echec apres une premiere
/// lecture ne retire rien : la relecture suivante corrige.
Stream<List<CoursDirect>> suivreCoursDirect(
  PortCoursDirect port, {
  PortSignauxCours? signaux,
  String? classeId,
  String? seanceId,
  void Function({required bool vivant})? tempsReel,
}) => _Suivi(port, signaux, classeId, seanceId, tempsReel).flux.stream;

class _Suivi {
  _Suivi(this.port, this.signaux, this.classeId, this.seanceId, this.tempsReel);

  final PortCoursDirect port;
  final PortSignauxCours? signaux;
  final String? classeId;
  final String? seanceId;
  final void Function({required bool vivant})? tempsReel;

  late final StreamController<List<CoursDirect>> flux =
      StreamController<List<CoursDirect>>(onListen: _ouvrir, onCancel: _fermer);

  Map<String, CoursDirect>? _lus;
  final Set<String> _aRelire = <String>{};
  StreamSubscription<SignalCours>? _ecoute;
  Timer? _rafale;
  Timer? _filet;
  Timer? _heure;
  bool _arrete = false;
  bool _vivant = false;
  int _tour = 0;

  void _ouvrir() {
    _ecoute = signaux?.ecouter().listen(
      _signal,
      onError: (Object _) => _signal(const SignauxCoupes()),
    );
    unawaited(_toutLire());
  }

  void _fermer() {
    _arrete = true;
    _rafale?.cancel();
    _filet?.cancel();
    _heure?.cancel();
    unawaited(_ecoute?.cancel());
    unawaited(flux.close());
  }

  void _signal(SignalCours s) {
    if (_arrete) return;
    switch (s) {
      case CoursAChange(seanceId: final String id):
        // Le cours d'une autre salle ou d'une autre classe ne concerne pas
        // cette lecture.
        if (seanceId != null && id != seanceId) return;
        if (classeId != null && !(_lus?.containsKey(id) ?? false)) return;
        _aRelire.add(id);
        _rafale ??= Timer(CadenceCoursDirect.rafale, () {
          _rafale = null;
          unawaited(_relire());
        });
      case SignauxVivants():
        final bool retour = !_vivant && _lus != null;
        _direVivant(true);
        // Ce qui a change pendant la coupure n'a pas ete dit.
        if (retour) unawaited(_toutLire());
      case SignauxCoupes():
        _direVivant(false);
        _armerFilet();
    }
  }

  void _direVivant(bool vivant) {
    _vivant = vivant;
    tempsReel?.call(vivant: vivant);
  }

  void _armerFilet() {
    _filet?.cancel();
    if (_arrete) return;
    _filet = Timer(
      _vivant ? CadenceCoursDirect.filet : CadenceCoursDirect.sansSignal,
      () => unawaited(_toutLire()),
    );
  }

  Future<void> _toutLire() async {
    final int tour = ++_tour;
    _aRelire.clear();
    try {
      final List<CoursDirect> cours = await port.lire(
        classeId: classeId,
        seanceId: seanceId,
      );
      if (_arrete || tour != _tour) return;
      _lus = <String, CoursDirect>{
        for (final CoursDirect c in cours) c.seanceId: c,
      };
      _dire();
    } on CoursRefuse catch (e, pile) {
      // Pas le droit : on le dit une fois et on cesse de relire.
      if (!_arrete) flux.addError(e, pile);
      _filet?.cancel();
      return;
    } on Object catch (e, pile) {
      if (_arrete || tour != _tour) return;
      if (_lus == null) flux.addError(e, pile);
    }
    _armerFilet();
  }

  Future<void> _relire() async {
    final Map<String, CoursDirect>? lus = _lus;
    if (_arrete || lus == null || _aRelire.isEmpty) return;
    if (_aRelire.length > CadenceCoursDirect.lecturesSeules) return _toutLire();
    final int tour = _tour;
    final List<String> ids = _aRelire.toList();
    _aRelire.clear();
    try {
      final List<List<CoursDirect>> rendus = await Future.wait(
        ids.map((String id) => port.lire(seanceId: id)),
      );
      // Une lecture entiere est partie depuis : elle est plus recente.
      if (_arrete || tour != _tour) return;
      for (int i = 0; i < ids.length; i++) {
        final CoursDirect? c = rendus[i].firstOrNull;
        c == null ? lus.remove(ids[i]) : lus[ids[i]] = c;
      }
      _dire();
    } on Object {
      // Le filet relira tout.
      if (!_arrete) _armerHeure();
    }
  }

  void _dire() {
    final List<CoursDirect> cours = _lus!.values.toList()..sort(parGravite);
    flux.add(cours);
    _armerHeure();
  }

  /// Le premier cours que l'heure seule changera.
  void _armerHeure() {
    _heure?.cancel();
    Duration? dans;
    final Set<String> qui = <String>{};
    for (final CoursDirect c in _lus!.values) {
      final DateTime? p = c.prochainChangement;
      if (p == null) continue;
      final Duration d = p.difference(c.aCetInstant);
      if (dans == null || d < dans - const Duration(seconds: 1)) {
        dans = d;
        qui.clear();
      }
      if (d <= dans + const Duration(seconds: 1)) qui.add(c.seanceId);
    }
    if (dans == null) return;
    // Une demi-seconde de marge : jamais relu juste avant l'instant ; deux
    // secondes au moins, qu'une horloge bancale ne fasse pas tourner a vide.
    _heure = Timer(
      Duration(milliseconds: math.max(2000, dans.inMilliseconds + 500)),
      () {
        _aRelire.addAll(qui);
        unawaited(_relire());
      },
    );
  }
}
