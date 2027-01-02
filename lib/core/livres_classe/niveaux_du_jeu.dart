import 'package:flutter/foundation.dart';

import 'lettres_du_jeu.dart';
import 'partie_lettres.dart';

/// Les mondes du jeu des lettres, dans l'ordre du livre (directeur, 02/01/2027 :
/// « d'abord les lettres qui n'ont pas d'accent [...] ensuite on commence avec
/// les voyelles »). L'ordre est celui des lecons d'« Apprendre a lire » : les mots
/// de la damma portent deja des kasras, ceux de la chadda un tanwin.
enum MondeDuJeu {
  /// Les lettres sans voyelle : leur nom, leurs points, leurs formes, leur trace.
  lettres('ا'),

  /// « a ».
  fatha('بَ'),

  /// « i ».
  kasra('بِ'),

  /// « ou ».
  damma('بُ'),

  /// Les voyelles longues.
  allongements('بَا'),

  /// La lettre sans voyelle.
  soukoun('أَبۡ'),

  /// « an », « in », « oun ».
  tanwin('بٌ'),

  /// La lettre double.
  chadda('أَبَّ');

  const MondeDuJeu(this.signe);

  /// Ce qui le montre.
  final String signe;

  /// Ses niveaux, dans l'ordre.
  List<NiveauDuJeu> get niveaux => <NiveauDuJeu>[
    for (final NiveauDuJeu n in niveauxDuJeu)
      if (n.monde == this) n,
  ];
}

/// Ce qu'on fait a un niveau.
enum GenreDeNiveau {
  /// Une lettre, en six etapes.
  uneLettre,

  /// Les quatre lettres de la ligne : ecouter et toucher.
  ensemble,

  /// Les vingt-huit lettres : ecouter et toucher.
  toutes,

  /// Les lettres qui se ressemblent : remettre les points.
  ressemblent,

  /// La meme lettre, au debut, au milieu, a la fin.
  formes,

  /// Trouver un petit signe.
  signe,

  /// Remettre les lettres d'un mot dans l'ordre.
  mots,

  /// Remettre les mots d'une phrase dans l'ordre.
  phrases,
}

/// Un niveau du jeu des lettres : une partie, a une etape d'une lecon.
@immutable
class NiveauDuJeu {
  const NiveauDuJeu._(this.monde, this.lecon, this.etape);

  /// Son monde.
  final MondeDuJeu monde;

  /// La lecon du livre qui l'apprend.
  final String lecon;

  /// L'etape dans cette lecon, depuis zero ([etapesDuJeu]).
  final int etape;

  /// Ce que l'appareil retient.
  String get cle => '$lecon:$etape';

  /// Sa place, depuis zero.
  int get rang => niveauxDuJeu.indexOf(this);

  /// Le niveau d'apres ; `null` au dernier.
  NiveauDuJeu? get suivant => niveauxDuJeu.elementAtOrNull(rang + 1);

  /// Ce qu'on y fait.
  GenreDeNiveau get genre => switch (jeuDeLaLecon(lecon, etape)) {
    JeuDuChapitre.ecouter when _lettres.length == 1 => GenreDeNiveau.uneLettre,
    JeuDuChapitre.ecouter when _lettres.isEmpty => GenreDeNiveau.toutes,
    JeuDuChapitre.ecouter => GenreDeNiveau.ensemble,
    JeuDuChapitre.points => GenreDeNiveau.ressemblent,
    JeuDuChapitre.signe => GenreDeNiveau.signe,
    JeuDuChapitre.assembler when lecon == leconDesFormes =>
      GenreDeNiveau.formes,
    JeuDuChapitre.assembler when contenuDuJeu[lecon]!.contains(' ') =>
      GenreDeNiveau.phrases,
    JeuDuChapitre.assembler => GenreDeNiveau.mots,
  };

  String get _lettres => etapesDuJeu(lecon).elementAtOrNull(etape) ?? '';

  /// Les lettres qu'il apprend, sans signe ; vide : toutes, ou des mots.
  List<String> get lettres =>
      signesEtMots.containsKey(lecon) ? const <String>[] : _lettres.split('');

