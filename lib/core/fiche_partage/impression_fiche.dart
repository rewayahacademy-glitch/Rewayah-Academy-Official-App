// LOT 7 : l'impression d'une fiche par le navigateur (CARTE-CONSEQUENCES §15 :
// « impression par le navigateur depuis une page de fiche dediee » ; aucune
// bibliotheque d'impression ni de PDF n'est ajoutee, `pubspec.yaml` n'est pas
// touche). La feuille est d'abord peinte par Flutter en PNG, puis posee seule,
// a la taille A4 exacte, dans un cadre invisible qui ouvre la fenetre
// d'impression du navigateur ; « Enregistrer en PDF » y est propose par le
// navigateur lui-meme.
//
// Hors du navigateur (mobile, bureau, tests), aucune impression : la page ne
// pose alors pas de bouton « Imprimer » (jamais un bouton qui ne peut pas
// aboutir), l'image reste a enregistrer.
library;

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'impression_fiche_memoire.dart'
    if (dart.library.js_interop) 'impression_fiche_web.dart';

/// Ouvre la fenetre d'impression du navigateur sur [png], une feuille A4
/// entiere, sous le titre [titre]. Leve si le navigateur refuse.
typedef ImprimerFiche = Future<void> Function(Uint8List png, String titre);

/// L'impression de l'application, ou `null` hors navigateur. Surcharge par les
/// tests.
final Provider<ImprimerFiche?> imprimerFicheProvider = Provider<ImprimerFiche?>(
  (Ref _) => imprimerFicheNatif(),
);
