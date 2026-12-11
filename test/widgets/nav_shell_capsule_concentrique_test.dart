// GARDE-FOUS-COHERENCE (11/12/2026), regle `rayon-imbrique` : une forme
// arrondie posee dans une autre, avec une marge entre les deux, porte le
// rayon interieur `AppRadius.interieur(exterieur, marge)` et la meme marge de
// tous les cotes, sinon les deux courbes ne sont plus paralleles.
//
// Une detection fiable par regex est impossible (la marge, le conteneur et
// l'enfant arrondis vivent souvent dans trois widgets differents) : ce test
// mesure le cas qui a ete releve, la capsule de l'onglet ouvert de la barre
// flottante (`NavShell`, `retraitCapsule`). A 390 de large, pour chaque
// onglet ouvert a son tour, la capsule doit etre a la meme distance du bord
// de la pilule en haut et en bas, et a la meme distance des bords de sa
// colonne a gauche et a droite, soit `NavShell.retraitCapsule`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';

import '../support/harnais.dart';

// Mesure du 11/12/2026 sur main (449ea0802) : haut 4 et bas 4, mais gauche
// et droite 11 a 12 (la capsule etait centree dans une colonne plus large
// qu'elle). Corrige par COHERENCE-VISUELLE : la capsule remplit sa colonne.

void main() {
  final List<Destination> destinations = destinationsPour(
    role: AppRole.guardian,
    mode: InterfaceMode.standard,
  );
  final List<int> onglets = <int>[
    for (int i = 0; i < destinations.length; i++)
      if (!destinations[i].compte) i,
  ];

  for (final int index in onglets) {
    testWidgets(
      '390 : capsule de « ${destinations[index].chemin} » a marges egales',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          hote(
            NavShell(
              destinations: destinations,
              indexActif: index,
              onAller: (_) {},
              child: const SizedBox.expand(),
            ),
            surcharges: <Override>[sansPersonneConnectee()],
          ),
        );
        await tester.pumpAndSettle();

        final BuildContext contexte = tester.element(
          find.byKey(NavShell.barreBasseKey),
        );
        final AppPalette palette = AppPalette.of(contexte);
        final Color doux = palette.selectionBarre.background;
        final Finder dansLaBarre = find.descendant(
          of: find.byKey(NavShell.barreBasseKey),
          matching: find.byType(DecoratedBox),
        );
        bool estBoite(Widget w, bool Function(BoxDecoration d) test) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            test(w.decoration as BoxDecoration);
        // La pilule : la plus large des boites de la matiere de la barre (le
        // cercle Compte a la meme matiere).
        final List<Element> ombrees = dansLaBarre
            .evaluate()
            .where(
              (Element e) => estBoite(
                e.widget,
                (BoxDecoration d) =>
                    d.color == palette.surfaceMatiere.background,
              ),
            )
            .toList();
        expect(ombrees, isNotEmpty);
        ombrees.sort(
          (Element a, Element b) => tester
              .getRect(find.byElementPredicate((Element e) => e == b))
              .width
              .compareTo(
                tester
                    .getRect(find.byElementPredicate((Element e) => e == a))
                    .width,
              ),
        );
        final Finder pilule = find.byElementPredicate(
          (Element e) => e == ombrees.first,
        );
        // La capsule : le fond doux arrondi pose dans l'onglet ouvert (la
        // goutte de l'effet liquide, hors des onglets, n'en est pas une).
        final Finder capsule = find
            .descendant(
              of: find.descendant(
                of: find.byKey(NavShell.barreBasseKey),
                matching: find.byType(Pressable),
              ),
              matching: find.byWidgetPredicate(
                (Widget w) => estBoite(w, (BoxDecoration d) => d.color == doux),
              ),
            )
            .first;
        final Finder colonne = find
            .ancestor(of: capsule, matching: find.byType(Pressable))
            .first;

        final Rect p = tester.getRect(pilule);
        final Rect c = tester.getRect(capsule);
        final Rect o = tester.getRect(colonne);
        final Map<String, double> marges = <String, double>{
          'haut': c.top - p.top,
          'bas': p.bottom - c.bottom,
          'gauche': c.left - o.left,
          'droite': o.right - c.right,
        };
        for (final MapEntry<String, double> m in marges.entries) {
          expect(
            m.value,
            moreOrLessEquals(NavShell.retraitCapsule, epsilon: 0.5),
            reason: 'marge ${m.key} de la capsule : $marges',
          );
        }
      },
    );
  }
}
