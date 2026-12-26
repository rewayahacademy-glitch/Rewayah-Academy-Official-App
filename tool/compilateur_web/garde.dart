// La garde du compilateur web : la forme de code que dart2js compile mal, a tous
// ses niveaux, et que ni la machine Dart ni les essais ne montrent
// (docs/current/COMPILATEUR-WEB-2026-12-23.md ; dart-lang/sdk 64706, corrigee
// dans Dart 3.15). A retirer quand Flutter portera cette version.
//
//   String? echec;
//   try {
//     await envoyer();
//   } on Object {
//     echec = 'perdu';                        // 1. changee dans un « catch »
//   }
//   if (echec != null) ...                    // 2. lue ici, directement
//   setState(() => _message = echec);         // 3. et lue par une fermeture
//
// Le remede : `final String? dit = echec;` juste apres le `try`, et ne plus lire
// que `dit`, dehors comme dans la fermeture. Reposer `echec = null` dans le `try`
// ne corrige rien, et une seule lecture de `echec` laissee dans la fermeture
// rend `dit` faux lui aussi.
//
// Un champ, une variable globale ou une variable prise a la fonction d'autour se
// trompe de la meme facon, sans fermeture, quand le `try` n'attend rien (`await`)
// ou change lui aussi ce champ. Le remede : une variable locale, rangee dans le
// champ apres le `try`.
//
// La garde refuse la forme, meme la ou le compilateur tombe juste par chance.
//
// Lancement : dart run tool/compilateur_web/garde.dart [dossier]

// `analyzer` vient avec les outils de construction ; il lit le code comme le
// compilateur, ce qu'une recherche de texte ne sait pas faire.
// ignore_for_file: depend_on_referenced_packages

import 'dart:io';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// Une variable a copier : la ligne de sa declaration (celle du `try` pour un
/// champ) et son nom.
typedef VariableMalCompilee = ({int ligne, String nom});

/// Les variables de [source] que le compilateur web relirait mal.
List<VariableMalCompilee> variablesMalCompilees(String source) {
  if (!source.contains('catch') && !source.contains(' on ')) {
    return const <VariableMalCompilee>[];
  }
  final ParseStringResult lu = parseString(
    content: source,
    throwIfDiagnostics: false,
  );
  final Set<VariableMalCompilee> trouvees = <VariableMalCompilee>{};
  lu.unit.accept(
    _Fonctions((FunctionBody corps, FormalParameterList? parametres) {
      for (final (AstNode ou, String nom) in _malRelues(corps, parametres)) {
        trouvees.add((
          ligne: lu.lineInfo.getLocation(ou.offset).lineNumber,
          nom: nom,
        ));
      }
    }),
  );
  return trouvees.toList();
}

/// Chaque fonction du fichier, fermetures comprises.
class _Fonctions extends RecursiveAstVisitor<void> {
  _Fonctions(this.voir);

  final void Function(FunctionBody corps, FormalParameterList? parametres) voir;

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    voir(node.body, node.parameters);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    voir(node.body, node.parameters);
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    voir(node.body, node.parameters);
    super.visitFunctionExpression(node);
  }
}

/// Une variable de la fonction : ou elle nait, jusqu'ou elle vit, et si elle peut
/// contenir `null`, un booleen, un nombre ou un texte. Le compilateur ne se
/// trompe que sur ces valeurs-la : une enumeration, une liste ou un objet
/// jamais nuls sont justes.
typedef _Variable = ({AstNode declaration, AstNode portee, bool simple});

/// Un emploi d'un nom dans la fonction. [variable] nulle : un champ, une variable
/// globale ou une variable de la fonction d'autour.
typedef _Emploi = ({
  String nom,
  AstNode noeud,
  _Variable? variable,
  bool ecrit,
  bool dansUneFermeture,
});

/// Les emplois et les `try` d'une fonction.
class _Emplois extends RecursiveAstVisitor<void> {
  final List<TryStatement> essais = <TryStatement>[];
  final List<_Emploi> emplois = <_Emploi>[];
  final Map<String, List<_Variable>> _variables = <String, List<_Variable>>{};
  int _fermetures = 0;

  void _declarer(
    Token? nom,
    AstNode declaration,
    TypeAnnotation? type, {
    AstNode? portee,
  }) {
    if (nom == null) return;
    (_variables[nom.lexeme] ??= <_Variable>[]).add((
      declaration: declaration,
      portee: portee ?? _portee(declaration),
      simple: _valeurSimple(type),
    ));
  }

