// `build` vient avec `build_runner`, seul declare dans `pubspec.yaml`.
// ignore: depend_on_referenced_packages
import 'package:build/build.dart';

import 'alleger_traductions.dart';

/// Ecrit `lib/core/i18n/strings*.g.dart` depuis ce que `dart run slang` a pose
/// dans `tool/i18n/brut/` (voir `slang.yaml` et `build.yaml`).
Builder constructeurTextes(BuilderOptions options) => _ConstructeurTextes();

const List<String> _fichiers = <String>[
  'strings.g.dart',
  'strings_fr.g.dart',
  'strings_ar.g.dart',
  'strings_en.g.dart',
  'strings_es.g.dart',
  'strings_pt.g.dart',
];

const String _entree = 'tool/i18n/brut/strings.g.dart';

class _ConstructeurTextes implements Builder {
  @override
  final Map<String, List<String>> buildExtensions = <String, List<String>>{
    '^$_entree': <String>[
      for (final String nom in _fichiers) 'lib/core/i18n/$nom',
    ],
  };

  @override
  Future<void> build(BuildStep etape) async {
    final String paquet = etape.inputId.package;
    final Map<String, String> brut = <String, String>{
      for (final String nom in _fichiers)
        nom: await etape.readAsString(AssetId(paquet, 'tool/i18n/brut/$nom')),
    };
    for (final MapEntry<String, String> e in allegerTraductions(brut).entries) {
      await etape.writeAsString(
        AssetId(paquet, 'lib/core/i18n/${e.key}'),
        e.value,
      );
    }
  }
}
