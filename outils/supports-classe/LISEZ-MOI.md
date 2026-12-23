# Les pages de classe : comment elles sont faites

Des pages normales, que l'enseignant partage comme le Coran de l'application : six livres, sans jeu et sans son. Le cap et l'ordre : `docs/current/SUPPORTS-BIBLIOTHEQUE/LIRE-D-ABORD.md`.
**Rien d'ici n'est dans l'application.** Avant tout code : `docs/current/SUPPORTS-BIBLIOTHEQUE/DANS-L-APPLICATION.md`, et l'accord du pilote.

## Ce qu'il y a ici

| Fichier | Ce que c'est |
| :--- | :--- |
| `grands_mots.py` | Compose les trois livres du Coran aux grands mots. Il choisit seulement où finissent les lignes et les pages |
| `largeurs.json` | La largeur de chacun des 1 493 mots, mesurée par l'application elle-même |
| `livres/grands-mots-*.json` | Le résultat : 341 pages pour les enfants, 173 pour les adolescents, 93 pour les adultes. Même format que `web/livres/madina15-*`, plus `largeurLigne`, `lignes` et `debuts` (la première page de chaque sourate) |
| `lettres.json` | **Le livre des lettres**, étape 1 du programme : seize leçons, huit révisions, 400 lignes. Les mêmes lignes pour tous les âges, avec le même numéro. **À relire par un enseignant** |
| `lettres.py`, `livres/lettres-*.json` | Contrôle le livre, et dit où finissent ses pages : 107 pour les enfants, 78 pour les adolescents, 54 pour les adultes |
| `voyelles.json` | **Le livre des voyelles**, étape 2 du programme : vingt-huit leçons, quatorze révisions, 650 lignes, de la première voyelle à la lettre doublée. **À relire par un enseignant** |
| `voyelles.py`, `livres/voyelles-*.json` | Contrôle le livre, et dit où finissent ses pages : 173 pour les enfants, 129 pour les adolescents, 87 pour les adultes |
| `versets.py`, `livres/morceaux.json` | **La règle des morceaux de versets, et son contrôle.** Il écrit, pour chaque morceau : le verset, le premier et le dernier mot, ce qui vient avant et après |
| `points.py`, `points.json` | La place des points ronds de chaque lettre et de chaque syllabe, et la largeur de chaque mot, mesurées sur une image. La police n'est ni ouverte ni modifiée |
| `illustres.py`, `illustres.json` | **Les trois livres illustrés** : 13 pages pour les ablutions, 27 pour la prière, 19 pour les invocations. **À relire par un enseignant** |
| `exporter.js` | Un livre en images, une par page : ce que la salle sait déjà partager |
| `essai-application/` | L'essai fait sur une copie de l'application, pour photographier la vraie salle. En `.txt` exprès : ce n'est pas du code à livrer |

## Refaire les livres

```
cd outils/supports-classe && python3 grands_mots.py ../.. largeurs.json livres
```

Le texte vient de `web/livres/madina15-*` et n'est jamais retapé. À la fin, le programme relit chaque mot, dans l'ordre, contre ce livre : s'il en manque un, il s'arrête.

**Changer une taille** : `TAILLES`, en haut du programme. `largeur` est la largeur d'une ligne (en nombre de fois la taille du caractère) : plus elle est petite, plus les mots sont grands.

## Où l'on coupe

1. Une sourate commence en haut d'une page.
2. Pour les enfants et les adolescents, chaque verset commence sa ligne.
3. **Une page finit avec un verset.** Seul un verset plus long qu'une page peut se couper, et seulement à un signe de pause imprimé dans le mushaf (« jim » ۚ : on s'arrête ou on continue ; « sala » ۖ : on
   peut s'arrêter, continuer est mieux ; « qala » ۗ : s'arrêter est mieux).
4. **S'il n'a pas de signe, il reste entier** : la page porte une à trois lignes de plus. Une fin de ligne n'est pas un arrêt ; une fin de page, si.
5. Aucune page ne finit sur « Malheur à ceux qui prient » (107:4) sans la suite. Quand c'est possible, aucune ne finit juste avant « sauf… » ou « ceux qui… ».

