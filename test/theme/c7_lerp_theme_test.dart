// C7-BUGS 1 (directeur, 01/12/2026 : « j'ai change le theme de l'appareil en
// plein cours et l'app a plante »), revue independante du pilote : la
// transition clair <-> sombre passe par `ThemeData.lerp` a chaque image de
// l'`AnimatedTheme`. Ce test parcourt t de 0 a 1 par pas de 0,1, dans les deux
// sens et pour chaque mode d'interface, et verifie que les extensions du
// depot survivent et que les styles de texte et de bouton se resolvent.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_metriques.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

void main() {
  for (final InterfaceMode mode in InterfaceMode.values) {
    for (final (Brightness, Brightness) sens in <(Brightness, Brightness)>[
      (Brightness.light, Brightness.dark),
      (Brightness.dark, Brightness.light),
    ]) {
      test('${mode.name}, ${sens.$1.name} vers ${sens.$2.name}', () {
        final ThemeData depart = AppTheme.pour(mode, sens.$1);
        final ThemeData arrivee = AppTheme.pour(mode, sens.$2);
        for (int i = 0; i <= 10; i++) {
          final double t = i / 10;
          final ThemeData theme = ThemeData.lerp(depart, arrivee, t);
          final String ou = 't = $t';
          expect(theme.extension<AppPalette>(), isNotNull, reason: ou);
          expect(theme.extension<AppMetriques>(), isNotNull, reason: ou);
          expect(theme.textTheme.labelLarge, isNotNull, reason: ou);
          expect(theme.textTheme.bodyMedium, isNotNull, reason: ou);
          for (final ButtonStyle? style in <ButtonStyle?>[
            theme.filledButtonTheme.style,
            theme.outlinedButtonTheme.style,
            theme.textButtonTheme.style,
            theme.elevatedButtonTheme.style,
          ]) {
            expect(
              () => style?.textStyle?.resolve(<WidgetState>{}),
              returnsNormally,
              reason: ou,
            );
          }
        }
      });
    }
  }
}
