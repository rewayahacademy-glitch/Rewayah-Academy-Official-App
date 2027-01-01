import 'package:flutter/foundation.dart';

import 'session_son_appareil.dart'
    if (dart.library.js_interop) 'session_son_web.dart';

/// Qui tient le son de l'iPhone et de l'iPad : les jeux, ou le micro.
///
/// Dans Safari, `navigator.audioSession.type` vaut pour toute la page, cadres
/// compris. « playback » fait entendre un jeu meme quand l'appareil est en mode
/// silencieux ; mais tant qu'il est pose, Safari refuse le micro
/// (`MediaDevices::getUserMedia` de WebKit : « AudioSession category is not
/// compatible with audio capture »). Le micro passe donc toujours devant : la
/// session est rendue (« auto ») avant qu'on le demande, et plus rien ne la
/// reprend tant qu'il sert ou que la salle est ouverte.
class SessionSon {
  /// Cree la session sur [_appareil].
  @visibleForTesting
  SessionSon(this._appareil);

  /// Celle de l'application : il n'y en a qu'une par page.
  static SessionSon laSeule = SessionSon(sessionDeLAppareil());

  final SessionDeLAppareil _appareil;
  final Set<Object> _micros = Set<Object>.identity();

  /// Un jeu va se faire entendre, meme en mode silencieux. Sans effet tant que
  /// le micro est pris.
  void jouer() {
    if (_micros.isEmpty) _appareil.type = 'playback';
  }

  /// Rend la session : a la sortie d'un jeu, d'une lecon, d'un lecteur, et
  /// juste avant toute demande de micro.
  void rendre() => _appareil.type = 'auto';

  /// [qui] (la salle, l'essai du materiel) a besoin du micro, jusqu'a
  /// [laisserMicro]. Les pages integrees le lisent aussi.
  void prendreMicro(Object qui) {
    _micros.add(qui);
    _appareil.microPris = true;
    rendre();
  }

  /// [qui] n'a plus besoin du micro. Sans effet s'il ne l'avait pas.
  void laisserMicro(Object qui) {
    _micros.remove(qui);
    _appareil.microPris = _micros.isNotEmpty;
  }
}

/// Ce que la plateforme sait faire de la session.
abstract interface class SessionDeLAppareil {
  /// « auto » ou « playback ».
  set type(String valeur);

  /// Dit aux pages integrees que le micro est pris.
  set microPris(bool pris);
}
