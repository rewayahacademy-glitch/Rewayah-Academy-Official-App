// Quelles lettres, dans le jeu de chaque lecon. A part des dessins et des
// regles du jeu : le lecteur du livre ne lit que ceci, pour savoir ou montrer
// « Jouer ».

/// Les lettres du jeu de chaque lecon de « Les lettres », la premiere a droite.
///
/// Celles de la lecon, avec leurs soeurs deja vues (meme corps, ou celles qu'on
/// confond) ; une lecon sans point (kaf, lam) prend une lettre d'avant. Jamais
/// une lettre que le livre n'a pas encore montree : l'essai le relit sur la
/// table du livre.
const Map<String, String> lettresDuJeu = <String, String>{
  'A': 'بتث',
  'L1': 'اءب',
  'L2': 'بتث',
  'R1': 'ثبت',
  'L3': 'جحب',
  'L4': 'جحخ',
  'R2': 'خجت',
  'L5': 'دذخ',
  'L6': 'رزذ',
  'R3': 'ذزث',
  'L7': 'سشث',
  'L8': 'صضش',
  'R4': 'ضشخ',
  'L9': 'طظت',
  'L10': 'عغخ',
  'R5': 'ظغج',
  'L11': 'فقغ',
  'L12': 'كلق',
  'R6': 'قفش',
  'L13': 'منت',
  'L14': 'هوي',
  'R7': 'نيب',
  'L15': 'بني',
  'L16': 'خحج',
  'R8': 'قثي',
};

/// Les lettres d'un jeu, une par une ; celles de la premiere page pour un code
/// inconnu (une adresse tapee a la main).
List<String> lettresDeLaLecon(String? code) =>
    (lettresDuJeu[code] ?? lettresDuJeu['A']!).split('');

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
