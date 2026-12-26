# Les pages de classe : comment elles sont faites

Des pages normales, que l'enseignant partage comme le Coran de l'application : sans jeu et sans son. Cinq livres : Juz 'Amma en grands mots, Apprendre à lire, Les ablutions, La prière, Les invocations quotidiennes.
Le cap et l'ordre : `docs/current/SUPPORTS-BIBLIOTHEQUE/LIRE-D-ABORD.md`. **Ce qui est décidé** (le directeur et le pilote, 23/12/2026) : `docs/current/SUPPORTS-BIBLIOTHEQUE/DECISIONS-2026-12-23.md`.
**La mise dans l'application** se fait sur la branche `claude/supports-bibliotheque`.

## Qui fait quoi

| Fichier | Ce que c'est |
| :--- | :--- |
| `lettres.json`, `voyelles.json`, `lecture.json`, `sourates.json` | **Les lignes du livre « Apprendre à lire »** : 400, 650, 225 et 162. Les trois premiers sont écrits à la main ; le dernier est copié du Mushaf par `sourates.py`. Les mêmes pour tous les âges, avec le même numéro. **À relire par un enseignant** |
| `illustres.json` (`illustres.py`, `anglais.py`) | **Les trois livres illustrés** : 14 pages pour les ablutions, 27 pour la prière, 19 pour les invocations. La prière et les invocations sont relues par le directeur (23/12/2026) ; les ablutions, pas encore. À part, sous `attente` : 19 pages pour l'adhân, l'iqâma et la prosternation de récitation, dans aucun livre avant sa relecture |
| `structure-<livre>.json`, `pages-davant.js` | **Le plan d'un livre illustré** (24/12/2026) : l'ouverture, l'annonce de chaque partie, sa révision, la pratique complète. Écrit à la main. Le second dit à l'application où se lit maintenant chaque page d'avant |
| `couts.py`, `couts.json` | **La part du sens** : ce que coûte une ligne, ou une page, qui finit sur chaque mot ; -1, jamais |
| `../supports-vivants/moteur/` | **Le dessin** : `feuilles.ts` (les bandes, le tableau, les pages illustrées), `dessin.ts` (les couleurs, les lettres, les cadres), `ligne.ts` (une ligne pleine d'un bord à l'autre), `composer.ts` (où finissent les lignes et les pages) |
| `livres/*.json` | **Le résultat** : pour chaque page, seulement des rangs de lignes et de mots, et une taille. Jamais un texte du Coran recopié. `longs-traits.json` : les lignes aux plus longs traits, à regarder. `attendent.json` : les lignes du Coran qui finissent encore sur un petit mot en attente, pour la page que relit le directeur |
| `grands_mots.py`, `lettres.py`, `voyelles.py`, `lecture.py`, `sourates.py`, `versets.py`, `regles.py` | **Les contrôles.** Chacun relit un livre et s'arrête s'il manque à une règle |
| `plages.py`, `livres/plages.json` | Quelles lignes de quel livre, à chaque séance, pour les quatre étapes et les quatre tranches d'âge, 312 séances |
| `points.py`, `points.json` | La place des points ronds de chaque lettre et de chaque syllabe, mesurée sur une image. La police n'est ni ouverte ni modifiée |
| `livres-application.js`, `decrire.js`, `redessiner.js` | **Les livres pour l'application** : chaque page en quelques milliers d'ordres simples (un mot, un trait, un fond), sans image. Le dernier la redessine et la compare à l'original |
| `a-dire.py` | La feuille « À dire » de l'enseignant, pour l'application |
| `exporter.js` | Des pages en images, pour une vidéo ou un document |

