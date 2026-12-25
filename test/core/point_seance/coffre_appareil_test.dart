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
  final Set<String> abimees = <String>{};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final String? cle = invocation.namedArguments[#key] as String?;
    switch (invocation.memberName) {
      case #read:
        return Future<String?>(() {
          if (abimees.contains(cle)) {
            throw PlatformException(code: 'BadPadding');
          }
          return contenu[cle];
        });
      case #write:
        contenu[cle!] = invocation.namedArguments[#value] as String;
        abimees.remove(cle);
        return Future<void>.value();
      case #delete:
        contenu.remove(cle);
        abimees.remove(cle);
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
    t.abimees.add('cahier_envois_a');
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
    t.abimees.addAll(<String>['cahier_envois_a', 'cahier_brouillons_a']);
    await c.vider('a');
    expect(t.contenu, isEmpty);
  });
}
