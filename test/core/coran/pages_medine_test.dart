// La page d'un verset est celle ou l'ecran le montre, et la page dit le verset
// que l'ecran montre en premier : une seule source, la mise en page de Medine
// (pilote, 25/12/2026 : « l'enseignant qui choisit 94:3 ouvre la page 596, ou ce
// verset n'est pas »). Rien n'est remplace ici : le vrai service, les vrais
// fichiers du site, les 604 pages, les 6 236 versets.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/pages_medine.g.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';

import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart' show layoutMadina15DesTests;
import '../../teaching_core/a/faux/faux_reseau.dart';

void main() {
  servirLeTexteDuCoran();

  /// Les versets que montre chaque page, dans l'ordre : lus dans ses lignes.
  final List<List<String>> montres = <List<String>>[];
  final List<LayoutPage> pages = <LayoutPage>[];
  late ProviderContainer app;

  setUpAll(() async {
    final source = layoutMadina15DesTests();
    for (int p = 1; p <= pagesMushafMedine; p++) {
      final LayoutPage page = (await source.layoutDe(p))!;
      pages.add(page);
      montres.add(<String>[
        for (final SectionLigne l in page.lignes)
          for (final SegmentVersetLigne s in l.segments)
            if (s.debuteLAyah) '${s.sourate}:${s.ayah}',
      ]);
    }
    app = ProviderContainer(
      overrides: [
        serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
      ],
    );
  });
  tearDownAll(() => app.dispose());

  test('la table generee est celle de la mise en page', () {
    expect(premiersVersetsDesPagesMedine.join(' ').split(' '), <String>[
      for (final List<String> p in montres) p.first,
    ]);
  });

  test('du verset a la page : les 6 236 versets', () async {
    expect(app.read(serviceCoranProvider), isA<ServiceCoranLivres>());
    int versets = 0;
    for (final (int i, List<String> page) in montres.indexed) {
      for (final String v in page) {
        final [int sourate, int verset] = v.split(':').map(int.parse).toList();
        final ({int sourate, int verset}) ref = (
          sourate: sourate,
          verset: verset,
        );
        expect(
          await app.read(pageDuVersetProvider(ref).future),
          i + 1,
          reason: v,
        );
        versets++;
      }
    }
    expect(versets, 6236);
  });

  test('de la page a ses versets : les 604 pages', () async {
    final PortCorpusCoran corpus = app.read(portCorpusCoranProvider);
    for (final (int i, List<String> page) in montres.indexed) {
      final PageCoran lue = (await app.read(pageCoranProvider(i + 1).future))!;
      expect(
        <String>[for (final VersetCoran v in lue.versets) v.reference],
        page,
        reason: 'page ${i + 1}',
      );
      expect(
        lue.versets.every((VersetCoran v) => v.pageNumero == i + 1),
        isTrue,
      );
      expect(<String>[
        for (final VersetCorpus v in (await corpus.page(i + 1))!.versets)
          v.reference,
      ], page);
    }
  });

  test(
    '« Aller a » : la reference et le texte menent a la page qui les montre',
    () async {
      final PortCorpusCoran corpus = app.read(portCorpusCoranProvider);
      // Les bouts des 56 versets que l'autre edition met sur la page d'a cote.
      for (final (String ref, int page) in <(String, int)>[
        ('5:77', 120),
        ('6:131', 145),
        ('55:69', 533),
        ('79:16', 583),
        ('83:6', 588),
        ('94:3', 597),
        ('94:8', 597),
        ('100:9', 600),
      ]) {
        expect((await corpus.rechercher(ref)).single.page, page, reason: ref);
        final [int sourate, int verset] = ref
            .split(':')
            .map(int.parse)
            .toList();
        final PageCorpus lue = (await corpus.pageDeAyah(
          sourate: sourate,
          ayah: verset,
        ))!;
        expect(lue.numero, page, reason: ref);
        final VersetCorpus v = lue.versets.singleWhere(
          (VersetCorpus v) => v.reference == ref,
        );
        final ResultatRechercheCoran trouve = (await corpus.rechercher(v.texte))
            .firstWhere((ResultatRechercheCoran r) => r.libelle == ref);
        expect(trouve.page, page, reason: 'le texte de $ref');
      }
    },
  );

  test(
    'le juz ecrit en haut de la page est celui de la page montree',
    () async {
      for (final (int i, LayoutPage page) in pages.indexed) {
        final PageMushafVM vue = PageMushafVM.depuis(
          pageDemandee: i + 1,
          page: await app.read(portCorpusCoranProvider).page(i + 1),
          chargementEnCours: false,
          sourates: await app.read(souratesCoranProvider.future),
          fidelite: DisponibiliteLayout.fidele,
          layout: page,
        );
        expect(vue.juzNumero, page.juz, reason: 'page ${i + 1}');
      }
    },
  );
}
