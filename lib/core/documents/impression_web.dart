import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'impression.dart';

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

/// Le document imprime : une image par feuille, a sa taille, sans marge. Toutes
/// les feuilles ont la taille de la premiere.
String _html(List<PageImprimee> pages, String titre) {
  final String taille =
      '${pages.first.format.largeurMm}mm ${pages.first.format.hauteurMm}mm';
  final StringBuffer b = StringBuffer(
    '<!DOCTYPE html><html><head><meta charset="utf-8">'
    '<title>${const HtmlEscape().convert(titre)}</title>'
    '<style>@page{size:$taille;margin:0}html,body{margin:0;padding:0}'
    'img{display:block;break-after:page}img:last-child{break-after:auto}'
    '</style></head><body>',
  );
  for (final PageImprimee p in pages) {
    b.write(
      '<img alt="" style="width:${p.format.largeurMm}mm;'
      'height:${p.format.hauteurMm}mm" '
      'src="data:image/png;base64,${base64Encode(p.png)}">',
    );
  }
  return (b..write('</body></html>')).toString();
}

Future<void> _imprimer(List<PageImprimee> pages, String titre) async {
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
  cadre.srcdoc = _html(pages, titre);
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
ImprimerPages? imprimerPagesNatif() => _imprimer;
