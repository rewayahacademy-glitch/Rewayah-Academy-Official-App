// Quelles lettres, dans le jeu de chaque lecon. A part des dessins et des
// regles du jeu : le lecteur du livre ne lit que ceci, pour savoir ou montrer
// « Jouer ».

/// Les lettres du jeu de chaque lecon de « Les lettres », la premiere a droite.
///
/// Toutes sont ecrites sur les pages de cette lecon : un essai les y cherche.
/// On prend celles qu'on confond : le meme corps (« ج ح خ »), la meme dent au
/// milieu d'un mot (« ب ت ن »), la meme tete ronde (« ف ق و »), un son proche
/// (« ض ظ »). Ensemble, les treize jeux portent les quinze lettres a points.
const Map<String, String> lettresDuJeu = <String, String>{
  'L1': 'بتث',
  'L2': 'جحخ',
  'A': 'نيب',
  'L3': 'بني',
  'L4': 'فقغ',
  'L5': 'دذخ',
  'L6': 'رزذ',
  'L7': 'سشث',
  'L8': 'ضظي',
  'L9': 'بتن',
  'L10': 'عغخ',
  'L11': 'فقو',
  'R1': 'قثي',
};

/// La lecon avec Bilal et Khadija qui ouvre le chapitre 1 : « Une forme, trois
/// lettres ». « Jouer » l'ouvre depuis la premiere page du livre et l'annonce du
/// chapitre.
const String leconOuverture = 'ouverture';

/// Son fichier, sous `web/supports/`.
const String pageLeconOuverture = 'lettres.html';

/// Ce que « Jouer » ouvre dans « Les lettres », pour le chapitre de code [code]
/// et de rang [rang] (depuis zero) ; `null` : cette page n'a pas de jeu.
String? jeuDuChapitre(String? code, int rang) => code == null
    ? (rang < 2 ? leconOuverture : null)
    : (lettresDuJeu.containsKey(code) ? code : null);

/// Les lettres d'un jeu, une par une ; celles de la premiere page pour un code
/// inconnu (une adresse tapee a la main).
List<String> lettresDeLaLecon(String? code) =>
    (lettresDuJeu[code] ?? lettresDuJeu['L1']!).split('');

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
