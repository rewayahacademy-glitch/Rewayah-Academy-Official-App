// SALLE-ELEVE (directeur, 12/12/2026) : la salle vue par l'eleve et le
// tuteur. Un test par point du lot.
//
// - 9, 13 : la zone du chrono ne s'etire pas sur toute la largeur d'un
//   ordinateur ; au telephone, rien ne change ;
// - 4, 10, 14 : l'alerte du tour de reciter porte « Ouvrir mon micro » et une
//   seule impulsion, aucune sous « reduire les animations » ;
// - 7 : « Visite de controle possible. » disparait pendant la pause ;
// - 6 : le trait neutre est une encre sombre, la meme dans les deux themes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart';
import 'package:rewayah_academy/core/tc_outils/couleur_intention.dart';
import 'package:rewayah_academy/core/tc_outils/intention_pedagogique.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/marque_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/mention_seance.dart';
import 'package:rewayah_academy/features/salle_seance/pilote_dynamique.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../../support/demo/seance_demo.dart';

final DateTime _t0 = DateTime.utc(2026, 12, 12, 17);
final DateTime _maintenant = _t0.add(const Duration(minutes: 20));
final BornesChrono _bornes = BornesChrono(
  debutUtc: _t0,
  finPrevueUtc: _t0.add(const Duration(minutes: 60)),
);

VueSeance _vue({PauseSeance? pause}) => DonneesSeanceDemo.vue(
  RoleSeance.eleve,
  EtatDemoSalle.repos,
).copyWith(chrono: _bornes, pause: pause);

Future<void> _poser(
  WidgetTester tester,
  VueSeance vue, {
  required Size taille,
  bool reduit = false,
  AlerteChrono? alerte,
  Brightness luminosite = Brightness.light,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        horlogeChronoProvider.overrideWithValue(() => _maintenant),
      ],
      child: TranslationProvider(
        child: MediaQuery(
          data: MediaQueryData(size: taille, disableAnimations: reduit),
          child: MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, luminosite),
            home: Material(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: LayoutBuilder(
                    builder: (BuildContext _, BoxConstraints c) =>
                        alerte == null
                        ? ZoneChrono(vue: vue, largeur: c.maxWidth)
                        : DynamiqueChrono(
                            vue: vue,
                            avecChrono: true,
                            largeurMax: c.maxWidth,
                            alerte: alerte,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

AlerteChrono _alerteReciter(VoidCallback onMicro) => AlerteChrono(
  id: 'recitation-1',
  groupe: groupeRecitation,
  titre: "C'est à vous de réciter",
  detail: 'Ouvrez votre micro.',
  actions: <ActionAlerteChrono>[
    ActionAlerteChrono(
      libelle: t.salle.gestes.ouvrirMicro,
      principale: true,
      onPress: onMicro,
    ),
  ],
);

void main() {
  setUpAll(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('SALLE-ELEVE', () {
    testWidgets('9, 13 : un ordinateur ne l etire pas, un telephone si', (
      WidgetTester tester,
    ) async {
      await _poser(tester, _vue(), taille: const Size(1280, 800));
      expect(
        tester.getSize(find.byKey(ZoneChrono.cle)).width,
        ZoneChrono.plafondOrdinateur,
      );
      await _poser(tester, _vue(), taille: const Size(390, 844));
      expect(tester.getSize(find.byKey(ZoneChrono.cle)).width, 390 - 32);
    });

    testWidgets('9, 13 : l alerte deplie la zone sans depasser le plafond', (
      WidgetTester tester,
    ) async {
      await _poser(
        tester,
        _vue(),
        taille: const Size(1280, 800),
        alerte: _alerteReciter(() {}),
      );
      expect(find.byKey(DynamiqueChrono.cleAlerte), findsOneWidget);
      // Le bandeau ne prend pas « toute la largeur de l'ecran » (1280).
      expect(find.byKey(DynamiqueChrono.cleSurLaLargeur), findsNothing);
      await _poser(
        tester,
        _vue(),
        taille: const Size(390, 844),
        alerte: _alerteReciter(() {}),
      );
      expect(find.byKey(DynamiqueChrono.cleSurLaLargeur), findsOneWidget);
    });

    testWidgets('4 : « Ouvrir mon micro » est dans l alerte et agit', (
      WidgetTester tester,
    ) async {
      int ouvert = 0;
      await _poser(
        tester,
        _vue(),
        taille: const Size(390, 844),
        alerte: _alerteReciter(() => ouvert++),
      );
      expect(find.text('Ouvrir mon micro'), findsOneWidget);
      await tester.tap(find.text('Ouvrir mon micro'));
      await tester.pump();
      expect(ouvert, 1);
    });

    testWidgets('10, 14 : une impulsion, puis plus rien', (
      WidgetTester tester,
    ) async {
      const Key impulsion = ValueKey<String>('impulsion-signal');
      await _poser(
        tester,
        _vue(),
        taille: const Size(390, 844),
        alerte: _alerteReciter(() {}),
      );
      expect(find.byKey(impulsion), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      // Plus aucune animation de l'impulsion (le chrono vit seul).
      final Transform fin = tester.widget<Transform>(
        find
            .descendant(
              of: find.byKey(impulsion),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(fin.transform.storage[0], closeTo(1, 1e-6));
    });

    testWidgets('10 : aucune impulsion sous « reduire les animations »', (
      WidgetTester tester,
    ) async {
      await _poser(
        tester,
        _vue(),
        taille: const Size(390, 844),
        reduit: true,
        alerte: _alerteReciter(() {}),
      );
      expect(
        find.byKey(const ValueKey<String>('impulsion-signal')),
        findsNothing,
      );
    });

    testWidgets('7 : la mention disparait pendant la pause', (
      WidgetTester tester,
    ) async {
      await _poser(tester, _vue(), taille: const Size(390, 844));
      expect(find.byType(MentionSeance), findsOneWidget);
      await _poser(
        tester,
        _vue(
          pause: PauseSeance(
            statut: StatutPause.enCours,
            dureePrevueMinutes: 10,
            debutUtc: _maintenant.subtract(const Duration(minutes: 1)),
          ),
        ),
        taille: const Size(390, 844),
      );
      expect(find.byType(MentionSeance), findsNothing);
    });

    testWidgets('6 : le trait neutre se lit sur la page du theme', (
      WidgetTester tester,
    ) async {
      for (final Brightness b in Brightness.values) {
        final AppPalette palette = AppTheme.pour(
          InterfaceMode.standard,
          b,
        ).extension<AppPalette>()!;
        final Color c = CouleurIntention.encre(
          palette,
          IntentionPedagogique.aRevoir,
        ).couleur();
        final double lp = palette.surfaceRaised.background.computeLuminance();
        final double lc = c.computeLuminance();
        final double ratio = lp > lc
            ? (lp + 0.05) / (lc + 0.05)
            : (lc + 0.05) / (lp + 0.05);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: '$b');
      }
    });
  });
}
