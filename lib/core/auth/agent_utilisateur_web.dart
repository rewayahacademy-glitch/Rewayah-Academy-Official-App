import 'dart:js_interop';

@JS('navigator.userAgent')
external String? get _agent;

/// `navigator.userAgent`, ou `null` s'il est illisible.
String? agentUtilisateur() {
  try {
    return _agent;
  } on Object {
    return null;
  }
}
