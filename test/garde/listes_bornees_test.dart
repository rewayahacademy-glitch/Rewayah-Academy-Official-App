// Aucune liste ne grandit sans fin et ne se coupe sans le dire (DECISION-LISTES,
// §5 quinquies, directeur, 25/12/2026 : « elle ne se finit jamais. Les éléments
// s'entassent, séance après séance »).
//
// Une lecture qui suit ses pages (un curseur, un rang qui avance) n'a rien a
// ecrire. Les autres s'expliquent dans `tool/listes_bornees.txt` : pourquoi la
// liste ne peut pas grandir, ou ce que la personne ne voit pas.
//
// Dans `lib/`, cinq facons d'ecrire une lecture sans page suivante :
//   * `.limit(20)`, ou `p_limite` et `p_taille` d'une fonction du serveur ;
//   * `.range(0, 199)` : des bornes fixes, toujours le meme debut ;
//   * `lireParPages(…)` : tous les paquets, rendus en une seule liste ;
//   * `.from('t').select()` sans aucune limite ;
//   * `rpc<List…>('f')` sans aucune limite.
// Dans les migrations ecrites depuis le 25/12/2026, une fonction `public` qui
// s'arrete a un nombre fixe, ou qui rend des lignes sans limite ni curseur.
//
// Ce qu'elle ne voit pas : une fonction du serveur d'avant le 25/12/2026 appelee
// par `rpc<Object?>`, et un nombre calcule sur les lignes recues. Le releve du
// 25/12 les nomme : `docs/current/LISTES-SANS-FIN-2026-12-25/`.
//
// Contre-epreuve : le groupe « la detection » lui donne du code fautif, dont la
// lecture de la page que le directeur a critiquee, et du code juste.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Le registre.
const String registre = 'tool/listes_bornees.txt';

/// La premiere migration soumise a la regle : celles d'avant sont relevees
/// dans `docs/current/LISTES-SANS-FIN-2026-12-25/`.
const String premiereMigration = '20261226398910';

