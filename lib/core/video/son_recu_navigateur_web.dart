import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Vrai si un element `<audio>` de la salle (conteneur de LiveKit) a un flux
/// attache et reste en pause : le navigateur refuse de le lire. Faux s'il n'y
/// a aucun element (personne ne parle encore) ou si tous jouent.
bool sonRecuMuetDansLeNavigateur() {
  try {
    final JSObject document = globalContext.getProperty<JSObject>(
      'document'.toJS,
    );
    final JSObject liste = document.callMethod<JSObject>(
      'querySelectorAll'.toJS,
      '#livekit_audio_container audio'.toJS,
    );
    final int n = liste.getProperty<JSNumber>('length'.toJS).toDartInt;
    for (int i = 0; i < n; i++) {
      final JSObject element = liste.callMethod<JSObject>('item'.toJS, i.toJS);
      final bool attache = !element
          .getProperty<JSAny?>('srcObject'.toJS)
          .isNull;
      final bool enPause = element.getProperty<JSBoolean>('paused'.toJS).toDart;
      if (attache && enPause) {
        return true;
      }
    }
    return false;
  } on Object {
    return false;
  }
}
