// RESTES-CL (R-07c et R-08) : la lecture d'une classe de `groupes_admin()` qui
// n'a pas d'enseignant, et la minute d'une classe et d'une ligne par horaire.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';

void main() {
  test('une classe sans enseignant se lit : identifiant vide, jamais une '
      'erreur', () {
    final GroupeAdmin g = GroupeAdmin.depuisJson(const <String, dynamic>{
      'groupe_id': 'g1',
      'libelle': 'Classe sans enseignant',
      'type_public': 'enfant',
      'seuil_max': 5,
      'teacher_id': null,
      'teacher_immutable_id': null,
      'teacher_prenom': null,
      'teacher_nom': null,
      'weekday': 2,
      'hour_local': 18,
      'minute_local': 30,
      'nombre_membres': 0,
      'actif': true,
      'timezone_iana': 'Europe/Paris',
    });
    expect(g.teacherId, isEmpty);
    expect(g.teacherIdentifiant, isEmpty);
    expect(g.creneau.minute, 30);
    expect(g.creneau.heure, 18);
  });

  test('une ligne par horaire lit sa minute ; absente, 0', () {
    LigneHoraire ligne(Map<String, dynamic> j) =>
        LigneHoraire.depuisJson(<String, dynamic>{
          'id': 'enfant|3|18|Europe/Paris',
          'jour': 3,
          'heure': 18,
          ...j,
        });
    expect(ligne(<String, dynamic>{'minute': 30}).minute, 30);
    expect(ligne(<String, dynamic>{}).minute, 0);
  });
}
