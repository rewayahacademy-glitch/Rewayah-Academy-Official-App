// STYLET-IPAD (directeur, 12/12/2026) : un stylet a 240 evenements par
// seconde ne fige plus l'ecran. Un test par critere STY-xx.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_etat_partage/shared_content_state.dart'
    show ModeAffichagePartage;
import 'package:rewayah_academy/core/tc_outils/annotation_layer.dart';
import 'package:rewayah_academy/core/tc_outils/compaction_trait.dart';
import 'package:rewayah_academy/core/tc_outils/etat_outils.dart';
import 'package:rewayah_academy/core/tc_outils/evenements_outils.dart';
import 'package:rewayah_academy/core/tc_outils/port_annotations.dart';
import 'package:rewayah_academy/core/tc_outils/port_dock_hote.dart';
import 'package:rewayah_academy/features/salle_seance/surface_page_fixe.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';
import 'package:rewayah_academy/features/tc_dock/couche_annotation.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../support/demo/seance_demo.dart';
import '../../teaching_core/d/support/hote_d.dart';

class _ControleurArme extends ControleurOutils {
  @override
  EtatOutils build() => const EtatOutils(outilActif: OutilDock.stylet);
}

const Duration _pas = Duration(milliseconds: 4); // 250 Hz

/// Un point du parcours : une courbe qui ne se repete pas, toujours a plus
/// d'un pixel du precedent.
Offset _sur(Rect zone, int i) => Offset(
  zone.center.dx + zone.width * 0.4 * math.sin(i * 0.037),
  zone.center.dy + zone.height * 0.4 * math.cos(i * 0.051 + i * 0.0003),
);

