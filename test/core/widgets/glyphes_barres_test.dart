// C5-ICONES (03/12/2026) : deux destinations d'une meme barre ne partagent
// jamais un glyphe. « Ma classe » et « Apprendre » portaient la meme toque
// (0xe62c) dans la barre de l'eleve ; aucune barre ne doit plus s'y exposer.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

void _sansDoublon(String barre, List<(String, AppIcon)> entrees) {
  final Map<int, String> vus = <int, String>{};
  for (final (String nom, AppIcon icone) in entrees) {
    final int glyphe = icone.repos.codePoint;
    expect(
      vus.containsKey(glyphe),
      isFalse,
      reason:
          '$barre : « $nom » et « ${vus[glyphe]} » partagent le glyphe '
          '0x${glyphe.toRadixString(16)}',
    );
    vus[glyphe] = nom;
  }
}

void main() {
  group('Glyphes des barres', () {
    for (final AppRole role in AppRole.values) {
      for (final InterfaceMode mode in InterfaceMode.values) {
        for (final bool adulte in <bool>[false, true]) {
          if (adulte && role != AppRole.student) continue;
          test('${role.name} / ${mode.name}${adulte ? ' adulte' : ''}', () {
            _sansDoublon('${role.name} / ${mode.name}', <(String, AppIcon)>[
              for (final Destination d in destinationsPour(
                role: role,
                mode: mode,
                eleveAdulte: adulte,
              ))
                (d.chemin, d.icone),
            ]);
          });
        }
      }
    }

    test("direction : les domaines de l'administration", () {
      _sansDoublon('direction', <(String, AppIcon)>[
        for (final AdminDomaine d in AdminDomaine.values) (d.name, d.icone),
      ]);
    });
  });
}
