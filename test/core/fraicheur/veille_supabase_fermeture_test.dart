// Le canal temps reel ferme : par l'application (silence) ou par le serveur
// (dit a la veille, qui prend le relais et en ouvre un autre). Sur le vrai
// adaptateur ; aucune connexion n'aboutit.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fraicheur/port_veille.dart';
import 'package:rewayah_academy/core/fraicheur/veille_supabase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late SupabaseClient client;

  setUp(() {
    client = SupabaseClient(
      'http://127.0.0.1:1',
      'cle',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
  });
  tearDown(() => client.dispose());

  /// Le serveur ferme le canal.
  void fermerParLeServeur(RealtimeChannel canal) =>
      // ignore: invalid_use_of_internal_member
      canal.trigger('phx_close', null, canal.joinRef);

  test('le serveur ferme le canal : la veille l apprend', () async {
    final List<Object> erreurs = <Object>[];
    final StreamSubscription<SignalVeille> ecoute = VeilleSupabase(client)
        .ecouter()
        .listen((_) {}, onError: erreurs.add);
    await pumpEventQueue();
    erreurs.clear();
    fermerParLeServeur(client.getChannels().single);
    await pumpEventQueue();
    expect(
      erreurs.whereType<ErreurCanalVeille>().map((e) => e.statut),
      contains('closed'),
    );
    await ecoute.cancel();
  });

  test('l application ferme elle-meme : silence', () async {
    final List<Object> erreurs = <Object>[];
    final StreamSubscription<SignalVeille> ecoute = VeilleSupabase(client)
        .ecouter()
        .listen((_) {}, onError: erreurs.add);
    await pumpEventQueue();
    final RealtimeChannel canal = client.getChannels().single;
    erreurs.clear();
    await ecoute.cancel();
    fermerParLeServeur(canal);
    await pumpEventQueue();
    expect(erreurs, isEmpty);
    expect(client.getChannels(), isEmpty);
  });
}
