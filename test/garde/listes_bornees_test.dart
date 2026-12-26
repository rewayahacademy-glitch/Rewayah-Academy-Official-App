// Aucune liste ne se coupe sans le dire (DECISION-LISTES, §5 quinquies,
// directeur, 25/12/2026 : « les éléments s'entassent, séance après séance »).
//
// Une lecture qui s'arrete a un nombre fixe, sans page suivante dans le meme
// appel, s'explique dans `tool/listes_bornees.txt` : ce que la personne voit
// au-dela. Une lecture qui suit ses pages (curseur, rang) n'a rien a ecrire.
//
// Deux endroits sont lus :
//   * `lib/` : `.limit(n)` et les parametres `p_limite`, `p_taille` d'une
//     fonction du serveur ; une seule ligne lue (`1`) ne compte pas ;
//   * les migrations ecrites depuis le 25/12/2026 : `LIMIT 10` et plus dans
//     une fonction `public`.
//
// Ce qu'il ne voit pas encore : une lecture sans aucune limite, des bornes
// fixes (`.range(0, 199)`), une fonction du serveur sans limite. L'ancienne
// page Historique ne l'aurait pas fait tomber.
//
// Contre-epreuve : le groupe « la detection » lui donne du code fautif et du
// code juste.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Le registre.
const String registre = 'tool/listes_bornees.txt';

/// La premiere migration soumise a la regle : celles d'avant sont relevees
/// dans `docs/current/LISTES-SANS-FIN-2026-12-25/`.
const String premiereMigration = '20261226398910';

/// Les sortes admises.
const Set<String> sortes = <String>{
  'suite',
  'extrait',
  'choix',
  'lot',
  'inerte',
  'dette',
};

final RegExp _limite = RegExp(
  r'\.limit\(\s*([\w.$]+(?:\([^()]*\))?)\s*,?\s*\)'
  r"|'(p_(?:limite|limit|taille))'\s*:\s*([\w.$]+(?:\([^()]*\))?)",
);

/// Ce qui prouve, dans le meme appel, qu'il y a une page suivante.
final RegExp _suite = RegExp(
  r"'p_(?:curseur|avant|apres|decalage|page|offset)\w*'|\.range\(|decalage|curseur",
  caseSensitive: false,
);

/// La fin d'un membre, d'une fonction ou d'une instruction suivie d'un blanc.
final RegExp _bord = RegExp(r'\n  \}\n|\n\}\n|;\n\n|\n  @override\n');

/// Les limites sans suite d'un fichier Dart, telles qu'elles sont ecrites.
List<String> limitesSansSuite(String source) {
  // Un commentaire ne lit rien.
  final String code = source.replaceAll(
    RegExp(r'^[ \t]*//.*$', multiLine: true),
    '',
  );
  final List<int> bords = <int>[
    0,
    for (final RegExpMatch m in _bord.allMatches(code)) m.end,
    code.length,
  ];
  final List<String> trouvees = <String>[];
  for (final RegExpMatch m in _limite.allMatches(code)) {
    final String valeur = (m.group(1) ?? m.group(3))!;
    if (valeur == '1') continue;
    final int debut = bords.lastWhere((int b) => b <= m.start);
    final int fin = bords.firstWhere((int b) => b > m.start);
    if (_suite.hasMatch(code.substring(debut, fin))) continue;
    trouvees.add(
      m.group(1) != null ? '.limit($valeur)' : "'${m.group(2)}': $valeur",
    );
  }
  return trouvees;
}

final RegExp _fonction = RegExp(
  r'CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+(\w+)\.(\w+)\s*\(',
  caseSensitive: false,
);
final RegExp _limiteSql = RegExp(r'\bLIMIT\s+(\d{2,})\b', caseSensitive: false);

/// Les limites de 10 et plus des fonctions `public` d'une migration.
List<({String fonction, String limite})> limitesDeMigration(String source) {
  final String sql = source.replaceAll(RegExp(r'--.*$', multiLine: true), '');
  final List<RegExpMatch> fonctions = _fonction.allMatches(sql).toList();
  return <({String fonction, String limite})>[
    for (final (int i, RegExpMatch f) in fonctions.indexed)
      if (f.group(1)!.toLowerCase() == 'public')
        for (final RegExpMatch l in _limiteSql.allMatches(
          sql.substring(
            f.end,
            i + 1 < fonctions.length ? fonctions[i + 1].start : sql.length,
          ),
        ))
          (fonction: f.group(2)!, limite: 'LIMIT ${l.group(1)}'),
  ];
}

typedef _Ligne = ({String cle, String sorte, String vue});

