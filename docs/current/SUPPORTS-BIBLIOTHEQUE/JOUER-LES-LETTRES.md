# La leçon des lettres ب ت ث, avec Bilal et Khadija

État au 26/12/2026 : écrite et essayée, **pas en ligne pour les élèves : aucun bouton ne l'ouvre**. C'est la leçon de la page « Du cours à la maison » (directeur, 22/12/2026 : « J'adore, il faut juste pousser à fond cette gamification »). Elle marche comme celle des ablutions (`JOUER-LES-ABLUTIONS.md`) : même écran, mêmes règles du son. Ici, seulement ce qui lui est propre.

**Ce qui n'est pas prouvé** : personne ne l'a essayée sur un vrai iPhone ni un vrai Android ; aucun enseignant ne l'a jouée d'un bout à l'autre ; les phrases sont en français seulement ; Bilal et Khadija se lisent, ils n'ont pas encore leur voix ; **ses six mots n'ont pas de lecteur** (باب، تمر، ثلج…) : la leçon le dit, et l'enseignant peut les lire.

## Où elle s'ouvrira

Décidé avec le pilote le 26/12/2026 : **rien ne change à « Jouer » avant le film du jeu « Les points »**, que le directeur veut tourner avant le mercredi 30/12. Ensuite, sur cette leçon du livre seulement (« Apprendre à lire », partie « Les lettres », ب ت ث), « Jouer » montrera deux lignes : « Les points », et « La leçon avec Bilal et Khadija ». Le jeu reste.

## Ce qu'on y fait

Neuf étapes : on se souvient, les points, la bouche, on corrige, on trie, les mots, on écrit, dans le Coran, c'est su. Une forme, trois lettres : ce sont les points qui changent. L'élève remet les points, place la langue du doigt, corrige les erreurs de Bilal, reconnaît les lettres vite puis à l'oreille, les retrouve au début de six mots, les écrit, puis les cherche toutes les trois dans un seul mot du Coran.

| Âge | L'histoire |
|---|---|
| 6 à 13 ans | Un phare éteint, des bateaux en mer : une fenêtre s'allume à chaque réussite sans aide |
| 14 à 17 ans | Un mot du Coran, au début, où l'on ne reconnaît rien ; à la fin, on y retrouve les trois lettres |
| Adultes | Ce qu'on saura en sortant : quinze cases, à remplir sans aide |

Une réussite « sans aide » compte ; ce qui résiste revient, puis se dit « À renforcer ». Ni chronomètre affiché, ni points gagnés, ni classement, ni musique.

## Ce qu'elle dit, et ce qu'elle ne dit pas

- **Dans l'histoire, aucune invocation et aucun nom d'Allah** : c'est la règle du pilote pour le jeu « Les points » (24/12/2026 : pas dans un jeu sans les mots datés du directeur). Bilal éternue, les points s'envolent, et la phrase est la même que dans le jeu. Si le directeur veut les paroles de l'éternuement dans le jeu, elles reviennent ici aussi.
- **Le mot du Coran** (Ibrâhîm, 27) et **la Fatiha** sont ceux du Moushaf de l'application, au signe près ; un essai compare. Ni le sens du mot ni une traduction du verset : ils ne sont pas dans un texte relu.
- Une ث mal dite « n'est plus la même lettre » : c'est tout ce que la leçon en dit.
- Les mots en image (la porte, les dattes, la neige, la maison, les pommes, le vêtement) sont des mots de tous les jours, pas du Coran.

## Ce qui s'entend

- **Les trois lettres** : Rima Bitar, professeure d'arabe, « The Arabic Alphabet », https://archive.org/details/TheArabicAlphabet2, publié dans le domaine public (CC0). La page ne prend que le passage de la lettre.
- **Le verset**, à la fin : le cheikh al-Minshâwî, chez mp3quran.net, à la même adresse que « Écouter » (`ECOUTER-LE-CORAN.md`). Il va du début du verset à un signe d'arrêt du Moushaf ; le fichier reste entier.
- **Une adresse chacun**, en tête de `web/supports/lettres.html` (`<meta name="paroles">` et `<meta name="recitation">`) : si un site tombe, on change une ligne.
- **Un appel, une alarme, pas de réseau ?** La voix s'arrête, la page le dit, un toucher la reprend. À l'oreille, une lettre qu'on n'a pas entendue ne compte pas.
- Un vieux téléphone, que archive.org refuse quand on demande un morceau de fichier, prend le début du fichier une seule fois.
- Aucune voix de synthèse pour l'arabe.

Ce que cela coûte : la page pèse 136 Ko sur le réseau.

## Comment c'est fait

`web/supports/lettres.html` est un seul fichier, écrit par un programme (`outils/supports-vivants/`, branche `claude/supports-vivants`), comme les autres pages jouées. On ne le corrige pas à la main : `node application/construire.mjs <copie de l'application> lettres`.

## Une leçon de lettres de plus, ce qu'elle demande

Cette leçon a pris le plus de temps parce que tout y était à dessiner. Pour chacune des autres leçons de lettres du livre :

1. **des dessins** : la bouche vue de côté et de face pour chaque lettre nouvelle (où va la langue, les lèvres, la gorge), et six images de mots ;
2. **une histoire** : trois scénarios, un par âge (trois cents phrases pour cette leçon), relus phrase à phrase ;
3. **des voix** : les vingt-huit lettres ont déjà Rima Bitar ; les mots attendent une voix humaine, et le mot du Coran se choisit dans le Moushaf, avec le passage du cheikh al-Minshâwî.

Aucune autre n'est commencée : le directeur décide (pilote, 26/12/2026).

Les images : `docs/current/captures/E2E/JOUER-LES-LETTRES/`.
