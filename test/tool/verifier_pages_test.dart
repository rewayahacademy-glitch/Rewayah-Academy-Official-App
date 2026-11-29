// Le detecteur de pages mortes de la console (lot V1-MENAGE, directeur,
// 29/11/2026) : chaque route /admin du routeur est atteinte par un lien, ou
// c'est une redirection declaree ; sinon elle figure dans
// tool/pages_tolerees.txt, qui ne fait que retrecir.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/verifier_pages.dart';

void main() {
  test('aucune page morte dans la console, hors tolerance', () {
    final Releve releve = releverPages();
    final List<String> erreurs = comparer(
      releve,
      File(fichierTolere).readAsStringSync(),
    );
    expect(erreurs, isEmpty, reason: erreurs.join('\n'));
    expect(releve.routes.length, greaterThan(40));
  });

  test('une entree de la tolerance devenue inutile fait echouer', () {
    final Releve releve = releverPages();
    final List<String> erreurs = comparer(
      releve,
      '# plafond: 1\n/admin/inexistante | raison\n',
    );
    expect(erreurs.join('\n'), contains('/admin/inexistante'));
    expect(erreurs.join('\n'), contains('retirer sa ligne'));
  });

  test('une ligne sans raison, ou au-dessus du plafond, fait echouer', () {
    final Releve releve = releverPages();
    expect(
      comparer(releve, '# plafond: 5\n/admin/x\n').join('\n'),
      contains('sans raison'),
    );
    expect(
      comparer(releve, '/admin/x | r\n').join('\n'),
      contains('plafond'),
    );
  });

  group('sur un depot factice', () {
    late Directory dossier;

    setUp(() {
      dossier = Directory.systemTemp.createTempSync('pages_mortes_');
      void ecrire(String chemin, String contenu) {
        final File f = File('${dossier.path}/$chemin');
        f.parent.createSync(recursive: true);
        f.writeAsStringSync(contenu);
      }

      ecrire('lib/core/router/routes.dart', '''
abstract final class Routes {
  static const String adminVivante = '/admin/vivante';
  static const String adminMorte = '/admin/morte';
  static const String adminAncienne = '/admin/ancienne';
  static const String adminFicheMorte = '/admin/fiche/:id';
  static String adminFichePour(String id) => '/admin/fiche/\${Uri.encodeComponent(id)}';
  static const String adminBuilderMort = '/admin/builder-mort';
}
''');
      ecrire('lib/core/router/routes_gestion_eleves.dart', '''
abstract final class RoutesGestionEleves {
  static const String vivante = '/admin/vivante';
}
''');
      ecrire('lib/core/router/app_router.dart', '''
import '../../features/a/page_a.dart' deferred as d_page_a;
final r = <RouteBase>[
  GoRouteSure(
    path: Routes.adminVivante,
    builder: (c, e) => d_page_a.PageA(),
  ),
  GoRouteSure(
    path: Routes.adminMorte,
    builder: (c, e) => d_page_a.PageA(),
  ),
  GoRouteSure(
    path: Routes.adminAncienne,
    redirect: (c, e) => Routes.adminVivante,
  ),
  GoRouteSure(
    path: Routes.adminFicheMorte,
    builder: (c, e) => d_page_a.PageA(),
  ),
  GoRouteSure(
    path: Routes.adminBuilderMort,
    redirect: (c, e) => '/admin/vivante',
    builder: (c, e) => d_page_a.PageA(),
  ),
];
''');
      // La page propre de adminMorte se lie elle-meme : ce n'est pas un lien.
      ecrire('lib/features/a/page_a.dart', '''
void f() {
  go(Routes.adminMorte);
}
''');
      ecrire('lib/features/b/page_b.dart', '''
void g() {
  go(Routes.adminVivante);
  go(Routes.adminBuilderMort);
}
''');
    });

    tearDown(() => dossier.deleteSync(recursive: true));

    test('une page sans lien est morte ; une redirection ne l\'est pas', () {
      final Releve releve = releverPages(racine: dossier.path);
      expect(releve.mortes, contains('/admin/morte'));
      expect(releve.mortes, contains('/admin/fiche/:id'));
      expect(releve.mortes, isNot(contains('/admin/vivante')));
      expect(releve.mortes, isNot(contains('/admin/ancienne')));
    });

    test('un builder que sa redirection rend inatteignable est mort', () {
      final Releve releve = releverPages(racine: dossier.path);
      expect(releve.mortes, contains('/admin/builder-mort'));
    });

    test('une page nommee dans la tolerance passe, avec sa raison', () {
      final Releve releve = releverPages(racine: dossier.path);
      const String tolere =
          '# plafond: 3\n'
          '/admin/morte | essai\n'
          '/admin/fiche/:id | essai\n'
          '/admin/builder-mort | essai\n';
      expect(comparer(releve, tolere), isEmpty);
    });
  });
}
