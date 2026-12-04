// C6-CHARGEMENT, defaut de la page d'entree (PE-F8, vu en production le
// 21/11/2026 : « pendant l'ecriture de sa phrase, un mot passe sur la toque de
// Praxis ») : la coquille de la page de connexion, image par image pendant que Praxis
// ecrit sa phrase. A chaque image, aucun mot (en vol vers sa place, puis en
// envol vers la porte) ne touche la toque ni le haut du visage ; deux captures par cas : des mots en vol, puis la phrase
// posee. A 390, 412, 1280 et 1440 points, en clair et en sombre, en francais
// et en arabe.
//
// Saute sans CAPTURE_DIR. Sortie de preuve :
// docs/current/captures/E2E/C6-CHARGEMENT/.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_entree.dart';
import 'package:rewayah_academy/features/connexion/coquille_praxis.dart';
import 'package:rewayah_academy/features/connexion/scenes_entree.dart';

import '../support/harnais.dart';
import 'outil_capture.dart';

/// La coquille de la page d'entree, avec un formulaire de la hauteur du vrai
/// (adresse, bouton, Google) : la scene et ses phrases sont les vraies.
Future<void> _monter(WidgetTester tester, ThemeMode mode, Size taille) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      CoquillePraxis(
        situation: SituationEntree.arrivee,
        formulaire: (bool _) => const SizedBox(height: 280),
      ),
      themeMode: mode,
      surcharges: <Override>[
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      ],
    ),
  );
  await tester.pump();
}

/// Les mots qui touchent la toque a cette image, en vol comme en envol vers
/// la porte (le calcul meme de `ScenePeintre`, `Theatre.motPeint`).
List<String> _surLaToque(Theatre th) {
  final Parole? pa = th.parole;
  if (pa == null || th.reduit) return const <String>[];
  final Rect zone = th.zoneSansMots;
  final List<String> fautes = <String>[];
  for (final MotVol m in pa.mots) {
    final ({Offset pos, double sc, double o})? v = th.motPeint(m);
    if (v == null) continue;
    final Rect r = Rect.fromCenter(
      center: v.pos,
      width: m.taille.width * v.sc,
      height: m.taille.height * v.sc,
    );
    if (r.overlaps(zone)) {
      fautes.add('$r sur $zone (t=${m.t.x}, e=${m.s.x})');
    }
  }
  return fautes;
}

int _enVol(Theatre th) =>
    th.parole?.mots
        .where((MotVol m) => m.ne && m.t.x > 0.2 && m.t.x < 0.8)
        .length ??
    0;

void main() {
  group('Capture : C6-CHARGEMENT, mots et toque', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    final List<(Size, ThemeMode, AppLocale)> cas =
        <(Size, ThemeMode, AppLocale)>[
          // Reprise du pilote du 04/12/2026 : 390, 412, 1280 et 1440, en
          // clair et en sombre, en francais et en arabe.
          for (final AppLocale langue in <AppLocale>[
            AppLocale.fr,
            AppLocale.ar,
          ])
            for (final Size taille in const <Size>[
              Size(390, 844),
              Size(412, 915),
              Size(1280, 800),
              Size(1440, 900),
            ])
              for (final ThemeMode mode in <ThemeMode>[
                ThemeMode.light,
                ThemeMode.dark,
              ])
                (taille, mode, langue),
        ];
    for (final (Size taille, ThemeMode mode, AppLocale langue) in cas) {
      final String n =
          '${taille.width.toInt()}x${taille.height.toInt()}-'
          '${mode == ThemeMode.light ? 'clair' : 'sombre'}'
          '${langue == AppLocale.ar ? '-arabe' : ''}';
      testWidgets('connexion, la phrase de Praxis $n', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        await _monter(tester, mode, taille);
        final CoquillePraxisState etat = tester.state(
          find.byType(CoquillePraxis),
        );
        final Theatre th = etat.regie.th;
        final List<String> fautes = <String>[];
        int mieux = 0, images = 0;
        bool parle = false, finie = false;
        // Vingt secondes au plus, image par image, jusqu'a la fin de la phrase.
        for (int i = 0; i < 1200 && !finie; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          fautes.addAll(_surLaToque(th));
          if (th.parole != null) {
            parle = true;
            images++;
          }
          // Seconde reprise du pilote (04/12/2026) : « connexion-phrase »
          // se prend une fois la premiere phrase finie (`th.parole` nulle),
          // jamais pendant le vol des mots.
          if (parle && !finie && th.parole == null) {
            finie = true;
            debugPrint('PNG ${await capturer(tester, 'connexion-phrase-$n')}');
          }
          final int vol = _enVol(th);
          if (vol > mieux) {
            mieux = vol;
            debugPrint(
              'PNG ${await capturer(tester, 'connexion-mots-en-vol-$n')}',
            );
          }
        }
        debugPrint(
          '$n : $images images avec une phrase, ${fautes.length} sur la toque',
        );
        expect(parle, isTrue, reason: 'Praxis doit ecrire une phrase');
        expect(finie, isTrue, reason: 'la phrase doit finir');
        expect(fautes, isEmpty);
      });
    }
  });
}
