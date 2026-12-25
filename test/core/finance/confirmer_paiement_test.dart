import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/finance/formulaire_paiement.dart';

typedef _Reponse = ReponseConfirmation;

Future<IssueConfirmation> _presser(
  Future<_Reponse> Function() confirmer, {
  Future<void> Function()? preparer,
  void Function(EtatEnvoi)? envoi,
}) async => (await confirmerPaiement(
  preparer: preparer ?? () async {},
  confirmer: confirmer,
  envoi: envoi ?? (EtatEnvoi _) {},
)).issue;

void main() {
  test('Stripe repond : paye, ou refuse avec sa phrase', () async {
    expect(
      await _presser(() async => (type: 'success', code: null, message: null)),
      IssueConfirmation.paye,
    );
    final ({IssueConfirmation issue, String? message, Object? erreur}) r =
        await confirmerPaiement(
          preparer: () async {},
          confirmer: () async => (
            type: 'error',
            code: codeRefusCertain,
            message: 'Carte refusée.',
          ),
          envoi: (EtatEnvoi _) {},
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
        return (type: 'success', code: null, message: null);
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
        await _presser(() async => (type: type, code: null, message: null)),
        IssueConfirmation.incertain,
      );
    }
  });

  test(
    'le doute commence avant le depart, et ne finit que sur un refus sur ou un '
    'envoi manque',
    () async {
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
          envoi: vus.add,
        );
        return vus;
      }

      expect(
        await suite(() async => (type: 'success', code: null, message: null)),
        <Object>[EtatEnvoi.enRoute, 'depart'],
      );
      expect(
        await suite(() => Future<_Reponse>.error(StateError('coupure'))),
        <Object>[EtatEnvoi.enRoute, 'depart'],
      );
      expect(
        await suite(
          () async => (type: 'error', code: codeRefusCertain, message: null),
        ),
        <Object>[EtatEnvoi.enRoute, 'depart', EtatEnvoi.sansPaiement],
      );
      expect(await suite(() => throw StateError('total jamais lu')), <Object>[
        EtatEnvoi.enRoute,
        'depart',
        EtatEnvoi.sansPaiement,
      ]);
      expect(
        await suite(
          () async => (type: 'success', code: null, message: null),
          preparer: () async => throw StateError('session illisible'),
        ),
        isEmpty,
      );
    },
  );

  test(
    'une erreur de Stripe sans refus certain garde le doute, et sa phrase se '
    'lit',
    () async {
      for (final String? code in <String?>[null, 'autre']) {
        final List<EtatEnvoi> vus = <EtatEnvoi>[];
        final ({IssueConfirmation issue, String? message, Object? erreur}) r =
            await confirmerPaiement(
              preparer: () async {},
              confirmer: () async =>
                  (type: 'error', code: code, message: 'Non.'),
              envoi: vus.add,
            );
        expect(r.issue, IssueConfirmation.refuse, reason: '$code');
        expect(r.message, 'Non.');
        expect(vus, <EtatEnvoi>[
          EtatEnvoi.enRoute,
          EtatEnvoi.enDoute,
        ], reason: '$code');
      }
    },
  );
}
