/// Rend le francais telechargeable a part, comme les autres langues
/// (directeur, 02/01/2027 : « tu obliges l'app a telecharger toutes les langues
/// alors que le user n'en a besoin que d'une »).
///
/// slang ecrit la langue de base dans la bibliotheque commune : ses textes
/// partent dans le premier telechargement de tout le monde, meme d'une personne
/// qui lit l'espagnol. Ici, ce que slang a ecrit est redecoupe :
///
/// * `strings.g.dart` ne garde que la liste des textes (leur nom et leurs
///   parametres), sans un mot ;
/// * `strings_fr.g.dart` porte les textes francais et se charge a la demande,
///   comme `strings_ar`, `strings_en`, `strings_es` et `strings_pt`.
///
/// Un texte qui manque dans une langue garde son francais dans la partie
/// commune : la langue de secours reste la, pour lui seul.
library;

const String _classeBase = 'Traductions';

/// Les familles dont le francais reste dans la partie commune : l'application
/// les lit en francais quelle que soit la langue de la personne.
///
/// `programmeBases` : la base ne porte que le francais du programme ;
/// `texte_programme.dart` le reconnait pour le rendre dans la langue lue.
const List<String> famillesToujoursEnFrancais = <String>['programmeBases'];

/// Les fichiers de slang par nom (`strings.g.dart`, `strings_fr.g.dart`...),
/// redecoupes.
Map<String, String> allegerTraductions(Map<String, String> brut) {
  final String commun = brut['strings.g.dart']!;
  final List<_Classe> francais = _classes(brut['strings_fr.g.dart']!);
  final Map<String, Set<String>> manquants = _manquants(francais, brut);
  return <String, String>{
    'strings.g.dart': _commun(commun) + _squelette(francais, manquants),
    'strings_fr.g.dart': _francais(francais),
    for (final MapEntry<String, String> e in brut.entries)
      if (e.key != 'strings.g.dart' && e.key != 'strings_fr.g.dart')
        e.key: e.key == 'strings_pt.g.dart' ? _portugais(e.value) : e.value,
  };
}

/// Une classe ecrite par slang : son nom et ses textes, dans l'ordre.
class _Classe {
  _Classe(this.nom);

  final String nom;
  final List<_Texte> textes = <_Texte>[];

  bool get racine => nom == _classeBase;
}

/// Un texte : ses lignes, avec celle de commentaire.
class _Texte {
  _Texte(this.nom, this.lignes, {required this.debut, required this.famille});

  /// Le nom par lequel l'application le lit.
  final String nom;

  /// Tout ce que slang a ecrit, commentaire compris.
  final List<String> lignes;

  /// Le rang, dans [lignes], de la declaration.
  final int debut;

  /// La classe de la famille de textes qu'il ouvre, ou nul pour un texte.
  final String? famille;
}

final RegExp _ouverture = RegExp(
  r'^class (_?Traductions(?:[A-Z][a-z]+)?(?:\$[\w$]+)?) (?:extends|with|\{)',
);
final RegExp _ouvertureFamille = RegExp(r'^class (_?Traductions\$[\w$]+) \{');
final RegExp _familleDeclaree = RegExp(
  r'^\t(?:@override )?late final (_?Traductions\$[\w$]+) (\w+) = ',
);
final RegExp _texteDeclare = RegExp(
  r'^\t(?:@override )?(?:String|(?:List|Map)<[\w$<>, ]+>) (?:get )?([\w$]+)(?= =>|\()',
);

