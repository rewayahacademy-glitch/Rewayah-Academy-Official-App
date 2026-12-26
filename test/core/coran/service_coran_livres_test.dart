// Lire le Coran ne coute rien a la base : le service n'a pas de client. Lire
// les 604 pages, la liste des sourates, la page d'un verset, le debut d'un juz
// et les pages voisines de la salle se fait sans elle. La place de la personne
// (donnee du compte) est gardee ailleurs, par le carnet de lecture.

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/corpus_tanzil.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/livre_tranches.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';

import '../../support/livres_du_site.dart';
import '../../teaching_core/a/faux/faux_reseau.dart';

void main() {
  // Ce fichier lit le texte du Coran : il le demande au site des tests.
  servirLeTexteDuCoran();
  late ServiceCoranLivres service;

  setUp(() {
    oublierLivresDecodes();
    service = ServiceCoranLivres(
      corpus: CorpusTanzil(
        chargeur: ChargeurLivres(depot: DepotLivresMemoire()),
      ),
    );
  });

  test('lire les 604 pages, les sourates, les versets et les juz', () async {
    expect(await service.sourates(), hasLength(114));
    for (int p = 1; p <= 604; p++) {
      final PageCoran? page = await service.page(p);
      expect(page, isNotNull);
      expect(page!.versets, isNotEmpty);
    }
    expect(await service.pageDe(2, 255), 42);
    expect(await service.pageDe(18, 1), 293);
    expect(await service.pageDe(114, 9), isNull);
    for (int j = 1; j <= 30; j++) {
      expect(await service.debutDeJuz(j), isNotNull);
    }
    expect(await service.debutDeJuz(2), (sourate: 2, verset: 142));
    expect(await service.debutDeJuz(31), isNull);
    expect(await service.page(0), isNull);
    expect(await service.page(605), isNull);
  });

  test('le service de l application lit une page sans meme demander le '
      'client Supabase', () async {
    // `Supabase.instance` n'est pas initialise dans les tests : y toucher
    // leverait. Lire des pages, et leurs voisines comme la salle, n'y touche
    // donc pas.
    final ProviderContainer c = ProviderContainer(
      overrides: [
        serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
      ],
    );
    addTearDown(c.dispose);
    final ServiceCoran s = c.read(serviceCoranProvider);
    expect(s, isA<ServiceCoranLivres>());
    expect((await s.page(544))!.versets.first.sourateNumero, 58);
    for (final int p in <int>[543, 544, 545]) {
      await c.read(pageCorpusProvider(p).future);
      await c.read(layoutPageProvider(p).future);
      await c.read(souratesCoranProvider.future);
      await c.read(disponibiliteLayoutProvider.future);
      final PageMushafVM vue = await c.read(pageMushafProvider(p).future);
      expect(vue.numero, p);
      expect(vue.estMadina15, isTrue, reason: 'page $p');
      expect(vue.versets, isNotEmpty);
      expect(vue.nomSourate(58), 'المُجَادلة');
    }
  });

  test('une page se lit meme si le plugin reseau manque ou echoue', () async {
    // Web, tests, plateforme sans service : le relais du retour du reseau
    // est absent, la page ne doit pas echouer pour autant.
    final ProviderContainer c = ProviderContainer(
      overrides: [serviceReseauProvider.overrideWithValue(_ReseauAbsent())],
    );
    addTearDown(c.dispose);
    await c.read(pageCorpusProvider(544).future);
    await c.read(layoutPageProvider(544).future);
    await c.read(souratesCoranProvider.future);
    await c.read(disponibiliteLayoutProvider.future);
    final PageMushafVM vue = await c.read(pageMushafProvider(544).future);
    expect(vue.numero, 544);
    expect(vue.versets, isNotEmpty);
  });

  test(
    'une tranche illisible : la page est « je ne sais pas », jamais vide',
    () async {
      final ServiceCoranLivres enPanne = ServiceCoranLivres(
        corpus: CorpusTanzil(
          chargeur: ChargeurLivres(
            depot: DepotLivresMemoire(),
            lireWeb: (String _) async => throw StateError('hors ligne'),
          ),
        ),
      );
      expect(await enPanne.page(1), isNull);
      expect(await enPanne.sourates(), isNull);
      expect(await enPanne.pageDe(2, 255), isNull);
      expect(await enPanne.debutDeJuz(1), isNull);
    },
  );
}

/// Un service reseau dont la plateforme manque : toute lecture leve.
class _ReseauAbsent implements ServiceReseau {
  @override
  Stream<bool> horsLigne() =>
      throw MissingPluginException('connectivity absent');
}
