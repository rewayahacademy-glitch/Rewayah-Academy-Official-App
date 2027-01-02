// LIVRES-2 : les fichiers du site (`web/livres/`) sous `flutter test`, ou il
// n'y a ni navigateur ni serveur. Le moteur des livres les recoit comme du
// reseau, verifies par leur empreinte, comme dans l'application.
//
// **Par defaut, le texte du Coran (livre « tanzil ») n'est pas servi**, la
// mise en page de Medine l'est : c'est l'environnement des tests d'avant
// LIVRES-2, ou la mise en page etait compilee (toujours la) et le texte
// venait de Supabase, jamais initialise dans les tests (donc illisible). Des
// centaines de tests posent ainsi, sans le dire, « page illisible » (salle,
// cahier) ; ils gardent ce qu'ils verifient, et l'echec passe maintenant par
// le chemin d'echec du moteur des livres. Un test qui veut le texte le
// demande : `servirLeTexteDuCoran()`.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livres_classe_providers.dart'
    show ressourceDuLivre;
import 'package:rewayah_academy/core/livres_classe/mots_des_livres.dart';

/// Les fichiers de `web/livres/`, lus une fois (lecture synchrone : elle
/// marche aussi dans l'horloge simulee d'un test).
final Map<String, Uint8List> fichiersDuSite = <String, Uint8List>{
  for (final File f in Directory('web/livres').listSync().whereType<File>())
    'livres/${f.uri.pathSegments.last}': f.readAsBytesSync(),
};

/// La lecture des fichiers du site ; sans [tanzil], le texte du Coran
/// echoue comme un reseau coupe.
LectureWeb lectureDuSite({bool tanzil = true}) => (String chemin) {
  final Uint8List? octets = fichiersDuSite[chemin];
  if (octets == null || (!tanzil && chemin.startsWith('livres/tanzil-'))) {
    return Future<Uint8List>.error(
      StateError('non servi dans ce test : $chemin'),
    );
  }
  return Future<Uint8List>.value(octets);
};

/// L'environnement par defaut des tests : la mise en page, pas le texte.
void servirLesLivresParDefaut() =>
    ChargeurLivres.lectureWebDesTests = lectureDuSite(tanzil: false);

/// Sert aussi le texte du Coran dans ce fichier de test (chaque fichier de
/// test a son propre processus).
void servirLeTexteDuCoran() =>
    ChargeurLivres.lectureWebDesTests = lectureDuSite();

/// Les fichiers de `web/livres/` que l'application d'avant demande encore :
/// gardes une semaine, nommes par `outils/supports-classe/anciens.json`.
final Set<String> fichiersDAvant = <String>{
  for (final Object? f
      in (jsonDecode(
            File('outils/supports-classe/anciens.json').readAsStringSync(),
          ) as Map<String, Object?>)['fichiers']!
          as List<Object?>)
    'web/livres/$f',
};

/// Les pages des livres de classe dans les autres langues.
final List<RessourceLivre> livresAutresLangues = <RessourceLivre>[
  for (final String nom in fichiersLivresClasse.keys)
    if (fichiersLivresClasse[nom]!.ressource != null)
      for (final String langue in autresLanguesDesLivres)
        ressourceDuLivre(nom, langue),
];
