// Le refus d'affectation ou de deplacement d'une classe : chaque message que le
// serveur leve (`tc_verifier_affectation_enseignant` de 0082 et ses suites)
// devient un motif ferme ; un message inconnu devient `inconnu`, jamais le texte
// lui-meme. Sur le chemin de l'application, ces motifs arrivent par la
// modification d'une classe (`service_groupes_supabase_test.dart`).
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/offres/affectation_refusee.dart';

void main() {
  group('motifRefusAffectation : un motif ferme par message serveur', () {
    // Les messages exacts du serveur (0079/F86, 0082), valeurs comprises.
    final Map<String, MotifRefusAffectation> attendus =
        <String, MotifRefusAffectation>{
          'classe indisponible': MotifRefusAffectation.classeIndisponible,
          'enseignant indisponible ou genre inconnu':
              MotifRefusAffectation.enseignantIndisponible,
          'enseignant incompatible avec le public de la classe':
              MotifRefusAffectation.genreIncompatible,
          'plafond horaire enseignant dépassé': MotifRefusAffectation.plafond,
          'enseignant non disponible: jour 1, heure 18, fuseau Europe/Paris, '
                  'semaine 0, instant 2026-10-26 17:00:00+00':
              MotifRefusAffectation.nonDisponible,
          'chevauchement avec une classe ou affectation active':
              MotifRefusAffectation.chevauchementClasse,
          'chevauchement avec une séance existante':
              MotifRefusAffectation.chevauchementSeance,
          'classe ou enseignant absent': MotifRefusAffectation.inconnu,
          'compatibilite enseignant non verifiable : source titre public '
                  'absente':
              MotifRefusAffectation.inconnu,
          '': MotifRefusAffectation.inconnu,
        };
    for (final MapEntry<String, MotifRefusAffectation> e in attendus.entries) {
      test('« ${e.key} » -> ${e.value.name}', () {
        expect(motifRefusAffectation(code: 'P0001', message: e.key), e.value);
      });
    }

    test('42501 : la garde ou la fonction fermee, quel que soit le texte', () {
      expect(
        motifRefusAffectation(
          code: '42501',
          message: "affectation reservee a l'administration",
        ),
        MotifRefusAffectation.reservee,
      );
      expect(
        motifRefusAffectation(
          code: '42501',
          message: 'permission denied for function x',
        ),
        MotifRefusAffectation.reservee,
      );
    });

    test('seuls P0001 et 42501 sont un verdict de la fonction', () {
      expect(estRefusAffectation('P0001'), isTrue);
      expect(estRefusAffectation('42501'), isTrue);
      for (final String? code in <String?>[
        null,
        '',
        '500',
        '502',
        '503',
        '504',
        'PGRST303',
        'PGRST202',
        '57014',
        '40001',
        '40P01',
        '55P03',
        '23505',
        '08006',
      ]) {
        expect(estRefusAffectation(code), isFalse, reason: '$code');
      }
    });

    test('le refus ne garde pas le texte du serveur', () {
      const AffectationRefusee refus = AffectationRefusee(
        MotifRefusAffectation.nonDisponible,
      );
      expect(refus.toString(), 'AffectationRefusee(nonDisponible)');
    });
  });
}