void main() {
  group('couche seule', () {
    late AnnotationsMemoire depot;
    late List<EvenementOutil> emis;

    setUp(() {
      depot = AnnotationsMemoire('prof-1');
      emis = <EvenementOutil>[];
    });
    tearDown(() async => depot.liberer());

    Future<void> monter(WidgetTester tester, {bool gomme = false}) async {
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[portAnnotationsProvider.overrideWithValue(depot)],
      );
      addTearDown(c.dispose);
      c.read(etatOutilsProvider.notifier).choisirOutil(OutilDock.stylet);
      if (gomme) {
        c.read(etatOutilsProvider.notifier).choisirOutilTrait(OutilTrait.gomme);
      }
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: hoteSansScope(
            SizedBox(
              width: 200,
              height: 400,
              child: CoucheAnnotation(
                support: supportTest(mode: ModeAffichagePartage.page),
                contexte: const ContexteDock(
                  groupeId: 'g',
                  sessionId: 's',
                  profilId: 'prof-1',
                ),
                traits: const <TraitVectoriel>[],
                onEvenement: emis.add,
              ),
            ),
          ),
        ),
      );
    }

    /// Un geste de [n] deplacements, une trame de 4 ms entre chacun.
    Future<void> geste(
      WidgetTester tester,
      int n, {
      double pression = 0.5,
      void Function(int)? parPas,
    }) async {
      final Rect zone = tester.getRect(find.byType(CoucheAnnotation));
      final TestPointer p = TestPointer(1, PointerDeviceKind.stylus);
      Duration t = Duration.zero;
      await tester.sendEventToBinding(p.down(_sur(zone, 0), timeStamp: t));
      for (int i = 1; i <= n; i++) {
        t += _pas;
        await tester.sendEventToBinding(p.move(_sur(zone, i), timeStamp: t));
        await tester.pump(_pas);
        parPas?.call(i);
      }
      await tester.sendEventToBinding(p.up(timeStamp: t));
      await tester.pumpAndSettle();
    }

    testWidgets('STY-01 2000 deplacements rapides : aucune exception', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      await geste(tester, 2000);
      expect(tester.takeException(), isNull);
      expect(depot.couches, isNotEmpty);
    });

    testWidgets('STY-02 le trait depose a 1500 points au plus', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      await geste(tester, 4000);
      final List<TraitVectoriel> traits = <TraitVectoriel>[
        for (final AnnotationLayer c in depot.couches) ...c.traits,
      ];
      expect(traits.length, greaterThan(1), reason: 'le geste est coupe');
      for (final TraitVectoriel t in traits) {
        expect(t.points.length, lessThanOrEqualTo(TraitEnCours.plafondPoints));
      }
      // Le compteur vivant : les points emis pour un meme trait, avant son
      // terme, ne depassent jamais le plafond.
      final Map<String, int> parTrait = <String, int>{};
      for (final EvenementTraitEnCours e
          in emis.whereType<EvenementTraitEnCours>()) {
        parTrait.update(
          e.traitId,
          (int n) => n + e.pointsNouveaux.length,
          ifAbsent: () => e.pointsNouveaux.length,
        );
      }
      for (final int n in parTrait.values) {
        expect(n, lessThanOrEqualTo(TraitEnCours.plafondPoints));
      }
    });

    testWidgets('STY-04 au plus un paint de l apercu par pump', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      final RenderRepaintBoundary apercu = tester.renderObject(
        find.byKey(CoucheAnnotation.cleApercu),
      );
      int pire = 0;
      await geste(tester, 300, parPas: (int _) {});
      // Mesure : plusieurs evenements entre deux trames.
      final Rect zone = tester.getRect(find.byType(CoucheAnnotation));
      final TestPointer p = TestPointer(2, PointerDeviceKind.stylus);
      await tester.sendEventToBinding(p.down(_sur(zone, 0)));
      for (int i = 1; i <= 200; i++) {
        final int avant =
            apercu.debugSymmetricPaintCount + apercu.debugAsymmetricPaintCount;
        for (int k = 0; k < 4; k++) {
          await tester.sendEventToBinding(p.move(_sur(zone, i * 4 + k)));
        }
        await tester.pump(const Duration(milliseconds: 16));
        pire = math.max(
          pire,
          apercu.debugSymmetricPaintCount +
              apercu.debugAsymmetricPaintCount -
              avant,
        );
      }
      await tester.sendEventToBinding(p.up());
      await tester.pumpAndSettle();
      expect(pire, lessThanOrEqualTo(1));
    });

    testWidgets('STY-05 un paquet reseau toutes les 16 ms au plus', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      await geste(tester, 1000); // 4 s simulees
      final int paquets = emis.whereType<EvenementTraitEnCours>().length;
      expect(paquets, greaterThan(0));
      expect(paquets, lessThanOrEqualTo(4000 ~/ 16 + 1));
    });

    testWidgets('STY-06 pression nulle ou constante : aucune exception', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      final Rect zone = tester.getRect(find.byType(CoucheAnnotation));
      final TestPointer p = TestPointer(3, PointerDeviceKind.stylus);
      await tester.sendEventToBinding(p.down(_sur(zone, 0)));
      await tester.sendEventToBinding(
        PointerMoveEvent(
          pointer: 3,
          kind: PointerDeviceKind.stylus,
          position: _sur(zone, 5),
          pressure: 0,
          pressureMin: 1,
          pressureMax: 1,
        ),
      );
      for (int i = 6; i < 300; i++) {
        await tester.sendEventToBinding(p.move(_sur(zone, i * 3)));
        await tester.pump(_pas);
      }
      await tester.sendEventToBinding(p.up());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final AnnotationLayer c in depot.couches) {
        for (final TraitVectoriel t in c.traits) {
          for (final PointNormalise q in t.points) {
            expect(q.x.isNaN || q.y.isNaN, isFalse);
          }
          expect(t.pression == null || !t.pression!.isNaN, isTrue);
        }
      }
    });

    testWidgets('STY-07 gomme : 2000 deplacements sur 50 traits', (
      WidgetTester tester,
    ) async {
      await monter(tester, gomme: true);
      for (int i = 0; i < 50; i++) {
        final TraitVectoriel t = TraitVectoriel(
          id: 't$i',
          ancrage: pageCourante,
          points: <PointNormalise>[
            PointNormalise(0.1, 0.01 + i * 0.019),
            PointNormalise(0.9, 0.01 + i * 0.019),
          ],
          outil: OutilTrait.stylet,
        );
        final AnnotationLayer? c = await depot.couche(
          resourceId: ressourceTest,
          sessionId: 's',
          portee: PorteeAnnotation.temporaire,
        );
        await depot.ajouterTrait(c!.id, t);
      }
      await geste(tester, 2000);
      expect(tester.takeException(), isNull);
    });
  });

  group('surface de la salle', () {
    Future<AnnotationsMemoire> monterSurface(
      WidgetTester tester,
      SituationTb situation, {
      required bool arme,
      double zoom = 1,
      Widget Function(Widget)? enrober,
    }) async {
      fixerVueCapture(tester, const Size(1024, 768), 1);
      addTearDown(tester.view.reset);
      final AnnotationsMemoire depot = AnnotationsMemoire('prof-demo');
      addTearDown(depot.liberer);
      final VueSeance vue = DonneesSeanceDemo.vueTb(
        RoleSeance.enseignant,
        situation,
      );
      await tester.pumpWidget(
        hoteCapture(
          SurfacePageFixe(vue: vue, surface: vue.vueSurface, zoom: zoom),
          surcharges: <Override>[
            portAnnotationsProvider.overrideWithValue(depot),
            if (arme) etatOutilsProvider.overrideWith(_ControleurArme.new),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return depot;
    }

    testWidgets('STY-03 ecrire desarme : la page bouge, la surface ne se '
        'reconstruit pas a chaque evenement', (WidgetTester tester) async {
      await monterSurface(tester, SituationTb.ped03, arme: false, zoom: 2);
      final Finder page = find.byKey(SurfacePageFixe.clePage);
      final Rect avant = tester.getRect(page);
      int builds = 0;
      final RebuildDirtyWidgetCallback? ancien = debugOnRebuildDirtyWidget;
      final bool anciennePrise = debugPrintRebuildDirtyWidgets;
      debugPrintRebuildDirtyWidgets = true;
      debugOnRebuildDirtyWidget = (Element e, bool _) {
        if (e.widget is SurfacePageFixe) builds++;
      };
      final DebugPrintCallback impression = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) {};
      // Remis en place dans le corps du test : flutter_test verifie les
      // variables de debogage avant les addTearDown.
      void restaurer() {
        debugOnRebuildDirtyWidget = ancien;
        debugPrintRebuildDirtyWidgets = anciennePrise;
        debugPrint = impression;
      }

      try {
        final Rect zone = tester.getRect(find.byType(SurfacePageFixe));
        final TestPointer p = TestPointer(4, PointerDeviceKind.stylus);
        await tester.sendEventToBinding(p.down(zone.center));
        for (int i = 1; i <= 2000; i++) {
          await tester.sendEventToBinding(
            p.move(zone.center + Offset(i * 0.05, i * 0.03)),
          );
          await tester.pump(_pas);
        }
        await tester.sendEventToBinding(p.up());
        await tester.pump();
      } finally {
        restaurer();
      }
      expect(tester.takeException(), isNull);
      expect(tester.getRect(page).topLeft, isNot(avant.topLeft));
      expect(builds, lessThanOrEqualTo(3));
    });

    for (final (String, SituationTb) cas in <(String, SituationTb)>[
      ('page du mushaf', SituationTb.ped03),
      ('tableau libre', SituationTb.ped01),
    ]) {
      testWidgets('STY-08 ${cas.$1} : 2000 deplacements, trait borne', (
        WidgetTester tester,
      ) async {
        final AnnotationsMemoire depot = await monterSurface(
          tester,
          cas.$2,
          arme: true,
        );
        final Rect zone = tester.getRect(find.byType(CoucheAnnotation));
        final TestPointer p = TestPointer(5, PointerDeviceKind.stylus);
        await tester.sendEventToBinding(p.down(_sur(zone, 0)));
        for (int i = 1; i <= 2000; i++) {
          await tester.sendEventToBinding(p.move(_sur(zone, i)));
          await tester.pump(_pas);
        }
        await tester.sendEventToBinding(p.up());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final List<TraitVectoriel> traits = <TraitVectoriel>[
          for (final AnnotationLayer c in depot.couches) ...c.traits,
        ];
        expect(traits, isNotEmpty);
        for (final TraitVectoriel t in traits) {
          expect(
            t.points.length,
            lessThanOrEqualTo(TraitEnCours.plafondPoints),
          );
        }
      });
    }
  });
}
