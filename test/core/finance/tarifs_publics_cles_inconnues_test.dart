import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/finance/delai_retractation.dart';
import 'package:rewayah_academy/core/finance/tarifs_publics.dart';

void main() {
  test('une cle que l application ne connait pas ne change rien a ce qu elle '
      'lit de tarifs_publics()', () {
    const Map<String, Object?> connue = <String, Object?>{
      'courante': <String, Object?>{
        'devise': 'USD',
        'tarifEnfantMineur': 5500,
        'tarifAdulteMineur': 6500,
        'remboursementDelaiJours': 14,
        'classes': <String, Object?>{'tailleEnfant': 5, 'tailleAdulte': 6},
      },
      'suivante': null,
      'individuel': <String, Object?>{
        'prixEnfantMineur': 7900,
        'prixAdulteMineur': 8500,
        'dureeMinutes': 45,
        'seancesParSemaine': 3,
      },
    };
    // Les visites d'un parent, pour le site (24/12/2026), ouvertes ou fermees.
    for (final Object? observation in <Object?>[
      <String, Object?>{
        'visitesParSeance': 2,
        'secondesParVisite': 120,
        'secondesParSeance': 240,
      },
      null,
    ]) {
      final Map<String, Object?> lue = <String, Object?>{
        ...connue,
        'observation': observation,
      };
      expect(prixDepuisTarifs(lue)?.enfant.mineur, 5500);
      expect(prixDepuisTarifs(lue)?.adulte.mineur, 6500);
      expect(offreIndividuelleDepuisTarifs(lue)?.dureeMinutes, 45);
      expect(taillesDepuisTarifs(lue), (enfant: 5, adulte: 6));
      expect(delaiDepuisTarifs(lue), 14);
    }
  });
}
