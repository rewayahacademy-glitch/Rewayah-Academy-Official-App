// Sur chacune des 604 pages du Mushaf, chaque verset a sa place, et une seule :
// le doigt pose sur un mot designe le verset de ce mot, jamais son voisin.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart';

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });

  testWidgets('les 6236 versets, page par page', (WidgetTester tester) async {
    fixerVueCapture(tester, const Size(390, 844), 1);
    final ValueNotifier<PageMushafVM?> ouverte = ValueNotifier<PageMushafVM?>(
      null,
    );
    late WidgetRef lecteur;
    await tester.pumpWidget(
      hoteCapture(
        Scaffold(
          body: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              lecteur = ref;
              return ValueListenableBuilder<PageMushafVM?>(
                valueListenable: ouverte,
                builder: (BuildContext context, PageMushafVM? vue, Widget? _) =>
                    vue == null
                    ? const SizedBox()
                    : SingleChildScrollView(
                        child: PageMadina15(
                          vue: vue,
                          largeur: 360,
                          reperee: true,
                        ),
                      ),
              );
            },
          ),
        ),
        surcharges: surchargesMadina15(page: 1),
      ),
    );
    int suivante = 0;
    for (int page = 1; page <= 604; page++) {
      // La page se lit de quatre sources : elle se redit prete quand toutes le
      // sont.
      lecteur.read(pageMushafProvider(page));
      for (int i = 0; i < 20; i++) {
        await tester.pump();
        if (lecteur.read(pageMushafProvider(page)).value?.estMadina15 ??
            false) {
          break;
        }
      }
      final PageMushafVM vue = lecteur.read(pageMushafProvider(page)).value!;
      expect(vue.estMadina15, isTrue, reason: 'page $page');
      ouverte.value = vue;
      await tester.pump();
      final RenderBox cadre = tester.renderObject(find.byType(PageMadina15));
      final Map<String, List<Rect>> bandes = bandesDesVersets(
        tester.element(find.byType(PageMadina15)),
        repere: cadre,
      );
      final Rect entiere = Offset.zero & cadre.size;
      final Map<double, double> gauche = <double, double>{};
      for (final MapEntry<String, List<Rect>> v in bandes.entries) {
        final List<String> ou = v.key.split(':');
        // Dans l'ordre du Coran, sans en sauter un.
        expect(
          SuiteDeReperes.coran.place(Borne(int.parse(ou[1]), ou: ou[0])),
          suivante,
          reason: 'page $page, verset ${v.key}',
        );
        suivante++;
        for (final Rect b in v.value) {
          expect(b.width, greaterThan(4), reason: 'page $page, ${v.key}');
          expect(entiere.contains(b.topLeft), isTrue, reason: v.key);
          expect(entiere.contains(b.bottomRight), isTrue, reason: v.key);
          // Sur une ligne, un verset commence ou l'autre finit.
          final double? avant = gauche[b.top];
          if (avant != null) {
            expect(b.right, moreOrLessEquals(avant, epsilon: 0.01));
          }
          gauche[b.top] = b.left;
        }
      }
      expect(
        gauche,
        hasLength(
          vue.lignes
              .where((SectionLigne l) => l.type == TypeLigneMushaf.texte)
              .length,
        ),
        reason: 'page $page : chaque ligne de texte a ses versets',
      );
    }
    expect(suivante, 6236);
  });
}
