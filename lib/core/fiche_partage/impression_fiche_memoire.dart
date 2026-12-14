import 'dart:typed_data';

/// Hors navigateur (mobile, bureau, tests) : aucune impression.
Future<void> Function(Uint8List, String)? imprimerFicheNatif() => null;