List<_Classe> _classes(String source) {
  final List<_Classe> classes = <_Classe>[];
  _Classe? classe;
  bool textes = false;
  List<String> commentaires = <String>[];
  final List<String> lignes = source.split('\n');
  for (int i = 0; i < lignes.length; i++) {
    final String ligne = lignes[i];
    final String? nom =
        (_ouvertureFamille.firstMatch(ligne) ?? _ouverture.firstMatch(ligne))
            ?.group(1);
    if (nom != null) {
      classe = _Classe(nom);
      classes.add(classe);
      textes = false;
      continue;
    }
    if (ligne == '\t// Translations') {
      textes = true;
      commentaires = <String>[];
      continue;
    }
    if (ligne == '}') {
      textes = false;
      continue;
    }
    if (!textes || classe == null) continue;
    if (ligne.trim().isEmpty || ligne.startsWith('\t///')) {
      commentaires.add(ligne);
      continue;
    }
    final RegExpMatch? famille = _familleDeclaree.firstMatch(ligne);
    final RegExpMatch? texte = _texteDeclare.firstMatch(ligne);
    if (famille == null && texte == null) {
      throw FormatException('Declaration de slang non reconnue', ligne);
    }
    final List<String> bloc = <String>[...commentaires, ligne];
    final int debut = commentaires.length;
    commentaires = <String>[];
    // Une declaration sur plusieurs lignes finit a la premiere ligne qui n'est
    // indentee que d'une tabulation.
    if (!ligne.endsWith(';')) {
      do {
        i++;
        bloc.add(lignes[i]);
      } while (!(lignes[i].startsWith(RegExp(r'\t{1,2}[)\]}]')) &&
          lignes[i].endsWith(';')));
    }
    classe.textes.add(
      _Texte(
        famille?.group(2) ?? texte!.group(1)!,
        bloc,
        debut: debut,
        famille: famille?.group(1),
      ),
    );
  }
  return classes;
}

/// Pour chaque classe du francais, les textes absents d'au moins une langue.
Map<String, Set<String>> _manquants(
  List<_Classe> francais,
  Map<String, String> brut,
) {
  final Map<String, Set<String>> sortie = <String, Set<String>>{
    for (final _Classe c in francais)
      if (c.nom.startsWith('$_classeBase\$') &&
          famillesToujoursEnFrancais.contains(c.nom.split(r'$')[1]))
        c.nom: <String>{for (final _Texte t in c.textes) t.nom},
  };
  for (final MapEntry<String, String> fichier in brut.entries) {
    final String? langue = RegExp(r'^strings_(\w+)\.g\.dart$')
        .firstMatch(fichier.key)
        ?.group(1);
    if (langue == null || langue == 'fr') continue;
    final Map<String, Set<String>> ecrits = <String, Set<String>>{
      for (final _Classe c in _classes(fichier.value))
        c.nom: <String>{for (final _Texte t in c.textes) t.nom},
    };
    for (final _Classe c in francais) {
      final String nom = c.racine
          ? 'Traductions${langue[0].toUpperCase()}${langue.substring(1)}'
          : '_${c.nom.substring(0, c.nom.length - 2)}$langue';
      final Set<String> ici = ecrits[nom] ?? const <String>{};
      for (final _Texte t in c.textes) {
        if (!ici.contains(t.nom)) (sortie[c.nom] ??= <String>{}).add(t.nom);
      }
    }
  }
  return sortie;
}

String _remplacer(String source, Pattern ancien, String nouveau) {
  if (!source.contains(ancien)) {
    throw FormatException('Passage de slang introuvable', '$ancien');
  }
  return source.replaceFirst(ancien, nouveau);
}

/// Le debut de `strings.g.dart` : le francais y devient une langue chargee a la
/// demande, et la langue de depart est celle de la personne.
String _commun(String source) {
  String s = _remplacer(
    source,
    "part 'strings_fr.g.dart';",
    "import 'strings_fr.g.dart' deferred as l_fr;",
  );
  s = _remplacer(
    s,
    'case AppLocale.fr:\n\t\t\t\treturn TraductionsFr(',
    'case AppLocale.fr:\n\t\t\t\tawait l_fr.loadLibrary();\n'
        '\t\t\t\treturn l_fr.TraductionsFr(',
  );
  s = _remplacer(
    s,
    'case AppLocale.fr:\n\t\t\t\treturn TraductionsFr(',
    'case AppLocale.fr:\n\t\t\t\treturn l_fr.TraductionsFr(',
  );
  s = _remplacer(
    s,
    '\t\tbaseLocale: AppLocale.fr,',
    '\t\tbaseLocale: langueDeDepart,',
  );
  s = _remplacer(s, '/// Supported locales.', '''
/// La premiere langue affichee : slang la construit des le premier texte lu.
/// A poser, une fois cette langue chargee (`AppLocale.build`), avant de lire
/// quoi que ce soit ; sans cela, le francais, qui doit alors etre charge.
/// Voir `langue_demarrage.dart`.
AppLocale langueDeDepart = AppLocale.fr;

/// Supported locales.''');
  return '$s\n';
}

