// Lot salle 3, audit reseau du 25/10/2026 (decision du pilote) : le repli
// audio seul, avec hysteresis. Dart pur, sans SDK : le moteur LiveKit y lit
// ce qu'il doit faire, la salle ce qu'elle doit dire, sur la meme suite de
// mesures.

import 'video_session_provider.dart';

/// Le niveau de repli de la salle.
enum NiveauRepli {
  /// Aucun repli : la video circule normalement.
  aucun,

  /// Lien mediocre : les videos recues passent a la couche basse et la
  /// camera locale se coupe ; la voix continue.
  videoBasse,

  /// Lien perdu : les videos recues ne sont plus recues du tout ; la voix
  /// continue.
  audioSeul,
}

/// L'hysteresis du repli : on descend des la premiere mauvaise mesure, on ne
/// remonte qu'apres [mesuresPourRevenir] bonnes mesures consecutives (bonne ou
/// excellente). Une mesure inconnue ne change rien. Ainsi une suite mauvais,
/// bon, mauvais ne fait jamais clignoter la video.
///
/// **Le battement.** LiveKit ne publie la qualite du lien que lorsqu'elle
/// **change** : un lien qui passe de mediocre a bon et y reste ne donne qu'UNE
/// bonne mesure, et l'image ne revenait jamais (« Image coupee » restait
/// affiche). Le moteur appelle donc [battre] a intervalle regulier
/// ([intervalleBattement]) : la derniere qualite connue compte alors comme une
/// mesure de plus.
///
/// **Le retour prudent.** Une image revenue sur un lien trop etroit le remplit
/// de nouveau : elle repartait et revenait toutes les dix secondes. Une rechute
/// dans les [stabiliteApresRetour] double donc l'attente du retour suivant,
/// jusqu'a [mesuresPourRevenirMax].
class RepliAudio {
  /// Cree le repli. [horloge] : pour les tests.
  RepliAudio({DateTime Function()? horloge})
    : _horloge = horloge ?? DateTime.now;

  final DateTime Function() _horloge;

  /// Le nombre de bonnes mesures consecutives qui ramenent la video.
  static const int mesuresPourRevenir = 2;

  /// L'attente la plus longue apres des rechutes : environ 80 secondes.
  static const int mesuresPourRevenirMax = 16;

  /// Le temps qu'une image revenue doit tenir pour que la chute suivante ne
  /// compte pas comme une rechute.
  static const Duration stabiliteApresRetour = Duration(minutes: 2);

  /// Le temps entre deux battements.
  static const Duration intervalleBattement = Duration(seconds: 5);

  NiveauRepli _niveau = NiveauRepli.aucun;
  int _bonnes = 0;
  QualiteLien? _derniere;
  int _attente = mesuresPourRevenir;
  DateTime? _revenueA;

  void _tomber() {
    final DateTime? revenue = _revenueA;
    _revenueA = null;
    final bool rechute =
        revenue != null &&
        _horloge().difference(revenue) < stabiliteApresRetour;
    _attente = rechute
        ? (_attente * 2).clamp(mesuresPourRevenir, mesuresPourRevenirMax)
        : mesuresPourRevenir;
  }

  /// La derniere qualite mesuree, ou `null` avant la premiere.
  QualiteLien? get derniereMesure => _derniere;

  /// Rejoue la derniere qualite connue comme une nouvelle mesure. Sans
  /// mesure encore, ne change rien.
  NiveauRepli battre() {
    final QualiteLien? derniere = _derniere;
    return derniere == null ? _niveau : mesurer(derniere);
  }

  /// Le niveau courant.
  NiveauRepli get niveau => _niveau;

  /// Vrai quand l'image est coupee ou reduite (la salle le dit).
  bool get videoSuspendue => _niveau != NiveauRepli.aucun;

  /// Prend une mesure du lien et rend le niveau qui en resulte.
  NiveauRepli mesurer(QualiteLien lien) {
    if (lien != QualiteLien.inconnue) {
      _derniere = lien;
    }
    switch (lien) {
      case QualiteLien.perdue:
        _bonnes = 0;
        if (_niveau == NiveauRepli.aucun) _tomber();
        _niveau = NiveauRepli.audioSeul;
      case QualiteLien.mediocre:
        _bonnes = 0;
        if (_niveau == NiveauRepli.aucun) {
          _tomber();
          _niveau = NiveauRepli.videoBasse;
        }
      case QualiteLien.bonne || QualiteLien.excellente:
        if (_niveau != NiveauRepli.aucun) {
          _bonnes++;
          if (_bonnes >= _attente) {
            _bonnes = 0;
            _revenueA = _horloge();
            _niveau = NiveauRepli.aucun;
          }
        }
      case QualiteLien.inconnue:
        break;
    }
    return _niveau;
  }

  /// Revient a l'etat de depart (nouvelle entree en salle).
  void remettre() {
    _niveau = NiveauRepli.aucun;
    _bonnes = 0;
    _derniere = null;
    _attente = mesuresPourRevenir;
    _revenueA = null;
  }
}