  /// Ce que sa case montre, en arabe ; vide pour tout l'alphabet.
  List<String> get montre => switch (genre) {
    GenreDeNiveau.toutes => const <String>[],
    // Toutes ensemble : la meme lettre au debut, au milieu, a la fin.
    GenreDeNiveau.formes when lettres.isEmpty => const <String>[
      'بـ', 'ـبـ', 'ـب', //
    ],
    GenreDeNiveau.formes => <String>[for (final String l in lettres.take(4)) l],
    GenreDeNiveau.signe => <String>[
      for (final String l in lettres.isEmpty ? <String>['ب'] : lettres.take(3))
        signesDuJeu[lecon]!.sur(l),
    ],
    GenreDeNiveau.mots || GenreDeNiveau.phrases => <String>[
      if (signesEtMots[lecon] case final List<String> deux)
        deux[etape]
      else
        contenuDuJeu[lecon]!.split(RegExp('[| ]')).first,
    ],
    _ => lettres,
  };

  /// Le niveau de cle [cle] ; `null` s'il n'existe plus.
  static NiveauDuJeu? deCle(String cle) =>
      niveauxDuJeu.where((NiveauDuJeu n) => n.cle == cle).firstOrNull;

  /// Le premier niveau de la lecon [lecon] : celui que « Jouer » montre depuis sa
  /// page ; `null` si elle n'en a pas.
  static NiveauDuJeu? deLaLecon(String? lecon) =>
      niveauxDuJeu.where((NiveauDuJeu n) => n.lecon == lecon).firstOrNull;
}

/// Tous les niveaux, dans l'ordre ou ils s'ouvrent.
final List<NiveauDuJeu> niveauxDuJeu = List<NiveauDuJeu>.unmodifiable(
  <NiveauDuJeu>[
    for (final MapEntry<MondeDuJeu, List<String>> m in _lecons.entries)
      for (final String l in m.value)
        for (
          int i = 0;
          i < (etapesDuJeu(l).isEmpty ? 1 : etapesDuJeu(l).length);
          i++
        )
          NiveauDuJeu._(m.key, l, i),
  ],
);

/// Les lecons de chaque monde. D'abord tout ce qu'une lettre seule apprend (son
/// nom, ses points, son trace, ses formes), puis ses voyelles.
const Map<MondeDuJeu, List<String>> _lecons = <MondeDuJeu, List<String>>{
  MondeDuJeu.lettres: <String>['L1', 'L2', 'L3', 'A'],
  MondeDuJeu.fatha: <String>['L4', 'L5', 'L6'],
  MondeDuJeu.kasra: <String>['L7', 'L8', 'L9'],
  MondeDuJeu.damma: <String>['L10', 'L11', 'R1'],
  MondeDuJeu.allongements: <String>[
    'L12', 'L13', 'L14', 'L16', 'L17', 'L18', 'L20', 'L21', 'L22', //
  ],
  MondeDuJeu.soukoun: <String>['L24', 'L25', 'L28'],
  MondeDuJeu.tanwin: <String>['L29', 'L30', 'L31', 'R4'],
  MondeDuJeu.chadda: <String>['L32', 'L34', 'L35', 'L36'],
};

/// Ou en est une personne : ce qu'elle a fini, ce qui s'ouvre a elle.
@immutable
class AvanceeDuJeu {
  /// Cree l'avancee ; [libre] : rien n'est ferme (enseignant, parent, direction).
  const AvanceeDuJeu(this.finis, {this.libre = false});

  /// Les cles des niveaux finis.
  final Set<String> finis;

  /// Vrai quand tout est ouvert.
  final bool libre;

  /// Vrai quand [n] est fini.
  bool fini(NiveauDuJeu n) => finis.contains(n.cle);

  /// Le premier niveau pas encore fini ; `null` : tout est fini.
  NiveauDuJeu? get prochain =>
      niveauxDuJeu.where((NiveauDuJeu n) => !fini(n)).firstOrNull;

  /// Vrai quand [n] peut se jouer : fini, le prochain, ou apres un niveau fini.
  bool ouvert(NiveauDuJeu n) =>
      libre || fini(n) || n.rang == 0 || fini(niveauxDuJeu[n.rang - 1]);

  /// Combien de niveaux de [monde] sont finis.
  int finisDe(MondeDuJeu monde) => monde.niveaux.where(fini).length;
}