/// Les sortes admises.
const Set<String> sortes = <String>{
  'borne',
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

/// Ce qui prouve, dans le meme membre, qu'il y a une page suivante : un curseur,
/// ou un rang qui avance (`.range(de, a)`, jamais `.range(0, 199)`).
final RegExp _suite = RegExp(
  r"'p_(?:curseur|avant|apres|decalage|page|offset)\w*'"
  r'|\.range\(\s*[a-zA-Z_]|decalage|curseur',
  caseSensitive: false,
);

/// La fin d'un membre, d'une fonction ou d'une instruction suivie d'un blanc.
final RegExp _bord = RegExp(r'\n  \}\n|\n\}\n|;\n\n|\n  @override\n');

final RegExp _rangFixe = RegExp(r'\.range\(\s*(\d+)\s*,\s*([^()]+?)\s*,?\s*\)');
final RegExp _parPaquets = RegExp(r'\blireParPages\(');
final RegExp _table = RegExp(r"\.from\(\s*'(\w+)'\s*,?\s*\)");
final RegExp _lignesDuServeur = RegExp(
  r"\brpc<\s*(?:List|Iterable)\b[^(]*\(\s*'(\w+)'",
);
final RegExp _ecrit = RegExp(r'\.(?:insert|update|upsert|delete)\(');
final RegExp _finit = RegExp(r'\.(?:limit|range|single|maybeSingle|count)\(');
final RegExp _parametreBorne = RegExp(
  r"'p_(?:curseur|avant|apres|decalage|page|offset|limite|limit|taille)\w*'",
);

/// La fin de l'expression qui commence a [debut] : son `;`, sa `,`, ou la
/// parenthese qui l'entoure.
int _finExpression(String code, int debut) {
  int niveau = 0;
  for (int i = debut; i < code.length; i++) {
    final String c = code[i];
    if (c == "'" || c == '"') {
      for (i++; i < code.length && code[i] != c; i++) {
        if (code[i] == r'\') i++;
      }
    } else if ('([{'.contains(c)) {
      niveau++;
    } else if (')]}'.contains(c)) {
      if (niveau == 0) return i;
      niveau--;
    } else if (niveau == 0 && (c == ';' || c == ',')) {
      return i;
    }
  }
  return code.length;
}

/// Les lectures sans page suivante d'un fichier Dart, telles qu'elles sont
/// ecrites. Deux lectures pareilles : la seconde porte « (2) ».
List<String> lecturesSansSuite(String source) {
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
  (int, int) membre(int i) =>
      (bords.lastWhere((int b) => b <= i), bords.firstWhere((int b) => b > i));
  final List<(int, String)> trouvees = <(int, String)>[];

  for (final RegExpMatch m in _limite.allMatches(code)) {
    final String valeur = (m.group(1) ?? m.group(3))!;
    if (valeur == '1') continue;
    final (int debut, int fin) = membre(m.start);
    if (_suite.hasMatch(code.substring(debut, fin))) continue;
    trouvees.add((
      m.start,
      m.group(1) != null ? '.limit($valeur)' : "'${m.group(2)}': $valeur",
    ));
  }

  for (final RegExpMatch m in _rangFixe.allMatches(code)) {
    trouvees.add((m.start, '.range(${m.group(1)}, ${m.group(2)})'));
  }

  // Ce que `lireParPages` rassemble : la table ou la fonction qu'il relit.
  final List<(int, int)> paquets = <(int, int)>[];
  for (final RegExpMatch m in _parPaquets.allMatches(code)) {
    final int fin = _finExpression(code, m.start);
    final String appel = code.substring(m.start, fin);
    final RegExpMatch? lue =
        _table.firstMatch(appel) ??
        RegExp(r"\brpc\b[^(]*\(\s*'(\w+)'").firstMatch(appel);
    if (lue == null) continue;
    paquets.add((m.start, fin));
    trouvees.add((m.start, 'lireParPages(${lue.group(1)})'));
  }

  for (final RegExpMatch m in _table.allMatches(code)) {
    // Un dossier de fichiers n'est pas une table.
    if (code.substring(0, m.start).trimRight().endsWith('storage')) continue;
    if (paquets.any(((int, int) p) => p.$1 < m.start && m.start < p.$2)) {
      continue;
    }
    final int fin = _finExpression(code, m.start);
    final String lecture = code.substring(m.start, fin);
    if (!lecture.contains('.select(') ||
        _ecrit.hasMatch(lecture) ||
        _finit.hasMatch(lecture)) {
      continue;
    }
    // Une requete rangee dans une variable peut recevoir sa limite plus loin.
    final (int debut, int bout) = membre(m.start);
    final String? variable = RegExp(r'(\w+)\s*=\s*(?:await\s+)?[\w.()!?\s]*$')
        .firstMatch(code.substring(debut, m.start))
        ?.group(1);
    if (variable != null &&
        RegExp('\\b$variable\\b[^;]*${_finit.pattern}')
            .hasMatch(code.substring(fin, bout))) {
      continue;
    }
    trouvees.add((m.start, ".from('${m.group(1)}') sans limite"));
  }

  for (final RegExpMatch m in _lignesDuServeur.allMatches(code)) {
    final String appel = code.substring(m.start, _finExpression(code, m.start));
    if (_parametreBorne.hasMatch(appel)) continue;
    trouvees.add((m.start, "rpc('${m.group(1)}') sans limite"));
  }

  trouvees.sort(((int, String) a, (int, String) b) => a.$1.compareTo(b.$1));
  final Map<String, int> vues = <String, int>{};
  return <String>[
    for (final (_, String lecture) in trouvees)
      if ((vues[lecture] = (vues[lecture] ?? 0) + 1) == 1)
        lecture
      else
        '$lecture (${vues[lecture]})',
  ];
}

final RegExp _fonction = RegExp(
  r'CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+(\w+)\.(\w+)\s*\(',
  caseSensitive: false,
);
final RegExp _limiteSql = RegExp(r'\bLIMIT\s+(\d{2,})\b', caseSensitive: false);
final RegExp _rendDesLignes = RegExp(
  r'\bRETURNS\s+(?:TABLE|SETOF)\b|\bjsonb?_agg\s*\(',
  caseSensitive: false,
);
final RegExp _bornee = RegExp(
  r'\bLIMIT\b|\bp_(?:curseur|avant|apres|decalage|page|offset|limite|limit|taille)\w*',
  caseSensitive: false,
);

/// Les fonctions `public` d'une migration qui s'arretent a 10 lignes et plus, ou
/// qui rendent des lignes sans limite ni curseur.
List<({String fonction, String limite})> limitesDeMigration(String source) {
  final String sql = source.replaceAll(RegExp(r'--.*$', multiLine: true), '');
  final List<RegExpMatch> fonctions = _fonction.allMatches(sql).toList();
  final List<({String fonction, String limite})> trouvees =
      <({String fonction, String limite})>[];
  for (final (int i, RegExpMatch f) in fonctions.indexed) {
    if (f.group(1)!.toLowerCase() != 'public') continue;
    final String corps = sql.substring(
      f.end,
      i + 1 < fonctions.length ? fonctions[i + 1].start : sql.length,
    );
    for (final RegExpMatch l in _limiteSql.allMatches(corps)) {
      trouvees.add((fonction: f.group(2)!, limite: 'LIMIT ${l.group(1)}'));
    }
    if (_rendDesLignes.hasMatch(corps) && !_bornee.hasMatch(corps)) {
      trouvees.add((fonction: f.group(2)!, limite: 'sans LIMIT'));
    }
  }
  return trouvees;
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
        lecturesSansSuite('''
  Future<List<X>> lister() async {
    final rows = await client.from('t').select().limit(20);
  }
'''),
        <String>['.limit(20)'],
      );
      expect(
        lecturesSansSuite('''
  Future<List<X>> lister({int limite = 100}) async {
    await rpc('f', <String, dynamic>{'p_limite': limite.clamp(1, 50)});
  }
'''),
        <String>["'p_limite': limite.clamp(1, 50)"],
      );
    });

    test('la page que le directeur a critiquee : tous les paquets, en une '
        'seule liste', () {
      // `ServiceSuiviSupabase.seances` et `presences`, avant le 25/12/2026.
      expect(
        lecturesSansSuite(r'''
  @override
  Future<List<Seance>> seances({String? eleveId, int pages = 1}) async {
    // Lecture volontaire de tout le foyer (tuteur) quand [eleveId] est nul.
    final List<Map<String, dynamic>> lignes = await lireParPages(
      (int de, int a) {
        var requete = _client.from('mes_seances_v').select();
        if (eleveId != null) {
          requete = requete.eq('student_id', eleveId);
        }
        return requete
            .order('started_at', ascending: false)
            .order('session_id', ascending: false)
            .order('student_id', ascending: false)
            .range(de, a);
      },
      taille: plafondSuiviFoyer,
      pagesMax: pages,
    );
    return lignes.map(Seance.depuisJson).toList();
  }

  @override
  Future<List<PresenceParticipant>?> presences({int pages = 1}) async {
    final List<Map<String, dynamic>> lignes = await lireParPages(
      (int de, int a) => _client
          .from('presence_seance_v')
          .select()
          .order('started_at', ascending: false)
          .range(de, a),
      taille: plafondSuiviFoyer,
      pagesMax: pages,
    );
    return lignes.map(PresenceParticipant.depuisJson).toList();
  }
'''),
        <String>[
          'lireParPages(mes_seances_v)',
          'lireParPages(presence_seance_v)',
        ],
      );
    });

    test('des bornes fixes rendent toujours le meme debut', () {
      expect(
        lecturesSansSuite('''
  Future<void> a() async {
    await client.from('t').select().order('le').range(0, 199);
  }

  Future<void> b() async {
    await client.from('t').select().range(0, taille - 1);
  }
'''),
        <String>['.range(0, 199)', '.range(0, taille - 1)'],
      );
    });

    test('une lecture sans aucune limite, d une table ou du serveur', () {
      expect(
        lecturesSansSuite('''
  Future<void> a() async {
    final lignes = await _client
        .from('t')
        .select('id, nom')
        .order('nom');
    final autres = await _client.from('t').select().eq('id', id);
    final List<dynamic> rendues = await _client.rpc<List<dynamic>>('f', params: {'p_id': id});
  }
'''),
        <String>[
          ".from('t') sans limite",
          ".from('t') sans limite (2)",
          "rpc('f') sans limite",
        ],
      );
      // La limite d'une autre lecture du meme membre ne la couvre pas.
      expect(
        lecturesSansSuite('''
  Future<void> a() async {
    final un = await _client.from('t').select().eq('id', id).maybeSingle();
    final tous = await _client.from('u').select();
  }
'''),
        <String>[".from('u') sans limite"],
      );
    });

    test('une lecture qui suit ses pages, ou d une seule ligne, ne l est '
        'pas', () {
      for (final String juste in <String>[
        "rpc('f', {'p_curseur': curseur, 'p_taille': 20});",
        "rpc('f', {'p_limite': limite, 'p_avant': avant});",
        "rpc<List<dynamic>>('f', params: {'p_curseur': curseur});",
        "from('t').select().limit(1);",
        "from('t').select().eq('id', id).maybeSingle();",
        "from('t').select().range(debut, fin);",
        "client.storage.from('pieces').list();",
        "from('t').insert(ligne).select();",
        '''
    var requete = client.from('t').select();
    if (avant != null) requete = requete.lt('le', avant);
    return await requete.order('le').range(debut, fin);
''',
        '// .limit(50) : ce que faisait la lecture d avant',
      ]) {
        expect(lecturesSansSuite(juste), isEmpty, reason: juste);
      }
    });

    test('la suite d une autre methode ne couvre pas la limite', () {
      expect(
        lecturesSansSuite('''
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

    test('dans une migration, des lignes rendues sans limite ni curseur', () {
      expect(
        limitesDeMigration(r'''
CREATE FUNCTION public.tout() RETURNS TABLE (id uuid) AS $$ SELECT id FROM t $$;
CREATE FUNCTION public.tout_json() RETURNS jsonb AS $$ SELECT jsonb_agg(t) FROM t $$;
CREATE FUNCTION public.page(p_curseur text) RETURNS SETOF t AS $$ SELECT * FROM t $$;
CREATE FUNCTION public.une() RETURNS SETOF t AS $$ SELECT * FROM t LIMIT 1 $$;
CREATE FUNCTION public.nombre() RETURNS integer AS $$ SELECT count(*) FROM t $$;
CREATE FUNCTION private.regle() RETURNS SETOF t AS $$ SELECT * FROM t $$;
'''),
        <({String fonction, String limite})>[
          (fonction: 'tout', limite: 'sans LIMIT'),
          (fonction: 'tout_json', limite: 'sans LIMIT'),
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
          for (final String limite in lecturesSansSuite(f.readAsStringSync()))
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

    test('chaque lecture sans page suivante dit pourquoi elle a une fin, ou '
        'ce que la personne ne voit pas', () {
      final Set<String> connues = <String>{
        for (final _Ligne l in lignes) l.cle,
      };
      expect(
        trouvees.difference(connues).toList()..sort(),
        isEmpty,
        reason:
            'Cette liste grandit sans fin, ou se coupe sans le dire. Lisez-la '
            'page par page (ListeParPages, total rendu par le serveur), ou '
            'expliquez-la dans $registre. Règle : '
            'DECISION-LISTES-2026-10-23.md, §5 quinquies.',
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
