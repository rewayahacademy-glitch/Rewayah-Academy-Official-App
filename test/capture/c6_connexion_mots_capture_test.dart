// C6-CHARGEMENT, defaut de la page d'entree (PE-F8, vu en production le
// 21/11/2026 : « pendant l'ecriture de sa phrase, un mot passe sur la toque de
// Praxis ») : la coquille de la page de connexion, image par image pendant que Praxis
// ecrit sa phrase. A chaque image, aucun mot en vol ne touche la toque ni le
// haut du visage ; deux captures par cas : des mots en vol, puis la phrase
// posee. A 412, 1280 et 1440 points, en clair et en sombre, et en arabe a 412.
//
// Saute sans CAPTURE_DIR. Sortie de preuve :
// docs/current/captures/E2E/C6-CHARGEMENT/.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/vivant/entree/lumiere_entree.dart';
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

/// Les mots en vol qui touchent la toque a cette image (meme calcul que
/// `ScenePeintre`, hors envol final vers la porte).
List<String> _surLaToque(Theatre th) {
  final Parole? pa = th.parole;
  if (pa == null || th.reduit) return const <String>[];
  final Rect zone = th.zoneSansMots;
  final List<String> fautes = <String>[];
  for (final MotVol m in pa.mots) {
    if (!m.ne || m.s.x > 0.001) continue;
    final double tt = cl(m.t.x, 0, 1.2);
    final double sc = 0.12 + 0.88 * tt;
    final Offset p = trajetMot(m.naissance, m.fin, tt, zone, m.taille);
    final Rect r = Rect.fromCenter(
      center: p,
      width: m.taille.width * sc,
      height: m.taille.height * sc,
    );
    if (r.overlaps(zone)) fautes.add('$r sur $zone (t=$tt)');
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
          for (final Size taille in const <Size>[
            Size(412, 915),
            Size(1280, 800),
            Size(1440, 900),
          ])
            for (final ThemeMode mode in <ThemeMode>[
              ThemeMode.light,
              ThemeMode.dark,
            ])
              (taille, mode, AppLocale.fr),
          (const Size(412, 915), ThemeMode.light, AppLocale.ar),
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
        bool parle = false;
        // Dix secondes, image par image.
        for (int i = 0; i < 600; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          fautes.addAll(_surLaToque(th));
          if (th.parole != null) {
            parle = true;
            images++;
          }
          final int vol = _enVol(th);
          if (vol > mieux) {
            mieux = vol;
            debugPrint(
              'PNG ${await capturer(tester, 'connexion-mots-en-vol-$n')}',
            );
          }
        }
        debugPrint('PNG ${await capturer(tester, 'connexion-phrase-$n')}');
        debugPrint(
          '$n : $images images avec une phrase, ${fautes.length} sur la toque',
        );
        expect(parle, isTrue, reason: 'Praxis doit ecrire une phrase');
        expect(fautes, isEmpty);
      });
    }
  });
}