/// L'envoi engorge (01/01/2027, la tablette d'une enseignante en plein cours).
///
/// Sur une liaison TCP trop etroite, rien ne se perd : tout s'empile derriere
/// l'image, la voix et la signalisation comprises. L'aller-retour a grimpe
/// jusqu'a 57 secondes pendant que LiveKit, qui juge surtout les pertes,
/// disait « excellente ». Cette garde lit donc l'aller-retour lui-meme.
///
/// Engorge : au moins [allerRetourLourd] pendant [tenueLourde], ou
/// [allerRetourCritique] une seule fois, ou plus aucune reponse depuis
/// [silenceMax]. Libre : moins de [allerRetourLibre] pendant [tenueLibre], ou
/// plus aucune mesure pendant [tenueSansLecture] : sans preuve, LiveKit juge.
class GardeEngorgement {
  /// Un aller-retour trop long s'il dure, en secondes.
  static const double allerRetourLourd = 1.5;

  /// Un aller-retour trop long des la premiere mesure, en secondes.
  static const double allerRetourCritique = 3;

  /// Un aller-retour de nouveau sain, en secondes.
  static const double allerRetourLibre = 0.8;

  /// Le temps qu'un aller-retour lourd doit tenir : un pic seul ne coupe rien.
  static const Duration tenueLourde = Duration(seconds: 4);

  /// Le navigateur interroge la liaison toutes les deux a trois secondes : ce
  /// silence veut dire que les reponses attendent dans la file.
  static const Duration silenceMax = Duration(seconds: 8);

  /// Le compteur des reponses doit avoir avance ce nombre de fois sur la
  /// liaison avant que son arret compte : un navigateur qui le laisse fige
  /// perdrait sinon sa camera sur une bonne liaison.
  static const int avancesPourCroire = 2;

  /// Le temps sans aucun aller-retour lu apres lequel l'engorgement ne se
  /// soutient plus.
  static const Duration tenueSansLecture = Duration(seconds: 30);

  /// Le temps sain avant de dire la liaison libre.
  static const Duration tenueLibre = Duration(seconds: 10);

  /// Le temps entre deux lectures.
  static const Duration intervalle = Duration(seconds: 2);

  bool _engorge = false;
  DateTime? _lourdDepuis;
  DateTime? _libreDepuis;
  num? _reponses;
  DateTime? _reponseA;
  DateTime? _lueA;
  int _avances = 0;
  DateTime? _videDepuis;

  /// Vrai tant que l'envoi est engorge.
  bool get engorge => _engorge;

  /// Prend une lecture faite a [a] : l'[allerRetour] de la liaison en secondes
  /// et le nombre de [reponses] recues depuis son ouverture. Une lecture vide
  /// ne change rien avant [tenueSansLecture].
  bool mesurer({
    required DateTime a,
    required num? allerRetour,
    required num? reponses,
  }) {
    final DateTime? lue = _lueA;
    _lueA = a;
    // Une page endormie ne lit rien : son reveil n'est pas un silence du lien.
    final bool suivie =
        lue != null && a.difference(lue) <= const Duration(seconds: 6);
    final num? avant = _reponses;
    if (reponses != null && avant != null && reponses > avant) _avances++;
    if (reponses == null) {
      _reponseA = null;
    } else if (reponses != _reponses || _reponseA == null || !suivie) {
      _reponseA = a;
    }
    _reponses = reponses;
    final DateTime? derniere = _reponseA;
    final bool muette =
        reponses != null &&
        derniere != null &&
        _avances >= avancesPourCroire &&
        a.difference(derniere) >= silenceMax;
    if (allerRetour == null && !muette) {
      if (a.difference(_videDepuis ??= a) >= tenueSansLecture) {
        _lourdDepuis = null;
        _libreDepuis = null;
        _engorge = false;
      }
      return _engorge;
    }
    _videDepuis = null;

    final num duree = allerRetour ?? 0;
    if (muette || duree >= allerRetourLourd) {
      _libreDepuis = null;
      final DateTime lourd = _lourdDepuis ??= a;
      if (muette ||
          duree >= allerRetourCritique ||
          a.difference(lourd) >= tenueLourde) {
        _engorge = true;
      }
    } else {
      _lourdDepuis = null;
      if (duree >= allerRetourLibre) {
        _libreDepuis = null;
      } else if (a.difference(_libreDepuis ??= a) >= tenueLibre) {
        _engorge = false;
      }
    }
    return _engorge;
  }

  /// La liaison a change (reprise, nouvelle salle) : les lectures repartent,
  /// mais un engorgement reste vrai tant que la neuve n'a pas fait ses preuves.
  void nouvelleLiaison() {
    _lourdDepuis = null;
    _libreDepuis = null;
    _reponses = null;
    _reponseA = null;
    _lueA = null;
    _avances = 0;
    _videDepuis = null;
  }

  /// Oublie tout (sortie de la salle).
  void remettre() {
    nouvelleLiaison();
    _engorge = false;
  }
}
