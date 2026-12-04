import 'dart:js_interop';

@JS('window.rewayahZoneSureBas')
external JSNumber? get _zone;

/// La zone sure du bas mesuree par la page HTML (points CSS), 0 sans mesure.
double zoneSureBasPage() {
  final double v = _zone?.toDartDouble ?? 0;
  return v.isFinite && v > 0 ? v : 0;
}
