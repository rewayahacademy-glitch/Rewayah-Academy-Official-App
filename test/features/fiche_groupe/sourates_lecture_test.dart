// Ce que le serveur rend des sourates des bases : par eleve et dans l'ordre
// d'etude, ce qui se retire, et le compte du suivi, jamais un 0 invente.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/suivi/port_suivi_pedagogique.dart';
import 'package:rewayah_academy/features/fiche_groupe/sourates_classe.dart';

void main() {
  group('lecture', () {
    test('sourates de la classe : par eleve, dans l ordre d etude', () {
      final Map<String, List<SourateBases>> lu = souratesDepuisReponse(
        <Object?>[
          <String, Object?>{
            'student_id': 'e1',
            'ordre': 2,
            'numero': 114,
            'nom': 'An-Nas',
            'validee': false,
          },
          <String, Object?>{
            'student_id': 'e1',
            'ordre': 1,
            'numero': 1,
            'nom': 'Al-Fatiha',
            'validee': true,
          },
          <String, Object?>{'student_id': 'e2', 'ordre': 'x'},
          'illisible',
        ],
      );
      expect(lu.keys, <String>['e1']);
      expect(lu['e1']!.map((SourateBases s) => s.numero), <int>[1, 114]);
      expect(lu['e1']!.first.validee, isTrue);
      expect(souratesDepuisReponse(null), isEmpty);
    });

    test('suivi : le compte du serveur, nul s il manque ou s il est '
        'incoherent', () {
      final MaProgression? avec = MaProgression.depuisJson(<String, Object?>{
        'etape': <String, Object?>{'nom': 'Les sourates courtes', 'ordre': 3},
        'sourates': <String, Object?>{
          'sourates_validees': 3,
          'sourates_total': 17,
        },
      });
      expect(avec!.sourates!.validees, 3);
      expect(avec.sourates!.total, 17);
      expect(avec.sourates!.toutes, isFalse);
      final MaProgression? sans = MaProgression.depuisJson(<String, Object?>{
        'etape': <String, Object?>{'nom': 'Lire avec les voyelles', 'ordre': 2},
      });
      expect(sans!.sourates, isNull);
      expect(SouratesValidees.depuis(18, 17), isNull);
      expect(SouratesValidees.depuis(1, 0), isNull);
      expect(SouratesValidees.depuis(17, 17)!.toutes, isTrue);
    });
  });

  test('ma_progression porte les sourates avec l etape ; sans le compte, '
      'la progression reste lisible sans sourates', () {
    final MaProgression? lu = MaProgression.depuisJson(<String, Object?>{
      'etape': <String, Object?>{'nom': 'Les sourates courtes', 'ordre': 3},
      'sourates': <String, Object?>{
        'sourates_validees': 4,
        'sourates_total': 17,
      },
    });
    expect(lu!.sourates!.validees, 4);
    final MaProgression? sans = MaProgression.depuisJson(<String, Object?>{
      'etape': <String, Object?>{'nom': 'Lire', 'ordre': 1},
      'sourates': null,
    });
    expect(sans!.suivi!.etapeNom, 'Lire');
    expect(sans.sourates, isNull);
  });

  test('lecture des retirables : par eleve et numero, limite ou sans', () {
    final Map<String, Map<int, DateTime?>> lu = retirablesDepuisReponse(
      <Object?>[
        <String, Object?>{
          'student_id': 'e1',
          'numero': 1,
          'retirable_jusqua': '2026-11-12T16:00:00Z',
        },
        <String, Object?>{
          'student_id': 'e1',
          'numero': 114,
          'retirable_jusqua': null,
        },
        <String, Object?>{'student_id': 'e2', 'numero': 'x'},
        'illisible',
      ],
    );
    expect(lu.keys, <String>['e1']);
    expect(lu['e1']![1], DateTime.utc(2026, 11, 12, 16));
    expect(lu['e1']!.containsKey(114), isTrue);
    expect(lu['e1']![114], isNull);
    expect(retirablesDepuisReponse(null), isEmpty);
  });

  test('sans serveur : rien a retirer, et un retrait est refuse', () async {
    const SouratesClasseAbsentes port = SouratesClasseAbsentes();
    expect(await port.souratesRetirables('c1'), isEmpty);
    await expectLater(
      port.retirer(eleveId: 'e1', numero: 1),
      throwsA(isA<RetraitSourateRefuse>()),
    );
  });
}
