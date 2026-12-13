// FLUIDITE-REACTIVITE (lot 2, ligne 53, 13/12/2026) : apres un geste abouti,
// les compteurs de la barre et les listes de la direction se relisent
// ensemble, depuis un seul endroit (`apresGeste`, `veille_fraicheur.dart`).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_classes_admin.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/calendrier/port_calendrier.dart';
import 'package:rewayah_academy/core/fraicheur/veille_fraicheur.dart';
import 'package:rewayah_academy/core/gestion_eleves/dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/lecture_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demande_entiere.dart';
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';
import 'package:rewayah_academy/features/admin_familles/familles_page.dart';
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

class _Demandes implements PortDemandeEntiere {
  int lectures = 0;

  @override
  Future<DemandeEntiere?> lire(String demande) async {
    lectures++;
    return null;
  }
}

void main() {
  test('la liste unique couvre compteurs, Eleves, Familles, Classes, '
      'dossiers, demandes et pauses', () {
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
        demandesCreneauxProvider,
        groupesCreneauxProvider,
        filePausesProvider,
      ]),
    );
  });

  test('un geste signale : compteurs et dossier de classe relus ensemble, '
      'sans aucun ecran qui invalide', () async {
    final _Compteurs compteurs = _Compteurs();
    final _Dossiers dossiers = _Dossiers();
    final _Demandes demandes = _Demandes();
    final ProviderContainer c = ProviderContainer(
      overrides: [
        portCompteursProvider.overrideWithValue(compteurs),
        portDossierClasseProvider.overrideWithValue(dossiers),
        portDemandeEntiereProvider.overrideWithValue(demandes),
      ],
    );
    addTearDown(c.dispose);
    c
      ..listen(relaisGestesProvider, (_, _) {})
      ..listen(compteursGestionProvider, (_, _) {})
      ..listen(dossierClasseProvider('classe-a'), (_, _) {})
      ..listen(demandeEntiereProvider('demande-a'), (_, _) {});
    await c.read(compteursGestionProvider.future);
    await c.read(dossierClasseProvider('classe-a').future);
    await c.read(demandeEntiereProvider('demande-a').future);
    expect(c.read(compteursGestionProvider).value?.sansClasse, 4);

    signalerGeste();
    await c.read(compteursGestionProvider.future);
    await c.read(dossierClasseProvider('classe-a').future);

    await c.read(demandeEntiereProvider('demande-a').future);
    expect(compteurs.lectures, 2);
    expect(dossiers.lectures, 2);
    // La page d'une demande, derriere la feuille « Creer la classe ».
    expect(demandes.lectures, 2);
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

    setUp(() async {
      serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      serveur.listen((HttpRequest r) async {
        await utf8.decoder.bind(r.cast<List<int>>()).join();
        r.response
          ..statusCode = 200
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

    test('ok faux (refus sous_minimum de creer_classe_depuis_demandes) : '
        'un signal aussi, la page de la demande doit etre relue', () async {
      reponse = <String, Object?>{'ok': false, 'code': 'sous_minimum'};
      final int avant = gestesAboutis.value;
      await expectLater(
        appelerGeste(
          client,
          'creer_classe_depuis_demandes',
          const <String, Object?>{},
        ),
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
  });
}
