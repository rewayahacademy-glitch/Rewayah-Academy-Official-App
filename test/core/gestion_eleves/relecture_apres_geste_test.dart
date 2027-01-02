// Apres un geste abouti, les compteurs de la barre et les listes de la
// direction se relisent ensemble, depuis un seul endroit (`apresGeste`,
// `veille_fraicheur.dart`).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/fusion_classes_supabase.dart';
import 'package:rewayah_academy/core/admin/port_classes_admin.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/calendrier/port_calendrier.dart';
import 'package:rewayah_academy/core/fraicheur/veille_fraicheur.dart';
import 'package:rewayah_academy/core/gestion_eleves/dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/lecture_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/notes_eleve.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/features/admin_eleves/requete_eleves.dart';
import 'package:rewayah_academy/features/admin_familles/requete_familles.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/fournisseurs_dossier.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Compteurs implements PortCompteurs {
  int lectures = 0;

  @override
  Future<CompteursGestion> lire() async {
    lectures++;
    return CompteursGestion(sansClasse: 5 - lectures);
  }
}

class _Dossiers extends Fake implements PortDossierClasse {
  int lectures = 0;

  @override
  Future<DossierClasse?> lire(String classe) async {
    lectures++;
    return null;
  }
}

void main() {
  test('la liste unique couvre compteurs, Eleves, Familles, Classes, '
      'dossiers et pauses', () {
    expect(
      lecturesApresGeste,
      containsAll(<Object>[
        compteursGestionProvider,
        elevesPremierePageProvider,
        famillesPremierePageProvider,
        dossierEleveProvider,
        groupesProvider,
        pageClassesAdminProvider,
        listeClassesProvider,
        dossierClasseProvider,
        membresGroupeProvider,
        filePausesProvider,
      ]),
    );
  });

  test('un geste signale : compteurs et dossier de classe relus ensemble, '
      'sans aucun ecran qui invalide', () async {
    final _Compteurs compteurs = _Compteurs();
    final _Dossiers dossiers = _Dossiers();
    final ProviderContainer c = ProviderContainer(
      overrides: [
        portCompteursProvider.overrideWithValue(compteurs),
        portDossierClasseProvider.overrideWithValue(dossiers),
      ],
    );
    addTearDown(c.dispose);
    c
      ..listen(relaisGestesProvider, (_, _) {})
      ..listen(compteursGestionProvider, (_, _) {})
      ..listen(dossierClasseProvider('classe-a'), (_, _) {});
    await c.read(compteursGestionProvider.future);
    await c.read(dossierClasseProvider('classe-a').future);
    expect(c.read(compteursGestionProvider).value?.sansClasse, 4);

    signalerGeste();
    await c.read(compteursGestionProvider.future);
    await c.read(dossierClasseProvider('classe-a').future);

    expect(compteurs.lectures, 2);
    expect(dossiers.lectures, 2);
    expect(c.read(compteursGestionProvider).value?.sansClasse, 3);
  });

  test('aucun ecran ouvert : un signal ne lit rien', () async {
    final _Compteurs compteurs = _Compteurs();
    final ProviderContainer c = ProviderContainer(
      overrides: [portCompteursProvider.overrideWithValue(compteurs)],
    );
    addTearDown(c.dispose);
    c.listen(relaisGestesProvider, (_, _) {});
    signalerGeste();
    await Future<void>.delayed(Duration.zero);
    expect(compteurs.lectures, 0);
  });

  group('appelerGeste emet le signal des que le serveur repond', () {
    late HttpServer serveur;
    late SupabaseClient client;
    late Object? reponse;
    int statut = 200;

    setUp(() async {
      statut = 200;
      serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      serveur.listen((HttpRequest r) async {
        await utf8.decoder.bind(r.cast<List<int>>()).join();
        r.response
          ..statusCode = statut
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(reponse));
        await r.response.close();
      });
      client = SupabaseClient(
        'http://${serveur.address.address}:${serveur.port}',
        'cle-factice',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
    });

    tearDown(() async {
      await client.dispose();
      await serveur.close(force: true);
    });

    test('ok vrai : un signal', () async {
      reponse = <String, Object?>{'ok': true, 'code': 'fait'};
      final int avant = gestesAboutis.value;
      await appelerGeste(client, 'placer_eleve', const <String, Object?>{});
      expect(gestesAboutis.value, avant + 1);
    });

    test('ok faux (refus enseignant_occupe de proposer_eleve) : '
        'un signal aussi, la page de l eleve doit etre relue', () async {
      reponse = <String, Object?>{'ok': false, 'code': 'enseignant_occupe'};
      final int avant = gestesAboutis.value;
      await expectLater(
        appelerGeste(client, 'proposer_eleve', const <String, Object?>{}),
        throwsA(isA<GesteRefuse>()),
      );
      expect(gestesAboutis.value, avant + 1);
    });

    test('reponse illisible (pas un objet) : aucun signal', () async {
      reponse = <Object?>[];
      final int avant = gestesAboutis.value;
      await expectLater(
        appelerGeste(client, 'placer_eleve', const <String, Object?>{}),
        throwsA(isA<FormatException>()),
      );
      expect(gestesAboutis.value, avant);
    });
    test('une lecture (lister_notes_eleve) : aucun signal', () async {
      reponse = <String, Object?>{
        'ok': true,
        'code': 'fait',
        'donnees': <String, Object?>{'notes': <Object?>[]},
      };
      final int avant = gestesAboutis.value;
      await NotesEleveSupabase(client).lister('eleve-a');
      expect(gestesAboutis.value, avant);
    });

    test('capacite manquante (42501) : aucun signal', () async {
      statut = 403;
      reponse = <String, Object?>{
        'code': '42501',
        'message': 'capacite requise',
        'details': null,
        'hint': null,
      };
      final int avant = gestesAboutis.value;
      await expectLater(
        appelerGeste(client, 'placer_eleve', const <String, Object?>{}),
        throwsA(isA<CapaciteManquante>()),
      );
      expect(gestesAboutis.value, avant);
    });

    test('erreur de transport (serveur injoignable) : aucun signal', () async {
      final HttpServer ferme = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      final int port = ferme.port;
      await ferme.close(force: true);
      final SupabaseClient injoignable = SupabaseClient(
        'http://127.0.0.1:$port',
        'cle-factice',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(injoignable.dispose);
      final int avant = gestesAboutis.value;
      await expectLater(
        appelerGeste(injoignable, 'placer_eleve', const <String, Object?>{}),
        throwsA(anything),
      );
      expect(gestesAboutis.value, avant);
    });

    test('transfert refuse par le serveur (erreur metier) : un signal ; '
        '42501 : aucun', () async {
      statut = 400;
      reponse = <String, Object?>{
        'code': 'P0001',
        'message': 'classe_pleine',
        'details': null,
        'hint': null,
      };
      final FusionClassesSupabase fusion = FusionClassesSupabase(client);
      int avant = gestesAboutis.value;
      await expectLater(
        fusion.transferer(
          eleveId: 'e',
          sourceId: 's',
          cibleId: 'c',
          cleEnvoi: 'k',
        ),
        throwsA(isA<PostgrestException>()),
      );
      expect(gestesAboutis.value, avant + 1);

      statut = 403;
      reponse = <String, Object?>{
        'code': '42501',
        'message': 'capacite requise',
        'details': null,
        'hint': null,
      };
      avant = gestesAboutis.value;
      await expectLater(
        fusion.transferer(
          eleveId: 'e',
          sourceId: 's',
          cibleId: 'c',
          cleEnvoi: 'k',
        ),
        throwsA(isA<PostgrestException>()),
      );
      expect(gestesAboutis.value, avant);
    });
  });
}
