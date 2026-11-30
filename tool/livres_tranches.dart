// Ecrit un livre du moteur des livres (lot LIVRES-2, directeur, 30/11/2026 :
// « telecharger tout cela sur l'appareil du user, mais au bon moment [...]
// sans surcharger la base ») : des fichiers de donnees statiques, versionnes
// par leur empreinte, sous `web/livres/` (copies tels quels dans `build/web`
// et servis par Vercel avant la reecriture vers l'application), et leur
// catalogue Dart genere sous `lib/core/livres/`.
//
// Un livre = un sommaire (ce qu'il faut savoir sans lire les pages) et des
// tranches de [pagesParTranche] pages. Le nom d'un fichier porte les huit
// premiers caracteres de son sha256 : une nouvelle version a une nouvelle
// adresse, et l'ancienne ne peut jamais etre servie a sa place.
//
// Employe par `tool/generer_livre_tanzil.dart` et
// `tool/generer_layout_madina_15.dart`. Regles et mesures :
// `docs/current/LIVRES-MOTEUR.md`.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Le nombre de pages d'une tranche : la premiere page s'affiche apres une
/// tranche, jamais apres le livre entier.
const int pagesParTranche = 20;

/// Le dossier des fichiers servis.
const String dossierLivres = 'web/livres';

/// Le JSON compact d'un fichier de livre, en UTF-8 : l'arabe est ecrit en
/// clair (deux octets par lettre), jamais echappe.
List<int> encoderLivre(Object donnees) =>
    utf8.encode(const JsonEncoder().convert(donnees));

/// Les bornes de la tranche [indice] (0 pour la premiere), pages comprises.
(int, int) bornesTranche(int indice, int nombrePages) => (
  indice * pagesParTranche + 1,
  ((indice + 1) * pagesParTranche).clamp(1, nombrePages),
);

/// Le nombre de tranches d'un livre de [nombrePages] pages.
int nombreTranches(int nombrePages) =>
    (nombrePages + pagesParTranche - 1) ~/ pagesParTranche;

class _Ecrit {
  _Ecrit(this.id, this.chemin, this.empreinte, this.taille);

  final String id;
  final String chemin;
  final String empreinte;
  final int taille;
}

_Ecrit _ecrire(String livre, String nom, Object donnees) {
  final List<int> octets = encoderLivre(donnees);
  final String empreinte = sha256.convert(octets).toString();
  final String fichier = '$livre-$nom-${empreinte.substring(0, 8)}.json';
  File('$dossierLivres/$fichier').writeAsBytesSync(octets);
  return _Ecrit('$livre/$nom', 'livres/$fichier', empreinte, octets.length);
}

String _ressource(_Ecrit e, String retrait) =>
    'RessourceLivre(\n'
    "$retrait  id: '${e.id}',\n"
    '$retrait  nature: NatureRessource.donnees,\n'
    "$retrait  source: SourceWeb('${e.chemin}'),\n"
    "$retrait  empreinte:\n$retrait      '${e.empreinte}',\n"
    '$retrait  taille: ${e.taille},\n'
    '$retrait  garder: true,\n'
    '$retrait)';

/// Ecrit le livre [livre] : son sommaire, ses tranches (une par
/// [pagesParTranche] pages, dans l'ordre), retire ses anciens fichiers, puis
/// ecrit son catalogue [catalogue] (constante [constante]).
void ecrireLivre({
  required String livre,
  required String constante,
  required String generateur,
  required List<String> documentation,
  required int nombrePages,
  required Map<String, Object?> sommaire,
  required List<Map<String, Object?>> tranches,
  required String catalogue,
}) {
  if (tranches.length != nombreTranches(nombrePages)) {
    throw StateError(
      '$livre : ${tranches.length} tranches, '
      '${nombreTranches(nombrePages)} attendues',
    );
  }
  final Directory dossier = Directory(dossierLivres)
    ..createSync(recursive: true);
  for (final FileSystemEntity f in dossier.listSync()) {
    final String nom = f.uri.pathSegments.last;
    if (f is File && nom.startsWith('$livre-') && nom.endsWith('.json')) {
      f.deleteSync();
    }
  }
  final _Ecrit ecritSommaire = _ecrire(livre, 'sommaire', sommaire);
  final List<_Ecrit> ecritTranches = <_Ecrit>[
    for (int i = 0; i < tranches.length; i++)
      _ecrire(
        livre,
        'p${bornesTranche(i, nombrePages).$1.toString().padLeft(3, '0')}',
        tranches[i],
      ),
  ];
  final StringBuffer s = StringBuffer()
    ..writeln('// GENERE par $generateur : ne pas modifier a la main.')
    ..writeln('// Fichiers : web/livres/$livre-*.json. Regles et mesures :')
    ..writeln('// docs/current/LIVRES-MOTEUR.md. Empreintes et tailles relues')
    ..writeln(
      '// sur les fichiers par test/core/livres/catalogue_coran_test.dart.',
    )
    ..writeln()
    ..writeln("import 'livre_tranches.dart';")
    ..writeln("import 'ressource_livre.dart';")
    ..writeln();
  for (final String ligne in documentation) {
    s.writeln('/// $ligne');
  }
  s
    ..writeln('const LivreTranches $constante = LivreTranches(')
    ..writeln("  id: '$livre',")
    ..writeln('  nombrePages: $nombrePages,')
    ..writeln('  pagesParTranche: $pagesParTranche,')
    ..writeln('  sommaire: ${_ressource(ecritSommaire, '  ')},')
    ..writeln('  tranches: <RessourceLivre>[');
  for (final _Ecrit e in ecritTranches) {
    s.writeln('    ${_ressource(e, '    ')},');
  }
  s
    ..writeln('  ],')
    ..writeln(');');
  File(catalogue).writeAsStringSync(s.toString());
  final int total = ecritTranches.fold<int>(
    ecritSommaire.taille,
    (int t, _Ecrit e) => t + e.taille,
  );
  stdout.writeln(
    '$livre : sommaire + ${ecritTranches.length} tranches, $total octets',
  );
}
