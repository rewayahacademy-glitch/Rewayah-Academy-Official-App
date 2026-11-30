// Detecteur de pages mortes de la console de la direction (lot V1-MENAGE,
// directeur, 29/11/2026 : « ca veut dire qu'il y a toujours des pages mortes.
// C'est tres grave ca. » ; regle de CLAUDE.md : une refonte ne laisse jamais
// deux pages pour la meme chose).
//
// Chaque route `/admin...` du routeur unique doit etre :
//   * soit la cible d'au moins un lien ailleurs que dans sa propre page :
//     `Routes.x` ou `RoutesGestionEleves.x` (ou une fonction d'adresse de
//     routes*.dart qui la construit), une adresse ecrite en toutes lettres,
//     ou la cible d'une redirection d'une autre route ;
//   * soit une redirection declaree (route sans `builder`).
// Sinon c'est une page morte : elle ne passe que si elle figure dans
// tool/pages_tolerees.txt, qui ne fait que retrecir (comme
// tool/branchement_tolere.txt).
//
// Limites, dites : la page propre d'une route n'est reconnue que pour les
// pages chargees en differe (`deferred as d_x`) ; un lien qui construit son
// adresse par du texte dynamique n'est pas vu ; ce qui est atteint par un
// lien mort (une page elle-meme morte) compte comme atteint.
//
// Dart pur, aucune dependance.
//
// Lancement : dart run tool/verifier_pages.dart
//             dart run tool/verifier_pages.dart --lister   (releve brut)

import 'dart:io';

const String fichierRouteur = 'lib/core/router/app_router.dart';
const List<String> fichiersAdresses = <String>[
  'lib/core/router/routes.dart',
  'lib/core/router/routes_gestion_eleves.dart',
];
const String fichierTolere = 'tool/pages_tolerees.txt';

/// Une route de la console.
class RouteAdmin {
  RouteAdmin(this.chemin, this.expression, this.debut, this.fin,
      {required this.redirection,
      required this.pagesPropres,
      this.builderMort = false});

  final String chemin;
  final String expression;
  final int debut;
  final int fin;
  final bool redirection;
  final Set<String> pagesPropres;
  final bool builderMort;
}

class Releve {
  Releve(this.routes, this.mortes);
  final List<RouteAdmin> routes;
  final List<String> mortes;
}

String retirerCommentaires(String source) {
  final sansBlocs = source.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  // Les `//` d'une chaine (https://) ne sont pas dans ces fichiers d'adresses.
  return sansBlocs.replaceAll(RegExp(r'(?<!:)//[^\n]*'), '');
}

String normaliserChemin(String chemin) {
  final morceaux = <String>[];
  for (final m in chemin.split('/')) {
    if (m.isEmpty || m == '.') continue;
    if (m == '..') {
      if (morceaux.isNotEmpty) morceaux.removeLast();
      continue;
    }
    morceaux.add(m);
  }
  return morceaux.join('/');
}

/// Une adresse en forme canonique : `:nom` et `$x` deviennent `:p`, la
/// requete est retiree.
String canonique(String adresse) {
  var a = adresse.split('?').first;
  a = a.replaceAll(RegExp(r'\$\{[^}]*\}|\$\w+'), ':p');
  a = a.replaceAll(RegExp(r':\w+'), ':p');
  return a;
}

/// Les membres `static ... nom = expression;` ou `nom(args) => expression;`
/// d'un fichier d'adresses : nom -> texte de l'expression.
Map<String, String> membres(String source) {
  final res = <String, String>{};
  final re = RegExp(
    r'static\s+(?:const\s+|final\s+)*(?:String|bool|[A-Za-z<>?]+)\s+(\w+)\s*(?:=|\([^)]*\)\s*(?:=>|\{))([^;]*);',
  );
  for (final m in re.allMatches(source)) {
    res[m.group(1)!] = m.group(2)!;
  }
  return res;
}

/// Le texte d'une expression d'adresse, ses constantes remplacees.
String? evaluer(String expression, Map<String, String> membresAdresses,
    {int profondeur = 0}) {
  if (profondeur > 6) return null;
  final morceaux = <String>[];
  final re = RegExp(r'''(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")''');
  for (final m in re.allMatches(expression)) {
    morceaux.add(m.group(1) ?? m.group(2)!);
  }
  if (morceaux.isEmpty) return null;
  var texte = morceaux.join();
  // Remplacer `$const` / `${const}` par la valeur connue.
  texte = texte.replaceAllMapped(RegExp(r'\$\{(\w+)\}|\$(\w+)'), (m) {
    final nom = m.group(1) ?? m.group(2)!;
    final sous = membresAdresses[nom];
    if (sous == null) return ':p';
    final v = evaluer(sous, membresAdresses, profondeur: profondeur + 1);
    return v ?? ':p';
  });
  return texte;
}

