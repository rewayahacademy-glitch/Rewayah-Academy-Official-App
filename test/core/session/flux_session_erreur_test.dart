// L1-SESSION (audit A1, P0-A, 03/12/2026) : une erreur poussee dans le flux
// d'authentification (lien d'invitation pris pour un retour PKCE, lien
// ouvert ailleurs, retour en echec) ne ferme plus le flux de session ; une
// connexion qui arrive ensuite est vue.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/session/retour_auth.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _jeton(Map<String, Object?> charge) {
  String b(Object o) => base64Url.encode(utf8.encode(jsonEncode(o)));
  return '${b(<String, String>{'alg': 'HS256'})}.${b(charge)}.sig';
}

Session _session(String id) => Session(
  accessToken: _jeton(<String, Object?>{
    'sub': id,
    'exp': 4102444800,
    'app_metadata': <String, String>{'role': 'guardian', 'household_id': 'h1'},
  }),
  tokenType: 'bearer',
  user: User(
    id: id,
    appMetadata: const <String, dynamic>{},
    userMetadata: const <String, dynamic>{},
    aud: 'authenticated',
    createdAt: '2026-12-01T00:00:00Z',
  ),
);

/// Une source dont le flux emet un etat, puis une erreur, puis un autre etat.
class _SourceAvecErreur implements SourceSession {
  // Ferme par le test (addTearDown).
  // ignore: close_sinks
  final StreamController<SessionState> flux = StreamController<SessionState>();

  @override
  Stream<SessionState> etats() => flux.stream;

  @override
  Future<void> rafraichir() async {}
}

void main() {
  group('SourceSessionSupabase.etats()', () {
    test('une erreur du flux d\'authentification ne le ferme pas : le '
        'signedIn suivant est vu', () async {
      final SupabaseClient client = SupabaseClient(
        'https://exemple.supabase.test',
        'cle-publique',
        httpClient: MockClient(
          (http.Request r) async => http.Response(
            jsonEncode(<String, Object?>{
              'account_status': 'active',
              'student_profiles': null,
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
            request: r,
          ),
        ),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);

      final List<SessionState> vus = <SessionState>[];
      final List<Object> erreurs = <Object>[];
      bool ferme = false;
      final StreamSubscription<SessionState> abonnement =
          SourceSessionSupabase(client).etats().listen(
            vus.add,
            onError: erreurs.add,
            onDone: () => ferme = true,
          );
      // Le generateur reste suspendu dans son `await for` (le flux ne se
      // ferme plus) : on ne l'attend pas.
      addTearDown(() => unawaited(abonnement.cancel()));
      await pumpEventQueue();

      // Ce que fait supabase_flutter quand l'echange d'un lien echoue.
      // ignore: invalid_use_of_internal_member
      client.auth.notifyException(
        const AuthException('invalid flow state, no valid flow state found'),
      );
      await pumpEventQueue();
      // La personne tape ensuite le bon code : le serveur l'accepte.
      // ignore: invalid_use_of_internal_member
      client.auth.notifyAllSubscribers(
        AuthChangeEvent.signedIn,
        session: _session('u-l1'),
      );
      // La lecture du profil passe par le client HTTP : on attend l'etat
      // suivant, au plus deux secondes (un flux ferme n'en donnera aucun).
      final DateTime limite = DateTime.now().add(const Duration(seconds: 2));
      while (vus.length < 2 && !ferme && DateTime.now().isBefore(limite)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      expect(ferme, isFalse, reason: 'le flux de session ne se ferme pas');
      expect(erreurs, isEmpty, reason: 'l\'erreur est journalisee, filtree');
      expect(vus.first.profileId, isNull);
      expect(vus.last.profileId, 'u-l1');
      expect(vus.last.role, AppRole.guardian);
    });
  });

  group('SessionControleur', () {
    test('une erreur du flux ne coupe pas le controleur', () async {
      final _SourceAvecErreur source = _SourceAvecErreur();
      final ProviderContainer conteneur = ProviderContainer(
        overrides: <Override>[sourceSessionProvider.overrideWithValue(source)],
      );
      addTearDown(conteneur.dispose);
      addTearDown(source.flux.close);
      conteneur.listen(sessionProvider, (SessionState? _, SessionState _) {});

      source.flux.add(const SessionState.deconnecte());
      await pumpEventQueue();
      source.flux.addError(const AuthException('Code verifier not found'));
      await pumpEventQueue();
      source.flux.add(
        const SessionState(
          resolue: true,
          profileId: 'u-l1',
          role: AppRole.guardian,
          accountStatus: AccountStatus.active,
          lectureProfil: LectureProfil.presente,
        ),
      );
      await pumpEventQueue();

      expect(conteneur.read(sessionProvider).profileId, 'u-l1');
    });
  });

  group('estRetourAuthentification', () {
    test('main.dart branche le predicat a l initialisation de Supabase', () {
      final String main = File('lib/main.dart').readAsStringSync();
      final int debut = main.indexOf('Future<void> _initialiserSupabase()');
      expect(debut, greaterThan(0));
      final int ligne = main.indexOf(
        'detectSessionInUriPredicate: estRetourAuthentification',
      );
      expect(ligne, greaterThan(debut), reason: 'le predicat n est pas pose');
    });

    test('code PKCE dans la requete, route dans le fragment : un retour', () {
      expect(
        estRetourAuthentification(Uri.parse('https://app/?code=X#/connexion')),
        isTrue,
      );
    });

    test(
      'invitation de foyer : son code est dans le fragment, pas un retour',
      () {
        expect(
          estRetourAuthentification(
            Uri.parse('https://app/#/connexion?mode=creer&foyer=1&code=ABCD'),
          ),
          isFalse,
        );
      },
    );

    test('le lien d\'invitation n\'est pas un retour d\'authentification', () {
      expect(
        estRetourAuthentification(
          Uri.parse(
            'https://app.exemple.test/#/connexion?mode=creer&invitation=1'
            '&code=ABCD-EFGH-JKMN',
          ),
        ),
        isFalse,
      );
      expect(
        estRetourAuthentification(
          Uri.parse('https://app.exemple.test/#/invitation-foyer?code=XYZ'),
        ),
        isFalse,
      );
    });

    test('un vrai retour PKCE l\'est, marque du candidat comprise', () {
      expect(
        estRetourAuthentification(
          Uri.parse('https://app.exemple.test/?code=0b1c2d3e'),
        ),
        isTrue,
      );
      expect(
        estRetourAuthentification(
          Uri.parse(
            'https://app.exemple.test/?invitation=1&code_invitation=ABCD'
            '&code=0b1c2d3e#/',
          ),
        ),
        isTrue,
      );
    });

    test('flux implicite : access_token dans le fragment', () {
      expect(
        estRetourAuthentification(
          Uri.parse(
            'https://app.exemple.test/#access_token=a&refresh_token=b'
            '&expires_in=3600&token_type=bearer',
          ),
        ),
        isTrue,
      );
    });

    test('un retour en echec est laisse a la page de recuperation', () {
      expect(
        estRetourAuthentification(
          Uri.parse(
            'https://app.exemple.test/?error=access_denied'
            '&error_code=otp_expired&error_description=expired',
          ),
        ),
        isFalse,
      );
      expect(
        estRetourAuthentification(Uri.parse('https://app.exemple.test/#/')),
        isFalse,
      );
    });
  });
}
