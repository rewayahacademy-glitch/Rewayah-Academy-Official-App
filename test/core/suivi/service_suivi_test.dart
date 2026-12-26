// Ce que l'historique demande au serveur : un mois, jamais une liste entiere.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, Object?> _seance(String id, {String eleve = 'e1'}) =>
    <String, Object?>{
      'session_id': id,
      'started_at': '2026-12-23T18:00:00+00:00',
      'ended_at': '2026-12-23T19:00:00+00:00',
      'status': 'ended',
      'student_id': eleve,
      'student_first_name': 'Mariam',
      'student_immutable_id': 'RA-26-0001',
      'teacher_id': 'p1',
      'teacher_first_name': 'Idris',
      'teacher_immutable_id': 'RA-26-0002',
      'groupe_id': 'g1',
      'groupe_libelle': 'An-Nour',
      'prayer_pause_minutes': 0,
    };

Map<String, Object?> _presence(String id, {String eleve = 'e1'}) =>
    <String, Object?>{
      'session_id': id,
      'profile_id': eleve,
      'role': 'student',
      'prenom': 'Mariam',
      'identifiant_immuable': 'RA-26-0001',
      'etat': 'sortie',
      'consolide': true,
      'started_at': '2026-12-23T18:00:00+00:00',
      'minutes_connectees': 58,
      'minutes_prevues': 60,
      'presence_temps': 'presente',
    };

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late ServiceSuiviSupabase service;
  late Map<String, (int, Object?)> reponses;
  late List<(Uri, Object?)> requetes;

  setUp(() async {
    reponses = <String, (int, Object?)>{};
    requetes = <(Uri, Object?)>[];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final String corps = await utf8.decoder.bind(request).join();
      requetes.add((
        request.uri,
        corps.isEmpty ? null : jsonDecode(corps) as Object?,
      ));
      final (int, Object?) r =
          reponses[request.uri.pathSegments.last] ?? (200, <Object?>[]);
      request.response
        ..statusCode = r.$1
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(r.$2));
      await request.response.close();
    });
    client = SupabaseClient(
      'http://${server.address.address}:${server.port}',
      'fake-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    service = ServiceSuiviSupabase(client);
  });

  tearDown(() async {
    poserMonHorlogePourTest(null);
    await client.dispose();
    await server.close(force: true);
  });

  group('un mois', () {
    test('la demande porte l eleve et les deux bornes du mois', () async {
      reponses['historique_du_mois'] = (
        200,
        <String, Object?>{'cours': <Object?>[]},
      );
      await service.mois((eleveId: 'e1', annee: 2026, mois: 12));
      expect(requetes.single.$1.path, '/rest/v1/rpc/historique_du_mois');
      expect(requetes.single.$2, <String, Object?>{
        'p_eleve_id': 'e1',
        'p_debut': DateTime(2026, 12).toUtc().toIso8601String(),
        'p_fin': DateTime(2027).toUtc().toIso8601String(),
      });
    });

    // Un cours lu dans un mois mais montre dans un autre tomberait sur un faux
    // jour : les bornes suivent l'heure affichee, quel que soit le fuseau.
    for (final (String cas, FuseauVu? moi, bool? choisie)
        in <(String, FuseauVu?, bool?)>[
          ('sans fuseau de profil', null, null),
          (
            'a l heure du profil',
            const FuseauVu(fuseau: 'Asia/Riyadh', decalage: Duration(hours: 3)),
            null,
          ),
          (
            'ville choisie, appareil ailleurs (voyage)',
            const FuseauVu(
              fuseau: 'Pacific/Kiritimati',
              decalage: Duration(hours: 14),
            ),
            true,
          ),
          (
            'ville pas encore choisie',
            const FuseauVu(
              fuseau: 'America/Toronto',
              decalage: Duration(hours: -5),
            ),
            false,
          ),
        ]) {
      test('$cas : le premier du mois a minuit, a l heure montree', () async {
        poserMonHorlogePourTest(
          MonHorloge(
            maintenantServeur: DateTime.utc(2026, 12, 25),
            moi: moi,
            lieuChoisi: choisie,
          ),
        );
        reponses['historique_du_mois'] = (200, <String, Object?>{});
        for (final int mois in <int>[7, 12]) {
          await service.mois((eleveId: 'e1', annee: 2026, mois: mois));
          final Map<String, Object?> demande =
              requetes.last.$2! as Map<String, Object?>;
          DateTime montre(String cle) =>
              chezMoi(DateTime.parse(demande[cle]! as String));
          final DateTime debut = montre('p_debut');
          expect(
            (debut.year, debut.month, debut.day, debut.hour, debut.minute),
            (2026, mois, 1, 0, 0),
          );
          final DateTime fin = montre('p_fin');
          expect((fin.month, fin.day, fin.hour), (mois % 12 + 1, 1, 0));
        }
      });
    }

    test('chaque cours arrive avec sa presence et son point ; un cours '
        'illisible n emporte pas les autres', () async {
      reponses['historique_du_mois'] = (
        200,
        <String, Object?>{
          'eleve_id': 'e1',
          'premiere': '2026-09-01T18:00:00+00:00',
          'derniere': '2026-12-23T18:00:00+00:00',
          'cours': <Object?>[
            <String, Object?>{
              'seance': _seance('s1'),
              'presence': _presence('s1'),
              'point': <String, Object?>{
                'session_id': 's1',
                'debut': '2026-12-23T18:00:00+00:00',
                'presence': 'presente',
                'reponse': 'a_renforcer',
                'page_arret': 14,
                'phrases': <Object?>['Relisez la page 13.'],
              },
            },
            <String, Object?>{'seance': _seance('s2'), 'presence': null},
            <String, Object?>{
              'seance': <String, Object?>{'session_id': 's3'},
            },
            'illisible',
          ],
        },
      );
      final MoisDeCours m = await service.mois((
        eleveId: 'e1',
        annee: 2026,
        mois: 12,
      ));
      expect(m.premier, DateTime.utc(2026, 9, 1, 18));
      expect(m.dernier, DateTime.utc(2026, 12, 23, 18));
      expect(m.cours.map((CoursFini c) => c.seance.id), <String>['s1', 's2']);
      final CoursFini un = m.cours.first;
      expect(un.seance.classeNom, 'An-Nour');
      expect(un.presence?.presenceTemps, PresenceTemps.presente);
      expect(un.point?.reponse, ReponsePoint.aRenforcer);
      expect(un.point?.pageArret, 14);
      expect(un.point?.phrases, <String>['Relisez la page 13.']);
      // Sans ligne de presence : lue, et inconnue. Jamais une absence.
      expect(m.cours.last.presence, isNull);
      expect(m.cours.last.presenceLue, isTrue);
      expect(m.cours.last.point, isNull);
    });
  });

  test(
    'le nombre de cours de chaque enfant est compte par le serveur',
    () async {
      reponses['historique_par_eleve'] = (
        200,
        <String, Object?>{'e1': 152, 'e2': 3},
      );
      expect(await service.nombres(), <String, int>{'e1': 152, 'e2': 3});
      expect(requetes, hasLength(1));
    },
  );

  test('la derniere seance : une ligne, la plus recente, finie', () async {
    reponses['mes_seances_v'] = (200, <Object?>[_seance('s1')]);
    expect((await service.derniere('e1'))?.id, 's1');
    final Map<String, String> q = requetes.single.$1.queryParameters;
    expect(q['student_id'], 'eq.e1');
    expect(q['ended_at'], startsWith('lte.'));
    expect(q['order'], startsWith('started_at.desc'));
    expect(q['limit'], '1');

    reponses['mes_seances_v'] = (200, <Object?>[]);
    expect(await service.derniere('e2'), isNull);
  });

  group('un cours precis', () {
    test(
      'dans une fratrie, celui de l enfant demande, avec sa presence',
      () async {
        reponses['mes_seances_v'] = (
          200,
          <Object?>[_seance('s1'), _seance('s1', eleve: 'e2')],
        );
        reponses['presence_seance_v'] = (
          200,
          <Object?>[_presence('s1'), _presence('s1', eleve: 'e2')],
        );
        final CoursFini? c = await service.cours('s1', eleveId: 'e2');
        expect(c?.seance.eleveId, 'e2');
        expect(c?.presence?.profilId, 'e2');
        expect(c?.presenceLue, isTrue);
        for (final (Uri u, Object? _) in requetes) {
          expect(u.queryParameters['session_id'], 'eq.s1');
        }
      },
    );

    test(
      'une presence illisible se dit, elle n emporte pas le cours',
      () async {
        reponses['mes_seances_v'] = (200, <Object?>[_seance('s1')]);
        reponses['presence_seance_v'] = (
          500,
          <String, Object?>{'message': 'x'},
        );
        final CoursFini? c = await service.cours('s1');
        expect(c?.seance.id, 's1');
        expect(c?.presence, isNull);
        expect(c?.presenceLue, isFalse);
      },
    );

    test('un cours que la personne ne lit pas : rien', () async {
      expect(await service.cours('inconnu'), isNull);
    });
  });
}
