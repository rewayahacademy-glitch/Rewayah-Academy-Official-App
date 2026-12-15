import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

// Le DOM reduit a ce qui sert : creer un cadre, le poser dans la page, lire
// sa fenetre et l'imprimer. `package:web` n'est qu'une dependance transitive
// du projet : on ne l'importe pas, comme `ouvreur_onglet_web.dart`.

@JS('document')
external _Document get _document;

extension type _Document._(JSObject _) implements JSObject {
  external _Cadre createElement(String nom);
  external _Element get body;
}

extension type _Element._(JSObject _) implements JSObject {
  external void appendChild(JSObject enfant);
}

extension type _Cadre._(JSObject _) implements JSObject {
  external void setAttribute(String nom, String valeur);
  external set srcdoc(String html);
  external set onload(JSFunction? rappel);
  external _Fenetre? get contentWindow;
  external void remove();
}

extension type _Fenetre._(JSObject _) implements JSObject {
  external void focus();
  external void print();
}

/// Le cadre de la derniere impression, retire a la suivante.
_Cadre? _precedent;

/// La page imprimee : l'image seule, a la taille A4, sans marge.
String _page(Uint8List png, String titre) =>
    '<!DOCTYPE html><html><head><meta charset="utf-8">'
    '<title>${const HtmlEscape().convert(titre)}</title>'
    '<style>@page{size:A4;margin:0}html,body{margin:0;padding:0}'
    'img{display:block;width:210mm;height:297mm}</style></head>'
    '<body><img alt="" src="data:image/png;base64,${base64Encode(png)}">'
    '</body></html>';

Future<void> _imprimer(Uint8List png, String titre) async {
  _precedent?.remove();
  final _Cadre cadre = _document.createElement('iframe')
    ..setAttribute(
      'style',
      'position:fixed;bottom:0;right:0;width:0;height:0;border:0',
    )
    ..setAttribute('aria-hidden', 'true');
  _precedent = cadre;
  final Completer<void> charge = Completer<void>();
  cadre.onload = () {
    if (!charge.isCompleted) charge.complete();
  }.toJS;
  cadre.srcdoc = _page(png, titre);
  _document.body.appendChild(cadre);
  await charge.future;
  final _Fenetre? fenetre = cadre.contentWindow;
  if (fenetre == null) {
    throw StateError('impression : cadre sans fenetre');
  }
  fenetre
    ..focus()
    ..print();
}

/// Dans un navigateur : l'impression.
Future<void> Function(Uint8List, String)? imprimerFicheNatif() => _imprimer;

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
    final JSPromise<JSAny?> promesse = pressePapiers.callMethod<JSPromise<JSAny?>>(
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
