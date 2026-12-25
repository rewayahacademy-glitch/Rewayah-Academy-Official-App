// H1-SUITE R2 : la famille voit ou en est son remboursement, sur la ligne de
// son paiement. La cle `remboursement` est optionnelle : une ligne sans elle se
// decode exactement comme avant.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/paiements_foyer_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/rpc_finance_supabase.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/foyer/remboursement_paiement.dart'
    show phraseRemboursement;

Map<String, Object?> _m(int mineur) => <String, Object?>{
  'mineur': mineur,
  'devise': 'USD',
};

/// Une ligne de paiement telle que `private.bf1_mouvement_json` la rendait
/// avant H1-SUITE.
Map<String, Object?> _credit() => <String, Object?>{
  'id': '91',
  'date': '2026-10-17T10:00:00+00:00',
  'nature': 'recharge',
  'montant': _m(5500),
  'statut': 'enregistre',
  'periode': '2026-10-01',
  'recu': null,
};

Map<String, Object?> _remb(String etat) => <String, Object?>{
  'etat': etat,
  'montant': _m(4000),
  'demandeLe': '2026-12-10T09:00:00+00:00',
  'envoyeLe': etat == 'envoye' ? '2026-12-11T09:00:00+00:00' : null,
  'echecLe': etat == 'echec' ? '2026-12-11T09:00:00+00:00' : null,
};

Map<String, Object?> _paiement([Map<String, Object?>? remboursement]) =>
    <String, Object?>{
      'id': '12',
      'montantMineur': 5500,
      'devise': 'USD',
      'statut': 'confirme',
      'date': '2026-10-17T10:00:00+00:00',
      'justificatifDisponible': true,
      'remboursement': ?remboursement,
    };

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('mouvementProfilJson (H1-SUITE R2)', () {
    test('une ligne sans la cle se decode exactement comme avant', () {
      final MouvementProfil m = mouvementProfilJson(_credit());
      expect(m.id, '91');
      expect(m.date.toUtc(), DateTime.utc(2026, 10, 17, 10));
      expect(m.nature, NatureMouvement.recharge);
      expect(m.montant, const Montant(5500, 'USD'));
      expect(m.statut, StatutMouvement.enregistre);
      expect(m.periode, DateTime(2026, 10));
      expect(m.remboursement, isNull);
    });

    test('la meme ligne avec la cle garde tous ses champs, plus le '
        'remboursement', () {
      final MouvementProfil sans = mouvementProfilJson(_credit());
      final MouvementProfil avec = mouvementProfilJson(<String, Object?>{
        ..._credit(),
        'remboursement': _remb('envoye'),
      });
      expect(avec.id, sans.id);
      expect(avec.date, sans.date);
      expect(avec.nature, sans.nature);
      expect(avec.montant, sans.montant);
      expect(avec.statut, sans.statut);
      expect(avec.periode, sans.periode);
      expect(avec.remboursement!.etat, EtatRemboursement.envoye);
      expect(avec.remboursement!.montant, const Montant(4000, 'USD'));
      expect(avec.remboursement!.jour!.toUtc(), DateTime.utc(2026, 12, 11, 9));
    });

    test('les trois etats ; une forme inattendue est refusee', () {
      expect(remboursementJson(null), isNull);
      expect(
        remboursementJson(_remb('demande'))!.etat,
        EtatRemboursement.demande,
      );
      expect(
        remboursementJson(_remb('demande'))!.jour!.toUtc(),
        DateTime.utc(2026, 12, 10, 9),
      );
      expect(remboursementJson(_remb('echec'))!.etat, EtatRemboursement.echec);
      // « Envoye » sans date d'envoi connue : aucune date, jamais celle de la
      // demande.
      final RemboursementPaiement sansEnvoi = remboursementJson(
        <String, Object?>{..._remb('envoye'), 'envoyeLe': null},
      )!;
      expect(sansEnvoi.demandeLe, isNotNull);
      expect(sansEnvoi.jour, isNull);
      expect(
        phraseRemboursement(sansEnvoi),
        phraseRemboursement(
          const RemboursementPaiement(
            etat: EtatRemboursement.envoye,
            montant: Montant(4000, 'USD'),
          ),
        ),
      );
      expect(() => remboursementJson(_remb('recu')), throwsFormatException);
      expect(
        () => remboursementJson(<String, Object?>{'etat': 'envoye'}),
        throwsFormatException,
      );
    });
  });

  group('PaiementsFoyerSupabase (H1-SUITE R2)', () {
    test('un paiement sans la cle reste tel quel ; un paiement rembourse '
        'porte son remboursement', () async {
      final PaiementsFoyerSupabase port = PaiementsFoyerSupabase.avecAppel(
        (String f, Map<String, dynamic>? p) async => <String, Object?>{
          'lignes': <Object?>[_paiement(), _paiement(_remb('demande'))],
          'total': 2,
          'suivant': null,
          'taille': 20,
        },
      );
      final List<PaiementFoyer> l = (await port.historique()).lignes;
      expect(l, hasLength(2));
      expect(l.first.id, '12');
      expect(l.first.montantMineur, 5500);
      expect(l.first.remboursement, isNull);
      expect(l.last.remboursement!.etat, EtatRemboursement.demande);
    });
  });

  group('phraseRemboursement (H1-SUITE R2)', () {
    RemboursementPaiement r(EtatRemboursement e, {DateTime? le}) =>
        RemboursementPaiement(
          etat: e,
          montant: const Montant(4000, 'USD'),
          demandeLe: le,
          envoyeLe: e == EtatRemboursement.envoye ? le : null,
          echecLe: e == EtatRemboursement.echec ? le : null,
        );

    test('demande, envoye avec le delai de la banque, echec : jamais « recu '
        'par votre banque »', () {
      final DateTime le = DateTime.utc(2026, 12, 11, 12);
      final String demande = phraseRemboursement(
        r(EtatRemboursement.demande, le: le),
      );
      final String envoye = phraseRemboursement(
        r(EtatRemboursement.envoye, le: le),
      );
      final String echec = phraseRemboursement(r(EtatRemboursement.echec));
      expect(demande, contains('demandé par la direction'));
      expect(envoye, contains('envoyé à votre banque'));
      expect(envoye, contains('5 à 10 jours ouvrés'));
      // Le meme texte quand Stripe refuse avant ou apres l'envoi ; la famille
      // lit que l'academie s'en occupe.
      expect(echec, contains("n'a pas abouti"));
      expect(echec, contains("l'académie s'en occupe"));
      for (final String p in <String>[demande, envoye, echec]) {
        expect(p.toLowerCase(), isNot(contains('reçu par votre banque')));
      }
      expect(
        phraseRemboursement(r(EtatRemboursement.envoye)),
        startsWith('Remboursement de '),
      );
    });
  });
}