Le programme refuse d'écrire un livre qui manque aux règles 3 et 5 ; `essais/classe.js` les contrôle encore sur la page.

### Les onze coupures relues le 23/12/2026

La première version en avait onze, dont cinq choisies à la main. **Ces cinq étaient mauvaises** : le cheikh al-Minshâwî lit trois de ces versets d'un seul souffle (89:15, 98:1, 105:1), et s'arrête ailleurs dans les deux
autres (78:40 après « yadâh », 85:10 après « jahannam »). Il en reste quatre, chez les enfants seulement :

| Verset | La page finit sur | Le signe | Le cheikh s'y arrête-t-il ? |
| :--- | :--- | :--- | :--- |
| 85:11 | « al-anhâr » | jim | Oui |
| 98:5 | « az-zakâh » | jim | Oui |
| 98:6 | « fîhâ » | jim | Oui |
| 98:8 | « abadâ » | sala | Oui |

Sept pages d'enfant sont plus longues, pour garder le verset entier : 105:1, 89:15 et 78:38 (cinq lignes), 78:40, 85:10 et 98:5 (six), 98:1 (sept, avec le nom de la sourate et la basmala). Les mots y sont un peu plus petits.

**Encore à faire relire par un enseignant** : ces quatre coupures, et les pages qui finissent juste avant « sauf » ou « ceux qui » (dix-huit, dont 103:2 et 95:5 chez les enfants). Ce sont toutes des fins de versets.

## La règle des morceaux de versets (pilote, 23/12/2026)

« C'est le risque le plus grave de tout ce chantier : un morceau de verset qui dit autre chose que le Coran. » Elle vaut pour tous les livres de lecture, dès l'écriture.

```
python3 versets.py controler                              # après toute correction d'un livre de lecture
```

1. **Un verset entier, ou une phrase coupée à un signe d'arrêt du Mushaf** (du début du verset ou d'un signe d'arrêt, jusqu'à la fin du verset ou à un signe d'arrêt). La page l'écrit d'un trait, sur un fond violet.
2. **Tout le reste, ce sont des mots**, jamais une phrase : la page les écarte, sans fond, pour qu'on les lise un par un.
3. **Des mots ne séparent jamais un « ne … pas », un « sauf », un « si » ou une question de ce qu'ils portent.** Le programme refuse ces petits mots dans le morceau ou juste avant lui. S'il en trouve un plus haut dans la même
   phrase, il demande une relecture à la main, et la raison s'écrit dans `versets.py` (`PORTE`, `LOIN`).
4. **Une ligne de mots pris à des endroits différents ne ressemble jamais à un verset** : ni un verset avec un mot changé, ni un verset avec un mot sauté. Le programme refuse les deux. Il ne voit pas une phrase née par hasard
   (« yuhibbûna » puis « rabbanâ » se lisait « ils aiment notre Seigneur ») : ces lignes se relisent à la main.
5. **Chaque mot est pris dans le Mushaf de l'application, au signe près**, et le programme note où chaque morceau commence et finit.
6. **Tous les « mots » pris dans un verset vont sur la page « À relire par le directeur »**, avec leur verset : lui seul dit si le sens tient.

**Passée sur les deux livres le 23/12.** Les lettres : aucun morceau de verset. Les voyelles : 35 versets entiers, 30 phrases, 190 groupes de mots, 102 lignes de mots sans suite. 159 lignes ont été refaites ce jour-là. La règle
a trouvé ce que deux relectures avaient laissé : « yakûnu lî », dont le verset dit « comment serait-il pour moi ? » (3:40) ; « iyyâhu ta'budûn », dont le verset dit « si c'est Lui que vous adorez » (2:172) ; « yablugha majma'a », presque
« ablugha majma'a » (18:60) ; « na'budu nasta'în », qui sautait « wa iyyâka » (1:5).

## Le livre des lettres

