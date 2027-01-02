import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/pays_iso.dart';

/// L'espagnol et le portugais portent tous les textes de l'application
/// (directeur, 02/01/2027 : « je veux aussi que l'app soit traduite dans ces 2
/// langues comme le site public »). Un texte oublie se lirait en francais.
void main() {
  Map<String, String> plat(String langue) {
    final Map<String, String> sortie = <String, String>{};
    void lire(Object? noeud, String chemin) {
      if (noeud is Map<String, dynamic>) {
        noeud.forEach(
          (String cle, Object? v) =>
              lire(v, chemin.isEmpty ? cle : '$chemin.$cle'),
        );
      } else if (noeud is List<dynamic>) {
        for (int i = 0; i < noeud.length; i++) {
          lire(noeud[i], '$chemin.$i');
        }
      } else {
        sortie[chemin] = '$noeud';
      }
    }

    lire(
      jsonDecode(File('assets/i18n/$langue.i18n.json').readAsStringSync()),
      '',
    );
    return sortie;
  }

  // Jamais montre a une personne (galerie, demonstrations), ou ecrit par le
  // chantier des livres (`outils/supports-classe/i18n/`).
  bool horsChamp(String cle) =>
      cle.startsWith('galerie.') ||
      cle.startsWith('livresClasse.') ||
      cle.split('.').contains('demo');

  final Map<String, String> francais = plat('fr')
    ..removeWhere((String cle, String _) => horsChamp(cle));
  final RegExp parametre = RegExp(r'\{(\w+)\}');
  Set<String> parametres(String texte) => <String>{
    for (final RegExpMatch m in parametre.allMatches(texte)) m.group(1)!,
  };
  // Un pluriel : « zero », « one » et « many » dependent de la langue.
  final RegExp forme = RegExp(r'\([\w=:, ]*\)\.(zero|one|two|few|many)$');

  for (final String langue in <String>['es', 'pt']) {
    final Map<String, String> ici = plat(langue);

    test('$langue : aucun texte ne manque', () {
      expect(<String>[
        for (final String cle in francais.keys)
          if (!forme.hasMatch(cle) &&
              (ici[cle] ?? '').isEmpty != francais[cle]!.isEmpty)
            cle,
      ], isEmpty);
    });

    test('$langue : aucun parametre perdu ni invente', () {
      expect(<String>[
        for (final MapEntry<String, String> e in francais.entries)
          if (ici.containsKey(e.key) &&
              !forme.hasMatch(e.key) &&
              parametres(ici[e.key]!)
                  .difference(parametres(e.value))
                  .isNotEmpty)
            e.key,
      ], isEmpty);
      expect(<String>[
        for (final MapEntry<String, String> e in francais.entries)
          if (ici.containsKey(e.key) &&
              !forme.hasMatch(e.key) &&
              parametres(e.value)
                  .difference(parametres(ici[e.key]!))
                  .isNotEmpty)
            e.key,
      ], isEmpty);
    });
  }

  test('es : les mots de l application', () {
    final Map<String, String> es = plat('es');
    final RegExp interdit = RegExp(
      r'\b(docentes?|reemplaz\w+|vosotros|ustedes os)\b',
      caseSensitive: false,
    );
    expect(<String>[
      for (final MapEntry<String, String> e in es.entries)
        if (interdit.hasMatch(e.value)) '${e.key} : ${e.value}',
    ], isEmpty);
  });

  test('pt : le portugais du Portugal', () {
    final Map<String, String> pt = plat('pt');
    final RegExp interdit = RegExp(
      r'\b(você|vocês|celular|arquivos?|senhas?|telas?|usuários?|cadastr\w+|aplicativos?)\b',
      caseSensitive: false,
    );
    expect(<String>[
      for (final MapEntry<String, String> e in pt.entries)
        if (interdit.hasMatch(e.value)) '${e.key} : ${e.value}',
    ], isEmpty);
  });

  test('les pays : six colonnes par ligne, aucun nom coupe', () {
    final Iterable<String> lignes = File('lib/core/i18n/pays_iso.dart')
        .readAsLinesSync()
        .where((String l) => RegExp(r"^(const.*''')?[A-Z]{2}\|").hasMatch(l));
    expect(lignes.length, greaterThan(200));
    for (final String l in lignes) {
      expect(l.split('|').length, 6, reason: l);
    }
    final PaysIso ci = paysDuCode('CI')!;
    expect(
      <String>[ci.fr, ci.en, ci.es, ci.pt],
      <String>[
        "Côte d'Ivoire",
        "Côte d'Ivoire",
        'Costa de Marfil',
        'Costa do Marfim',
      ],
    );
  });
}
