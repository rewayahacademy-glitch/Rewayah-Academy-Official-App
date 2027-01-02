import 'dart:io';

import 'i18n/alleger_traductions.dart';

/// Le meme travail que `dart run build_runner build` pour les seuls textes, en
/// une seconde au lieu d'une minute :
///
///     dart run slang && dart run tool/alleger_traductions.dart
void main() {
  final Directory brut = Directory('tool/i18n/brut');
  final Map<String, String> textes = allegerTraductions(<String, String>{
    for (final File f in brut.listSync().whereType<File>())
      f.uri.pathSegments.last: f.readAsStringSync(),
  });
  for (final MapEntry<String, String> e in textes.entries) {
    File('lib/core/i18n/${e.key}').writeAsStringSync(e.value);
  }
}
