import 'dart:typed_data';

/// Hors navigateur (mobile, bureau, tests) : aucune impression.
Future<void> Function(Uint8List, String)? imprimerFicheNatif() => null;

/// Hors navigateur : aucune copie d'image dans le presse-papiers.
Future<bool> Function(Uint8List)? copierImageFicheNatif() => null;
