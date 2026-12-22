// L'impression directe : les pages, a leur taille en millimetres, posees seules
// dans un cadre invisible qui ouvre la fenetre d'impression du navigateur.
// Hors navigateur (mobile, bureau, tests) il n'y en a pas : l'ecran ne pose
// alors pas de bouton « Imprimer », le PDF reste a telecharger.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'format_page.dart';
import 'impression_memoire.dart'
    if (dart.library.js_interop) 'impression_web.dart';

/// Une page a imprimer : son image et sa taille sur le papier.
@immutable
class PageImprimee {
  /// Cree la page.
  const PageImprimee({required this.png, required this.format});

  /// L'image de la page entiere.
  final Uint8List png;

  /// Sa taille.
  final FormatPage format;
}

/// Ouvre la fenetre d'impression sur [pages], sous le titre [titre]. Leve si le
/// navigateur refuse.
typedef ImprimerPages = Future<void> Function(
  List<PageImprimee> pages,
  String titre,
);

/// L'impression de l'application, ou `null` hors navigateur.
final Provider<ImprimerPages?> imprimerPagesProvider = Provider<ImprimerPages?>(
  (Ref _) => imprimerPagesNatif(),
);
