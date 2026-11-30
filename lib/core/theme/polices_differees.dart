import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

import '../observabilite/journal_dev.dart';

/// Les polices chargees apres la premiere image, hors du manifeste des
/// polices (lot ouverture rapide, 29/10/2026).
///
/// Le moteur web de Flutter attend toutes les polices de
/// `assets/FontManifest.json` avant sa premiere image. Une famille deplacee
/// de la section `fonts` du pubspec vers la section `assets` en sort, et se
/// charge ici, sous son nom de famille, depuis son asset.
///
/// Regle du directeur du 05/11 (lot 22 a) : la police arabe d'interface
/// n'est chargee qu'en arabe ([chargerPoliceArabe], appele quand l'arabe est
/// applique). Les deux polices du Coran ne sont plus ici : le moteur des
/// livres les charge a la demande et les precharge au bon moment (lot
/// LIVRES-1, `lib/core/livres/catalogue_livres.dart`).
const Map<String, String> policesDifferees = <String, String>{
  'NotoSansArabic': 'assets/fonts/NotoSansArabic-Variable.ttf',
};

/// La police arabe d'interface, chargee seulement en arabe.
const String policeArabeInterface = 'NotoSansArabic';

/// Charge celles des [familles] que le manifeste des polices ne declare pas ;
/// rend les familles chargees. Ne leve jamais : une police qui manque laisse
/// le texte dans la police de repli, l'application continue.
Future<List<String>> chargerPolicesDifferees({
  required Iterable<String> familles,
  AssetBundle? paquet,
}) async {
  final Set<String> voulues = <String>{...familles};
  final AssetBundle source = paquet ?? rootBundle;
  final Set<String> declarees = <String>{};
  try {
    final Object? manifeste = jsonDecode(
      await source.loadString('FontManifest.json'),
    );
    if (manifeste is List<Object?>) {
      for (final Object? entree in manifeste) {
        if (entree is Map<String, Object?> && entree['family'] is String) {
          declarees.add(entree['family']! as String);
        }
      }
    }
  } on Object catch (erreur) {
    journalDev('Manifeste des polices illisible : $erreur');
    return const <String>[];
  }
  final List<String> chargees = <String>[];
  for (final MapEntry<String, String> police in policesDifferees.entries) {
    if (!voulues.contains(police.key) || declarees.contains(police.key)) {
      continue;
    }
    try {
      await (FontLoader(police.key)..addFont(source.load(police.value))).load();
      chargees.add(police.key);
    } on Object catch (erreur) {
      journalDev('Police ${police.key} non chargee : $erreur');
    }
  }
  return chargees;
}

Future<List<String>>? _policeArabe;

/// Charge la police arabe d'interface, une seule fois pour la vie de
/// l'application, si le manifeste ne la declare pas deja. Appele quand
/// l'arabe est applique (`appliquerPreferenceLangue`) : une personne qui
/// ouvre l'application en francais ne la telecharge jamais.
Future<List<String>> chargerPoliceArabe({AssetBundle? paquet}) =>
    _policeArabe ??= chargerPolicesDifferees(
      paquet: paquet,
      familles: const <String>[policeArabeInterface],
    );

/// Oublie le chargement deja fait (tests).
@visibleForTesting
void oublierPoliceArabe() => _policeArabe = null;
