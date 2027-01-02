// Le DETAIL d'un refus de chevauchement dit la classe et l'heure deja prises
// (migration 20261105200000) ; rien n'est invente quand il manque.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/creation_classe_refusee.dart';
import 'package:rewayah_academy/features/admin_groupes/refus_creation_classe_libelles.dart';

void main() {
  test('classe active : nom, jour, heure et fuseau lus dans le DETAIL', () {
    final ConflitHoraire? c = conflitDuDetail(
      '{"classe" : "Al-Fajr", "jour" : 2, "heure" : 17, '
      '"fuseau" : "Europe/Paris"}',
    );
    expect(
      c,
      const ConflitHoraire(
        classe: 'Al-Fajr',
        jour: 2,
        heure: 17,
        fuseau: 'Europe/Paris',
      ),
    );
    final String phrase = quandConflit(c!);
    expect(phrase, contains('mardi'));
    expect(phrase, contains('17'));
    expect(phrase, isNot(contains('Europe/Paris')));
  });

  test('seance datee : la phrase d\'avant puis le JSON ; la date se lit', () {
    final ConflitHoraire? c = conflitDuDetail(
      'ce creneau chevauche une seance a venir de cet enseignant '
      '{"classe" : "Al-Asr", "date" : "2026-11-09", "jour" : 1, '
      '"heure" : 18, "minute" : 30, "fuseau" : "UTC"}',
    );
    expect(c?.date, '2026-11-09');
    expect(quandConflit(c!), contains('9 novembre'));
  });

  test('DETAIL ancien, vide ou illisible : aucun conflit invente', () {
    expect(conflitDuDetail(null), isNull);
    expect(conflitDuDetail('ce creneau chevauche une seance'), isNull);
    expect(conflitDuDetail('{pas du json'), isNull);
    expect(conflitDuDetail('{"jour" : 9, "heure" : 17}'), isNull);
    expect(conflitDuDetail('{"jour" : 1}'), isNull);
  });
}
