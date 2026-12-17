// SALLE-UX-1216, verificateur independant (16/12/2026) : avant l'heure
// officielle, « Debut a HH:MM » est dans LA capsule du chrono (meme hauteur,
// meme surface, meme encre que le decompte), et non en texte nu. Captures :
// ile du telephone et en-tete de l'ordinateur, clair et sombre, avant et
// apres T0 (`CAPTURE_DIR=... flutter test ...`). La salle reduite :
// `test/features/salle_seance/barre_reduite_dynamique_test.dart`.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart';
import 'package:rewayah_academy/core/video/signal_rappel.dart';
import 'package:rewayah_academy/core/widgets/chrono_vivant.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/chrome_seance.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart'
    show TeteSalleBornee;
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/seance_demo.dart';

void _rien() {}

const ActionsSeance _actions = ActionsSeance(
  onRetour: _rien,
  onQuitter: _rien,
  onNotifications: _rien,
  onReglages: _rien,
  onCompte: _rien,
);

final DateTime _t0 = DateTime.utc(2026, 12, 16, 18, 30);

VueSeance _vue() =>
    DonneesSeanceDemo.vue(RoleSeance.enseignant, EtatDemoSalle.repos).copyWith(
      chrono: BornesChrono(
        debutUtc: _t0,
        finPrevueUtc: _t0.add(const Duration(minutes: 60)),
      ),
    );

Future<void> _poser(
  WidgetTester tester, {
  required bool ordinateur,
  required ThemeMode mode,
  required DateTime maintenant,
}) async {
  final Size taille = ordinateur ? const Size(1440, 900) : const Size(390, 844);
  fixerVueCapture(tester, taille, 1);
  final VueSeance vue = _vue();
  await tester.pumpWidget(
    hoteCapture(
      Material(
        child: Align(
          alignment: Alignment.topLeft,
          child: ordinateur
              ? TeteSalleBornee(
                  children: <Widget>[ChromeSeance(vue: vue, actions: _actions)],
                )
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: DynamiqueChrono(
                    vue: vue,
                    avecChrono: true,
                    largeurMax: taille.width - 32,
                    microOuvert: false,
                  ),
                ),
        ),
      ),
      surcharges: <Override>[
        horlogeChronoProvider.overrideWithValue(() => maintenant),
        signalChronoProvider.overrideWithValue(() {}),
        signalRappelProvider.overrideWithValue(() {}),
      ],
      themeMode: mode,
    ),
  );
  // Le souffle d'entree de la capsule (ressort) se pose : la hauteur se
  // mesure telle qu'elle est peinte (`getRect`, transformations comprises).
  for (int i = 0; i < 3; i++) {
    await stabiliser(tester);
  }
}

({double hauteur, double haut, double ligne, Color? fond, Color? encre})
_mesure(WidgetTester tester) {
  final Finder capsule = find.byKey(ChronoVivant.cleCapsule);
  final BoxDecoration? deco =
      tester.widget<AnimatedContainer>(capsule).decoration as BoxDecoration?;
  final Finder texte = find.descendant(
    of: capsule,
    matching: find.byType(Text),
  );
  return (
    hauteur: tester.getRect(capsule).height,
    haut: tester.getRect(capsule).top,
    // Le bas du texte (meme style des deux cotes : meme ligne de base).
    ligne: tester.getRect(texte.last).bottom,
    fond: deco?.color,
    encre: tester.widget<Text>(texte.last).style?.color,
  );
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  for (final bool ordinateur in <bool>[false, true]) {
    for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      final String nom =
          '${ordinateur ? '1440-entete' : '390-ile'}-${mode.name}';
      testWidgets('$nom : avant T0, la meme capsule que le decompte', (
        WidgetTester tester,
      ) async {
        await _poser(
          tester,
          ordinateur: ordinateur,
          mode: mode,
          maintenant: _t0.subtract(const Duration(minutes: 3)),
        );
        expect(find.byKey(ChronoSalle.cleAvantDebut), findsOneWidget);
        expect(find.byKey(ChronoVivant.cleAvant), findsOneWidget);
        final avant = _mesure(tester);
        if (dossierCapture != null) {
          await capturer(tester, 'chrono-avant-$nom');
        }
        await _poser(
          tester,
          ordinateur: ordinateur,
          mode: mode,
          maintenant: _t0.add(const Duration(minutes: 1)),
        );
        expect(find.byKey(ChronoVivant.cleChiffres), findsOneWidget);
        final apres = _mesure(tester);
        if (dossierCapture != null) {
          await capturer(tester, 'chrono-apres-$nom');
        }
        expect(avant.hauteur, apres.hauteur);
        // SALLE-UX-SUITE-1216 : aucun saut au debut officiel.
        expect(avant.haut, apres.haut);
        expect(avant.ligne, apres.ligne);
        expect(avant.fond, apres.fond);
        expect(avant.encre, apres.encre);
      });
    }
  }
}
