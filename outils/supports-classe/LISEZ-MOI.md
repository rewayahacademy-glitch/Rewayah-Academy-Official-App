# Les pages de classe : comment elles sont faites

Des pages normales, que l'enseignant partage comme le Coran de l'application : sept livres, sans jeu et sans son. Le cap et l'ordre : `docs/current/SUPPORTS-BIBLIOTHEQUE/LIRE-D-ABORD.md`.
**Ce qui est décidé** (le directeur et le pilote, 23/12/2026) : `docs/current/SUPPORTS-BIBLIOTHEQUE/DECISIONS-2026-12-23.md`. **La mise dans l'application** se fait sur la branche `claude/supports-bibliotheque` : `livres-application.js` y écrit les livres (plus bas).

## Ce qu'il y a ici

| Fichier | Ce que c'est |
| :--- | :--- |
| `grands_mots.py` | Compose les trois livres du Coran aux grands mots. Il choisit seulement où finissent les lignes et les pages |
| `largeurs.json` | La largeur de chacun des 1 493 mots, mesurée par l'application elle-même |
| `livres/grands-mots-*.json` | Le résultat : 345 pages pour les enfants, 174 pour les adolescents, 94 pour les adultes. Même format que `web/livres/madina15-*`, plus `largeurLigne`, `lignes` et `debuts` (la première page de chaque sourate) |
| `lettres.json` | **Le livre des lettres**, étape 1 du programme : seize leçons, huit révisions, 400 lignes. Les mêmes lignes pour tous les âges, avec le même numéro. **À relire par un enseignant** |
| `lettres.py`, `livres/lettres-*.json` | Contrôle le livre, et dit où finissent ses pages : 107 pour les enfants, 78 pour les adolescents, 54 pour les adultes |
| `voyelles.json` | **Le livre des voyelles**, étape 2 du programme : vingt-huit leçons, quatorze révisions, 650 lignes, de la première voyelle à la lettre doublée. **À relire par un enseignant** |
| `voyelles.py`, `livres/voyelles-*.json` | Contrôle le livre, et dit où finissent ses pages : 173 pour les enfants, 129 pour les adolescents, 87 pour les adultes |
| `lecture.json` | **« Lire dans le Coran »**, étape 3 du programme : dix leçons, cinq révisions, 225 lignes, presque toutes de vrais versets ; puis deux règles que l'étape 4 nomme, 26 lignes. **À relire par un enseignant** |
| `lecture.py`, `livres/lecture-*.json` | Contrôle le livre, dit où finissent ses pages et où un long verset va à la ligne : 109 pour les enfants, 68 pour les adolescents, 45 pour les adultes |
| `regles.py` | **Où s'entendent les deux dernières règles** (le noun sans voyelle et le tanwin, les allongements longs), trouvé deux fois : par les lettres, puis par les signes du Mushaf. Si les deux ne sont pas d'accord, il s'arrête. Il dit aussi quoi surligner |
| `versets.py`, `livres/morceaux.json` | **La règle des morceaux de versets, et son contrôle.** Il écrit, pour chaque morceau : le verset, le premier et le dernier mot, ce qui vient avant et après |
| `plages.py`, `livres/plages.json` | **Quelles lignes de quel livre, à chaque séance**, pour les quatre étapes et les quatre tranches d'âge, 312 séances : la colonne « Plage » du programme, qui disait « à fixer par le livre » |
| `points.py`, `points.json` | La place des points ronds de chaque lettre et de chaque syllabe, et la largeur de chaque mot, mesurées sur une image. La police n'est ni ouverte ni modifiée |
| `illustres.py`, `illustres.json` | **Les trois livres illustrés** : 14 pages pour les ablutions, 27 pour la prière, 19 pour les invocations. La prière et les invocations sont relues par le directeur (23/12/2026) ; les ablutions, pas encore. À part, sous `attente` : 19 pages pour l'adhân, l'iqâma et la prosternation de récitation, dans aucun livre avant sa relecture |
| `anglais.py` | **Leurs phrases en anglais**, écrites directement en anglais, et le sens de chaque parole avec sa source. **À relire par le directeur** |
| `exporter.js` | Un livre en images, une par page : ce que la salle sait déjà partager |
| `livres-application.js`, `decrire.js` | **Les livres pour l'application** : chaque page, telle qu'elle est dessinée ici, en quelques milliers d'ordres simples (un mot, un trait, un fond), sans image. `redessiner.js` la redessine et la compare à l'original |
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
5. **Une ligne ne finit pas n'importe où non plus** (23/12, après la relecture de l'étape 3) : jamais sur un « ne … pas », jamais devant un « sauf » ; le moins possible sur un « si », un « sauf », ou un petit mot qui attend la suite (`coupes`,
   dans `versets.py`). Une fin de ligne n'est pas un arrêt, mais un élève y reprend son souffle : « donc tu n'oublieras / pas » (87:6) disait l'inverse à qui repartait de la ligne suivante. Il y en avait 95 chez les enfants, 46 chez les
   adolescents, 94 chez les adultes ; il en reste 15, 6 et 1, dans des versets trop longs pour faire mieux. La plupart finissent
   sur le « sauf » lui-même : l'élève entend que la suite vient. Un seul verset garde une ligne coupée entre son « ne … pas » et son « sauf », chez les enfants et les adolescents : 98:4, où elle finit sur « ceux qui ».
   **Une ligne ne dit pas non plus, lue seule, le contraire du verset** : « un égal, quelqu'un » (112:4), son « ne … pas » resté au-dessus. Les 164 lignes qui suivent une négation de la même phrase ont été lues une à une ;
   quatre pages ont changé (112:4, 89:8, 78:35), et le programme refuse ces débuts de ligne (`RENVERSE`, dans `versets.py`). Il en reste une, chez les enfants : 80:23, « mâ amarah », dans les notes de l'enseignant. **Al-Fatiha est composée à la main** pour les trois âges (`LIGNES`).
