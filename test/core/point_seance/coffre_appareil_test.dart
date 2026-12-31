// Ce que l'appareil garde du cahier : une entree abimee n'arrete rien, ce qui
// est ecrit se relit, et tout s'efface sans etre lu.

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/point_seance/coffre_cahiers.dart';

/// Un navigateur : plein, ou qui dit oui sans rien garder.
class _Navigateur implements StockageNavigateur {
  final Map<String, String> contenu = <String, String>{'sb-auth': 'jeton'};
  bool plein = false;
  bool menteur = false;

  @override
  List<String> get cles => contenu.keys.toList();

  @override
  String? lire(String cle) => contenu[cle];

  @override
  void ecrire(String cle, String valeur) {
    if (plein) throw StateError('QuotaExceededError');
    if (!menteur) contenu[cle] = valeur;
  }

  @override
  void effacer(String cle) => contenu.remove(cle);
}

/// Le coffre du telephone, dont une entree peut etre illisible.
class _Telephone extends Fake implements FlutterSecureStorage {
  final Map<String, String> contenu = <String, String>{};

  /// Les prochaines lectures qui echouent (panne d'un instant).
  int pannes = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final String? cle = invocation.namedArguments[#key] as String?;
    switch (invocation.memberName) {
      case #read:
        return Future<String?>(() {
          if (pannes > 0) {
            pannes--;
            throw PlatformException(code: 'Exception encountered');
          }
          return contenu[cle];
        });
      case #write:
        contenu[cle!] = invocation.namedArguments[#value] as String;
        return Future<void>.value();
      case #delete:
        contenu.remove(cle);
        return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  group('navigateur', () {
    test(
      'une entree par seance ; le reste du navigateur ne bouge pas',
      () async {
        final _Navigateur n = _Navigateur();
        final CoffreCahiers un = CoffreCahiersNavigateur(n);
        final CoffreCahiers deux = CoffreCahiersNavigateur(n);
        await un.ecrire('a', RayonCahier.envois, 's1', '1');
        await deux.ecrire('a', RayonCahier.envois, 's2', '2');
        await deux.ecrire('b', RayonCahier.envois, 's3', '3');
        expect(await un.lire('a', RayonCahier.envois), <String, String>{
          's1': '1',
          's2': '2',
        });
        expect(await un.lire('a', RayonCahier.brouillons), isEmpty);
        await un.vider('a');
        expect(await un.lire('a', RayonCahier.envois), isEmpty);
        expect(await un.lire('b', RayonCahier.envois), <String, String>{
          's3': '3',
        });
        expect(n.contenu['sb-auth'], 'jeton');
      },
    );

    test('jamais rouvert : au-dela de 30 jours, tout s efface, de tous les '
        'comptes', () async {
      final _Navigateur n = _Navigateur();
      DateTime jour = DateTime.utc(2026, 12, 25);
      final CoffreCahiersNavigateur c = CoffreCahiersNavigateur(
        n,
        maintenant: () => jour,
      );
      await c.ecrire('a', RayonCahier.envois, 's1', '1');
      n.contenu['rewayah_cahier/a/envois/abimee'] = '{abime';
      jour = DateTime.utc(2027, 1, 24);
      await c.ecrire('b', RayonCahier.envois, 's2', '2');
      c.oublierLesVieux();
      expect(await c.lire('a', RayonCahier.envois), <String, String>{
        's1': '1',
      });
      jour = DateTime.utc(2027, 1, 25);
      c.oublierLesVieux();
      expect(n.contenu.keys, <String>['sb-auth', 'rewayah_cahier/b/envois/s2']);
    });

    test('heure fausse a l ouverture : les gestes et les envois de la personne '
        'connectee restent', () async {
      final _Navigateur n = _Navigateur();
      DateTime jour = DateTime.utc(2026, 12, 25);
      final CoffreCahiersNavigateur c = CoffreCahiersNavigateur(
        n,
        maintenant: () => jour,
      );
      for (final RayonCahier r in RayonCahier.values) {
        await c.ecrire('a', r, 's1', '1');
        await c.ecrire('b', r, 's1', '1');
      }
      jour = jour.add(const Duration(days: 31));
      c.oublierLesVieux(connecte: 'a');
      expect(await c.lire('a', RayonCahier.brouillons), hasLength(1));
      expect(await c.lire('a', RayonCahier.envois), hasLength(1));
      expect(await c.lire('a', RayonCahier.lectures), isEmpty);
      for (final RayonCahier r in RayonCahier.values) {
        expect(await c.lire('b', r), isEmpty);
      }
    });

    test('plein, ou garde sans se relire : l echec se dit', () async {
      final _Navigateur n = _Navigateur()..menteur = true;
      final CoffreCahiers c = CoffreCahiersNavigateur(n);
      await expectLater(
        c.ecrire('a', RayonCahier.envois, 's1', '1'),
        throwsA(isA<CoffreIllisible>()),
      );
      n
        ..menteur = false
        ..plein = true;
      await expectLater(
        c.ecrire('a', RayonCahier.envois, 's1', '1'),
        throwsStateError,
      );
    });
  });

  test('telephone : les ecritures se suivent ; une entree abimee se remplace, '
      'et s efface sans etre lue', () async {
    final _Telephone t = _Telephone();
    final CoffreCahiers c = CoffreCahiersTelephone(t);
    await Future.wait<void>(<Future<void>>[
      c.ecrire('a', RayonCahier.envois, 's1', '1'),
      c.ecrire('a', RayonCahier.envois, 's2', '2'),
      c.ecrire('a', RayonCahier.brouillons, 's1', 'x'),
    ]);
    expect(await c.lire('a', RayonCahier.envois), <String, String>{
      's1': '1',
      's2': '2',
    });
    t.contenu['cahier_envois_a'] = '{abime';
    expect(await c.lire('a', RayonCahier.envois), isEmpty);
    expect(await c.lire('a', RayonCahier.brouillons), hasLength(1));
    await c.ecrire('a', RayonCahier.envois, 's3', '3');
    expect(await c.lire('a', RayonCahier.envois), <String, String>{'s3': '3'});
    // Quatre points en attente : aucun n'en ecrase un autre ; un autre compte
    // ne les voit pas, et sa sortie ne les efface pas.
    for (int i = 4; i <= 6; i++) {
      await c.ecrire('a', RayonCahier.envois, 's$i', '$i');
    }
    await c.ecrire('b', RayonCahier.envois, 's3', 'b');
    expect(await c.lire('b', RayonCahier.envois), <String, String>{'s3': 'b'});
    await c.vider('b');
    expect(await c.lire('b', RayonCahier.envois), isEmpty);
    expect(await c.lire('a', RayonCahier.envois), <String, String>{
      's3': '3',
      's4': '4',
      's5': '5',
      's6': '6',
    });
    t.pannes = 9;
    await c.vider('a');
    expect(t.contenu, isEmpty);
  });

  test('telephone : une lecture en panne pendant une ecriture n efface '
      'aucune autre seance', () async {
    final _Telephone t = _Telephone();
    final CoffreCahiers c = CoffreCahiersTelephone(t);
    for (int i = 1; i <= 15; i++) {
      await c.ecrire('a', RayonCahier.envois, 's$i', '$i');
    }
    t.pannes = 1;
    await expectLater(
      c.ecrire('a', RayonCahier.envois, 's16', '16'),
      throwsA(isA<PlatformException>()),
    );
    expect(await c.lire('a', RayonCahier.envois), hasLength(15));
    t.pannes = 1;
    await expectLater(
      c.effacerSi('a', RayonCahier.envois, 's1', (_) => true),
      throwsA(isA<PlatformException>()),
    );
    // Le geste d'apres passe.
    await c.ecrire('a', RayonCahier.envois, 's16', '16');
    expect(await c.lire('a', RayonCahier.envois), hasLength(16));
    expect(
      await c.effacerSi('a', RayonCahier.envois, 's1', (String g) => g == '2'),
      isFalse,
    );
    expect(
      await c.effacerSi('a', RayonCahier.envois, 's1', (String g) => g == '1'),
      isTrue,
    );
    expect(await c.lire('a', RayonCahier.envois), hasLength(15));
  });
}