List<_Ligne> _lireRegistre(String texte) => <_Ligne>[
  for (final String l in texte.split('\n'))
    if (l.trim().isNotEmpty && !l.startsWith('#'))
      switch (l.split(' | ')) {
        [
          final String chemin,
          final String limite,
          final String sorte,
          final String vue,
        ] =>
          (
            cle: '${chemin.trim()} | ${limite.trim()}',
            sorte: sorte.trim(),
            vue: vue.trim(),
          ),
        _ => throw FormatException('ligne illisible dans $registre : $l'),
      },
];

void main() {
  group('la detection', () {
    test('une limite sans suite est vue, telle qu elle est ecrite', () {
      expect(
        limitesSansSuite('''
  Future<List<X>> lister() async {
    final rows = await client.from('t').select().limit(20);
  }
'''),
        <String>['.limit(20)'],
      );
      expect(
        limitesSansSuite('''
  Future<List<X>> lister({int limite = 100}) async {
    await rpc('f', <String, dynamic>{'p_limite': limite.clamp(1, 50)});
  }
'''),
        <String>["'p_limite': limite.clamp(1, 50)"],
      );
    });

    test('une lecture qui suit ses pages, ou d une seule ligne, ne l est '
        'pas', () {
      for (final String juste in <String>[
        "rpc('f', {'p_curseur': curseur, 'p_taille': 20});",
        "rpc('f', {'p_limite': limite, 'p_avant': avant});",
        "from('t').select().limit(1);",
        '// .limit(50) : ce que faisait la lecture d avant',
      ]) {
        expect(limitesSansSuite(juste), isEmpty, reason: juste);
      }
    });

    test('la suite d une autre methode ne couvre pas la limite', () {
      expect(
        limitesSansSuite('''
  Future<void> a() async {
    await rpc('f', {'p_curseur': c, 'p_taille': 20});
  }

  Future<void> b() async {
    await rpc('g', {'p_taille': 20});
  }
'''),
        <String>["'p_taille': 20"],
      );
    });

    test('dans une migration, seules les fonctions public comptent', () {
      expect(
        limitesDeMigration(r'''
-- LIMIT 300 dans un commentaire
CREATE FUNCTION private.passer() RETURNS void AS $$ SELECT 1 LIMIT 500 $$;
CREATE OR REPLACE FUNCTION public.lister() RETURNS jsonb AS $$
  SELECT x FROM t ORDER BY le DESC LIMIT 200; SELECT y LIMIT 1;
$$;
'''),
        <({String fonction, String limite})>[
          (fonction: 'lister', limite: 'LIMIT 200'),
        ],
      );
    });
  });

  group('le depot', () {
    final String texte = File(registre).readAsStringSync();
    final List<_Ligne> lignes = _lireRegistre(texte);
    final Set<String> trouvees = <String>{
      for (final FileSystemEntity f in Directory(
        'lib',
      ).listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.endsWith('.g.dart'))
          for (final String limite in limitesSansSuite(f.readAsStringSync()))
            '${f.path.replaceAll(r'\', '/')} | $limite',
      for (final FileSystemEntity f in Directory(
        'supabase/migrations',
      ).listSync())
        if (f is File &&
            f.path.endsWith('.sql') &&
            f.uri.pathSegments.last.compareTo(premiereMigration) >= 0)
          for (final (:String fonction, :String limite) in limitesDeMigration(
            f.readAsStringSync(),
          ))
            'supabase:$fonction | $limite',
    };

    test('chaque lecture qui s arrete a un nombre fixe dit ce que la personne '
        'voit au-dela', () {
      final Set<String> connues = <String>{
        for (final _Ligne l in lignes) l.cle,
      };
      expect(
        trouvees.difference(connues).toList()..sort(),
        isEmpty,
        reason:
            'Cette liste se coupe sans le dire. Lisez-la page par page '
            '(PiedDeListe, total rendu par le serveur), ou expliquez-la dans '
            '$registre. Règle : DECISION-LISTES-2026-10-23.md, §5 quinquies.',
      );
      expect(
        connues.difference(trouvees).toList()..sort(),
        isEmpty,
        reason: 'Cette lecture n existe plus : retirez sa ligne de $registre.',
      );
      expect(trouvees, isNotEmpty, reason: 'la garde ne passe jamais a vide');
    });

    test('le registre est lisible, et ses dettes ne font que partir', () {
      for (final _Ligne l in lignes) {
        expect(sortes, contains(l.sorte), reason: l.cle);
        expect(l.vue, isNotEmpty, reason: l.cle);
      }
      expect(
        lignes.map((_Ligne l) => l.cle).toSet().length,
        lignes.length,
        reason: 'une lecture a une seule ligne',
      );
      final int plafond = int.parse(
        RegExp(
          r'^# plafond des dettes: (\d+)$',
          multiLine: true,
        ).firstMatch(texte)!.group(1)!,
      );
      expect(
        lignes.where((_Ligne l) => l.sorte == 'dette').length,
        plafond,
        reason:
            'Une dette corrigée fait baisser le plafond ; aucune ne s ajoute.',
      );
    });
  });
}
