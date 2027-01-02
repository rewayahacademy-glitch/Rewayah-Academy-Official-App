import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Le premier telechargement ne contient que ce qu'une personne voit en
/// arrivant. Un seul `import` ordinaire vers une grande page suffit a y
/// ramener la salle ou les ecrans de la direction, sans que rien d'autre ne le
/// montre : ce test suit les imports depuis `lib/main.dart` et nomme le lien.
final List<String> _aLaDemande = <String>[
  'features/salle/salle_page.dart',
  'features/admin_eleves/eleves_page.dart',
  'features/admin_familles/familles_page.dart',
  'features/admin_import_formulaires/import_formulaires_page.dart',
  'features/studio/a_faire_page.dart',
  'features/studio/tache_page.dart',
  'features/studio/suivi_studio_page.dart',
  'features/point_seance/point_seance_page.dart',
  'features/fiche_groupe/fiche_groupe_page.dart',
  'features/revue_groupe/revue_groupe_page.dart',
  'features/parcours_offres/parcours_offres_page.dart',
  'features/partage_offre/partage_offre_page.dart',
  'features/candidature/candidature_page.dart',
  'features/apprendre/espace_apprendre_page.dart',
  'features/comptable/paiements/paiements_page.dart',
  'features/admin_finance/finance_page.dart',
  'features/tc_mushaf/mushaf_page.dart',
  // Une langue des livres ne part que chez ceux qui la lisent.
  for (final String l in <String>['ar', 'en', 'es', 'pt']) ...<String>[
    'core/livres_classe/catalogue_$l.g.dart',
    'core/passage/reperes_$l.g.dart',
  ],
];

final RegExp _directive = RegExp(
  r'^(import|export|part)\s+(?!of\b)(.*?);',
  multiLine: true,
  dotAll: true,
);
final RegExp _chemin = RegExp("'([^']+)'");

/// Les fichiers charges des l'ouverture, chacun avec celui qui l'amene.
Map<String, String?> _premierChargement() {
  final Map<String, String?> amenePar = <String, String?>{'main.dart': null};
  final List<String> pile = <String>['main.dart'];
  while (pile.isNotEmpty) {
    final String fichier = pile.removeLast();
    final String source = File('lib/$fichier').readAsStringSync();
    for (final RegExpMatch m in _directive.allMatches(source)) {
      final String corps = m.group(2)!;
      if (corps.contains('deferred as')) continue;
      for (final RegExpMatch c in _chemin.allMatches(corps)) {
        final String uri = c.group(1)!;
        final String cible;
        if (uri.startsWith('package:rewayah_academy/')) {
          cible = uri.substring('package:rewayah_academy/'.length);
        } else if (uri.contains(':')) {
          continue;
        } else {
          cible = Uri.parse(fichier).resolve(uri).path;
        }
        // La demonstration et la galerie ne sont pas compilees en production.
        if (cible.startsWith('features/demo/') ||
            cible.startsWith('features/_dev/') ||
            !File('lib/$cible').existsSync()) {
          continue;
        }
        if (amenePar.containsKey(cible)) continue;
        amenePar[cible] = fichier;
        pile.add(cible);
      }
    }
  }
  return amenePar;
}

String _trajet(Map<String, String?> amenePar, String fichier) {
  final List<String> pas = <String>[];
  for (String? f = fichier; f != null; f = amenePar[f]) {
    pas.add(f);
  }
  return pas.reversed.join('\n  > ');
}

void main() {
  final Map<String, String?> charge = _premierChargement();

  test('le parcours lit bien l application', () {
    expect(charge.length, greaterThan(800));
    expect(charge, contains('features/connexion/connexion_page.dart'));
  });

  for (final String page in _aLaDemande) {
    test('$page arrive a la demande', () {
      expect(File('lib/$page').existsSync(), isTrue, reason: 'page deplacee');
      expect(
        charge.containsKey(page),
        isFalse,
        reason:
            'Ce trajet ramene la page dans le premier telechargement :\n  '
            '${_trajet(charge, page)}\n'
            'Importez-la avec `deferred as` (`PageDifferee`), ou sortez-en la '
            'partie legere.',
      );
    });
  }

  test('chaque texte n est telecharge qu une fois', () {
    expect(
      File('lib/core/i18n/strings_fr.g.dart').readAsStringSync(),
      isNot(contains('_flatMapFunction')),
      reason: '`flat_map: false` dans slang.yaml',
    );
  });
}
