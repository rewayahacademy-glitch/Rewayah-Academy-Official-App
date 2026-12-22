import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('CompressionStream')
extension type _Compression._(JSObject _) implements JSObject {
  external factory _Compression(String format);
}

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external factory _Blob(JSArray<JSAny> morceaux);
  external JSObject stream();
}

@JS('Response')
extension type _Reponse._(JSObject _) implements JSObject {
  external factory _Reponse(JSObject corps);
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

/// Dans un navigateur : son propre compresseur (`deflate` y designe le format
/// zlib, celui d'un PDF). `null` s'il ne l'a pas : la version en Dart sert.
Future<Uint8List?> compresserNatif(Uint8List octets) async {
  if (!globalContext.has('CompressionStream')) return null;
  try {
    final JSObject flux = _Blob(<JSAny>[octets.toJS].toJS)
        .stream()
        .callMethod<JSObject>('pipeThrough'.toJS, _Compression('deflate'));
    final JSArrayBuffer tampon = await _Reponse(flux).arrayBuffer().toDart;
    return tampon.toDart.asUint8List();
  } on Object {
    return null;
  }
}
