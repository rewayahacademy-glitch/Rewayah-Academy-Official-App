// LIVRES-2 : lire le Coran ne coute rien a la base. Un faux client Supabase
// compte chaque requete : lire les 604 pages, la liste des sourates, la page
// d'un verset, le debut d'un juz, et les pages voisines de la salle n'en fait
// aucune. Seule la position de lecture (donnee de la personne) va en base,
// et jamais vers `verset` ni `page_mushaf`.

import 'dart:convert';

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/coran/corpus_tanzil.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/livre_tranches.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/livres_du_site.dart';
import '../../teaching_core/a/faux/faux_reseau.dart';

http.Response _reponse(http.Request r, Object corps, [int statut = 200]) =>
    http.Response(
      jsonEncode(corps),
      statut,
      request: r,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );

/// Un client Supabase dont chaque requete est comptee.
class _BaseComptee {
  _BaseComptee() {
    client = SupabaseClient(
      'https://faux-projet.supabase.co',
      'cle-factice',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((http.Request r) async {
        requetes.add(r.url.path);
        if (r.url.path.endsWith('/mushaf')) {
          return _reponse(r, <String, Object>{'id': 'm1'});
        }
        if (r.url.path.endsWith('/student_reading_position')) {
          if (r.method == 'GET') {
            return _reponse(r, <String, Object>{
              'page_mushaf': 50,
              'sourate': 2,
              'verset': 300,
              'zoom_level': 1,
              'updated_at': '2026-11-30T10:00:00Z',
            });
          }
          return _reponse(r, <Object>[], 201);
        }
        return _reponse(r, <Object>[]);
      }),
    );
  }

  late final SupabaseClient client;
  final List<String> requetes = <String>[];
}

void main() {
  // Ce fichier lit le texte du Coran : il le demande au site des tests.
  servirLeTexteDuCoran();
  late _BaseComptee base;
  late ServiceCoranLivres service;

  setUp(() {
    oublierLivresDecodes();
    base = _BaseComptee();
    service = ServiceCoranLivres(
      corpus: CorpusTanzil(
        chargeur: ChargeurLivres(depot: DepotLivresMemoire()),
      ),
      client: () => base.client,
    );
  });

  test('lire les 604 pages, les sourates, les versets et les juz : aucune '
      'requete en base', () async {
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
    expect(base.requetes, isEmpty);
  });

  test(
    'la position de lecture reste en base, jamais verset ni page_mushaf',
    () async {
      final PositionLecture? lue = await service.position('eleve-1');
      expect(lue?.page, 50);
      expect(
        await service.enregistrerPosition(
          'eleve-1',
          const PositionLecture(page: 51, sourate: 2, verset: 310),
        ),
        isTrue,
      );
      expect(base.requetes, isNotEmpty);
      for (final String chemin in base.requetes) {
        expect(
          chemin,
          anyOf(
            endsWith('/rest/v1/mushaf'),
            endsWith('/rest/v1/student_reading_position'),
          ),
        );
      }
      expect(base.requetes.where((String c) => c.contains('verset')), isEmpty);
      expect(
        base.requetes.where((String c) => c.contains('page_mushaf')),
        isEmpty,
      );
    },
  );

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
        client: () => base.client,
      );
      expect(await enPanne.page(1), isNull);
      expect(await enPanne.sourates(), isNull);
      expect(await enPanne.pageDe(2, 255), isNull);
      expect(await enPanne.debutDeJuz(1), isNull);
      expect(base.requetes, isEmpty);
    },
  );
}

/// Un service reseau dont la plateforme manque : toute lecture leve.
class _ReseauAbsent implements ServiceReseau {
  @override
  Stream<bool> horsLigne() =>
      throw MissingPluginException('connectivity absent');
}