/// La liste des textes, sans leurs mots.
String _squelette(List<_Classe> francais, Map<String, Set<String>> manquants) {
  final StringBuffer s = StringBuffer();
  for (final _Classe c in francais) {
    final Set<String> gardes = manquants[c.nom] ?? const <String>{};
    // Une famille absente d'une langue s'y lit telle quelle : elle se construit.
    final bool entiere =
        !c.racine && c.textes.isNotEmpty && gardes.length == c.textes.length;
    if (c.racine) {
      s.write('''
// Path: <root>
abstract class Traductions with BaseTranslations<AppLocale, Traductions> {
	/// Returns the current translations of the given [context].
	static Traductions of(BuildContext context) => InheritedLocaleData.of<AppLocale, Traductions>(context).translations;

	Traductions({PluralResolver? cardinalResolver, PluralResolver? ordinalResolver});

	late final Traductions _root = this; // ignore: unused_field

	Traductions \$copyWith({TranslationMetadata<AppLocale, Traductions>? meta});

''');
    } else {
      s
        ..writeln('${entiere ? '' : 'abstract '}class ${c.nom} {')
        ..writeln('\t${c.nom}.internal(this._root);')
        ..writeln()
        ..writeln('\tfinal Traductions _root; // ignore: unused_field')
        ..writeln();
    }
    for (final _Texte t in c.textes) {
      if (gardes.contains(t.nom)) {
        t.lignes.forEach(s.writeln);
        continue;
      }
      t.lignes.take(t.debut).forEach(s.writeln);
      s.writeln(
        t.famille != null
            ? '\t${t.famille} get ${t.nom};'
            : '${_signature(t.lignes[t.debut])};',
      );
    }
    s.writeln('}\n');
  }
  return s.toString();
}

/// `String heure({required Object h}) => '...';` sans sa reponse.
String _signature(String ligne) {
  final int fleche = ligne.indexOf(' => ');
  final int suite = fleche < 0 ? ligne.indexOf(' =>') : fleche;
  if (suite < 0) throw FormatException('Texte sans reponse', ligne);
  return ligne.substring(0, suite);
}

/// Les textes francais, dans leur propre fichier.
String _francais(List<_Classe> francais) {
  String ici(String nom) => '_$nom';
  final StringBuffer s = StringBuffer()
    ..write('''
///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

''');
  for (final _Classe c in francais) {
    if (c.racine) {
      s.write('''
// Path: <root>
class TraductionsFr extends Traductions {
	TraductionsFr({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Traductions>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.fr,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver);

	/// Metadata for the translations of <fr>.
	final TranslationMetadata<AppLocale, Traductions> _meta;
	@override TranslationMetadata<AppLocale, Traductions> get \$meta => _meta;

	late final TraductionsFr _root = this; // ignore: unused_field

	@override
	TraductionsFr \$copyWith({TranslationMetadata<AppLocale, Traductions>? meta}) => TraductionsFr(meta: meta ?? this.\$meta);

''');
    } else {
      s
        ..writeln('class ${ici(c.nom)} extends ${c.nom} {')
        ..writeln(
          '\t${ici(c.nom)}._(TraductionsFr root) : this._root = root, super.internal(root);',
        )
        ..writeln()
        ..writeln('\tfinal TraductionsFr _root; // ignore: unused_field')
        ..writeln();
    }
    for (final _Texte t in c.textes) {
      final String? famille = t.famille;
      if (famille != null) {
        s.writeln(
          '\t@override late final ${ici(famille)} ${t.nom} = ${ici(famille)}._(_root);',
        );
        continue;
      }
      for (int i = t.debut; i < t.lignes.length; i++) {
        final String ligne = t.lignes[i];
        s.writeln(i == t.debut ? '\t@override ${ligne.substring(1)}' : ligne);
      }
    }
    s.writeln('}\n');
  }
  return s.toString();
}

/// slang ne connait pas le pluriel du portugais : sans cette ligne, il se
/// plaint a chaque compte. Au Portugal, « 1 aluno » et « 0 alunos ».
String _portugais(String source) {
  final String s = source.replaceAll(
    "PluralResolvers.cardinal('pt')",
    "PluralResolvers.cardinal('es')",
  );
  return s;
}
