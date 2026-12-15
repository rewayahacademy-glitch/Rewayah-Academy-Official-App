// MFA-APPAREIL (directeur, 15/12/2026) : le port reel de l'appareil
// memorise, contre un vrai client gotrue et un faux serveur (aucun reseau).
// Donnees fictives.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/session/appareil_memorise.dart';
import 'package:rewayah_academy/core/session/client_http_garde.dart';
import 'package:rewayah_academy/features/mfa_controleur/port_appareil.dart';
import 'package:rewayah_academy/features/mfa_controleur/port_appareil_supabase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String _url = 'https://essai.supabase.co';
final DateTime _maintenant = DateTime.utc(2026, 12, 15, 10);

String _b64(Map<String, Object?> m) =>
    base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');

/// Un jeton d'acces fictif, non signe, qui expire dans une heure.
String _jwt({required String sujet, required String aal, String sel = ''}) {
  final int exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
  return '${_b64(<String, Object?>{'alg': 'HS256', 'typ': 'JWT'})}.'
      '${_b64(<String, Object?>{
        'sub': sujet,
        'aal': aal,
        'exp': exp,
        'iat': exp - 3600,
        'role': 'authenticated',
        'sel': sel,
        'app_metadata': <String, Object?>{'role': 'admin'},
      })}.'
      'c2lnbmF0dXJl';
}

Map<String, Object?> _utilisateur(String id) => <String, Object?>{
  'id': id,
  'aud': 'authenticated',
  'app_metadata': <String, Object?>{},
  'user_metadata': <String, Object?>{},
  'created_at': '2026-12-01T00:00:00Z',
};

Session _session({
  required String id,
  required String aal,
  required String rafraichissement,
}) => Session.fromJson(<String, dynamic>{
  'access_token': _jwt(sujet: id, aal: aal, sel: rafraichissement),
  'refresh_token': rafraichissement,
  'expires_in': 3600,
  'token_type': 'bearer',
  'user': _utilisateur(id),
})!;

/// Le faux serveur d'authentification : il note chaque requete.
class _Serveur {
  final List<http.Request> requetes = <http.Request>[];

  List<String> get revoques => <String>[
    for (final http.Request r in requetes)
      if (r.url.path.endsWith('/logout'))
        r.headers['Authorization']!.substring(7),
  ];

  late final MockClient client = MockClient((http.Request r) async {
    requetes.add(r);
    if (r.url.path.endsWith('/user')) {
      final String jeton = r.headers['Authorization']!.substring(7);
      final Map<String, dynamic> charge = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(jeton.split('.')[1]))),
      ) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(_utilisateur(charge['sub'] as String)),
        200,
      );
    }
    if (r.url.path.endsWith('/logout')) return http.Response('', 204);
    return http.Response('{}', 404);
  });
}

Future<GoTrueClient> _client(_Serveur serveur, Session courante) async {
  final GoTrueClient auth = GoTrueClient(
    url: '$_url/auth/v1',
    httpClient: serveur.client,
    autoRefreshToken: false,
  );
  await auth.setInitialSession(jsonEncode(courante.toJson()));
  return auth;
}

