// Le nom d'une sourate, le meme partout (pilote, 24/12/2026 : « en français, la
// table du Coran prend l'écriture de l'académie (source unique : le
// vocabulaire) ; anglais et arabe selon leur usage »).
//
// Une seule liste, dans les traductions (`tc.coran.nomsSourates`) : « An-Nâs »
// en francais, comme les livres et la feuille de l'enseignant ; « An-Nas » en
// anglais ; « الناس » en arabe. L'ecriture du corpus Tanzil (« An-Naas »,
// `nomTranslittere`) ne s'affiche plus : elle ne sert qu'a chercher.
import '../i18n/strings.g.dart';

/// Le nom de la sourate [numero] (1 a 114), dans la langue de l'application.
String nomDeSourate(int numero) => t.tc.coran.nomsSourates[numero - 1];

/// Son nom en arabe, quelle que soit la langue de l'ecran : celui du corpus
/// ([duCorpus]), sauf quatre noms ou il met une hamza de trop ou de moins ; le
/// Mushaf de Medine les ecrit comme ici.
String nomArabeDeSourate(int numero, String duCorpus) => switch (numero) {
  14 => 'إبراهيم',
  76 => 'الإنسان',
  82 => 'الانفطار',
  84 => 'الانشقاق',
  _ => duCorpus,
};
