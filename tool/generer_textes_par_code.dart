import 'dart:convert';
import 'dart:io';

/// Ecrit `lib/core/i18n/textes_par_code.g.dart` : les textes que l'application
/// lit par un code du serveur (`ge.codes.<code>`, `commun.fuseaux.<ville>`...).
///
/// slang sait generer une table de toutes les cles, mais elle recopie chaque
/// texte et part dans le premier telechargement. Celle-ci ne porte que les
/// familles lues par code, et renvoie a l'accesseur : aucun texte en double.
///
/// A relancer apres `dart run slang` quand une de ces familles change ;
/// `test/tool/textes_par_code_test.dart` le rappelle.
const List<String> famillesLuesParCode = <String>[
  'commun.fuseaux',
  'ge.antifuite.decisions',
  'ge.antifuite.ligne.types',
  'ge.antifuite.traiter',
  'ge.codes',
  'ge.eleves.dossier.journal.gestes',
  'ge.eleves.dossier.raisons',
  'ge.equipe.alertes.evenements',
  'ge.equipe.alertes.modes',
  'ge.equipe.alertes.modesAide',
  'ge.equipe.capacites',
  'ge.equipe.refus',
  'ge.equipe.roles',
  'ge.equipe.uneEntree.nonDonnee',
  'ge.moteurs.raisons',
  'recrutement.parcours',
  'recrutement.talents',
];

const String cheminTextesParCode = 'lib/core/i18n/textes_par_code.g.dart';
const String cheminTextesFrancais = 'assets/i18n/fr.i18n.json';

String genererTextesParCode(String francais) {
  final Map<String, dynamic> racine =
      jsonDecode(francais) as Map<String, dynamic>;
  final List<String> cles = <String>[];
  void parcourir(Object? noeud, String chemin) {
    if (noeud is! Map<String, dynamic>) {
      cles.add(chemin);
      return;
    }
    for (final MapEntry<String, dynamic> e in noeud.entries) {
      // `heures(param=n)` : un pluriel, une seule entree.
      final int parenthese = e.key.indexOf('(');
      if (parenthese > 0) {
        cles.add('$chemin.${e.key.substring(0, parenthese)}');
      } else {
        parcourir(e.value, '$chemin.${e.key}');
      }
    }
  }

  for (final String famille in famillesLuesParCode) {
    Object? noeud = racine;
    for (final String pas in famille.split('.')) {
      noeud = (noeud! as Map<String, dynamic>)[pas];
    }
    parcourir(noeud, famille);
  }

  final StringBuffer sortie = StringBuffer()
    ..writeln('/// Genere par tool/generer_textes_par_code.dart.')
    ..writeln('/// Ne pas modifier a la main.')
    ..writeln('library;')
    ..writeln()
    ..writeln("import 'strings.g.dart';")
    ..writeln()
    ..writeln('/// Le texte de la cle [cle], ou la fonction qui le compose ;')
    ..writeln('/// `null` hors des familles lues par code.')
    ..writeln('Object? texteParCode(Traductions t, String cle) =>')
    ..writeln('    switch (cle) {');
  for (final String cle in cles) {
    sortie.writeln("  '$cle' => t.$cle,");
  }
  sortie
    ..writeln('  _ => null,')
    ..writeln('};');
  return sortie.toString();
}

void main() {
  File(cheminTextesParCode).writeAsStringSync(
    genererTextesParCode(File(cheminTextesFrancais).readAsStringSync()),
  );
  Process.runSync('dart', <String>['format', cheminTextesParCode]);
  stdout.writeln('$cheminTextesParCode : ecrit.');
}