void main() {
  const String direction = 'direction-essai';
  const String autre = 'direction-autre';

  group('reprendre', () {
    late _Serveur serveur;
    late MemoireAppareilVive memoire;
    late Session neuve;

    setUp(() {
      serveur = _Serveur();
      memoire = MemoireAppareilVive();
      neuve = _session(id: direction, aal: 'aal1', rafraichissement: 'r-neuve');
    });

    PortAppareilSupabase port(
      GoTrueClient auth,
      Future<Session> Function(String) rafraichir,
    ) => PortAppareilSupabase(
      auth: auth,
      memoire: memoire,
      rafraichir: rafraichir,
      maintenant: () => _maintenant,
    );

    test('sans memoire : aucune, rien ne part', () async {
      final GoTrueClient auth = await _client(serveur, neuve);
      final RepriseAppareil issue = await port(
        auth,
        (_) => fail('aucun rafraichissement attendu'),
      ).reprendre();
      expect(issue, RepriseAppareil.aucune);
      expect(serveur.requetes, isEmpty);
    });

    test(
      'session rangee aal2 du meme compte : reprise, la neuve est revoquee',
      () async {
        await memoire.ecrire(
          AppareilMemorise(
            profilId: direction,
            jusquau: _maintenant.add(const Duration(days: 10)),
            jetonRafraichissement: 'r-rangee',
          ),
        );
        final Session rangee = _session(
          id: direction,
          aal: 'aal2',
          rafraichissement: 'r-tournee',
        );
        final GoTrueClient auth = await _client(serveur, neuve);
        final List<String> demandes = <String>[];
        final RepriseAppareil issue = await port(auth, (String j) async {
          demandes.add(j);
          return rangee;
        }).reprendre();
        await pumpEventQueue();

        expect(issue, RepriseAppareil.reprise);
        expect(demandes, <String>['r-rangee']);
        expect(auth.currentSession?.accessToken, rangee.accessToken);
        expect(serveur.revoques, <String>[neuve.accessToken]);
        final AppareilMemorise? apres = await memoire.lire(direction);
        expect(apres?.jetonRafraichissement, isNull);
        expect(apres?.jusquau, _maintenant.add(const Duration(days: 10)));
      },
    );

    test('serveur qui refuse la session rangee : refusee, memoire effacee, '
        'la session neuve reste', () async {
      await memoire.ecrire(
        AppareilMemorise(
          profilId: direction,
          jusquau: _maintenant.add(const Duration(days: 10)),
          jetonRafraichissement: 'r-rangee',
        ),
      );
      final GoTrueClient auth = await _client(serveur, neuve);
      final RepriseAppareil issue = await port(
        auth,
        (_) async => throw const SessionRangeeRefusee(),
      ).reprendre();
      expect(issue, RepriseAppareil.refusee);
      expect(await memoire.lire(direction), isNull);
      expect(auth.currentSession?.accessToken, neuve.accessToken);
      expect(serveur.revoques, isEmpty);
    });

    for (final (String cas, Session rendue) in <(String, Session)>[
      (
        'session rangee en aal1',
        _session(id: direction, aal: 'aal1', rafraichissement: 'r-x'),
      ),
      (
        'session rangee d un autre compte',
        _session(id: autre, aal: 'aal2', rafraichissement: 'r-y'),
      ),
    ]) {
      test('$cas : jamais reprise, revoquee, memoire effacee', () async {
        await memoire.ecrire(
          AppareilMemorise(
            profilId: direction,
            jusquau: _maintenant.add(const Duration(days: 10)),
            jetonRafraichissement: 'r-rangee',
          ),
        );
        final GoTrueClient auth = await _client(serveur, neuve);
        final RepriseAppareil issue = await port(
          auth,
          (_) async => rendue,
        ).reprendre();
        await pumpEventQueue();
        expect(issue, RepriseAppareil.refusee);
        expect(auth.currentSession?.accessToken, neuve.accessToken);
        expect(await memoire.lire(direction), isNull);
        expect(serveur.revoques, <String>[rendue.accessToken]);
      });
    }

    test('reseau absent : hors ligne, la memoire est gardee', () async {
      await memoire.ecrire(
        AppareilMemorise(
          profilId: direction,
          jusquau: _maintenant.add(const Duration(days: 10)),
          jetonRafraichissement: 'r-rangee',
        ),
      );
      final GoTrueClient auth = await _client(serveur, neuve);
      final RepriseAppareil issue = await port(
        auth,
        (_) async => throw const AppareilHorsLigne(),
      ).reprendre();
      expect(issue, RepriseAppareil.horsLigne);
      expect(
        (await memoire.lire(direction))?.jetonRafraichissement,
        'r-rangee',
      );
    });

    test('30 jours passes : echue, effacee, rien n est repris', () async {
      await memoire.ecrire(
        AppareilMemorise(
          profilId: direction,
          jusquau: _maintenant.subtract(const Duration(minutes: 1)),
        ),
      );
      final GoTrueClient auth = await _client(serveur, neuve);
      final RepriseAppareil issue = await port(
        auth,
        (_) => fail('aucun rafraichissement attendu'),
      ).reprendre();
      expect(issue, RepriseAppareil.echue);
      expect(await memoire.lire(direction), isNull);
    });

    test('la memoire d un autre compte n est jamais lue', () async {
      await memoire.ecrire(
        AppareilMemorise(
          profilId: autre,
          jusquau: _maintenant.add(const Duration(days: 10)),
          jetonRafraichissement: 'r-autre',
        ),
      );
      final GoTrueClient auth = await _client(serveur, neuve);
      final RepriseAppareil issue = await port(
        auth,
        (_) => fail('aucun rafraichissement attendu'),
      ).reprendre();
      expect(issue, RepriseAppareil.aucune);
      expect((await memoire.lire(autre))?.jetonRafraichissement, 'r-autre');
    });
  });

  group('memoriser, jusquau, oublier', () {
    test('apres un code (aal2) : 30 jours, sans jeton', () async {
      final _Serveur serveur = _Serveur();
      final MemoireAppareilVive memoire = MemoireAppareilVive();
      final GoTrueClient auth = await _client(
        serveur,
        _session(id: direction, aal: 'aal2', rafraichissement: 'r-1'),
      );
      final PortAppareilSupabase port = PortAppareilSupabase(
        auth: auth,
        memoire: memoire,
        rafraichir: (_) => fail('aucun rafraichissement attendu'),
        maintenant: () => _maintenant,
      );
      await port.memoriser();
      expect(await port.jusquau(), _maintenant.add(const Duration(days: 30)));
      expect((await memoire.lire(direction))?.jetonRafraichissement, isNull);
    });

    test('en aal1 : rien n est memorise', () async {
      final MemoireAppareilVive memoire = MemoireAppareilVive();
      final GoTrueClient auth = await _client(
        _Serveur(),
        _session(id: direction, aal: 'aal1', rafraichissement: 'r-1'),
      );
      await PortAppareilSupabase(
        auth: auth,
        memoire: memoire,
        rafraichir: (_) => fail('aucun rafraichissement attendu'),
      ).memoriser();
      expect(memoire.entrees, isEmpty);
    });

    test('oublier : la session rangee est revoquee, puis effacee', () async {
      final _Serveur serveur = _Serveur();
      final MemoireAppareilVive memoire = MemoireAppareilVive();
      await memoire.ecrire(
        AppareilMemorise(
          profilId: direction,
          jusquau: _maintenant.add(const Duration(days: 3)),
          jetonRafraichissement: 'r-rangee',
        ),
      );
      final Session rangee = _session(
        id: direction,
        aal: 'aal2',
        rafraichissement: 'r-2',
      );
      final GoTrueClient auth = await _client(
        serveur,
        _session(id: direction, aal: 'aal2', rafraichissement: 'r-1'),
      );
      await PortAppareilSupabase(
        auth: auth,
        memoire: memoire,
        rafraichir: (_) async => rangee,
        maintenant: () => _maintenant,
      ).oublier();
      expect(serveur.revoques, <String>[rangee.accessToken]);
      expect(memoire.entrees, isEmpty);
    });

    test('oublier hors ligne : leve, la memoire est gardee', () async {
      final MemoireAppareilVive memoire = MemoireAppareilVive();
      await memoire.ecrire(
        AppareilMemorise(
          profilId: direction,
          jusquau: _maintenant.add(const Duration(days: 3)),
          jetonRafraichissement: 'r-rangee',
        ),
      );
      final GoTrueClient auth = await _client(
        _Serveur(),
        _session(id: direction, aal: 'aal2', rafraichissement: 'r-1'),
      );
      await expectLater(
        PortAppareilSupabase(
          auth: auth,
          memoire: memoire,
          rafraichir: (_) async => throw const AppareilHorsLigne(),
          maintenant: () => _maintenant,
        ).oublier(),
        throwsA(isA<AppareilHorsLigne>()),
      );
      expect(memoire.entrees, hasLength(1));
    });
  });

  group('rafraichirSessionRangee', () {
    Future<Session> appel(MockClient client) => rafraichirSessionRangee(
      client: client,
      urlAuth: '$_url/auth/v1',
      entetes: const <String, String>{'apikey': 'cle-publique'},
      jeton: 'r-rangee',
    );

    test('200 : la session, demandee avec le jeton range', () async {
      late http.Request vue;
      final Session s = await appel(
        MockClient((http.Request r) async {
          vue = r;
          return http.Response(
            jsonEncode(
              _session(
                id: direction,
                aal: 'aal2',
                rafraichissement: 'r-suivant',
              ).toJson(),
            ),
            200,
          );
        }),
      );
      expect(vue.url.queryParameters['grant_type'], 'refresh_token');
      expect(jsonDecode(vue.body), <String, String>{
        'refresh_token': 'r-rangee',
      });
      expect(vue.headers['apikey'], 'cle-publique');
      expect(s.refreshToken, 'r-suivant');
    });

    test('400 : refusee', () async {
      await expectLater(
        appel(MockClient((_) async => http.Response('{}', 400))),
        throwsA(isA<SessionRangeeRefusee>()),
      );
    });

    test('500 : indisponible', () async {
      await expectLater(
        appel(MockClient((_) async => http.Response('', 503))),
        throwsA(isA<SessionRangeeIndisponible>()),
      );
    });

    test('transport en echec : hors ligne', () async {
      await expectLater(
        appel(MockClient((_) async => throw http.ClientException('coupe'))),
        throwsA(isA<AppareilHorsLigne>()),
      );
    });
  });

  group('sortie de la direction (ServiceAuthSupabase.deconnexion)', () {
    Future<(SupabaseClient, _Serveur)> client(Session courante) async {
      final _Serveur serveur = _Serveur();
      final SupabaseClient c = SupabaseClient(
        _url,
        'cle-publique',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: ClientHttpGarde(
          serveur.client,
          surJetonRefuse: () async {},
        ),
      );
      await c.auth.setInitialSession(jsonEncode(courante.toJson()));
      return (c, serveur);
    }

    test('appareil memorise, session aal2 : rangee, jamais revoquee', () async {
      final Session s = _session(
        id: direction,
        aal: 'aal2',
        rafraichissement: 'r-sortie',
      );
      final (SupabaseClient c, _Serveur serveur) = await client(s);
      final MemoireAppareilVive memoire = MemoireAppareilVive();
      await memoire.ecrire(
        AppareilMemorise(
          profilId: direction,
          jusquau: _maintenant.add(const Duration(days: 20)),
        ),
      );
      await ServiceAuthSupabase(
        c,
        memoire: memoire,
        maintenant: () => _maintenant,
      ).deconnexion();
      await pumpEventQueue();
      expect(
        c.auth.currentSession,
        isNull,
        reason: 'la sortie locale est faite',
      );
      expect(serveur.revoques, isEmpty, reason: 'la session aal2 reste');
      expect(
        (await memoire.lire(direction))?.jetonRafraichissement,
        'r-sortie',
      );
    });

    test('sans memoire : la session est revoquee comme avant', () async {
      final Session s = _session(
        id: direction,
        aal: 'aal2',
        rafraichissement: 'r-sortie',
      );
      final (SupabaseClient c, _Serveur serveur) = await client(s);
      await ServiceAuthSupabase(
        c,
        memoire: MemoireAppareilVive(),
      ).deconnexion();
      await pumpEventQueue();
      expect(serveur.revoques, <String>[s.accessToken]);
    });

    test('session aal1 (page du code) : revoquee, rien n est range', () async {
      final Session s = _session(
        id: direction,
        aal: 'aal1',
        rafraichissement: 'r-aal1',
      );
      final (SupabaseClient c, _Serveur serveur) = await client(s);
      final MemoireAppareilVive memoire = MemoireAppareilVive();
      await memoire.ecrire(
        AppareilMemorise(
          profilId: direction,
          jusquau: _maintenant.add(const Duration(days: 20)),
        ),
      );
      await ServiceAuthSupabase(
        c,
        memoire: memoire,
        maintenant: () => _maintenant,
      ).deconnexion();
      await pumpEventQueue();
      expect(serveur.revoques, <String>[s.accessToken]);
      expect((await memoire.lire(direction))?.jetonRafraichissement, isNull);
    });

    test('memoire echue : effacee, la session est revoquee', () async {
      final Session s = _session(
        id: direction,
        aal: 'aal2',
        rafraichissement: 'r-sortie',
      );
      final (SupabaseClient c, _Serveur serveur) = await client(s);
      final MemoireAppareilVive memoire = MemoireAppareilVive();
      await memoire.ecrire(
        AppareilMemorise(
          profilId: direction,
          jusquau: _maintenant.subtract(const Duration(seconds: 1)),
        ),
      );
      await ServiceAuthSupabase(
        c,
        memoire: memoire,
        maintenant: () => _maintenant,
      ).deconnexion();
      await pumpEventQueue();
      expect(serveur.revoques, <String>[s.accessToken]);
      expect(memoire.entrees, isEmpty);
    });
  });

  group('AppareilMemorise', () {
    test('aller-retour JSON', () {
      final AppareilMemorise a = AppareilMemorise(
        profilId: direction,
        jusquau: _maintenant,
        jetonRafraichissement: 'r',
      );
      final AppareilMemorise? b = AppareilMemorise.depuisJson(a.versJson());
      expect(b?.profilId, direction);
      expect(b?.jusquau, _maintenant);
      expect(b?.jetonRafraichissement, 'r');
      expect(AppareilMemorise.depuisJson('pas du json'), isNull);
      expect(AppareilMemorise.depuisJson('{"profil":""}'), isNull);
    });
  });
}
