// S01 : une seule page courante de la Classe.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/features/salle/memoire_page_classe.dart';
import 'package:rewayah_academy/features/salle/page_classe.dart';
import 'package:rewayah_academy/features/salle/position_reprise.dart';

class _Port implements PortPositionReprise {
  int? serveur;
  @override
  Future<int?> pageDeLaClasse(String groupeId) async => serveur;
  @override
  Future<int?> pageDeLaSeance(String sessionId) async => serveur;
  @override
  Future<void> enregistrer({
    required String sessionId,
    required int page,
  }) async => serveur = page;
}

void main() {
  test('pageClasseRetenue : direct, puis local, puis serveur', () {
    expect(pageClasseRetenue(enDirect: 493, locale: 492, serveur: 491), 493);
    expect(pageClasseRetenue(locale: 492, serveur: 491), 492);
    expect(pageClasseRetenue(serveur: 491), 491);
    expect(pageClasseRetenue(), isNull);
  });

  test('le fournisseur suit la memoire locale et relit le serveur', () async {
    final _Port port = _Port()..serveur = 491;
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[
        portPositionRepriseProvider.overrideWithValue(port),
      ],
    );
    addTearDown(c.dispose);
    const CleClasse cle = (
      groupeId: 'g1',
      seanceId: 's1',
      suivreDirect: false,
    );
    final List<int?> vues = <int?>[];
    c.listen<int?>(
      pageClasseProvider(cle),
      (int? _, int? n) => vues.add(n),
      fireImmediately: true,
    );
    await c.read(pageRepriseSeanceProvider('s1').future);
    expect(c.read(pageClasseProvider(cle)), 491);

    c.read(memoirePageClasseProvider).ecrire('g1', 493, sessionId: 's1');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(pageClasseProvider(cle)), 493);

    // Le serveur a ete ecrit puis la lecture invalidee : il dit 493 aussi.
    expect(await c.read(pageRepriseSeanceProvider('s1').future), 493);
  });
}
