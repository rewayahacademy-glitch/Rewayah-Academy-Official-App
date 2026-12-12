import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';

void main() {
  group('P6-SEANCE-NUMERO : le rang vient du serveur', () {
    test('numeroDeSeance : seul un entier strictement positif passe', () {
      expect(numeroDeSeance(14), 14);
      expect(numeroDeSeance(14.0), 14);
      expect(numeroDeSeance(0), isNull);
      expect(numeroDeSeance(-2), isNull);
      expect(numeroDeSeance(null), isNull);
      expect(numeroDeSeance('14'), isNull);
    });

    test('SeanceEnseignant lit seance_numero, nul quand il manque', () {
      final Map<String, dynamic> ligne = <String, dynamic>{
        'session_id': 's1',
        'started_at': '2026-12-14T17:00:00Z',
        'ended_at': '2026-12-14T17:45:00Z',
        'status': 'planned',
        'seance_numero': 14,
      };
      expect(SeanceEnseignant.depuisJson(ligne).numero, 14);
      ligne.remove('seance_numero');
      expect(SeanceEnseignant.depuisJson(ligne).numero, isNull);
      ligne['seance_numero'] = 0;
      expect(SeanceEnseignant.depuisJson(ligne).numero, isNull);
    });

    test('Seance (famille) lit seance_numero et le transmet', () {
      final Map<String, dynamic> ligne = <String, dynamic>{
        'session_id': 's1',
        'started_at': '2026-12-14T17:00:00Z',
        'ended_at': '2026-12-14T17:45:00Z',
        'status': 'planned',
        'student_id': 'e1',
        'seance_numero': 3,
      };
      final Seance seance = Seance.depuisJson(ligne);
      expect(seance.numero, 3);
      expect(seanceFamilleDepuis(seance).numero, 3);
      ligne['seance_numero'] = null;
      expect(seanceFamilleDepuis(Seance.depuisJson(ligne)).numero, isNull);
    });
  });
}