6. Aucune page ne finit sur « Malheur à ceux qui prient » (107:4) sans la suite. Quand c'est possible, aucune ne finit juste avant « sauf… » ou « ceux qui… ».

Le programme refuse d'écrire un livre qui manque aux règles 3, 5 et 6 ; `essais/classe.js` les contrôle encore sur la page.

### Les onze coupures relues le 23/12/2026

La première version en avait onze, dont cinq choisies à la main. **Ces cinq étaient mauvaises** : le cheikh al-Minshâwî lit trois de ces versets d'un seul souffle (89:15, 98:1, 105:1), et s'arrête ailleurs dans les deux
autres (78:40 après « yadâh », 85:10 après « jahannam »). Il en reste quatre, chez les enfants seulement :

| Verset | La page finit sur | Le signe | Le cheikh s'y arrête-t-il ? |
| :--- | :--- | :--- | :--- |
| 85:11 | « al-anhâr » | jim | Oui |
| 98:5 | « az-zakâh » | jim | Oui |
| 98:6 | « fîhâ » | jim | Oui |
| 98:8 | « abadâ » | sala | Oui |

Huit pages d'enfant sont plus longues, pour garder le verset entier : 1:7, 105:1, 89:15 et 78:38 (cinq lignes), 78:40, 85:10 et 98:5 (six), 98:1 (sept, avec le nom de la sourate et la basmala). Les mots y sont un peu plus petits. Une page d'adulte aussi : Al-Fatiha, entière.

**Encore à faire relire par un enseignant** : ces quatre coupures, et les pages qui finissent juste avant « sauf » ou « ceux qui » (dix-neuf, dont 103:2 et 95:5 chez les enfants). Ce sont toutes des fins de versets.

## La règle des morceaux de versets (pilote, 23/12/2026)

« C'est le risque le plus grave de tout ce chantier : un morceau de verset qui dit autre chose que le Coran. » Elle vaut pour tous les livres de lecture, dès l'écriture.

```
python3 versets.py controler                              # après toute correction d'un livre de lecture
```

1. **Un verset entier, ou une phrase coupée à un signe d'arrêt du Mushaf** (du début du verset ou d'un signe d'arrêt, jusqu'à la fin du verset ou à un signe d'arrêt). La page l'écrit d'un trait, sur un fond violet.
2. **Tout le reste, ce sont des mots**, jamais une phrase : la page les écarte, sans fond, pour qu'on les lise un par un.
3. **Des mots ne séparent jamais un « ne … pas », un « sauf », un « si » ou une question de ce qu'ils portent.** Le programme refuse ces petits mots dans le morceau ou juste avant lui. S'il en trouve un plus haut dans la même
   phrase, il demande une relecture à la main, et la raison s'écrit dans `versets.py` (`PORTE`, `LOIN`).
4. **Un verset entier peut, lui aussi, attendre celui d'avant** (« sauf… », « ceux qui… »), ou rapporter une parole sans dire de qui. Le programme le demande alors juste derrière le verset qu'il attend, ou relu à la main, avec la
   raison (`ENTIERS`). Ajouté à l'étape 3.
