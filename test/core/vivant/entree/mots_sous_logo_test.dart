// ECRAN-CHARGEMENT-LOGO (directeur, 16/12/2026 : « j'ai bien dit RIEN SUR LE
// LOGO ») : sur les ecrans de chargement et de mise a jour, le logo est seul
// en haut, Praxis dessous. Quand Praxis parle (« Je m'en occupe, merci de
// patienter. », « C'est parti. Je m'en occupe. »), ses mots se posent entre
// le logo et sa toque : a aucune image ils ne touchent le logo, ni la toque
// (PE-F8). Aucune etincelle ne monte vers le logo.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_entree.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_pleine.dart';

void main() {
  const List<(String, bool)> phrases = <(String, bool)>[
    ("Je m'en occupe, merci de patienter.", false),
    ("C'est parti. Je m'en occupe.", false),
    ('أنا أتابع الأمر، شكرًا على صبركم.', true),
  ];
  const List<Size> tailles = <Size>[
    Size(360, 640),
    Size(390, 844),
    Size(1024, 600),
    Size(1280, 800),
    Size(1440, 900),
  ];
  for (final (String phrase, bool arabe) in phrases) {
    for (final Size taille in tailles) {
      testWidgets('$taille, « $phrase » : aucun mot sur le logo', (
        WidgetTester tester,
      ) async {
        final Rect logo = logoOuverture(
          taille,
          reservePiedOuverture,
          rtl: arabe,
        );
        final Theatre th = Theatre()
          ..arabe = arabe
          ..sansPorte = true
          ..plafondMots = logo.bottom + 16
          ..styleBase = const TextStyle(fontSize: 24)
          ..geo = geoOuverture(taille, reservePiedOuverture, rtl: arabe);
        addTearDown(th.dispose);
        th.px
          ..lnZ = th.geo.lnZ
          ..hc = th.geo.hc
          ..placer(1);
        // Praxis entierement sous le logo, 64 points au moins.
        final Rect praxis = Rect.fromPoints(
          th.versEcran(const Offset(-14, -13)),
          th.versEcran(const Offset(214, 210)),
        );
        expect(praxis.top - logo.bottom, greaterThanOrEqualTo(64 - 0.5));
        th.etincelle();
        expect(th.etincelles, isEmpty);
        unawaited(th.dire(phrase, tenir: 0.6));
        final List<MotVol> mots = List<MotVol>.of(th.parole!.mots);
        expect(mots, isNotEmpty);
        final List<String> fautes = <String>[];
        double temps = 0;
        for (int i = 0; i < 2880 && th.parole != null; i++) {
          th.avancer(1 / 240);
          temps += 1 / 240;
          th.px.bob.x = 6 * math.sin(temps * 3.3);
          final Rect zone = th.zoneSansMots;
          for (final MotVol m in mots) {
            final ({Offset pos, double sc, double o})? v = th.motPeint(m);
            if (v == null) continue;
            final Rect r = Rect.fromCenter(
              center: v.pos,
              width: m.taille.width * v.sc,
              height: m.taille.height * v.sc,
            );
            if (r.overlaps(logo)) fautes.add('sur le logo : $r / $logo');
            if (r.overlaps(zone)) fautes.add('sur la toque : $r / $zone');
          }
        }
        expect(fautes, isEmpty, reason: fautes.take(5).join('\n'));
      });
    }
  }
}
