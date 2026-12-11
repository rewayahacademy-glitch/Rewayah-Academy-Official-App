// C7-BUGS 5 (directeur, 01/12/2026 : « le bottom nav doit avoir un peu
// d'ombre pour le detacher de l'arriere-plan, actuellement il se fond »),
// remplace par COHERENCE-VISUELLE (directeur, 11/12/2026 : l'ombre est
// « primitive, années 1990 » ; une couleur « légèrement » différente de la
// page).
//
// La pilule de la barre du bas (et le cercle Compte) ne porte plus aucune
// ombre ; elle se detache de la page par sa teinte
// (`AppPalette.surfaceMatiere`), en clair comme en sombre, et ses icones
// restent lisibles sur elle (4,5:1 au moins).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/theme/app_radius.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../support/harnais.dart' show sansPersonneConnectee;

double _contraste(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double haut = la > lb ? la : lb;
  final double bas = la > lb ? lb : la;
  return (haut + 0.05) / (bas + 0.05);
}

void main() {
  for (final Brightness lum in Brightness.values) {
    for (final AppRole role in <AppRole>[
      AppRole.guardian,
      AppRole.student,
      AppRole.teacher,
    ]) {
      testWidgets('COHERENCE-VISUELLE : la barre du bas ($role, ${lum.name}) '
          'n\'a aucune ombre et se detache de la page par sa teinte', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[sansPersonneConnectee()],
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.pour(InterfaceMode.standard, lum),
                home: NavShell(
                  destinations: destinationsPour(
                    role: role,
                    mode: InterfaceMode.standard,
                  ),
                  indexActif: 0,
                  onAller: (_) {},
                  child: const PageShell(child: SizedBox(key: Key('contenu'))),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final AppPalette palette = AppPalette.of(
          tester.element(find.byKey(const Key('contenu'))),
        );
        final Iterable<BoxDecoration> decors = tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byKey(NavShell.barreBasseKey),
                matching: find.byType(DecoratedBox),
              ),
            )
            .map((DecoratedBox b) => b.decoration)
            .whereType<BoxDecoration>();
        expect(
          decors.where((BoxDecoration d) => d.boxShadow?.isNotEmpty ?? false),
          isEmpty,
          reason: 'aucune ombre dans la barre',
        );
        final Iterable<BoxDecoration> pilules = decors.where(
          (BoxDecoration d) =>
              d.borderRadius == AppRadius.arrondiFull &&
              d.color == palette.surfaceMatiere.background,
        );
        expect(pilules, isNotEmpty);
        // Avant : 1,14:1 en clair, la barre se fondait dans la page.
        expect(
          _contraste(
            palette.surfaceMatiere.background,
            palette.surfaceCanvas.background,
          ),
          greaterThanOrEqualTo(1.3),
        );
        // Les icones au repos et la pastille de l'onglet ouvert.
        expect(
          _contraste(
            palette.surfaceMatiere.onBackground,
            palette.surfaceMatiere.background,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contraste(
            palette.selectionBarre.onBackground,
            palette.selectionBarre.background,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contraste(
            palette.selectionBarre.background,
            palette.surfaceMatiere.background,
          ),
          greaterThan(1.4),
        );
      });
    }
  }
}
