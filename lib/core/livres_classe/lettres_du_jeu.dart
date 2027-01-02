// Quelles lettres, dans le jeu de chaque lecon. A part des dessins et des
// regles du jeu : le lecteur du livre ne lit que ceci, pour savoir ou montrer
// « Jouer ».

/// Les trois jeux du chapitre 1. Chacun sert ce que la lecon apprend.
enum JeuDuChapitre {
  /// Remettre les points : la lecon apprend a distinguer des lettres.
  points,

  /// Ecouter, puis toucher : la lecon apprend un nom, ou une voyelle.
  ecouter,

  /// Remettre dans l'ordre : la lecon apprend a lire des mots.
  assembler,
}

/// Les lettres du jeu de chaque lecon de « Les lettres », la premiere a droite.
///
/// Toutes sont ecrites sur les pages de cette lecon : un essai les y cherche.
/// On prend celles qu'on confond : le meme corps (« ج ح خ »), la meme dent au
/// milieu d'un mot (« ب ت ن »), la meme tete ronde (« ف ق و »), un son proche
/// (« ض ظ »). Ensemble, les treize jeux portent les quinze lettres a points.
const Map<String, String> lettresDuJeu = <String, String>{
  'L1': 'بتث',
  'L2': 'بني',
  'L3': 'فقغ',
  'A': 'نيب',
  'L4': 'جحخ',
  'L5': 'دذخ',
  'L6': 'رزذ',
  'L7': 'سشث',
  'L8': 'ضظي',
  'L9': 'بتن',
  'L10': 'عغخ',
  'L11': 'فقو',
  'R1': 'قثي',
};

/// Les etapes de l'alphabet (directeur, 02/01/2027 : « 3 lettres au debut ne
/// suffisent pas. Ou sont les autres lettres ? [...] comment l'enfant pourra
/// continuer avec le reste ? ») : les sept premieres lignes de la lecon 1, dans
/// l'ordre du livre. Vingt-huit lettres ; la hamza s'apprend avec l'alif.
const List<String> etapesDeLAlphabet = <String>[
  'ابتث',
  'جحخد',
  'ذرزس',
  'شصضط',
  'ظعغف',
  'قكلم',
  'نهوي',
];

/// Ce que chaque etape apprend, jeu par jeu ; une etape vide melange tout. Les
/// jeux de mots et de phrases n'en ont pas : l'eleve y lit deja.
///
/// A la lecon 1, chaque lettre s'apprend d'abord seule, en entier
/// (`partie_une_lettre.dart`) ; puis les quatre de la ligne se melangent.
List<String> etapesDuJeu(String? lecon) => switch (lecon) {
  'L1' => <String>[
    for (final String ligne in etapesDeLAlphabet) ...<String>[
      ...ligne.split(''),
      ligne,
    ],
    '',
  ],
  'L2' => const <String>[...etapesDeLAlphabet, ''],
  // Une voyelle sur des lettres deja connues : deux lignes a la fois.
  'L4' ||
  'L7' ||
  'L10' => const <String>['ابتثجحخد', 'ذرزسشصضط', 'ظعغفقكلم', 'نهوي', ''],
  // Les familles qui se ressemblent, une par une.
  'L3' => const <String>['بتث', 'جحخ', 'رزذ', 'سشث', 'عغخ', 'فقغ'],
  // Puis celles qu'on confond d'une famille a l'autre, et dans un mot.
  'A' => const <String>['نيب', 'دذخ', 'ضظي', 'فقو', 'بتن'],
  _ => const <String>[],
};

/// Le jeu de la lecon [code]. La regle : elle apprend a distinguer des lettres
/// (tout l'alphabet, celles qui se ressemblent), on remet les points ; elle
/// apprend un nom ou une voyelle, on ecoute et on touche ; elle apprend a lire
/// des mots, on les remet dans l'ordre.
JeuDuChapitre jeuDeLaLecon(String? code) => switch (code) {
  'L1' || 'L4' || 'L7' || 'L10' => JeuDuChapitre.ecouter,
  'L2' ||
  'L5' ||
  'L6' ||
  'L8' ||
  'L9' ||
  'L11' ||
  'R1' => JeuDuChapitre.assembler,
  _ => JeuDuChapitre.points,
};

/// La lecon avec Bilal et Khadija qui ouvre le chapitre 1 : « Une forme, trois
/// lettres ». « Jouer » l'ouvre depuis la premiere page du livre et l'annonce du
/// chapitre.
const String leconOuverture = 'ouverture';

/// Son fichier, sous `web/supports/`.
const String pageLeconOuverture = 'lettres.html';

/// Le jeu des points de la premiere lecon, pour qui n'est plus un enfant.
const String leconPoints = 'L1';

/// Ce que « Jouer » ouvre dans « Les lettres », pour le chapitre de code [code]
/// et de rang [rang] (depuis zero) ; `null` : cette page n'a pas de jeu.
String? jeuDuChapitre(String? code, int rang) => code == null
    ? (rang < 2 ? leconOuverture : null)
    : (lettresDuJeu.containsKey(code) ? code : null);

/// Les lettres du jeu des points, une par une, a cette [etape] ; celles de la
/// premiere page pour un code inconnu (une adresse tapee a la main).
List<String> lettresDeLaLecon(String? code, [int? etape]) {
  final List<String> etapes = etapesDuJeu(code);
  return (etape != null && etape >= 0 && etape < etapes.length
          ? etapes[etape]
          : lettresDuJeu[code] ?? lettresDuJeu['L1']!)
      .split('');
}

/// Vrai quand les lettres sont toutes le meme dessin sans leurs points : on
/// peut alors les poser l'une sur l'autre pour le montrer.
bool memeCorps(Iterable<String> lettres) => _corps.any(
  (String famille) => lettres.every((String l) => famille.contains(l)),
);

const List<String> _corps = <String>[
  'بتث',
  'جحخ',
  'دذ',
  'رز',
  'سش',
  'صض',
  'طظ',
  'عغ',
];
