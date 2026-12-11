// FERMETURE-15, revue finale du 04/12 (point 3) : l'heure du serveur se relit
// a chaque entree dans la salle, pour tous les roles. Une ancre mesuree a
// l'Accueil n'est pas reprise telle quelle par la salle.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/signal_rappel.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../../support/harnais.dart' show FauxMoteurSalle;
import '../../support/salle_chrono.dart';

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final String role in <String>['student', 'teacher']) {
    testWidgets('$role : entrer dans la salle relit l\'heure du serveur', (
      WidgetTester tester,
    ) async {
      int mesures = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...surchargesSalleChrono(
              role,
              FauxMoteurSalle(),
              moderer: role == 'teacher',
              autres: <Override>[
                signalRappelProvider.overrideWithValue(() {}),
                signalChronoProvider.overrideWithValue(() {}),
              ],
            ),
            ancreServeurMesureeProvider.overrideWith((Ref _) async {
              mesures++;
              return null;
            }),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              home: const SallePage(seanceId: 's1'),
            ),
          ),
        ),
      );
      // La premiere lecture (celle de l'Accueil, ou du premier dessin) est
      // suivie d'une seconde a l'entree.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      expect(mesures, 2);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