| Pages | 6 à 13 ans | 14 à 17 ans | Adultes |
| :--- | ---: | ---: | ---: |
| Juz 'Amma en grands mots | 139 | 113 | 75 |
| Les lettres (tout l'alphabet, puis 24 séances) | 55 | 55 | 30 |
| Lire avec les voyelles (fermé) | 129 | 126 | 86 |
| Lire dans le Coran | 51 | 46 | 36 |
| Les sourates courtes | 40 | 36 | 29 |

## Refaire les livres

Dans cet ordre, après toute correction d'une ligne, d'une parole ou d'une règle :

```
cd outils/supports-classe
python3 sourates.py ecrire
python3 couts.py ../.. couts.json
python3 sourates.py marques livres/marques.json
cd ../supports-vivants && node page/composer.mjs                  # npm ci d'abord ; écrit ../supports-classe/livres
cd ../supports-classe
<python avec Pillow, numpy et scipy> points.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf points.json lettres.json voyelles.json lecture.json sourates.json      # la place des points, et chaque rangée d'un verset
python3 grands_mots.py ../.. livres && python3 lettres.py controler lettres.json && python3 voyelles.py controler voyelles.json points.json
python3 lecture.py controler lecture.json points.json && python3 sourates.py controler points.json && python3 versets.py controler && python3 plages.py
cd ../supports-vivants && node essais/traits.mjs                  # chaque mot du Mushaf entier : aucun trait n'est possible ailleurs qu'entre deux lettres
node page/construire.mjs …                                        # la page d'essai (LISEZ-MOI.md de ce dossier)
node essais/classe.js <adresse de la page>                        # relit chaque page telle qu'elle est dessinée
node essais/structure.js <adresse de la page>                    # les pages ajoutées aux livres illustrés : rien de plus que ce qui est relu
cd ../supports-classe
node livres-application.js <adresse de la page> <application>/web/livres --fermees voyelles --catalogue <application>/lib/core/livres_classe/catalogue_classe.g.dart
node pages-davant.js <application>/lib/core/livres_classe/catalogue_classe.g.dart      # puis `dart format` sur le même fichier
python3 -I a-dire.py ../../docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md <application> --fermees voyelles
```

`livres-application.js … --verifier <dossier> --pas 17` redessine une page sur dix-sept avec les seuls ordres de l'application, et compte les points qui changent : 0,04 % au plus pour le Coran, 0,56 % ailleurs (la forme d'un titre).

## La forme des pages (directeur, 23/12/2026, 23 h 30, sur trois images)

- **Les bandes**, pour tout texte du Coran, la prière, les invocations, les ablutions : un bandeau violet, puis une bande arrondie par ligne. Dans le Coran, la couleur change avec le verset (lilas, crème).
- **L'en-tête d'une sourate et le numéro d'un verset ont le dessin retenu pour le Moushaf** (directeur, 24/12/2026 : « le conteneur du nom doit avoir la même largeur pour toutes les sourates avec n'importe quel nom » ; pilote, le même jour : « en-tête de largeur unique, rosace »).
  Le nom est dans un médaillon d'une seule largeur, entre deux filets et les deux portes de la marque (`enTete`) ; le numéro, dans une rosace à huit lobes (`rosace`), à la place exacte du cercle d'avant : aucun mot n'a bougé. Les cotes sont celles de `cadre_ornement.dart` et de
  `rosace_verset.dart`. Le bandeau reste violet : c'est la page que le directeur a choisie. Le numéro de la page garde son cercle.
- **Le tableau**, pour les lettres, les syllabes et les mots seuls : un cadre violet, le titre, une ligne par rangée, son numéro au bord.
- **Trois tailles**, une par âge. Le Coran : 133, 110 et 90 pour une page large de 1000, à quelques centièmes près. **Sur une page, toutes les lignes ont la même taille** ; d'une page à la suivante,
  elle peut changer d'un rien, pour que les lignes se remplissent sans longs traits.
- **Clair et sombre** : les couleurs sont des rôles (`COULEURS`, dans `dessin.ts`), avec une valeur pour chaque thème.
- **La page d'An-Naba' que le directeur a choisie est gardée telle quelle** (`CHOISIES`, dans `composer.ts`).

## Des lignes pleines, sans déformer un mot

Le directeur, 23/12/2026, 21 h 49 et 21 h 56 : « toutes lignes aient la même longueur partout tout le temps mais sans déformer les mots » ; « Voici l'alignement que j'attends pour tous, y compris le coran ».

