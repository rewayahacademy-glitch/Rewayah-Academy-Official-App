// Quand un remplacant donne la seance, l'eleve et sa famille lisent son nom et
// son titre ; sinon rien ne change.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart'
    show TitreEnseignant;
import 'package:rewayah_academy/features/suivi_foyer/donnees_historique.dart';

Map<String, dynamic> _ligne([Map<String, dynamic> plus = const {}]) =>
    <String, dynamic>{
      'session_id': 's1',
      'started_at': '2026-12-23T18:00:00+00:00',
      'ended_at': '2026-12-23T19:00:00+00:00',
      'status': 'planned',
      'student_id': 'e1',
      'teacher_id': 'p1',
      'teacher_first_name': 'Idris',
      'teacher_immutable_id': 'RA-26-0001',
      'teacher_country': 'MA',
      ...plus,
    };

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('un remplacant donne la seance : lui, avec son titre', () {
    final Seance s = Seance.depuisJson(
      _ligne(<String, dynamic>{
        'remplacant_id': 'p2',
        'remplacant_first_name': 'Salma',
        'remplacant_immutable_id': 'RA-26-0002',
        'remplacant_titre': 'sayyida',
      }),
    );
    expect(s.enseignantId, 'p2');
    expect(s.enseignantPrenom, 'Salma');
    expect(s.enseignantIdentifiant, 'RA-26-0002');
    expect(s.enseignantTitre, TitreEnseignant.sayyida);
    // Le pays lu est celui de l'enseignant prevu : jamais pose sur un autre.
    expect(s.enseignantPays, isNull);
    expect(enseignantAffiche(s, null), 'Sayyida Salma');
    expect(seanceFamilleDepuis(s).enseignant.prenom, 'Salma');
    expect(seanceFamilleDepuis(s).enseignant.titre, TitreEnseignant.sayyida);
  });

  test('un remplacant sans titre connu : son prenom, jamais devine', () {
    final Seance s = Seance.depuisJson(
      _ligne(<String, dynamic>{
        'remplacant_id': 'p2',
        'remplacant_first_name': 'Salma',
        'remplacant_titre': null,
      }),
    );
    expect(enseignantAffiche(s, null), 'Salma');
  });

  test('sans remplacant, ou avec un serveur plus ancien : l enseignant '
      'prevu', () {
    for (final Map<String, dynamic> plus in <Map<String, dynamic>>[
      <String, dynamic>{},
      <String, dynamic>{'remplacant_id': null, 'remplacant_first_name': null},
    ]) {
      final Seance s = Seance.depuisJson(_ligne(plus));
      expect(s.enseignantId, 'p1');
      expect(s.enseignantPrenom, 'Idris');
      expect(s.enseignantTitre, isNull);
      expect(s.enseignantPays, 'MA');
    }
  });
}
