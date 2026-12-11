// C7-BUGS 5 (directeur, 01/12/2026 : « le bottom nav doit avoir un peu
// d'ombre pour le detacher de l'arriere-plan, actuellement il se fond »).
//
// Cause : la pilule de la barre du bas (et le cercle Compte, et leur cou de
// matiere) portaient l'ombre des cartes (`AppElevation.niveau1`, 4 et 6 %),
// sur un fond a peine plus fonce qu'elle. Correctif dans le composant commun
// (`NavShell`, `CercleSelectionnable`), par un jeton d'elevation unique
// (`AppElevation.barreBasse`) : les quatre espaces en heritent.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/theme/app_radius.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../support/harnais.dart';

/// L'opacite la plus forte d'une liste d'ombres.
double _opaciteMax(List<BoxShadow> ombres) => ombres.fold<double>(
  0,
  (double m, BoxShadow o) => o.color.a > m ? o.color.a : m,
);

void main() {
  for (final AppRole role in <AppRole>[
    AppRole.guardian,
    AppRole.student,
    AppRole.teacher,
  ]) {
    testWidgets('C7-BUGS 5 : la pilule de la barre du bas ($role) porte une '
        'ombre qui la detache du fond', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          NavShell(
            destinations: destinationsPour(
              role: role,
              mode: InterfaceMode.standard,
            ),
            indexActif: 0,
            onAller: (_) {},
            child: const PageShell(child: SizedBox(key: Key('contenu'))),
          ),
          surcharges: <Override>[sansPersonneConnectee()],
        ),
      );
      await tester.pumpAndSettle();
      final AppPalette palette = AppPalette.of(
        tester.element(find.byKey(const Key('contenu'))),
      );
      final Iterable<BoxDecoration> pilules = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((DecoratedBox b) => b.decoration)
          .whereType<BoxDecoration>()
          .where(
            (BoxDecoration d) =>
                d.borderRadius == AppRadius.arrondiFull &&
                d.color == palette.surfaceMatiere.background &&
                d.boxShadow != null,
          );
      expect(pilules, isNotEmpty);
      for (final BoxDecoration d in pilules) {
        // Avant : 0,06 au plus, la barre se fondait dans la page.
        expect(_opaciteMax(d.boxShadow!), greaterThanOrEqualTo(0.15));
      }
    });
  }
}
