import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

// Le presse-papiers d'image (WHATSAPP-FICHE) : `Blob`, `ClipboardItem` et
// `navigator.clipboard.write`, reduits a ce qui sert. Un navigateur qui n'a
// pas `ClipboardItem` (Firefox ancien) rend `false` sans lever.

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external factory _Blob(JSArray<JSAny> morceaux, _OptionsBlob options);
}

extension type _OptionsBlob._(JSObject _) implements JSObject {
  external factory _OptionsBlob({required String type});
}

@JS('ClipboardItem')
extension type _ElementPressePapiers._(JSObject _) implements JSObject {
  external factory _ElementPressePapiers(JSObject donnees);
}

Future<bool> _copierImage(Uint8List png) async {
  try {
    if (!globalContext.has('ClipboardItem')) return false;
    final JSObject? navigateur = globalContext.getProperty<JSObject?>(
      'navigator'.toJS,
    );
    final JSObject? pressePapiers = navigateur?.getProperty<JSObject?>(
      'clipboard'.toJS,
    );
    if (pressePapiers == null || !pressePapiers.has('write')) return false;
    final JSObject donnees = JSObject()
      ..setProperty(
        'image/png'.toJS,
        _Blob(<JSAny>[png.toJS].toJS, _OptionsBlob(type: 'image/png')),
      );
    // Appele dans le geste : aucun `await` avant `write`.
    final JSPromise<JSAny?> promesse = pressePapiers
        .callMethod<JSPromise<JSAny?>>(
          'write'.toJS,
          <JSObject>[_ElementPressePapiers(donnees)].toJS,
        );
    await promesse.toDart;
    return true;
  } on Object {
    return false;
  }
}

/// Dans un navigateur : la copie de l'image dans le presse-papiers.
Future<bool> Function(Uint8List)? copierImageFicheNatif() => _copierImage;
