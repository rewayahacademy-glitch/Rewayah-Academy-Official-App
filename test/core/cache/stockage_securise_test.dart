// Une entree que ce navigateur ne sait plus dechiffrer (deux onglets neufs
// ouverts ensemble) ne ferme pas la connexion par code pour toujours.

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_enfant.dart';
import 'package:rewayah_academy/core/cache/secure/stockage_securise.dart';

/// Le coffre : ce qui est abime ne se lit plus, jusqu'a la prochaine ecriture.
class _Coffre extends Fake implements FlutterSecureStorage {
  final Map<String, String> contenu = <String, String>{};
  final Set<String> abimees = <String>{};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final String cle = invocation.namedArguments[#key]! as String;
    switch (invocation.memberName) {
      case #read:
        return Future<String?>(() {
          if (abimees.contains(cle)) {
            throw PlatformException(code: 'OperationError');
          }
          return contenu[cle];
        });
      case #write:
        contenu[cle] = invocation.namedArguments[#value]! as String;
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

class _Serveur extends Fake implements ServiceEnfant {
  @override
  Future<AppairageReussi> appairer({
    required String code,
    required String empreinteAppareil,
    required String plateforme,
    String? reference,
  }) async => const AppairageReussi(
    profilId: 'p1',
    prenom: 'Adam',
    jetonAppareil: 'jeton-neuf',
  );
}

void main() {
  test(
    'navigateur : tout est illisible, un nouveau code fait entrer',
    () async {
      final _Coffre c = _Coffre()
        ..abimees.addAll(<String>[
          'empreinte_appareil',
          'jeton_appareil_p1',
          'empreinte_pin_p1',
        ]);
      final StockageSecuriseCoffre coffre = StockageSecuriseCoffre(c, true);
      expect(await coffre.jetonAppareil('p1'), isNull);
      // Il y avait un code personnel : on ne fait pas comme s'il manquait.
      await expectLater(
        coffre.empreintePin('p1'),
        throwsA(isA<CodePersonnelIllisible>()),
      );
      await connecterCetAppareil(
        service: _Serveur(),
        coffre: coffre,
        profils: null,
        code: '123456',
      );
      expect(await coffre.jetonAppareil('p1'), 'jeton-neuf');
      // L'empreinte neuve reste la meme ensuite.
      final String empreinte = await coffre.empreinteAppareil();
      expect(empreinte, isNotEmpty);
      expect(await coffre.empreinteAppareil(), empreinte);
    },
  );

  test(
    'telephone : une lecture en panne se dit, rien n est remplace',
    () async {
      final _Coffre c = _Coffre()
        ..contenu['empreinte_appareil'] = 'ancienne'
        ..abimees.addAll(<String>['empreinte_appareil', 'jeton_appareil_p1']);
      final StockageSecuriseCoffre coffre = StockageSecuriseCoffre(c, false);
      await expectLater(
        coffre.empreinteAppareil(),
        throwsA(isA<PlatformException>()),
      );
      await expectLater(
        coffre.jetonAppareil('p1'),
        throwsA(isA<PlatformException>()),
      );
      expect(c.contenu['empreinte_appareil'], 'ancienne');
    },
  );
}
