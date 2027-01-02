// Quelles lettres, dans le jeu de chaque lecon. A part des dessins et des
// regles du jeu : le lecteur du livre ne lit que ceci, pour savoir ou montrer
// « Jouer ».

/// Les quatre jeux des lettres. Chacun sert ce que la lecon apprend.
enum JeuDuChapitre {
  /// Remettre les points : la lecon apprend a distinguer des lettres.
  points,

  /// Ecouter, puis toucher : la lecon apprend un nom.
  ecouter,

  /// Reconnaitre un petit signe (fatha, soukoun, chadda...) et le toucher.
  signe,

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
  // Un signe nouveau, puis ses mots : l'etape montre l'un, puis l'un des autres.
  _ when signesEtMots.containsKey(lecon) => signesEtMots[lecon]!,
  _ => const <String>[],
};

/// Les lecons qui apprennent un signe, puis le lisent dans des mots : ce que
/// montre chacune des deux etapes.
const Map<String, List<String>> signesEtMots = <String, List<String>>{
  'L29': <String>['بًا', 'يَوۡمًا'],
  'L30': <String>['بٍ', 'يَوۡمٍ'],
  'L31': <String>['بٌ', 'يَوۡمٌ'],
  'L32': <String>['أَبَّ', 'ثُمَّ'],
  'L34': <String>['أَبِّ', 'أُمِّكَ'],
  'L35': <String>['أَبُّ', 'يُحِبُّ'],
};

/// Les lecons des chapitres 3 a 6 qui ont un jeu, avec celles du debut
/// ([lettresDuJeu]).
const Set<String> leconsSuivantes = <String>{
  'L12', 'L13', 'L14', 'L16', 'L17', 'L18', 'L20', 'L21', 'L22', //
  'L24', 'L25', 'L28',
  'L29', 'L30', 'L31', 'R4',
  'L32', 'L34', 'L35', 'L36',
};

/// Le jeu de la lecon [code], a son [etape]. La regle : elle apprend a
/// distinguer des lettres (tout l'alphabet, celles qui se ressemblent), on remet
/// les points ; elle apprend un nom, on ecoute et on touche ; elle apprend un
/// signe, on le cherche ; elle apprend a lire des mots, on les remet dans l'ordre.
///
/// **Une lettre qui porte un signe ne s'ecoute pas** tant qu'aucun lecteur ne l'a
/// enregistree avec ce signe : la voix disait « lam » devant « لَ » (directeur,
/// 02/01/2027 : « l'ecran n'affiche pas lam [...] ca ne correspond pas »).
JeuDuChapitre jeuDeLaLecon(String? code, [int etape = 0]) => switch (code) {
  'L1' => JeuDuChapitre.ecouter,
  'L4' ||
  'L7' ||
  'L10' ||
  'L12' ||
  'L16' ||
  'L20' ||
  'L24' => JeuDuChapitre.signe,
  _ when signesEtMots.containsKey(code) =>
    etape == 0 ? JeuDuChapitre.signe : JeuDuChapitre.assembler,
  'L2' ||
  'L5' ||
  'L6' ||
  'L8' ||
  'L9' ||
  'L11' ||
  'R1' => JeuDuChapitre.assembler,
  _ when leconsSuivantes.contains(code) => JeuDuChapitre.assembler,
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
    : (lettresDuJeu.containsKey(code) || leconsSuivantes.contains(code)
          ? code
          : null);

/// Les lettres du jeu des points, une par une, a cette [etape] ; celles de la
/// premiere page pour un code inconnu (une adresse tapee a la main).
List<String> lettresDeLaLecon(String? code, [int? etape]) {
  final List<String> etapes = lettresDuJeu.containsKey(code)
      ? etapesDuJeu(code)
      : const <String>[];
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