5. **Une ligne de mots pris à des endroits différents ne ressemble jamais à un verset** : ni un verset avec un mot changé, ni un verset avec un mot sauté. Le programme refuse les deux. Il ne voit pas une phrase née par hasard
   (« yuhibbûna » puis « rabbanâ » se lisait « ils aiment notre Seigneur ») : ces lignes se relisent à la main.
6. **Chaque mot est pris dans le Mushaf de l'application, au signe près**, et le programme note où chaque morceau commence et finit.
7. **Tous les « mots » pris dans un verset vont sur la page « À relire par le directeur »**, avec leur verset : lui seul dit si le sens tient.

**Passée sur les trois livres le 23/12.** Les lettres : aucun morceau de verset. « Lire dans le Coran », ses deux règles comprises : 139 versets entiers, 51 phrases, aucun groupe de mots pris dans un verset. Les voyelles : 35 versets entiers, 30 phrases, 190 groupes de mots, 102 lignes de mots sans suite. 159 lignes ont été refaites ce jour-là. La règle
a trouvé ce que deux relectures avaient laissé : « yakûnu lî », dont le verset dit « comment serait-il pour moi ? » (3:40) ; « iyyâhu ta'budûn », dont le verset dit « si c'est Lui que vous adorez » (2:172) ; « yablugha majma'a », presque
« ablugha majma'a » (18:60) ; « na'budu nasta'în », qui sautait « wa iyyâka » (1:5).

## Le livre des lettres

```
python3 lettres.py controler lettres.json                 # à lancer après toute correction
python3 lettres.py livres lettres.json livres             # refait les pages des trois tailles
<python avec Pillow, numpy et scipy> points.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf points.json lettres.json voyelles.json lecture.json
```

**Il se corrige à la main dans `lettres.json`, il ne se recompose plus** : l'enseignant dira « ligne 3 », et ce numéro doit rester. `composer` a servi une seule fois, pour la première version.

Ce que le contrôle vérifie : l'ordre des séances est celui de `PROGRAMME-SEANCE-PAR-SEANCE.md` ; aucune lettre n'apparaît avant sa leçon ; chaque lettre neuve revient au moins sept fois et à toutes les places ; les deux
dernières lignes d'une leçon sont des lettres d'avant ; les vingt-huit formes sont complètes ; aucune ligne ne revient deux fois ; **aucune suite de lettres ne forme un mot gênant**, à l'œil ou à l'oreille.

**Relu le 23/12 par un second agent, lettre par lettre et à voix haute** : treize suites sonnaient mal dans un dialecte (khâ puis râ, nûn puis kâf…). Elles sont remplacées, et le programme les refuse. Il a aussi trouvé ce
qui manquait : ghayn près de râ (l'élève francophone les confond), hâ près de ḥâ, qâf près de la hamza, et les six lettres qui ne s'attachent pas à la suivante. **Un enseignant doit encore le relire**, un hassanophone aussi.

Ce que l'enseignant dit, sans rien changer aux pages, pour ce livre et les deux suivants : `docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md`.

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

**Un enseignant doit encore le relire**, et une oreille wolof, poular et hassanophone.

**La page de garde explique le fond violet**, sur ce même fond : « une phrase entière du Coran ; sans fond, des mots, à lire un par un ».

## Le livre « Lire dans le Coran »

```
<python avec Pillow> lecture.py livres lecture.json livres    # refait les pages, et où un long verset va à la ligne ; puis points.py, plus haut
python3 lecture.py controler lecture.json points.json         # à lancer après toute correction, en dernier
```

La fin du livre de lecture : les séances 1 à 15 de l'étape 3. Ensuite, la classe lit dans le Coran aux grands mots. **Il se corrige à la main dans `lecture.json`.**

- **Presque tout est un vrai verset** : 123 versets entiers et 48 phrases, qui finissent toutes avec leur verset. Les 54 autres lignes sont des mots seuls ou des syllabes, dans les premières leçons. Aucun groupe de mots n'est pris dans un verset.
- **Rien avant sa leçon** : l'article (1), l'alif de liaison (2), les petites lettres (3), les signes (4), l'arrêt (5 et 6), le nom d'Allah (7 et 8). Une fusion entre deux lettres attend l'étape 4 : aucun de ces versets n'en a. Avant la
  leçon 5, aucun ne finit par un tanwin : l'élève ne sait pas encore s'y arrêter.
- **Un long verset prend deux à quatre rangées, et garde un seul numéro de ligne.** Une fin de rangée n'est pas un arrêt, mais un enfant y reprend son souffle : ce qu'il vient de lire, et ce qu'il va lire, ne doivent pas dire autre chose que le
  Coran. Les endroits sont choisis à la main (`COUPES`), et le programme refuse les mauvais (`mal_coupe`) : sur un « ne … pas », un « si », un petit mot qui attend ; devant un « sauf » ; devant « mâ » (« ce que », ou « ne … pas » ?) ; devant le
  nom d'Allah (son lam changerait) ; devant un verbe en ٱ (l'élève ne sait pas le commencer) ; devant un « la » qui affirme (« la-fî », « la-houwa » : allongé, il dirait « pas »). Une rangée n'est jamais faite du seul « wa-llâhou » : arrêtée là,
  elle dit le serment.
