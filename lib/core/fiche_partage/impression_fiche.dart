// La copie d'une image dans le presse-papiers du navigateur, pour « Envoyer
// par WhatsApp » sur ordinateur.
library;

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'impression_fiche_memoire.dart'
    if (dart.library.js_interop) 'impression_fiche_web.dart';

// Sur ordinateur, « Envoyer par WhatsApp » copie la feuille A4 dans le
// presse-papiers (`navigator.clipboard.write`, un `ClipboardItem` `image/png`)
// avant d'ouvrir WhatsApp Web ; l'administrateur la colle (Ctrl+V). Le
// `Clipboard` de Flutter ne copie que du texte.

/// Copie [png] dans le presse-papiers du navigateur ; rend `true` si la copie
/// a abouti, `false` sinon (navigateur sans `ClipboardItem`, refus, page non
/// sure). Ne leve jamais. L'ecriture part AVANT le premier `await` : elle doit
/// etre appelee dans le geste de la personne, l'image deja peinte.
typedef CopierImageFiche = Future<bool> Function(Uint8List png);

/// La copie d'image de l'application, ou `null` hors navigateur. Surchargee
/// par les tests.
final Provider<CopierImageFiche?> copierImageFicheProvider =
    Provider<CopierImageFiche?>((Ref _) => copierImageFicheNatif());
