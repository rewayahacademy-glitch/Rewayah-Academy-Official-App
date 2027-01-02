import '../observabilite/journal_dev.dart';
import '../passage/reperes_ar.g.dart' deferred as reperes_ar;
import '../passage/reperes_en.g.dart' deferred as reperes_en;
import '../passage/reperes_es.g.dart' deferred as reperes_es;
import '../passage/reperes_pt.g.dart' deferred as reperes_pt;
import 'catalogue_ar.g.dart' deferred as catalogue_ar;
import 'catalogue_en.g.dart' deferred as catalogue_en;
import 'catalogue_es.g.dart' deferred as catalogue_es;
import 'catalogue_pt.g.dart' deferred as catalogue_pt;
import 'livre_classe.dart';
import 'voix_du_jeu_en.g.dart' deferred as voix_en;
import 'voix_du_jeu_es.g.dart' deferred as voix_es;
import 'voix_du_jeu_pt.g.dart' deferred as voix_pt;

/// Ce que l'application sait des livres dans une autre langue que le
/// francais : le moment de chaque page d'un livre dessine, ce qui distingue
/// deux pages du meme moment, le fichier de chaque livre, et
/// les phrases de Bilal et de Khadija qui ont leur voix.
typedef MotsDesLivres = ({
  Map<PartieLivre, List<String>> moments,
  Map<PartieLivre, List<String>> details,
  Map<String, (String, int)> fichiers,
  Map<String, String> voix,
});

/// Une langue ne se telecharge que pour une personne qui la lit (utilisateur,
/// 02/01/2027 : « tu obliges l'app a telecharger toutes les langues alors que le
/// user n'en a besoin que d'une »). Le francais est toujours la : c'est la
/// langue de secours.
final Map<String, Future<MotsDesLivres> Function()> _aLaDemande =
    <String, Future<MotsDesLivres> Function()>{
      'ar': () async {
        await Future.wait(<Future<void>>[
          reperes_ar.loadLibrary(),
          catalogue_ar.loadLibrary(),
        ]);
        return (
          moments: reperes_ar.moments,
          details: reperes_ar.details,
          fichiers: catalogue_ar.fichiers,
          // Aucune voix fabriquee ne dit de l'arabe : une consigne mal dite
          // apprendrait une faute.
          voix: const <String, String>{},
        );
      },
      'en': () async {
        await Future.wait(<Future<void>>[
          reperes_en.loadLibrary(),
          catalogue_en.loadLibrary(),
          voix_en.loadLibrary(),
        ]);
        return (
          moments: reperes_en.moments,
          details: reperes_en.details,
          fichiers: catalogue_en.fichiers,
          voix: voix_en.phrases,
        );
      },
      'es': () async {
        await Future.wait(<Future<void>>[
          reperes_es.loadLibrary(),
          catalogue_es.loadLibrary(),
          voix_es.loadLibrary(),
        ]);
        return (
          moments: reperes_es.moments,
          details: reperes_es.details,
          fichiers: catalogue_es.fichiers,
          voix: voix_es.phrases,
        );
      },
      'pt': () async {
        await Future.wait(<Future<void>>[
          reperes_pt.loadLibrary(),
          catalogue_pt.loadLibrary(),
          voix_pt.loadLibrary(),
        ]);
        return (
          moments: reperes_pt.moments,
          details: reperes_pt.details,
          fichiers: catalogue_pt.fichiers,
          voix: voix_pt.phrases,
        );
      },
    };

final Map<String, MotsDesLivres> _lus = <String, MotsDesLivres>{};

/// Les langues des livres, hors le francais.
Iterable<String> get autresLanguesDesLivres => _aLaDemande.keys;

/// Les mots de [langue], s'ils sont deja la ; `null` pour le francais.
MotsDesLivres? motsDesLivres(String langue) => _lus[langue];

/// Charge les mots de [langue], une fois. Ne leve jamais : sans reseau, les
/// livres se nomment en francais, et l'appel suivant reessaie.
Future<void> chargerMotsDesLivres(String langue) async {
  final Future<MotsDesLivres> Function()? charger = _aLaDemande[langue];
  if (charger == null || _lus.containsKey(langue)) return;
  try {
    _lus[langue] = await charger();
  } on Object catch (erreur) {
    journalDev('Mots des livres en $langue non charges : $erreur');
  }
}