- **Le moins de rangées possible** : un verset descend jusqu'à un huitième plus petit s'il en gagne une. Un verset lu d'un trait vaut mieux qu'un mot un peu plus grand.
- **Le numéro du verset** apparaît à la leçon 4, avec les chiffres arabes. **Leçon 10 et révision 5 : des passages**, trois à six versets qui se suivent. Un passage ouvre toujours sa page, et la page dit sa sourate, en haut : sans cela, le verset 4
  d'une sourate était suivi du verset 5 d'une autre.
- **Trois colonnes de comparaison** : « seul, dans la suite » (leçon 2), « le mot, à l'arrêt » (5, 6, révision 3), « épais, fin » (7). Le programme vérifie que l'une est bien l'autre.
- **Deux règles reçoivent leur nom** : « S'arrêter en fin de verset » (leçon 6), « Le lam du nom d'Allah » (leçon 8).
- **Ajouté au programme, à confirmer par le directeur** : commencer par un verbe (« isbir », « ihdinâ »), parce que l'élève lira « iqra' » juste après ; les dix chiffres arabes ; la hamza posée sur un waw, sur un ya ou sur un trait.

**Relu le 23/12 par un second agent, ligne par ligne** : lu d'un trait, aucun verset ne disait autre chose que le Coran. Trente-cinq remarques, presque toutes suivies (65 lignes changées ou déplacées).

- **Trois fins de rangée étaient mauvaises.** « Wa inna llâha lama'a », sans « al-muhsinîn », pouvait s'entendre « Allah a brillé » (29:69) ; « ne remue pas ta langue avec lui », sans « pour te hâter », était un autre ordre (75:16) ; « y a-t-il une
  récompense pour le bien ? » finissait devant son « sauf » (55:60). C'est de là que viennent les refus de `mal_coupe`, et la même prudence dans le Coran aux grands mots.
- **Des trous** : l'arrêt sur deux consonnes (« fajr »), sur « rabbahou », sur une voyelle longue, sur ةࣰ ; le waw qui ne se lit pas (« as-salâh ») ; le lam fin après un autre mot (« yajzi-llâhou »).
- **Des versets qui demandaient une explication** (« la certitude », 15:99 ; « plus proche que la veine jugulaire », 50:16 ; « le meilleur des créateurs », 23:14) sont remplacés : ici, on apprend à lire.

