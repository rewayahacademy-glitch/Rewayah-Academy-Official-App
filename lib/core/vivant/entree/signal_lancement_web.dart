import 'dart:js_interop';

@JS('window.rewayahLancement')
external JSFunction? get _rappel;

/// Previent l'ouverture HTML que `runApp` va etre appele. Sans rappel (page
/// sans ouverture) : rien.
void signalerLancement() {
  try {
    _rappel?.callAsFunction();
  } on Object {
    // L'ouverture garde alors son plafond (web/index.html).
  }
}