```
python3 lettres.py controler lettres.json                 # à lancer après toute correction
python3 lettres.py livres lettres.json livres             # refait les pages des trois tailles
<python avec Pillow, numpy et scipy> points.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf points.json lettres.json voyelles.json
```

**Il se corrige à la main dans `lettres.json`, il ne se recompose plus** : l'enseignant dira « ligne 3 », et ce numéro doit rester. `composer` a servi une seule fois, pour la première version.

Ce que le contrôle vérifie : l'ordre des séances est celui de `PROGRAMME-SEANCE-PAR-SEANCE.md` ; aucune lettre n'apparaît avant sa leçon ; chaque lettre neuve revient au moins sept fois et à toutes les places ; les deux
dernières lignes d'une leçon sont des lettres d'avant ; les vingt-huit formes sont complètes ; aucune ligne ne revient deux fois ; **aucune suite de lettres ne forme un mot gênant**, à l'œil ou à l'oreille.

**Relu le 23/12 par un second agent, lettre par lettre et à voix haute** : treize suites sonnaient mal dans un dialecte (khâ puis râ, nûn puis kâf…). Elles sont remplacées, et le programme les refuse. Il a aussi trouvé ce
qui manquait : ghayn près de râ (l'élève francophone les confond), hâ près de ḥâ, qâf près de la hamza, et les six lettres qui ne s'attachent pas à la suivante. **Un enseignant doit encore le relire**, un hassanophone aussi.

À dire par l'enseignant, sans rien changer aux pages : l'alif seul n'a pas de son, on dit son nom ; le ḍâd n'est pas un « d » épais, il a son propre point de sortie ; dans la révision 7, une ligne n'est pas toujours un seul
point de sortie (qâf et kâf sont voisins, pas ensemble).

## Le livre des voyelles

```
python3 voyelles.py controler voyelles.json points.json    # à lancer après toute correction
python3 voyelles.py livres voyelles.json livres            # refait les pages des trois tailles
```

**Il se corrige à la main dans `voyelles.json`.** Un mot ou une syllabe jamais écrits avant demandent d'abord une mesure (`points.py`, plus haut) ; le contrôle le dit.

- **« =mot » : un mot pris dans le Mushaf de l'application, au signe près.** Le programme refuse un mot qui n'y est pas. Le reste, ce sont nos syllabes : une lettre et sa voyelle, une syllabe fermée, un mot coupé en morceaux.
- **Deux sortes de points.** Nos syllabes ont des points ronds (directeur, 22/12) ; un mot du Mushaf garde ses losanges, parce qu'on ne touche pas à son écriture. L'élève passe ainsi, sans rupture, du livre au Mushaf.
- **Quinze lignes par séance**, toujours : d'abord ce qui est neuf, seul ; puis à côté de ce qu'on confond ; puis dans des mots ; à la fin, une ou deux lignes d'avant. La leçon 28 prend une ligne à chaque leçon :
  **sa ligne 14 vient de la leçon 14**, on sait donc où revenir. La révision 14, celle du petit bilan, n'a que des lignes jamais lues, rangées comme les objectifs de l'étape (2.1 à 2.5).
- **Dès qu'il sait lire assez, l'élève lit de vraies phrases du Coran**, sur fond violet : « lam yalid wa lam yûlad », « a lam nashrah laka sadrak », « iyyâka na'budu wa iyyâka nasta'în ». Le reste, ce sont des mots, à lire un par un.
- **Ce qu'on n'y trouve pas** : le nom d'Allah (son lam s'apprend à l'étape 3), un nom de prophète, l'alif de liaison, le ta marbouta, les petites lettres du Mushaf, une fusion entre deux lettres. Une seule exception, voulue par le
  programme : « mâliki », avec son petit alif, à la leçon 14.
- **Le ya.** Seul avec sa voyelle, il garde ses deux points, comme dans le livre des lettres ; à la fin d'un mot, il n'en a pas, comme dans le Mushaf. La leçon 9 montre les deux côte à côte. **À confirmer par le directeur.**
- **Trois règles reçoivent leur nom** ce jour-là, en français et en arabe : « Brève ou longue » (leçon 14), « La qalqala » (17), « La chadda et la nasalisation » (24). Dans le livre des lettres : les révisions 4 et 7.

Ce que le contrôle vérifie : l'ordre des séances est celui du programme ; aucune lettre, aucune voyelle, aucun signe n'arrive avant sa leçon ; chaque syllabe neuve ouvre sa leçon, y revient, et se lit au moins quatre fois dans le livre ; **la
règle des morceaux de versets**, plus haut ; **lus d'un souffle, les mots gardent le son qu'on apprend** (après un tanwin ou un noun fermé, seulement une lettre de la gorge :
devant les autres, le son change, et cela s'apprend à l'étape 4) ; **aucune suite de syllabes ne sonne mal**, en arabe, en français, en anglais ou en wolof, dans une ligne ou d'une ligne à la suivante ; toute ligne tient sur la page d'un enfant ; la
leçon 28 et la révision 14 sont ce qu'elles disent.

**Ce que le contrôle ne voit pas : le sens.** Avant de poser un morceau de verset, lire les mots d'avant et d'après : lu seul, dit-il encore ce que dit le Coran ?

**Relu le 23/12 par un second agent, ligne par ligne et à voix haute** : aucune faute de voyelle, aucun mot mal coupé, et trente-neuf remarques, presque toutes suivies le jour même (88 lignes changées, avec celles que cette relecture a fait trouver).

- **Neuf versets étaient coupés au mauvais endroit, et cinq autres prêtaient à confusion.** « Hum yahzanûn », sans son « wa lâ », disait « ils sont affligés » au lieu de « ils ne seront pas affligés » ; « wa huwa bikulli chay' », sans « 'alîm », disait
  « Il est en toute chose ». C'est de là que vient la règle des morceaux de versets.
- **Des syllabes sonnaient mal** : un francophone dit le ghayn comme un « r ». Le programme écoute maintenant avec trois oreilles, et d'une ligne à la suivante.
- **Des trous** : « aw » et « ay » à côté de « oû » et « î » (leçon 15) ; la lettre simple à côté de la lettre doublée, « nazala, nazzala » (21) ; « ba, bâ, ban » (18) ; les lettres qui ne rebondissent pas, à côté de celles
  qui rebondissent (17) ; « lâ », lettre par lettre (11).

**Un enseignant doit encore le relire**, et une oreille wolof, poular et hassanophone. À dire par l'enseignant, sans rien changer aux pages : « iyyâka » a un y doublé, « î-yâ-ka » change la parole ; « sabab-nâ », de la sourate 80, se
dit avec un ṣâd : avec un sîn, c'est « nous avons insulté ».

**La page de garde explique le fond violet**, sur ce même fond : « une phrase entière du Coran ; sans fond, des mots, à lire un par un ».

## Les livres illustrés

```
<python avec Pillow et raqm> illustres.py ../.. illustres.json --voir
```

- **Aucune parole n'est écrite dans le programme** : il copie l'arabe, la lecture et le sens de `CONTENU-PRIERE-ET-ABLUTIONS.md` et de `INVOCATIONS-QUOTIDIENNES.md`. Une parole longue se coupe seulement là où le document met une virgule ;
  les morceaux mis bout à bout doivent refaire la parole entière, sinon le programme s'arrête.
- **La virgule arabe ne s'affiche jamais** : dans la police du Mushaf, elle se dessine comme un autre signe. En fin de ligne on l'enlève ; au milieu, on laisse un blanc.
- Chaque page de la prière porte, dans le programme, le numéro du point du livret du cheikh Ibn Baz qu'elle suit.
- Une page est un dessin de 1000 sur 1700, le même partout. Les dessins sont dans `outils/supports-vivants/supports/classe/`, la mise en page dans `moteur/illustre.ts`.
- **Deux versions partout, ablutions comprises** (pilote, 23/12) : une fille ne voit jamais une tête d'homme. Elle garde son voile ; à la page de la tête, elle l'a baissé, et ses cheveux ne sont pas dessinés : on voit la
  place à mouiller, en bleu.
- **Selon l'âge** : la parole est plus ou moins grande, l'homme devient un garçon (sans barbe), la femme une fille ; la lecture en lettres latines et le sens sont cachés aux enfants et aux adolescents, visibles pour les adultes. Le reste est le même.
- **La formule ﷺ** vient de `UthmanTahaNaskh`, l'autre police arabe de l'application : celle du français ne l'a pas.
- **Relus le 23/12 par un second agent** : 36 remarques sur les gestes, les dessins et les phrases, corrigées le même jour (les mains sur la poitrine, les pieds dans l'assise, l'index seul, la main droite pour l'eau, les
  pieds couverts d'une femme…). **Un enseignant doit encore les relire.**
- **Les phrases sont en français seulement.** Une classe en anglais ou en poular n'a que le dessin et la parole arabe, tant qu'elles ne sont pas traduites : une phrase par page, dans `illustres.py`.

## En images, pour la salle

```
NODE_PATH=/opt/node22/lib/node_modules node exporter.js <adresse de la page> <dossier> priere enfants [--femme] [--lecture]
```

Des images de 1200 sur 2040, et `livre.json`. **`000.png` est la page de garde** : elle n'a pas de numéro, et dit en une phrase ce qu'aucun enseignant n'a encore relu (pilote, 23/12). Quand c'est relu, la phrase se change
dans `outils/supports-vivants/moteur/garde.ts`, et nulle part ailleurs. Pour les lettres et les livres illustrés, **l'application n'a pas une page à dessiner** : la salle montre déjà des images, et retient la page exacte de chaque classe.
**Essayé le 23/12 dans la salle, sans changer une ligne de l'application** (`essai-application/salle_images_test.dart.txt`) : l'enseignant ouvre le livre, la classe suit, on tourne la page, le livre se rouvre à la bonne page, la page du Coran n'est pas touchée.

## Mesurer, photographier

Dans une **copie à part** de l'application (`git worktree add --detach <dossier> origin/main`), jamais ici : appliquer `essai-application/lecteur-et-salle.diff.txt`, puis poser les fichiers Dart (sans leur `.txt`) dans
`test/zz/`. `salle_livre_support_test` prouve que la salle partage déjà le livre comme un document ordinaire, et qu'il se rouvre à la page exacte.

```
SORTIE=<dossier>/largeurs.json flutter test test/zz/largeurs_test.dart
LIVRES=<dossier>/livres CAPTURE_DIR=<dossier>/images TAILLES=aujourdhui,enfants,adolescents,adultes flutter test test/zz/salle_grands_mots_test.dart
LIVRES=… CAPTURE_DIR=… flutter test test/zz/salle_livre_support_test.dart
LIVRES_IMAGES=<dossier>/priere:9,<dossier>/ablutions:4 CAPTURE_DIR=… flutter test test/zz/salle_images_test.dart      # sans le diff : l'application telle quelle
```

Tailles relevées ainsi le 23/12/2026, en points : élève au téléphone (390) 18 aujourd'hui, puis 32, 41 et 54 ; élève à l'ordinateur (1280) 23, puis 43, 58 et 85 ; enseignant à l'ordinateur 16, puis 29, 37 et 48.

## Contrôler

`node outils/supports-vivants/essais/classe.js <adresse de la page>` ouvre les six livres sur sept écrans : 1 235 pages de texte, 708 pages illustrées et 36 pages de garde (toutes les versions). Aucun mot coupé, rien qui se touche, le texte entier et dans l'ordre, aucune page qui finit là où l'on ne s'arrête pas ; pour les pages illustrées, un dessin assez grand et des lignes qui finissent au même endroit partout.

**Ce que cela ne prouve pas** : qu'un enfant de six ans lit bien à cette taille, sur son téléphone ; qu'il comprend un dessin du premier coup ; que les lignes et les gestes sont justes. Cela, c'est un enfant et un enseignant qui le diront.