**Relu ensuite par un troisième agent** : les 35 lignes neuves, et les 284 fins de rangée des trois âges. Dix-neuf remarques, toutes suivies : neuf lignes remplacées, les autres coupées ailleurs, ou confiées aux notes de l'enseignant. Deux étaient
graves : « et Nous sommes à lui » (15:9, une rangée d'enfant), « la demeure de son Seigneur : deux jardins » (55:46). De là viennent les deux derniers refus, et le « moins de rangées possible » : le livre y a perdu neuf pages et une vingtaine de coupes.

**Un enseignant doit encore le relire**, et une oreille wolof, poular et hassanophone.

### Deux règles, à la fin du livre (pilote, 23/12/2026, 19 h 51)

L'étape 4 nomme les deux dernières règles des bases : les allongements longs, le jour d'Al-Kâfiroûn (`N9`, 11 lignes) ; le noun sans voyelle et le tanwin, le jour d'Al-Fîl (`N8`, 15 lignes). La classe ouvre alors la page, à la fin de
« Lire dans le Coran ».

- **D'abord les signes, seuls, en colonnes** ; puis chaque cas, sous son petit titre, avec des versets entiers, des fins de verset après un signe d'arrêt, ou deux mots seuls. Tout est pris dans le Mushaf.
- **L'endroit où la règle s'entend est coloré, derrière les lettres.** Aucun signe n'est ajouté à l'écriture du Coran. Le programme mesure la place dans la police ; un verset ne va jamais à la ligne à cet endroit.
- **Un verset peut y être plus petit** (jusqu'à trois quarts), s'il ne se coupe nulle part ailleurs : c'est une page de règle, pas une page de lecture.
- `python3 regles.py` relève les deux règles dans les 17 sourates. Il retrouve la liste du programme (`EVALUATIONS.md`, 4.1 bis), à un mot près : « yamna'oûna » (107:7) y est compté comme un noun sans voyelle, mais ce noun
  porte une fatha. Le total est de 52, dont 12 « clair », et non de 53 et 13. **Dit au pilote ; ce document n'est pas à nous.**

**Relu le 23/12 par un quatrième agent** : tous les cas étaient justes ; vingt-quatre remarques, suivies. La plus grave : la rangée « un égal, quelqu'un » d'Al-Ikhlâs. Les autres : trois lignes de mots qui faisaient une phrase par hasard ; aucun
exemple devant ي, devant ر, ni de « ou » long ; un surlignage qui débordait ; quatre phrases des notes de l'enseignant.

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
- **Les phrases sont en français et en anglais ; le poular attend** (pilote, 23/12). L'anglais est écrit directement en anglais, à partir du geste et de la source, jamais traduit (`anglais.py`). Les pages, les dessins, les paroles et leur
  lecture en lettres latines ne changent pas ; les deux mots écrits dans un dessin (« gauche », « droit ») changent, eux. Le sens de chaque parole a sa source : la traduction anglaise officielle du livret du cheikh Ibn Baz, celle de « Hisn
  al-Muslim », HadeethEnc, le Coran traduit par le centre Rowwad. `illustres.py` vérifie que les deux langues se suivent page à page ; l'essai refuse un mot français sur une page anglaise.
  **Relu le 23/12 par un second agent** : aucun geste ni aucun sens faux ; dix-neuf remarques, et quelques mots plus simples, presque tous suivis. Plusieurs ont aussi corrigé le français (la page de l'éternuement, « Âmîn » à voix haute ou basse, l'intention). **Le sens de chaque parole est sur la page « À relire par le directeur ».**

## Quelle page, à quelle séance

```
python3 plages.py                                          # après toute correction d'un livre de lecture, ou du programme
```

Les livres suivent les séances des 6 à 9 ans : une leçon du programme, une leçon du livre. Les plus grands vont plus vite, une séance prend une à trois leçons. Le programme les dit dans les mêmes mots : tout se relie donc sans rien décider.
Une révision du livre va à la première consolidation où toutes ses leçons ont été faites. Le jour où le programme donne son nom à une règle, la classe ouvre bien la page qui la nomme, à tout âge.

**Dès 10 ans, la révision des 28 lettres est à la dernière séance de l'étape 1** (pilote, sur délégation du directeur, 23/12/2026). Avant, le programme la mettait plus tôt, quand la classe n'avait pas encore appris toutes les lettres ; nos livres
l'y attendaient déjà, la liste des pages n'a donc pas changé. La colonne « Plage » du programme attend, elle, la relecture des « Voyelles ».

**À l'étape 4**, la classe ouvre le Coran aux grands mots, à la page de la sourate ; et, le jour où une règle reçoit son nom, sa page, à la fin de « Lire dans le Coran ».

## En images, pour la salle

```
NODE_PATH=/opt/node22/lib/node_modules node exporter.js <adresse de la page> <dossier> priere enfants [--femme] [--lecture] [--anglais]
```

Des images de 1200 sur 2040, et `livre.json`. **`000.png` est la page de garde** : elle n'a pas de numéro, et dit en une phrase ce qui est relu, ou ce qu'aucun enseignant n'a encore relu (pilote, 23/12). Quand c'est relu, la phrase se change
dans `outils/supports-vivants/moteur/garde.ts`, et nulle part ailleurs. Pour les livres de lecture et les livres illustrés, **l'application n'a pas une page à dessiner** : la salle montre déjà des images, et retient la page exacte de chaque classe.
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

`node outils/supports-vivants/essais/classe.js <adresse de la page>` ouvre les sept livres sur sept écrans : 1 463 pages de texte, 1 440 pages illustrées et 60 pages de garde (toutes les versions, dans les deux langues). Aucun mot coupé, rien qui se touche, le texte entier et dans l'ordre, aucune page qui finit là où l'on ne s'arrête pas ; pour les pages illustrées, un dessin assez grand et des lignes qui finissent au même endroit partout.

**Ce que cela ne prouve pas** : qu'un enfant de six ans lit bien à cette taille, sur son téléphone ; qu'il comprend un dessin du premier coup ; que les lignes et les gestes sont justes. Cela, c'est un enfant et un enseignant qui le diront.