/// Le bloc `GoRouteSure(...)` qui commence en [debut], parentheses equilibrees.
int finBloc(String source, int debut) {
  var profondeur = 0;
  for (var i = source.indexOf('(', debut); i < source.length; i++) {
    final c = source[i];
    if (c == "'" || c == '"') {
      // saute la chaine
      final q = c;
      i++;
      while (i < source.length && source[i] != q) {
        if (source[i] == r'\') i++;
        i++;
      }
      continue;
    }
    if (c == '(') profondeur++;
    if (c == ')') {
      profondeur--;
      if (profondeur == 0) return i;
    }
  }
  return source.length;
}

List<String> lignesTolerees(String contenu) => contenu
    .split('\n')
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty && !l.startsWith('#'))
    .toList();

Releve releverPages({String racine = '.'}) {
  String lire(String p) => File('$racine/$p').readAsStringSync();
  // Valeur de chaque membre, par classe : `Routes.x` et `RoutesGestionEleves.x`
  // peuvent porter le meme nom pour deux adresses.
  final valeurs = <String, String>{};
  for (final f in fichiersAdresses) {
    final classe = f.endsWith('routes.dart') ? 'Routes' : 'RoutesGestionEleves';
    final adresses = membres(retirerCommentaires(lire(f)));
    adresses.forEach((nom, expr) {
      final v = evaluer(expr, adresses);
      if (v != null) valeurs['$classe.$nom'] = v;
    });
  }

  final source = retirerCommentaires(lire(fichierRouteur));
  final imports = <String, String>{};
  for (final m in RegExp(r'''import\s+'([^']+)'\s+deferred\s+as\s+(\w+)\s*;''')
      .allMatches(source)) {
    final cible = m.group(1)!;
    imports[m.group(2)!] = cible.startsWith('package:rewayah_academy/')
        ? 'lib/${cible.substring('package:rewayah_academy/'.length)}'
        : normaliserChemin('lib/core/router/$cible');
  }

  final routes = <RouteAdmin>[];
  for (final m in RegExp(r'GoRouteSure\(').allMatches(source)) {
    final fin = finBloc(source, m.start);
    var bloc = source.substring(m.start, fin);
    final enfants = bloc.indexOf('routes:');
    if (enfants > 0) bloc = bloc.substring(0, enfants);
    final p = RegExp(r'path:\s*([^,]+),').firstMatch(bloc);
    if (p == null) continue;
    final expression = p.group(1)!.trim();
    final chemin = expression.startsWith("'")
        ? expression.replaceAll("'", '')
        : valeurs[expression];
    if (chemin == null || !chemin.startsWith('/admin')) continue;
    // Une redirection qui ne renvoie jamais `null` rend son builder mort.
    final redirectInconditionnelle = bloc.contains('redirect:') &&
        !RegExp(r'\bnull\b').hasMatch(
          bloc.substring(bloc.indexOf('redirect:')).split('builder:').first,
        );
    final aBuilder = bloc.contains('builder:') && !redirectInconditionnelle;
    final builderMort = bloc.contains('builder:') && redirectInconditionnelle;
    final pages = <String>{};
    for (final a in RegExp(r'\b(d_\w+)\.').allMatches(bloc)) {
      final f = imports[a.group(1)];
      if (f != null) pages.add(f);
    }
    routes.add(RouteAdmin(chemin, expression, m.start, fin,
        redirection: !aBuilder, pagesPropres: pages, builderMort: builderMort));
  }

  // Les fichiers de lib/ lus une fois.
  final fichiers = <String, String>{};
  for (final e in Directory('$racine/lib').listSync(recursive: true)) {
    if (e is File && e.path.endsWith('.dart')) {
      final chemin = e.path.substring(racine.length + 1).replaceAll(r'\', '/');
      fichiers[chemin] = retirerCommentaires(e.readAsStringSync());
    }
  }

  // Les noms qui designent chaque route : sa constante, et toute fonction
  // d'adresse de routes*.dart qui construit la meme adresse.
  final mortes = <String>[];
  final vus = <String>{};
  for (final r in routes) {
    if (!vus.add(r.chemin)) continue;
    if (r.builderMort) {
      mortes.add(r.chemin);
      continue;
    }
    if (r.redirection) continue;
    final canon = canonique(r.chemin);
    final noms = <String>{};
    for (final e in valeurs.entries) {
      if (canonique(e.value) == canon) noms.add(e.key);
    }
    final reNoms = noms.isEmpty
        ? null
        : RegExp(r'\b(?:' + noms.map(RegExp.escape).join('|') + r')\b');
    // Adresse en toutes lettres : le chemin sans ses parametres.
    final prefixe = r.chemin.split(':').first;
    final reLitteral = r.chemin.contains(':')
        ? RegExp("['\"]${RegExp.escape(prefixe)}")
        : RegExp("['\"]${RegExp.escape(prefixe)}(?=['\"?#])");
    var lien = false;
    fichiers.forEach((chemin, texte) {
      if (lien) return;
      if (fichiersAdresses.contains(chemin)) return;
      if (r.pagesPropres.contains(chemin)) return;
      if (chemin == fichierRouteur) {
        // Une redirection d'une autre route vers celle-ci est un lien ;
        // les lignes `path:` et le bloc de la route elle-meme n'en sont pas.
        if (reNoms != null) {
          for (final u in reNoms.allMatches(texte)) {
            final dansSonBloc = u.start >= r.debut && u.start <= r.fin;
            final debutLigne = texte.lastIndexOf('\n', u.start) + 1;
            final ligne = texte.substring(
              debutLigne,
              texte.indexOf('\n', u.start) < 0
                  ? texte.length
                  : texte.indexOf('\n', u.start),
            );
            final surPath = RegExp(r'^\s*path:').hasMatch(ligne);
            if (!dansSonBloc && !surPath) {
              lien = true;
              return;
            }
          }
        }
        return;
      }
      if (reNoms != null && reNoms.hasMatch(texte)) lien = true;
      if (!lien && reLitteral.hasMatch(texte)) lien = true;
    });
    if (!lien) mortes.add(r.chemin);
  }
  mortes.sort();
  return Releve(routes, mortes);
}

/// Les manquements de [releve] face au contenu de la tolerance.
List<String> comparer(Releve releve, String contenuTolere) {
  final erreurs = <String>[];
  final tolerees = <String, String>{};
  int? plafond;
  var lignes = 0;
  for (final brute in contenuTolere.split('\n')) {
    final l = brute.trim();
    final p = RegExp(r'^#\s*plafond\s*:\s*(\d+)\s*$').firstMatch(l);
    if (p != null) {
      plafond = int.parse(p.group(1)!);
      continue;
    }
    if (l.isEmpty || l.startsWith('#')) continue;
    lignes++;
    final m = RegExp(r'^(/admin\S*)\s*\|\s*(\S.*)$').firstMatch(l);
    if (m == null) {
      erreurs.add('$fichierTolere : ligne sans raison : $l');
      continue;
    }
    if (tolerees.containsKey(m.group(1))) {
      erreurs.add('$fichierTolere : ligne en double : ${m.group(1)}');
    }
    tolerees[m.group(1)!] = m.group(2)!;
  }
  if (plafond == null) {
    erreurs.add('$fichierTolere : la ligne « # plafond: N » manque.');
  } else if (lignes > plafond) {
    erreurs.add('$fichierTolere : $lignes lignes pour un plafond de $plafond ; '
        'la liste ne peut que rétrécir.');
  }
  for (final morte in releve.mortes) {
    if (!tolerees.containsKey(morte)) {
      erreurs.add('$morte  page morte : aucun lien n\'y mène et ce n\'est pas '
          'une redirection. La brancher, la supprimer ou la rediriger.');
    }
  }
  final mortes = releve.mortes.toSet();
  for (final t in tolerees.keys) {
    if (!mortes.contains(t)) {
      erreurs.add('$t  n\'est plus une page morte (ou n\'existe plus) : '
          'retirer sa ligne de $fichierTolere et baisser le plafond.');
    }
  }
  return erreurs;
}

void main(List<String> arguments) {
  if (!File(fichierRouteur).existsSync()) {
    stderr.writeln('verifier_pages : lancer depuis la racine du depot.');
    exit(2);
  }
  final releve = releverPages();
  if (arguments.contains('--lister')) {
    releve.mortes.forEach(stdout.writeln);
    stdout.writeln('${releve.mortes.length} pages mortes sur '
        '${releve.routes.length} routes /admin.');
    return;
  }
  final tolere = File(fichierTolere);
  if (!tolere.existsSync()) {
    stderr.writeln('$fichierTolere absent.');
    exit(1);
  }
  final erreurs = comparer(releve, tolere.readAsStringSync());
  // Ne que rétrécir, par rapport a main (sautee sans git ou sans origin/main).
  final reference = Process.runSync(
    'git',
    <String>['show', 'origin/main:$fichierTolere'],
  );
  if (reference.exitCode == 0) {
    final deMain = lignesTolerees(reference.stdout as String)
        .map((l) => l.split('|').first.trim())
        .toSet();
    for (final l in lignesTolerees(tolere.readAsStringSync())) {
      final chemin = l.split('|').first.trim();
      if (!deMain.contains(chemin)) {
        erreurs.add('$chemin  toléré ici mais pas sur main : la liste ne peut '
            'que rétrécir.');
      }
    }
  }
  if (erreurs.isEmpty) {
    stdout.writeln('Pages : ${releve.mortes.length} pages mortes, toutes '
        'tolérées avec une raison. Aucune nouvelle.');
    return;
  }
  erreurs.forEach(stderr.writeln);
  stderr.writeln('${erreurs.length} manquement(s) aux pages mortes.');
  exit(1);
}
