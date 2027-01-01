import 'dart:js_interop';

import 'session_son.dart';

@JS('navigator.audioSession')
external _Session? get _session;

extension type _Session._(JSObject _) implements JSObject {
  external String get type;
  external set type(String valeur);
}

/// Lu par les lecons et le Coran (`outils/supports-vivants/moteur/voix.ts`).
@JS('rewayahMicroPris')
external set _microPris(bool pris);

/// Dans un navigateur. Seul Safari connait cette session.
SessionDeLAppareil sessionDeLAppareil() => const _SessionWeb();

class _SessionWeb implements SessionDeLAppareil {
  const _SessionWeb();

  @override
  set type(String valeur) {
    final _Session? s = _session;
    if (s != null && s.type != valeur) s.type = valeur;
  }

  @override
  set microPris(bool pris) => _microPris = pris;
}
