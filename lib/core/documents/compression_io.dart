import 'dart:io';
import 'dart:typed_data';

/// Hors navigateur : le zlib de la plateforme.
Future<Uint8List?> compresserNatif(Uint8List octets) async =>
    Uint8List.fromList(zlib.encode(octets));