  void declarerParametres(FormalParameterList? liste, AstNode portee) {
    for (final FormalParameter p
        in liste?.parameters ?? const <FormalParameter>[]) {
      _declarer(p.name, p, p.type, portee: portee);
    }
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    _fermetures++;
    declarerParametres(node.parameters, node);
    super.visitFunctionExpression(node);
    _fermetures--;
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final AstNode? liste = node.parent;
    _declarer(
      node.name,
      node,
      liste is VariableDeclarationList ? liste.type : null,
    );
    super.visitVariableDeclaration(node);
  }

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) {
    _declarer(node.name, node, node.type);
    super.visitDeclaredVariablePattern(node);
  }

  @override
  void visitDeclaredIdentifier(DeclaredIdentifier node) {
    _declarer(node.name, node, node.type);
    super.visitDeclaredIdentifier(node);
  }

  @override
  void visitCatchClauseParameter(CatchClauseParameter node) {
    _declarer(node.name, node, null, portee: node.parent);
    super.visitCatchClauseParameter(node);
  }

  @override
  void visitTryStatement(TryStatement node) {
    if (_fermetures == 0) essais.add(node);
    super.visitTryStatement(node);
  }

  @override
  void visitAssignedVariablePattern(AssignedVariablePattern node) {
    _noter(node.name.lexeme, node, ecrit: true);
    super.visitAssignedVariablePattern(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final AstNode? parent = node.parent;
    final bool ailleurs =
        parent is PropertyAccess &&
            identical(parent.propertyName, node) &&
            parent.target is! ThisExpression ||
        parent is PrefixedIdentifier && identical(parent.identifier, node) ||
        parent is MethodInvocation && identical(parent.methodName, node) ||
        parent is Label;
    if (ailleurs) return;
    if (node.inSetterContext()) _noter(node.name, node, ecrit: true);
    if (node.inGetterContext()) _noter(node.name, node, ecrit: false);
  }

  void _noter(String nom, AstNode noeud, {required bool ecrit}) {
    // `this.x` est toujours un champ ; sinon, la variable la plus proche dont la
    // portee contient l'emploi.
    final AstNode? parent = noeud.parent;
    final bool champ =
        parent is PropertyAccess && identical(parent.propertyName, noeud);
    emplois.add((
      nom: nom,
      noeud: noeud,
      variable: champ
          ? null
          : _variables[nom]
                ?.where((_Variable v) => _contient(v.portee, noeud))
                .lastOrNull,
      ecrit: ecrit,
      dansUneFermeture: _fermetures > 0,
    ));
  }
}

/// Les noms de la fonction que le compilateur relirait mal, chacun avec l'endroit
/// a montrer.
Iterable<(AstNode, String)> _malRelues(
  FunctionBody corps,
  FormalParameterList? parametres,
) sync* {
  final _Emplois lus = _Emplois()..declarerParametres(parametres, corps);
  corps.accept(lus);
  for (final TryStatement essai in lus.essais) {
    for (final _Emploi change in lus.emplois) {
      if (!change.ecrit ||
          change.dansUneFermeture ||
          !essai.catchClauses.any(
            (CatchClause c) => _contient(c, change.noeud),
          )) {
        continue;
      }
      final Iterable<_Emploi> memes = lus.emplois.where(
        (_Emploi e) => e.nom == change.nom && e.variable == change.variable,
      );
      // Relue plus loin, ou au tour suivant de la boucle qui contient le `try`.
      final Statement? boucle = _boucle(essai);
      final bool relue = memes.any(
        (_Emploi e) =>
            !e.ecrit &&
            !e.dansUneFermeture &&
            (e.noeud.offset >= essai.end ||
                boucle != null &&
                    _contient(boucle, e.noeud) &&
                    !_contient(essai, e.noeud)),
      );
      if (!relue) continue;
      if (change.variable case final _Variable v) {
        if (v.simple && memes.any((_Emploi e) => e.dansUneFermeture)) {
          yield (v.declaration, change.nom);
        }
      } else if (!_attend(essai.body) ||
          memes.any(
            (_Emploi e) =>
                e.ecrit &&
                !e.dansUneFermeture &&
                _contient(essai.body, e.noeud),
          )) {
        yield (essai, change.nom);
      }
    }
  }
}

/// Vrai quand [bloc] attend une reponse : le compilateur oublie alors ce qu'il
/// savait des champs, et les relit.
bool _attend(Block bloc) {
  final _Attentes attentes = _Attentes();
  bloc.accept(attentes);
  return attentes.trouvee;
}

class _Attentes extends RecursiveAstVisitor<void> {
  bool trouvee = false;

  @override
  void visitAwaitExpression(AwaitExpression node) => trouvee = true;

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}

/// La boucle la plus large de la fonction qui contient [essai].
Statement? _boucle(TryStatement essai) {
  Statement? trouvee;
  for (
    AstNode? n = essai.parent;
    n != null && n is! FunctionBody;
    n = n.parent
  ) {
    if (n is ForStatement || n is WhileStatement || n is DoStatement) {
      trouvee = n as Statement;
    }
  }
  return trouvee;
}

bool _contient(AstNode a, AstNode b) => a.offset <= b.offset && b.end <= a.end;

AstNode _portee(AstNode declaration) =>
    declaration.thisOrAncestorMatching(
      (AstNode n) =>
          n is Block ||
          n is ForStatement ||
          n is IfStatement ||
          n is SwitchMember,
    ) ??
    declaration.root;

bool _valeurSimple(TypeAnnotation? type) =>
    type == null ||
    type.question != null ||
    const <String>{
      'String',
      'int',
      'double',
      'num',
      'bool',
      'Object',
      'dynamic',
    }.contains(type.toSource());

/// Le code de [dossier], hors fichiers produits par un outil : « chemin:ligne
/// nom » pour chaque variable a corriger.
List<String> releverFormesDuCompilateurWeb([String dossier = 'lib']) =>
    <String>[
      for (final File f
          in Directory(dossier)
              .listSync(recursive: true)
              .whereType<File>()
              .where(
                (File f) =>
                    f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'),
              ))
        for (final VariableMalCompilee v in variablesMalCompilees(
          f.readAsStringSync(),
        ))
          '${f.path.replaceAll(r'\', '/')}:${v.ligne}  ${v.nom}',
    ]..sort();

void main(List<String> args) {
  final List<String> trouvees = releverFormesDuCompilateurWeb(
    args.firstOrNull ?? 'lib',
  );
  if (trouvees.isEmpty) {
    stdout.writeln('Compilateur web : aucune variable mal compilee.');
    return;
  }
  stderr
    ..writeln(trouvees.join('\n'))
    ..writeln(
      'Compilateur web : ${trouvees.length} variable(s) que la version en ligne '
      'peut relire de travers. Juste apres le `try` : `final ... = variable;`, '
      'et ne plus lire que cette copie, dehors comme dans la fermeture '
      '(tool/compilateur_web/garde.dart).',
    );
  exitCode = 1;
}