1. **Deux moyens seulement** : l'espace entre les mots, et le trait entre deux lettres qui se lient. Les traits se posent au dessin ; le texte gardé n'en a aucun, et il est comparé au Mushaf, signe pour signe.
2. **Un trait n'est jamais plus long que deux lettres** (pilote, 24/12/2026) : trois traits de la police du Mushaf, deux dans l'écriture courante. S'il en faut plus, ils se partagent entre plusieurs liaisons, et l'espace fait le reste.
3. **Un trait est toujours entre deux lettres du même mot.** Jamais devant un signe de prosternation, une marque de pause ou un numéro : le 24/12/2026, au verset 84:21, à la taille des adultes, deux traits allaient de la dernière lettre au signe
   de prosternation (trouvé par le pilote ; 27:26 aurait eu le même défaut). **Jamais** non plus après une lettre qui ne se lie pas, dans le nom d'Allah, entre lâm et alif, **entre une lettre qui porte un tanwîn et son alif**, dans un mot de deux lettres, près d'une petite lettre, après kâf, ni devant jîm, hâ et khâ
   (elles se dessinent sous la lettre d'avant).
4. **D'abord, on coupe ailleurs** : un mot monte ou descend, pour que chaque ligne ait trois mots.
5. **La dernière ligne d'une sourate peut rester au milieu**, sans aucun trait, comme dans un Mushaf imprimé ; dans un livre de lecture, la dernière rangée d'un verset aussi. Une parole de deux ou trois
   mots courts aussi (« Bismillâh ») : écrite plus grande, ses mots à une distance de lecture. Et « Allâhou-s-samad » (112:2), quand il a sa ligne : deux mots, dont le nom d'Allah, qui ne s'allonge pas (`auMilieu`, dans `feuilles.ts`). Ce sont les seules lignes qui ne sont pas pleines.
6. **Rien ne sort de sa bande** : quand un signe est très haut (une voyelle sur une hamza, un signe d'arrêt), toutes les lignes de la page descendent un peu (`assiette`, dans `dessin.ts`).
7. Les quinze lignes que le pilote a renvoyées le 24/12, avant et après : `docs/current/SUPPORTS-BIBLIOTHEQUE/images/lignes-aux-longs-traits.webp` et `lignes-aux-longs-traits-apres.webp`.
8. **« Un trait plus long ne change pas la lecture »** : écrit une fois, au bas de la première page du livre, et dans la feuille de l'enseignant.

## Deux écritures arabes

- **L'écriture du Mushaf** (UthmanicHafs), au signe près, pour tout texte du Coran : le ي en fin de mot y est sans points.
- **L'écriture courante** (UthmanTahaNaskh, l'autre police arabe de l'application), pour la prière, les ablutions, les invocations et le nom des règles : le ي en fin de mot porte ses deux points. Nos syllabes gardent leurs points ronds, et le ي
  final reçoit les siens (`points.py`).
- Pilote, 24/12/2026 : « Hors du Coran, le ي final s'écrit avec ses deux points, comme dans l'écriture courante que l'enfant apprend dans “Les lettres”. » **L'essai refuse un ي final sans points hors du Coran.** Deux invocations sont des versets
  (17:24 et 20:114) : elles gardent l'écriture du Mushaf, et `illustres.py` les compare au verset.
- **« Dans le Mushaf, le ي en fin de mot s'écrit sans points »** : écrit à la première page de « Lire dans le Coran », et, dans « Les voyelles », là où un mot du Mushaf finit ainsi pour la première fois.

## Où l'on coupe

1. Une sourate commence en haut d'une page. Les versets se suivent sur la ligne, comme dans le Mushaf.
2. **Une page finit avec un verset**, ou à un signe de pause imprimé dans le Mushaf (« jim » ۚ : on s'arrête ou on continue ; « sala » ۖ : on peut s'arrêter, continuer est mieux ; « qala » ۗ : s'arrêter est mieux) ; jamais sur les deux premiers mots d'un verset (« Non ! », 89:21). Quatre pages en
   tout finissent dans un verset, chez les enfants : 78:38, 85:9, 89:23 et 98:8. **À faire relire par un enseignant.**
3. **Une ligne ne finit pas n'importe où non plus** : une fin de ligne n'est pas un arrêt, mais un élève y reprend son souffle. Jamais sur un « ne … pas », sur un « n'est-ce pas… ? » (95:8), jamais devant un « sauf » (ni devant le « lammâ » de 86:4, qui veut dire « sauf que »), jamais là où la ligne suivante, lue seule, dirait le
   contraire du verset (« un égal, quelqu'un », 112:4) : `pas`, `coupes`, `separe` et `RENVERSE`, dans `versets.py`.
   Ajoutés le 24/12/2026, après la relecture de la quatrième partie : « Abî Lahab » ne se coupe jamais (« que périssent les deux mains de mon père », 111:1) ; « wa lâ ana » et « wa lâ antoum » restent avec « adorateur » (109:3 à 5) ;
   « personne », quand il est le sujet, reste avec son verbe (89:25, 89:26, 90:5, 90:7) ; 92:19 va à la ligne après « auprès de lui » ; et une ligne ne commence pas par le nom d'Allah quand son lam est fin dans le verset (110:2).
   **Un petit mot qui attend la suite va sur la ligne d'après** (« de », « que », « comment », « dans », « certes, il »), sauf si la ligne y perd son bord à bord, garde un trou, ou se réduit à un mot (`ATTENTE` dans `couts.py`, `TROU` et `SEUL`
   dans `composer.ts` ; pilote, 24/12/2026). Il en reste 10 chez les enfants, 3 chez les adolescents, 1 chez les adultes ; avec la même liste de mots, il y en avait 26, 15 et 11. Ils sont sur la page que relit le directeur, un par un, avec la raison.
   Quand un verset nié est trop long, la ligne finit sur le « sauf » lui-même : l'élève entend que la suite vient. Les paroles de la prière et des invocations, déjà relues, n'ont pas bougé. 98:4 tient sur une page (décision du directeur), sa négation et son « sauf » sur deux lignes, chez les enfants et les adolescents.
4. Aucune page ne finit sur « Malheur à ceux qui prient » (107:4), sur « l'homme est certes en perdition » (103:2) ni sur « au plus bas des bas » (95:5) sans la suite ; aucune ne finit sur « quant à celui qui… » sans son « alors… » (79:37, 80:5, 84:7, 92:5, 101:6 ; `sans_reponse`, dans `grands_mots.py`). Quand c'est possible, aucune ne finit juste avant « sauf… » ou « ceux qui… ».
   **« Quand… » et les serments** (relecture du pilote, 24/12/2026) : une page ne finit pas entre un « quand » et sa réponse, ni au milieu d'une suite de serments (`SUSPENS`, dans `grands_mots.py` : 79:34 à 37, 80:33 à 37, 81:15 à 19, 82:1 à 5, 84:16 à 19, 96:9 à 14…). Deux suites sont trop longues pour une page : 81:1 à 14, coupée après le verset 6, aux trois tailles ; 91:1 à 9, coupée après le verset 5, chez les enfants et les adolescents. Le contrôle les écrit dans `livres/suspens.json`, pour la page que relit le directeur : on n'écrit jamais « aucune condition sans réponse ». Chez les enfants, quelques pages d'An-Nâzi'ât et d'At-Takwîr s'écrivent un peu plus petit pour y arriver (`DEPUIS`, dans `composer.ts`).
   Pour cela, quatre sourates s'écrivent un peu plus petit chez les enfants (`TAILLES`, dans `composer.ts`) : Al-Kâfirûn tient sur une page, un verset par ligne ; Al-Masad sur une page ; At-Tîn ne laisse aucun « sauf » au bout d'une ligne ; **Al-Ikhlâs a un verset par ligne** (`UN_PAR_LIGNE`) :
   « ahad » n'est plus seul sur la dernière, et 112:4 ne se coupe pas. Al-'Asr tient sur une page à une taille ordinaire. Chez les adultes, Al-Kawthar est un peu plus grande : un verset par ligne.
5. Là où le cheikh al-Minshâwî reprend son souffle dans un long verset, une fin de ligne est un peu meilleure.

`grands_mots.py` et `essais/classe.js` refusent une page qui manque à ces règles : le premier relit les rangs, le second relit la page dessinée. **L'application relit à son tour les fichiers qu'elle sert**, avec ses propres règles
(`test/core/livres_classe/texte_et_traits_test.dart`, branche `claude/supports-bibliotheque`). Écrit à part, ce troisième contrôle a trouvé deux coupes que les deux autres laissaient passer (86:4 et 95:8, chez les adolescents) et, chez les enfants, quinze petits mots que la liste oubliait.
**Sans le Mushaf, `versets.py` échoue** ; il ne dit plus « tout passe » avec 0 verset.

## La règle des morceaux de versets (pilote, 23/12/2026)

« C'est le risque le plus grave de tout ce chantier : un morceau de verset qui dit autre chose que le Coran. » Elle vaut pour tous les livres de lecture, dès l'écriture.

```
python3 versets.py controler                              # après toute correction d'un livre de lecture
```

1. **Un verset entier, ou une phrase coupée à un signe d'arrêt du Mushaf** (du début du verset ou d'un signe d'arrêt, jusqu'à la fin du verset ou à un signe d'arrêt). La page l'écrit d'un trait, sur un fond de couleur.
2. **Tout le reste, ce sont des mots**, jamais une phrase : la page les range dans un tableau, une case par mot, pour qu'on les lise un par un.
3. **Des mots ne séparent jamais un « ne … pas », un « sauf », un « si » ou une question de ce qu'ils portent.** Le programme refuse ces petits mots dans le morceau ou juste avant lui. S'il en trouve un plus haut dans la même
   phrase, il demande une relecture à la main, et la raison s'écrit dans `versets.py` (`PORTE`, `LOIN`).
4. **Un verset entier peut, lui aussi, attendre celui d'avant** (« sauf… », « ceux qui… »), ou rapporter une parole sans dire de qui. Le programme le demande alors juste derrière le verset qu'il attend, ou relu à la main, avec la
   raison (`ENTIERS`). Ajouté à l'étape 3.
5. **Une ligne de mots pris à des endroits différents ne ressemble jamais à un verset** : ni un verset avec un mot changé, ni un verset avec un mot sauté. Le programme refuse les deux. Il ne voit pas une phrase née par hasard
   (« yuhibbûna » puis « rabbanâ » se lisait « ils aiment notre Seigneur ») : ces lignes se relisent à la main.
6. **Chaque mot est pris dans le Mushaf de l'application, au signe près**, et le programme note où chaque morceau commence et finit.
7. **Tous les « mots » pris dans un verset vont sur la page « À relire par le directeur »**, avec leur verset : lui seul dit si le sens tient.
8. **Aucun exercice ne lit une sourate à rebours** : deux versets d'une même sourate gardent l'ordre du Mushaf sur une page (pilote, 24/12/2026).
9. **Deux lignes voisines, de deux sourates, ne mettent jamais une menace contre une louange**, une adoration, un don ou une demande à Allah (pilote, 24/12/2026 : « sépare-les par une autre ligne » ; 111:3 suivait 1:5). Et un verset qui dit seulement « il », pour un homme, ne suit pas une ligne
   qui parle d'Allah. `voisines`, dans `versets.py` : les menaces, les louanges et les versets « il » y sont nommés un par un ; un verset nouveau qui porte un mot de menace doit y être rangé, sinon le programme s'arrête. Il relit aussi « Les voyelles », partie fermée.

**Passée sur les trois livres le 23/12.** Les lettres : aucun morceau de verset. « Lire dans le Coran », les deux pages de règle comprises : 139 versets entiers, 51 phrases, aucun groupe de mots pris dans un verset. Les voyelles : 35 versets entiers, 30 phrases, 190 groupes de mots, 102 lignes de mots sans suite. 159 lignes ont été refaites ce jour-là. La règle
a trouvé ce que deux relectures avaient laissé : « yakûnu lî », dont le verset dit « comment serait-il pour moi ? » (3:40) ; « iyyâhu ta'budûn », dont le verset dit « si c'est Lui que vous adorez » (2:172) ; « yablugha majma'a », presque
« ablugha majma'a » (18:60) ; « na'budu nasta'în », qui sautait « wa iyyâka » (1:5).

## Le livre des lettres

```
python3 lettres.py controler lettres.json                 # à lancer après toute correction
<python avec Pillow, numpy et scipy> points.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf points.json lettres.json voyelles.json lecture.json
```

**La première page montre tout l'alphabet** : les 28 lettres, chacune avec ses trois formes (le directeur, 23/12, 21 h 52 et 23 h 30). Elle ne compte pas comme une leçon.

**Il se corrige à la main dans `lettres.json`, il ne se recompose plus** : l'enseignant dira « ligne 3 », et ce numéro doit rester. `composer` a servi une seule fois, pour la première version.

Ce que le contrôle vérifie : l'ordre des séances est celui de `PROGRAMME-SEANCE-PAR-SEANCE.md` ; aucune lettre n'apparaît avant sa leçon ; chaque lettre neuve revient au moins sept fois et à toutes les places ; les deux
dernières lignes d'une leçon sont des lettres d'avant ; les vingt-huit formes sont complètes ; aucune ligne ne revient deux fois ; **aucune suite de lettres ne forme un mot gênant**, à l'œil ou à l'oreille.

**Relu le 23/12 par un second agent, lettre par lettre et à voix haute** : treize suites sonnaient mal dans un dialecte (khâ puis râ, nûn puis kâf…). Elles sont remplacées, et le programme les refuse. Il a aussi trouvé ce
qui manquait : ghayn près de râ (l'élève francophone les confond), hâ près de ḥâ, qâf près de la hamza, et les six lettres qui ne s'attachent pas à la suivante. **Un enseignant doit encore le relire**, un hassanophone aussi.

Ce que l'enseignant dit, sans rien changer aux pages, pour ce livre et les deux suivants : `docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md`.

## Le livre des voyelles

```
python3 voyelles.py controler voyelles.json points.json    # à lancer après toute correction
```

**Il se corrige à la main dans `voyelles.json`.** Un mot ou une syllabe jamais écrits avant demandent d'abord une mesure (`points.py`, plus haut) ; le contrôle le dit.

- **« =mot » : un mot pris dans le Mushaf de l'application, au signe près.** Le programme refuse un mot qui n'y est pas. Le reste, ce sont nos syllabes : une lettre et sa voyelle, une syllabe fermée, un mot coupé en morceaux.
- **Deux sortes de points.** Nos syllabes ont des points ronds (directeur, 22/12) ; un mot du Mushaf garde ses losanges, parce qu'on ne touche pas à son écriture. L'élève passe ainsi, sans rupture, du livre au Mushaf.
- **Quinze lignes par séance**, toujours : d'abord ce qui est neuf, seul ; puis à côté de ce qu'on confond ; puis dans des mots ; à la fin, une ou deux lignes d'avant. La leçon 28 prend une ligne à chaque leçon :
  **sa ligne 14 vient de la leçon 14**, on sait donc où revenir. La révision 14, celle du petit bilan, n'a que des lignes jamais lues, rangées comme les objectifs de l'étape (2.1 à 2.5).
- **Dès qu'il sait lire assez, l'élève lit de vraies phrases du Coran**, sur fond lilas : « lam yalid wa lam yûlad », « a lam nashrah laka sadrak », « iyyâka na'budu wa iyyâka nasta'în ». Le reste, ce sont des mots, à lire un par un.
- **Ce qu'on n'y trouve pas** : le nom d'Allah (son lam s'apprend à l'étape 3), un nom de prophète, l'alif de liaison, le ta marbouta, les petites lettres du Mushaf, une fusion entre deux lettres. Une seule exception, voulue par le
  programme : « mâliki », avec son petit alif, à la leçon 14.
- **Le ya** a ses deux points dans toutes nos syllabes, à la fin aussi ; dans un mot du Mushaf, il n'en a pas à la fin (pilote, 24/12/2026). Les leçons 9 et 12 montrent les deux, et la page le dit.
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

**Un enseignant doit encore le relire**, et une oreille wolof, poular et hassanophone. **Il reste fermé dans l'application** tant que le directeur n'a pas relu ses 160 groupes de mots.

## Le livre « Lire dans le Coran »

```
python3 lecture.py controler lecture.json points.json         # à lancer après toute correction, en dernier
```

La troisième partie du livre : les séances 1 à 15 de l'étape 3. Ensuite viennent les sourates courtes. **Il se corrige à la main dans `lecture.json`.**

- **Presque tout est un vrai verset** : 123 versets entiers et 48 phrases, qui finissent toutes avec leur verset. Les 54 autres lignes sont des mots seuls ou des syllabes, dans les premières leçons. Aucun groupe de mots n'est pris dans un verset.
- **Rien avant sa leçon** : l'article (1), l'alif de liaison (2), les petites lettres (3), les signes (4), l'arrêt (5 et 6), le nom d'Allah (7 et 8). Une fusion entre deux lettres attend l'étape 4 : aucun de ces versets n'en a. Avant la
  leçon 5, aucun ne finit par un tanwin : l'élève ne sait pas encore s'y arrêter.
- **Un long verset prend deux à cinq rangées, et garde un seul numéro de ligne.** Une fin de rangée n'est pas un arrêt, mais un enfant y reprend son souffle : ce qu'il vient de lire, et ce qu'il va lire, ne doivent pas dire autre chose que le
  Coran. Les endroits sont choisis à la main (`COUPES`), et le programme refuse les mauvais (`mal_coupe`) : sur un « ne … pas », un « si », un petit mot qui attend ; devant un « sauf » ; devant « mâ » (« ce que », ou « ne … pas » ?) ; devant le
  nom d'Allah (son lam changerait) ; devant un verbe en ٱ (l'élève ne sait pas le commencer) ; devant un « la » qui affirme (« la-fî », « la-houwa » : allongé, il dirait « pas »). Une rangée n'est jamais faite du seul « wa-llâhou » : arrêtée là,
  elle dit le serment.
- **Des rangées pleines, et le moins possible.** Les versets d'une leçon ont à peu près la même taille ; chacun s'en écarte un peu quand il tient alors d'un trait, ou quand ses rangées se remplissent mieux. Un verset lu d'un trait vaut mieux
  qu'un mot un peu plus grand. Jamais deux petits mots seuls aux deux bouts d'une longue bande.
- **Trois endroits ajoutés le 24/12**, avec l'accord du pilote, pour que les rangées soient pleines : 19:96 après quatre mots et après six, 16:98 après quatre. Trois autres étaient prévus (54:49, 55:6, 26:79) : ces versets tiennent
  maintenant d'un trait.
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

## « Les sourates courtes »

```
python3 sourates.py ecrire                                   # écrit sourates.json : chaque verset copié du Mushaf ; les deux pages de règle restent comme elles sont
python3 sourates.py marques livres/marques.json              # ce que les pages surlignent, dans cette partie et dans « Lire dans le Coran »
python3 sourates.py controler points.json                    # relit les règles ci-dessous, sans rien savoir de la façon dont la partie est écrite
```

La quatrième et dernière partie d'« Apprendre à lire » : l'étape 4 du programme. L'élève sait lire ; il apprend par cœur les treize sourates d'Al-Masad (111) à Az-Zalzalah (99), en quatorze leçons et sept révisions, dans l'ordre de
`PROGRAMME-SEANCE-PAR-SEANCE.md`. **Aucun mot n'est tapé ici.**

- **La page d'une sourate est celle de « Juz 'Amma en grands mots », ligne pour ligne.** On apprend par cœur avec ses yeux aussi : un verset est à la même place dans les deux livres. Al-'Âdiyât s'apprend en deux leçons ; son verset 7 ouvre donc
  une page, dans les deux livres (`OUVRE`, dans `moteur/composer.ts`).
- **La première page montre les dix-sept sourates** des bases, dans l'ordre où on les apprend : l'enseignant en montre une, l'élève la récite. On y revient à la dernière séance.
- **Un fond de couleur, derrière les lettres, montre où s'entendent les deux dernières règles** : le noun sans voyelle et le tanwin, l'allongement long. Une couleur chacune, dite au bas de la page. Les 42 et 18 endroits que relève `regles.py`,
  ni plus ni moins. Rien d'autre n'est en couleur.
- **Une révision par semaine** : des versets entiers, les sourates mélangées. L'élève lit le verset, puis récite la suite. Deux versets d'une même sourate gardent l'ordre du Mushaf (`versets.py`, règle 6). Le programme refuse un verset qui se lirait à deux endroits des dix-sept sourates, un verset qui finit sa sourate, une sourate pas
  encore apprise, et une page où la suite serait écrite. Un verset ne porte jamais le numéro juste après celui de la ligne d'avant : on croirait une suite. Deux lignes qui se suivent ne sont jamais de la même sourate. La dernière révision a une ligne par sourate.
- **« Malheur à ceux qui prient » (107:4)** : c'est la fin d'un verset, on peut s'y arrêter ; mais on continue toujours, parce que le verset 5 dit de qui l'on parle ([le cheikh Ibn 'Uthaymîn](https://al-fatawa.com/fatwa/41082) ; les avis des savants
  sur l'arrêt à cet endroit : [islamweb, 114662](https://islamweb.net/ar/fatwa/114662)). Aucune page ne finit là, et la feuille de l'enseignant le dit.

### Les deux pages de règle (pilote, 23/12/2026, 19 h 51)

L'étape 4 nomme les deux dernières règles des bases : les allongements longs, le jour d'Al-Kâfirûn (`N9`, 11 lignes) ; le noun sans voyelle et le tanwin, le jour d'Al-Fîl (`N8`, 15 lignes). La page de la première suit Al-Kâfirûn, celle de
la seconde suit Al-Fîl.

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
- **La virgule arabe ne s'affiche jamais** : elle n'est pas de la parole. Une ligne finit de préférence à cet endroit.
- Chaque page de la prière porte, dans le programme, le numéro du point du livret du cheikh Ibn Baz qu'elle suit.
- Les dessins sont dans `outils/supports-vivants/supports/classe/`, la mise en page dans `moteur/feuilles.ts`.
- **Deux versions partout, ablutions comprises** (pilote, 23/12) : une fille ne voit jamais une tête d'homme. Elle garde son voile ; à la page de la tête, elle l'a baissé, et ses cheveux ne sont pas dessinés : on voit la
  place à mouiller, en bleu.
- **Selon l'âge** : la parole est plus ou moins grande, l'homme devient un garçon (sans barbe), la femme une fille ; la lecture en lettres latines et le sens sont cachés aux enfants et aux adolescents, visibles pour les adultes. Le reste est le même.
- **La formule ﷺ** vient de `UthmanTahaNaskh`, comme les paroles : la police du français ne l'a pas.
- **Relus le 23/12 par un second agent** : 36 remarques sur les gestes, les dessins et les phrases, corrigées le même jour (les mains sur la poitrine, les pieds dans l'assise, l'index seul, la main droite pour l'eau, les
  pieds couverts d'une femme…). **Un enseignant doit encore les relire.**
- **Les phrases sont en français et en anglais ; le poular attend** (pilote, 23/12). L'anglais est écrit directement en anglais, à partir du geste et de la source, jamais traduit (`anglais.py`). Les pages, les dessins, les paroles et leur
  lecture en lettres latines ne changent pas ; les deux mots écrits dans un dessin (« gauche », « droit ») changent, eux. Le sens de chaque parole a sa source : la traduction anglaise officielle du livret du cheikh Ibn Baz, celle de « Hisn
  al-Muslim », HadeethEnc, le Coran traduit par le centre Rowwad. `illustres.py` vérifie que les deux langues se suivent page à page ; l'essai refuse un mot français sur une page anglaise.
  **Relu le 23/12 par un second agent** : aucun geste ni aucun sens faux ; dix-neuf remarques, et quelques mots plus simples, presque tous suivis. Plusieurs ont aussi corrigé le français (la page de l'éternuement, « Âmîn » à voix haute ou basse, l'intention). **Le sens de chaque parole est sur la page « À relire par le directeur ».**

### Le plan d'un livre illustré (directeur, 24/12/2026)

« Annonce les chapitres à la fin de chaque partie, de chaque chapitre. Donne une page de début qui annonce, qui montre, qui résume, qui donne des consignes à l'élève et à l'enseignant, bien joli. Et à la fin de chaque chapitre, il y a des révisions. »

- **Un fichier par livre, `structure-<livre>.json`** : de quelle page à quelle page va chaque partie, les phrases des pages ajoutées, ce que reprend chaque révision. Un livre sans ce fichier reste comme il est.
- **Les pages d'avant ne changent pas** : même dessin, mêmes mots, même ordre. Seul leur numéro change. `illustres.json` n'est pas touché.
- **Un dessin peut être montré dans le désordre ; une parole, jamais.** Elle est entière et à sa place, ou cachée (« ? »), et l'élève la dit. Elle est nommée dans le fichier, jamais écrite : la page la prend dans `illustres.json`. Un verset n'entre
  dans aucune révision.
- **Aucune phrase ajoutée ne dit une règle nouvelle** : seulement ce qu'une page du livre dit déjà. Ce qui manque de fond attend le directeur : `docs/current/SUPPORTS-BIBLIOTHEQUE/`.
- **Tout se fait à voix haute ou avec les mains** : ni case à cocher, ni rond vide, rien qui ressemble à un bouton.
- **L'anglais est écrit, il n'est pas servi** : il attend sa relecture, comme celui des autres pages (`--langues fr`).
- **Les places gardées** : `avant` dit combien de pages le livre avait, et l'empreinte de ses fichiers d'alors. `pages-davant.js` en tire `pagesDAvant`, à la fin du catalogue : pour chaque ancienne page, la page d'aujourd'hui. `test/core/livres_classe/pages_d_avant_test.dart` la relit sur les fichiers servis.
- `essais/structure.js` relit chaque page ajoutée, aux trois tailles, dans les deux dessins, avec et sans la lecture, dans les deux langues.

## Quelle page, à quelle séance

```
python3 plages.py                                          # après toute correction d'un livre de lecture, ou du programme
```

Une page se compte ici depuis le début de sa partie (les lettres, les voyelles, « Lire dans le Coran », les sourates courtes). Dans l'application, les pages d'« Apprendre à lire » se comptent du début à la fin du livre.

Les livres suivent les séances des 6 à 9 ans : une leçon du programme, une leçon du livre. Les plus grands vont plus vite, une séance prend une à trois leçons. Le programme les dit dans les mêmes mots : tout se relie donc sans rien décider.
Une révision du livre va à la première consolidation où toutes ses leçons ont été faites. Le jour où le programme donne son nom à une règle, la classe ouvre bien la page qui la nomme, à tout âge.

**Dès 10 ans, la révision des 28 lettres est à la dernière séance de l'étape 1** (pilote, sur délégation du directeur, 23/12/2026). Avant, le programme la mettait plus tôt, quand la classe n'avait pas encore appris toutes les lettres ; nos livres
l'y attendaient déjà, la liste des pages n'a donc pas changé. La colonne « Plage » du programme attend, elle, la relecture des « Voyelles ».

**À l'étape 4**, la classe ouvre « Les sourates courtes », à la page de la leçon ; à la consolidation, la page de la révision ; et, le jour où une règle reçoit son nom, sa page. Les mêmes versets sont à la même place dans « Juz 'Amma en grands mots ».

## Des pages en images

```
NODE_PATH=/opt/node22/lib/node_modules node exporter.js <adresse de la page> <dossier> coran:enfants:3 lettres:enfants:1 invocations:enfants:9:lire
```

1200 sur 2040, en webp : pour une vidéo, un document, une relecture. L'application, elle, ne reçoit pas d'image.

**La page de garde**, sur la page d'essai seulement, dit en une phrase ce qui est relu, ou ce qu'aucun enseignant n'a encore relu (pilote, 23/12). Quand c'est relu, la phrase se change dans `outils/supports-vivants/moteur/garde.ts`, et nulle part ailleurs.

## Contrôler

`node outils/supports-vivants/essais/classe.js <adresse de la page>` relit chaque page telle qu'elle est dessinée : chaque mot du Coran, dans l'ordre et au signe près ; chaque verset fermé par son numéro ; des lignes d'un bord à l'autre, sans trait
trop long ; aucun ي final sans points hors du Coran ; rien qui se touche ; chaque page des livres illustrés, dans les deux langues, avec un dessin assez grand.

**Ce que cela ne prouve pas** : qu'un enfant de six ans lit bien à cette taille, sur son téléphone ; qu'il comprend un dessin du premier coup ; que les lignes et les gestes sont justes. Cela, c'est un enfant et un enseignant qui le diront.
