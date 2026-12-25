import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/finance/formulaire_paiement.dart';

typedef _Reponse = ({String? type, String? message});

Future<IssueConfirmation> _presser(
  Future<_Reponse> Function() confirmer, {
  Future<void> Function()? preparer,
  void Function(bool)? enRoute,
}) async => (await confirmerPaiement(
  preparer: preparer ?? () async {},
  confirmer: confirmer,
  enRoute: enRoute ?? (bool _) {},
)).issue;

void main() {
  test('Stripe repond : paye, ou refuse avec sa phrase', () async {
    expect(
      await _presser(() async => (type: 'success', message: null)),
      IssueConfirmation.paye,
    );
    final ({IssueConfirmation issue, String? message, Object? erreur}) r =
        await confirmerPaiement(
          preparer: () async {},
          confirmer: () async => (type: 'error', message: 'Carte refusée.'),
          enRoute: (bool _) {},
        );
    expect(r.issue, IssueConfirmation.refuse);
    expect(r.message, 'Carte refusée.');
    expect(r.erreur, isNull);
  });

  test('une erreur avant le depart : rien n est parti', () async {
    bool parti = false;
    expect(
      await _presser(() async {
        parti = true;
        return (type: 'success', message: null);
      }, preparer: () async => throw StateError('session illisible')),
      IssueConfirmation.nonEnvoye,
    );
    expect(parti, isFalse);
    expect(
      await _presser(() => throw StateError('total jamais lu')),
      IssueConfirmation.nonEnvoye,
    );
  });

  test('une erreur apres le depart, ou une reponse inconnue : on ne sait pas, '
      'jamais « rien n a ete paye »', () async {
    expect(
      await _presser(() => Future<_Reponse>.error(StateError('coupure'))),
      IssueConfirmation.incertain,
    );
    for (final String? type in <String?>[null, 'autre']) {
      expect(
        await _presser(() async => (type: type, message: null)),
        IssueConfirmation.incertain,
      );
    }
  });

  test('le doute commence avant le depart, et ne finit que sur un refus ou un '
      'envoi manque', () async {
    Future<List<Object>> suite(
      Future<_Reponse> Function() confirmer, {
      Future<void> Function()? preparer,
    }) async {
      final List<Object> vus = <Object>[];
      await _presser(
        () {
          vus.add('depart');
          return confirmer();
        },
        preparer: preparer,
        enRoute: vus.add,
      );
      return vus;
    }

    expect(await suite(() async => (type: 'success', message: null)), <Object>[
      true,
      'depart',
    ]);
    expect(
      await suite(() => Future<_Reponse>.error(StateError('coupure'))),
      <Object>[true, 'depart'],
    );
    expect(await suite(() async => (type: 'error', message: null)), <Object>[
      true,
      'depart',
      false,
    ]);
    expect(await suite(() => throw StateError('total jamais lu')), <Object>[
      true,
      'depart',
      false,
    ]);
    expect(
      await suite(
        () async => (type: 'success', message: null),
        preparer: () async => throw StateError('session illisible'),
      ),
      isEmpty,
    );
  });
}
