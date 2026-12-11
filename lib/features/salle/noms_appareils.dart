// SALLE-1C (E03, reprise du 10/12/2026) : les noms d'appareils que l'on lit.
//
// Le navigateur et le systeme donnent des noms techniques (« camera2 1, facing
// front », « Speakerphone », « Default - Microphone (Realtek) (0bda:0129) »).
// Une personne ne choisit pas entre « camera 1 » et « camera 2 » : elle lit
// « Camera avant », « Camera arriere », « Haut-parleur », « Ecouteur ». Ce
// fichier ne parle jamais a un appareil : il traduit un libelle deja lu.
import '../../core/i18n/strings.g.dart';
import 'essai_materiel.dart';

/// Vrai quand [libelle] contient l'un des [mots], sans tenir compte de la
/// casse.
bool _contient(String libelle, List<String> mots) {
  final String bas = libelle.toLowerCase();
  return mots.any(bas.contains);
}

/// Le libelle d'un appareil sans prefixe de systeme (« Default - », « Par
/// defaut - ») ni identifiant materiel final (« (0bda:0129) »).
String nettoyerLibelleAppareil(String libelle) {
  String net = libelle.trim();
  net = net.replaceFirst(
    RegExp(
      r'^(default|communications|par d[ée]faut|communication)\s*[-:]\s*',
      caseSensitive: false,
    ),
    '',
  );
  net = net.replaceFirst(RegExp(r'\s*\([0-9a-f]{4}:[0-9a-f]{4}\)\s*$'), '');
  return net.trim();
}

/// SALLE-1E (8) : vrai quand le libelle est celui d'une SORTIE (haut-parleur,
/// ecouteur de telephone) : ce n'est pas un micro, il n'a pas sa place dans
/// « Changer de micro ». Le choix de la sortie son est un autre reglage du
/// systeme (non branche ici).
bool estSortieAudio(String libelle) =>
    _contient(nettoyerLibelleAppareil(libelle), <String>[
      'speakerphone',
      'speaker',
      'haut-parleur',
      'haut parleur',
      'earpiece',
      'ecouteur',
      'écouteur',
    ]);

/// Le nom lisible d'un appareil de [camera] (vrai) ou de micro (faux), ou
/// `null` quand le libelle n'en dit rien de plus que son rang.
String? _nomLisible(String libelle, {required bool camera}) {
  if (camera) {
    if (_contient(libelle, <String>['back', 'rear', 'arri', 'environment'])) {
      return t.avantSalle.appareils.cameraArriere;
    }
    if (_contient(libelle, <String>['front', 'avant', 'user'])) {
      return t.avantSalle.appareils.cameraAvant;
    }
  } else {
    if (_contient(libelle, <String>[
      'speakerphone',
      'speaker',
      'haut-parleur',
      'haut parleur',
    ])) {
      return t.avantSalle.appareils.hautParleur;
    }
    if (_contient(libelle, <String>['headset', 'headphone', 'casque'])) {
      return t.avantSalle.appareils.casque;
    }
    if (_contient(libelle, <String>['earpiece', 'ecouteur', 'écouteur'])) {
      return t.avantSalle.appareils.ecouteur;
    }
  }
  return null;
}

/// Les noms a montrer pour [appareils] (tous du meme genre : [camera] vrai
/// pour des cameras, faux pour des micros), dans le meme ordre.
///
/// Un libelle connu devient son nom (« Camera avant ») ; un autre garde son
/// nom net ; un libelle vide devient « Camera N » ou « Micro N ». Deux
/// appareils qui porteraient le meme nom se distinguent par un rang
/// (« Camera avant », « Camera avant 2 ») : jamais deux lignes identiques.
List<String> nomsAppareils(
  List<AppareilEssai> appareils, {
  required bool camera,
}) {
  final List<String> bruts = <String>[
    for (int i = 0; i < appareils.length; i++)
      () {
        final String net = nettoyerLibelleAppareil(appareils[i].libelle);
        if (net.isEmpty) {
          return camera
              ? t.avantSalle.cameraNumero(n: i + 1)
              : t.avantSalle.microNumero(n: i + 1);
        }
        return _nomLisible(net, camera: camera) ?? net;
      }(),
  ];
  final Map<String, int> vus = <String, int>{};
  return <String>[
    for (final String nom in bruts)
      () {
        final int rang = (vus[nom] ?? 0) + 1;
        vus[nom] = rang;
        return rang == 1 ? nom : '$nom $rang';
      }(),
  ];
}
