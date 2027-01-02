# Les 28 lettres, chacune apprise en entier

Directeur, 02/01/2027 : « l'exemple que tu as montré, est-ce qu'il va être généralisé ? […] tu commences tout à 20 %, tu laisses les 80 %. Je veux que tu complètes le jeu. »

**Ce qui n'est pas prouvé** : personne n'y a joué sur un vrai téléphone.

Les vingt-huit sont les premiers niveaux du jeu (`LE-JEU-DES-LETTRES.md`), une lettre par niveau. Chacune passe par les mêmes six étapes ; en séance, l'enseignant peut montrer le jeu (« Montrer le jeu »).

1. **Ses points** : combien, et où.
2. **Son nom** : on écoute, on dit si c'est elle ; d'où elle sort (la bouche).
3. **Toute seule** : on la trouve partout, parmi celles qui lui ressemblent.
4. **Dans un mot** : au début, au milieu, à la fin ; six lettres (ا د ذ ر ز و) ne donnent pas la main à la suivante et n'ont que deux formes.
5. **L'écrire** du doigt, trait par trait, puis ses points.
6. **Trois vrais mots** de tous les jours, avec leur sens. Le mot s'y montre **sans ses petits signes** (بيت) : l'élève y cherche une forme, il n'apprend les voyelles qu'aux niveaux d'après. Le tableau les écrit en entier pour qui les relit.

Puis les quatre lettres de la ligne jouent ensemble.

## Le tableau

Un nombre par case : ce qu'on y fait. Aucune case n'est vide. Les vingt-huit sont jouées d'un bout à l'autre par un essai, réparties sur trois âges et cinq écrans (`test/features/livres_classe/jeu_une_lettre_test.dart`).

| Lettre | 1. Points | 2. Écoutes | 3. À trouver | 4. Ses formes | 5. Gestes pour l'écrire | 6. Ses mots |
|---|---|---|---|---|---|---|
| ا | 0 | 3 | 3 | ا ‍ا | 1 | اِسْم، بَاب، عَصَا |
| ب | 1 | 3 | 3 | ب‍ ‍ب‍ ‍ب | 2 | بَيْت، حَبْل، قَلْب |
| ت | 2 | 3 | 3 | ت‍ ‍ت‍ ‍ت | 2 | تَمْر، كِتَاب، بَيْت |
| ث | 3 | 3 | 3 | ث‍ ‍ث‍ ‍ث | 2 | ثَلْج، كَثِير، مُثَلَّث |
| ج | 1 | 3 | 3 | ج‍ ‍ج‍ ‍ج | 2 | جَمَل، شَجَرَة، ثَلْج |
| ح | 0 | 3 | 3 | ح‍ ‍ح‍ ‍ح | 1 | حَلِيب، بَحْر، مِلْح |
| خ | 1 | 3 | 3 | خ‍ ‍خ‍ ‍خ | 2 | خُبْز، نَخْلَة، مَطْبَخ |
| د | 0 | 3 | 3 | د ‍د | 1 | دَرْس، مَدْرَسَة، يَد |
| ذ | 1 | 3 | 3 | ذ ‍ذ | 2 | ذَهَب، حِذَاء، تِلْمِيذ |
| ر | 0 | 3 | 3 | ر ‍ر | 1 | رَمْل، كُرَة، قَمَر |
| ز | 1 | 3 | 3 | ز ‍ز | 2 | زَيْت، خِزَانَة، خُبْز |
| س | 0 | 3 | 3 | س‍ ‍س‍ ‍س | 1 | سَمَاء، مَسْجِد، شَمْس |
| ش | 3 | 3 | 3 | ش‍ ‍ش‍ ‍ش | 2 | شَمْس، عُشْب، عُشّ |
| ص | 0 | 3 | 3 | ص‍ ‍ص‍ ‍ص | 1 | صَابُون، عَصِير، قَمِيص |
| ض | 1 | 3 | 3 | ض‍ ‍ض‍ ‍ض | 2 | ضَوْء، خُضَار، بَيْض |
| ط | 0 | 3 | 3 | ط‍ ‍ط‍ ‍ط | 2 | طَرِيق، مَطَر، خَيْط |
| ظ | 1 | 3 | 3 | ظ‍ ‍ظ‍ ‍ظ | 3 | ظِلّ، نَظَّارَة، حِفْظ |
| ع | 0 | 3 | 3 | ع‍ ‍ع‍ ‍ع | 1 | عَسَل، لُعْبَة، إِصْبَع |
| غ | 1 | 3 | 3 | غ‍ ‍غ‍ ‍غ | 2 | غُرْفَة، مَغْرِب، صَمْغ |
| ف | 1 | 3 | 3 | ف‍ ‍ف‍ ‍ف | 2 | فَم، سَفِينَة، صَيْف |
| ق | 2 | 3 | 3 | ق‍ ‍ق‍ ‍ق | 2 | قَلَم، بَقَرَة، طَرِيق |
| ك | 0 | 3 | 3 | ك‍ ‍ك‍ ‍ك | 2 | كِتَاب، سُكَّر، سَمَك |
| ل | 0 | 3 | 3 | ل‍ ‍ل‍ ‍ل | 1 | لَوْن، قَلَم، جَمَل |
| م | 0 | 3 | 3 | م‍ ‍م‍ ‍م | 1 | مَاء، شَمْس، فَم |
| ن | 1 | 3 | 3 | ن‍ ‍ن‍ ‍ن | 2 | نَار، عِنَب، عَيْن |
| ه | 0 | 3 | 3 | ه‍ ‍ه‍ ‍ه | 1 | هِلَال، نَهْر، وَجْه |
| و | 0 | 3 | 3 | و ‍و | 1 | وَرَق، مَوْز، دَلْو |
| ي | 2 | 3 | 3 | ي‍ ‍ي‍ ‍ي | 2 | يَد، بَيْت، كُرْسِيّ |
