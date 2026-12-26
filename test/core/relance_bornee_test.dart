// H5-H6 (17/12/2026) : la relance bornee de tout provider (cahier §3,
// point 4 : « trois essais espaces au plus, puis Reessayer ») :
// `relanceBornee`, `refusSansRelance`. Commit hors zone du lot, separe pour que
// le pilote puisse le garder ou l'ecarter seul.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/bloc_asynchrone.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

void main() {
  group('relance bornee', () {
    test('trois relances espacees au plus, puis plus rien', () {
      final Exception passager = Exception('reseau');
      expect(relanceBornee(0, passager), AppDelais.relancesAutomatiques[0]);
      expect(relanceBornee(1, passager), AppDelais.relancesAutomatiques[1]);
      expect(relanceBornee(2, passager), AppDelais.relancesAutomatiques[2]);
      expect(relanceBornee(3, passager), isNull);
      expect(relanceBornee(10, passager), isNull);
      expect(AppDelais.relancesAutomatiques, hasLength(3));
      expect(
        AppDelais.relancesAutomatiques.fold<Duration>(
          Duration.zero,
          (Duration somme, Duration d) => somme + d,
        ),
        lessThan(AppDelais.requeteMax),
      );
    });

    test('aucune relance sur un refus definitif', () {
      for (final String code in <String>[
        '42501',
        '42883',
        '22P02',
        '23505',
        'P0001',
        'PGRST116',
      ]) {
        expect(
          relanceBornee(0, PostgrestException(message: 'refus', code: code)),
          isNull,
          reason: code,
        );
      }
      expect(relanceBornee(0, const CapaciteIndisponible('x')), isNull);
      expect(refusSansRelance(const PermissionInsuffisante('x')), isTrue);
      expect(relanceBornee(0, const PermissionInsuffisante('x')), isNull);
      expect(relanceBornee(0, StateError('bogue')), isNull);
      expect(refusSansRelance(Exception('reseau')), isFalse);
    });

    test('une coupure ou un serveur occupe se relancent', () {
      for (final String? code in <String?>[
        null,
        '08006',
        '40001',
        '57014',
        'PGRST301',
      ]) {
        expect(
          relanceBornee(0, PostgrestException(message: 'passager', code: code)),
          isNotNull,
          reason: '$code',
        );
      }
    });

    test('un provider refuse par le serveur part une seule fois', () async {
      int appels = 0;
      final FutureProvider<int> lecture = FutureProvider<int>((Ref _) async {
        appels += 1;
        throw const PostgrestException(message: 'refus', code: '42501');
      });
      final ProviderContainer conteneur = ProviderContainer(
        retry: relanceBornee,
      );
      addTearDown(conteneur.dispose);
      await expectLater(
        conteneur.read(lecture.future),
        throwsA(isA<PostgrestException>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(appels, 1);
    });
  });
}
