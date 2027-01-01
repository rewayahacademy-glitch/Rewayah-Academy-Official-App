import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/observabilite/supervision.dart';
import 'package:rewayah_academy/core/video/trace_negociation.dart';

/// Le navigateur refuse une proposition de liaison : la bibliotheque le tait,
/// la supervision doit l'apprendre, sans adresse ni identite.
void main() {
  final List<(String, String, Map<String, Object?>)> recus =
      <(String, String, Map<String, Object?>)>[];

  setUp(() {
    recus.clear();
    Supervision.temoin = (
      String genre,
      String _,
      String message,
      Map<String, Object?> d,
    ) => recus.add((genre, message, d));
  });
  tearDown(() => Supervision.temoin = null);

  test('les vraies lignes de livekit_client 2.12.0', () {
    expect(
      refusNegociation(
        '[Transport#156264728] setRemoteDescription() failed with error: '
        'OperationError: Failed to set remote video description',
      ),
      (
        etape: 'description',
        phrase: 'OperationError: Failed to set remote video description',
      ),
    );
    expect(refusNegociation('[Engine#656613060] Failed to createAnswer()'), (
      etape: 'reponse',
      phrase: '',
    ));
    expect(
      refusNegociation('[Transport#1] setRemoteDescription() already disposed'),
      isNull,
    );
    expect(refusNegociation('ping timeout'), isNull);
  });

  test('ni adresse, ni identifiant, 180 caracteres au plus', () {
    final String phrase = refusNegociation(
      'setRemoteDescription() failed with error: a=candidate 192.0.2.17 '
      '2001:db8::8a2e:370:7334 0d16c465a2f847fbad829964ca0952bf '
      '${'x ' * 200}',
    )!.phrase;
    expect(phrase, isNot(contains('192.0.2.17')));
    expect(phrase, isNot(contains('2001:db8')));
    expect(phrase, isNot(contains('0d16c465')));
    expect(phrase.length, 180);
  });

  test('le journal de la bibliotheque arrive a la supervision : une miette par '
      'refus, un avertissement par phrase, plus rien apres la sortie', () async {
    final TraceNegociation trace = TraceNegociation(salleOpaque: 'r_0');
    void refuser() => lk.logger.warning(
      '[Transport#1] setRemoteDescription() failed with error: OperationError',
    );
    refuser();
    refuser();
    await Future<void>.delayed(Duration.zero);
    expect(recus.where((e) => e.$1 == 'miette'), hasLength(2));
    final List<(String, String, Map<String, Object?>)> envoyes = recus
        .where((e) => e.$1 == 'avertissement')
        .toList();
    expect(envoyes, hasLength(1));
    expect(envoyes.single.$2, 'negociation_refusee');
    expect(envoyes.single.$3, <String, Object?>{
      'salle': 'r_0',
      'etape': 'description',
      'phrase': 'OperationError',
    });

    trace.arreter();
    refuser();
    await Future<void>.delayed(Duration.zero);
    expect(recus, hasLength(3));
  });
}
