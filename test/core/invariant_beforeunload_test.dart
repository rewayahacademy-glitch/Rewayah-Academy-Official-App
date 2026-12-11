import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// C6-CHARGEMENT (04/12/2026, revue adverse finale, point 5) : l'ecran de
/// mise a jour ne rend jamais la main. Il n'est sur que parce que la seule
/// question de depart (`beforeunload`) de l'application est celle de
/// `GardeFermeture`, qui bloque deja l'avis de mise a jour pendant un appel.
/// Une seconde question, armee hors appel, ferait refuser le rechargement et
/// laisserait la personne enfermee derriere l'ecran de mise a jour.
///
/// Le test lit le code de `lib/` sans ses commentaires : seul le fichier web
/// de `GardeFermeture` a le droit d'ecouter `beforeunload`.
void main() {
  const String seulAutorise = 'lib/core/video/garde_fermeture_web.dart';

  test('GardeFermeture est la seule question beforeunload de lib/', () {
    final List<String> fautifs = <String>[];
    final Iterable<File> fichiers = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'));
    for (final File fichier in fichiers) {
      final String chemin = fichier.path.replaceAll(r'\', '/');
      if (chemin == seulAutorise) continue;
      final String code = _sansCommentaires(fichier.readAsStringSync());
      if (code.toLowerCase().contains('beforeunload')) fautifs.add(chemin);
    }
    expect(
      fautifs,
      isEmpty,
      reason:
          'beforeunload / onBeforeUnload hors de $seulAutorise : une seconde '
          'question de depart ferait refuser le rechargement demande par '
          '« Mettre a jour » et enfermerait la personne derriere l ecran de '
          'mise a jour, qui ne rend jamais la main. Passer par '
          'GardeFermeture (lib/core/video/garde_fermeture.dart).',
    );
  });

  test('le fichier autorise ecoute bien beforeunload', () {
    final String code = _sansCommentaires(
      File(seulAutorise).readAsStringSync(),
    );
    expect(code, contains("'beforeunload'"));
  });
}

/// Retire les commentaires `/* */` et `//`. Au pire, un `//` dans une chaine
/// (une adresse) cache la fin de sa ligne au test.
String _sansCommentaires(String source) => source
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'//[^\n]*'), '');
