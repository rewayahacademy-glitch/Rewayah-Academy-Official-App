// Les teintes des espaces (directeur, 22/12/2026 : « changer un peu de thème
// quand on change de space ») : lisibles partout, et chacune reconnaissable.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';

import 'support/contraste.dart';

void main() {
  // Les encres du Studio sont accordees a son fond : moins de paires interdites.
  for (final TeinteEspace teinte in TeinteEspace.values) {
    if (teinte == TeinteEspace.academie) continue;
    final bool studio = teinte == TeinteEspace.studio;
    testsDeContraste(
      '${teinte.name}, clair',
      AppPalette.claire().pourEspace(teinte),
      pairesInterditesSurFondsDoux: <String>{
        if (!studio) 'inkFaint / washAccent',
      },
    );
    testsDeContraste(
      '${teinte.name}, sombre',
      AppPalette.sombre().pourEspace(teinte),
      pairesInterditesSurFondsDoux: <String>{
        if (!studio) 'inkFaint / washSuccess',
        if (!studio) 'inkFaint / washWarning',
        'inkAlert / washWarning',
      },
    );
  }

  test('chaque espace a son fond et sa barre, de jour comme de nuit', () {
    for (final AppPalette base in <AppPalette>[
      AppPalette.claire(),
      AppPalette.sombre(),
    ]) {
      final List<AppPalette> tous = <AppPalette>[
        for (final TeinteEspace t in TeinteEspace.values) base.pourEspace(t),
      ];
      expect(
        tous.map((AppPalette p) => p.surfaceCanvas.background).toSet(),
        hasLength(tous.length),
      );
      expect(
        tous.map((AppPalette p) => p.surfaceActionDouce.background).toSet(),
        hasLength(tous.length),
      );
    }
  });
}
