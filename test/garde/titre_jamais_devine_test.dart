// « C'est une femme » (directeur, 01/01/2027) : une enseignante se lisait
// « Sayyid ». Le titre vient du serveur (le titre choisi, sinon le genre du
// profil) ; sans lui, aucun titre ne se dit. Ce fichier echoue si une ligne de
// l'application en met un par defaut.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/groupes_supabase.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/features/attente_classe/me_presenter_page.dart';

/// Un titre pose sans l'avoir lu : un repli, une valeur par defaut, un argument
/// ecrit en dur, ou « pas une femme, donc Sayyid ».
final RegExp _devine = RegExp(
  r'\?\?\s*TitreEnseignant\.|=\s*TitreEnseignant\.sayyida?\s*[,;}]|'
  r'titre\w*:\s*TitreEnseignant\.sayyida?\b|'
  r'\?\s*TitreEnseignant\.sayyida?\s*:\s*TitreEnseignant\.|'
  r"\?\?\s*'sayyida?'",
);

void main() {
  test('aucune ligne de l application ne devine un titre', () {
    final List<String> fautes = <String>[
      for (final File f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') &&
            !f.path.contains('/demo') &&
            !f.path.contains('/_dev/'))
          for (final RegExpMatch m in _devine.allMatches(f.readAsStringSync()))
            '${f.path} : ${m[0]}',
    ];
    expect(fautes, isEmpty);
  });

  test('sans titre du serveur, le prenom seul', () {
    GroupSummaryVM classe(String? titre) => groupeDepuisLigne(<String, dynamic>{
      'groupe_id': 'g',
      'libelle': 'An-Nour',
      'seuil_max': 5,
      'teacher_id': 'e',
      'teacher_prenom': 'Amina',
      'teacher_titre': titre,
    });
    expect(LibellesGroupe.enseignantNomme(classe(null).enseignant), 'Amina');
    expect(
      LibellesGroupe.enseignantNomme(classe('sayyida').enseignant),
      'Sayyida Amina',
    );
  });

  test('sa propre fiche : le titre choisi, sinon le genre, sinon rien', () {
    String? titre(String? choisi, String? genre) =>
        ProfilEnseignant.depuisJson(<String, dynamic>{
          'first_name': 'Amina',
          'gender': genre,
          'teacher_profiles': <String, dynamic>{'titre': choisi},
        }).titre;
    expect(titre(null, 'female'), 'sayyida');
    expect(titre(null, 'male'), 'sayyid');
    expect(titre('sayyida', null), 'sayyida');
    expect(titre(null, null), isNull);
    expect(
      messagePresentation(titre: null, nom: 'Amina', classe: 'An-Nour'),
      isNot(contains('Sayyid')),
    );
  });
}
