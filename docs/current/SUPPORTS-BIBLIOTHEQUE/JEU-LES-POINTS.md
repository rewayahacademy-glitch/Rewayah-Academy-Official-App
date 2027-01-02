# Le jeu « Les points »

État : **en ligne** depuis le 26/12/2026, 6 h 37 (#1201). C'est le premier vrai jeu de l'application. Il s'ouvre depuis le livre « Apprendre à lire » (#1115).

**Ce qui n'est pas prouvé** : personne n'y a joué sur un vrai téléphone ni une vraie tablette ; sa fluidité sur un appareil modeste est inconnue ; ses phrases et les noms des lettres ont été relus par l'agent le 02/01/2027, pas par un enseignant.

Directeur, 24/12/2026 : chaque support « en texte et en version jouée » ; « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas adaptés […] surtout pour les tablettes […] rien ne doit déborder ». Pilote, 24/12/2026 : « UN premier jeu, vrai, dans l'application, sur « Apprendre à lire » (les lettres), repris de la maquette que le directeur a vue, pas inventé. »

## Où il est

**Depuis le 31/12/2026, ce jeu est celui de deux leçons** : « Tout l'alphabet » et « Les lettres qui se ressemblent ». Les autres leçons du chapitre ont le leur, et Bilal et Khadija y ont leur voix : `JOUER-LE-CHAPITRE-1.md`.

Dans « Apprendre à lire », partie « Les lettres », la barre du bas porte **« Jouer »**. Un toucher ouvre le jeu de la leçon qu'on lit ; « Revenir au livre » ramène à la même page. L'ouverture du livre, l'annonce et la fin d'un chapitre n'ont pas de jeu : le bouton n'y est pas. Ailleurs (les trois autres parties, les autres livres), il n'y a pas de jeu, et la barre du bas ne change pas. Qui peut ouvrir le livre peut jouer ; un livre fermé ferme aussi son jeu.

Ouvert depuis le livre, le jeu se pose par-dessus : recharger la page du navigateur ramène au livre, à la même page.

Il ne se joue pas dans la salle : l'enseignant y partage les pages du livre.

## Ce qui s'y passe

Trois lettres de la leçon, avec leurs points. Les points s'en vont. On les remet.

| Âge choisi dans le livre | L'histoire |
|---|---|
| 6 à 13 ans | Bilal éternue, les points s'envolent. Une main montre, l'enfant fait une lettre à la fois. Bilal éternue encore : cette fois, sans aide. À la fin, un phare : une fenêtre allumée par lettre remise du premier coup |
| 14 à 17 ans | Khadija enlève les points et le met au défi. Il les remet de mémoire |
| Adulte | On montre, on enlève, on remet. Vouvoiement |

- **Une erreur se corrige.** La lettre fait non de la tête, une phrase dit quoi regarder (« dessus, ou dessous ? »), le point rentre à sa place. À la deuxième erreur, la main montre, même quand il ne reste qu'un point à poser. Jamais de rouge, jamais de croix, jamais « raté ».
- **Un point ne compte que s'il touche la lettre, ou la place éclairée de ses points.** Lâché plus loin, il revient sans un mot, et rien n'est noté. Si c'est le doigt qui touche la bonne place et le point qui est un peu au-dessus, il se pose (pilote, 26/12/2026).
- **À la fin, on dit ce qui est vrai** : « Deux fenêtres allumées. Rejoue pour allumer la troisième. » Une lettre qui a demandé de l'aide porte « À renforcer », le mot des bilans de l'académie.
- **Dans le phare, chaque lettre est entière, ses points compris** : la plus haute des trois donne sa taille aux deux autres. Ghayn y perdait son point et se lisait « 'ayn » (vu par le pilote le 26/12/2026) ; un essai mesure maintenant les 28 lettres sur l'image, fenêtre allumée et fenêtre éteinte.
- **Une erreur pendant qu'on lui montre ne compte pas.**
- **Ni chronomètre, ni points gagnés, ni classement, ni musique.**
- **Aucune invocation, aucun nom d'Allah dans le jeu** (pilote, 24/12/2026, 11 h 33 UTC : pas dans un jeu sans les mots datés du directeur ; l'éternuement suffit à l'histoire). Un essai relit toutes les phrases des trois langues. La question est sur la page que relit le directeur ; s'il le veut, les paroles reviennent.
- **Le son, depuis le 31/12/2026** : Bilal et Khadija disent leurs phrases françaises ; le nom des lettres est dit par une vraie voix humaine (Rima Bitar). « Couper le son » est en haut à droite.
- **Rien n'est gardé** de la partie, ni sur l'appareil ni sur le serveur : la progression est un lot à part, et l'écran n'en parle pas.

## Quelles lettres

Treize jeux, sur le nouveau plan d'« Apprendre à lire » (#1115, qui entre avec ce jeu) : les onze leçons des lettres, la page de l'alphabet, la révision. `lib/core/livres_classe/lettres_du_jeu.dart` les écrit une par une : des lettres qu'on confond (« jîm, ḥâ, khâ »). **Toutes sont écrites sur les pages de la leçon** : un essai les y cherche, leçon par leçon, aux trois âges. Ensemble, les treize jeux portent les quinze lettres à points.

Corrigé le 26/12/2026 (pilote) : les leçons 8, 9 et 11 montraient ṣâd, ṭâ, ẓâ et noûn, qui ne sont pas sur leurs pages. La leçon 8 a maintenant ḍâd, ẓâ et yâ ; la 9, bâ, tâ et noûn ; la 11, fâ, qâf et wâw.

Le dessin d'une lettre vient de la police du Coran, qui n'est ni modifiée ni redessinée : on cache ses points par-dessus, et on pose les nôtres, ronds. Un essai compare, lettre par lettre, l'image sans points à l'image de la police : pas un reste de point, pas un trait mangé.

## Quatre mises en place, pas une étirée

`lib/features/livres_classe/plan_points.dart` dit où va chaque chose ; rien d'autre ne calcule une place.

| Appareil | Ce qui change |
|---|---|
| Téléphone debout | La lettre et ses points prennent l'écran ; Khadija et Bilal, petits, dans les coins du bas ; les points à poser entre eux, sur deux rangs au plus ; ce qu'on lit juste au-dessus. Sur un téléphone haut, quand les lettres sont larges (« bâ, tâ, thâ »), la troisième passe sous les deux premières : elles y gagnent plus d'un dixième, et l'écran n'a plus de vide |
| Petite tablette debout (600 à 700 points de large) | Comme le téléphone, avec des choses plus grandes : on lit d'un bord à l'autre, au-dessus de Khadija et de Bilal ; entre eux, on lisait en colonne. Les deux boutons de la fin l'un sur l'autre, et de la bonne taille |
| Téléphone couché | Ce qu'on lit passe dans la barre du haut ; toute la hauteur va aux lettres |
| Tablette debout | Une seule bande en bas : Khadija, la consigne et les points, Bilal ; les lettres ont les trois quarts de l'écran |
| Tablette couchée, ordinateur | La mer va d'un bord à l'autre ; Khadija et Bilal, chacun de son côté. En haut, en grand, la consigne ; ou, quand elle n'y est pas, ce qu'ils racontent, d'un trait, la pointe vers celui qui parle. Un mot lancé (« Atchoum ! », « Bravo ! ») ou une réponse courte reste dans une bulle au-dessus d'eux. À la fin, le phare monte jusqu'en haut : la phrase se lit à côté de lui |

**Le jeu prend tout le téléphone**, comme le livre d'où il s'ouvre. La barre du bas de l'application s'efface pendant la partie ; elle revient quand on quitte le livre. Elle flotte sur la page : elle couvrait Khadija et Bilal (vu dans l'application entière le 25/12/2026). `SansBarreBasse`, dans `lib/core/accessibilite/effacement_barre_basse.dart`, sert à tout écran qui a besoin du téléphone entier et qui porte sa flèche de retour. À côté d'une colonne (tablette, ordinateur), rien ne change.

- **Une phrase ne se coupe jamais dans un mot, et ne se lit jamais en colonne** : quatre lignes au plus ; cinq quand la personne a agrandi le texte, jusqu'au double. Relu le 24/12/2026 par l'agent des tablettes sur cinquante écrans et trois cents parties : des mots coupés en deux, et jusqu'à dix lignes à côté d'une barre vide. Mesuré après correction, 42 phrases, trois langues, trois tailles de texte, 32 écrans : aucun mot coupé (55 avant), 120 phrases de cinq lignes (1 823 de cinq lignes ou plus avant), toutes agrandies.
- **Une lettre qui attend se tient loin de la grande** : au moins un quart de sa taille. Côte à côte, deux lettres arabes trop proches se lisent comme une seule.
- Un point se prend sur au moins 48 points d'écran, partout. Pris, il grossit, il a une ombre, il passe devant les mots ; à la souris, le curseur change. Au doigt, il se tient au-dessus du doigt.
- On peut aussi toucher le dessus ou le dessous d'une lettre : le point suivant y va seul.
- **Le second d'un double toucher ne compte pas** : au téléphone debout, celui de « Rejouer » tombait sur « J'ai regardé », et les lettres partaient avant d'être vues (pilote, 26/12/2026). Une phrase qui vient d'apparaître attend presque une demi-seconde avant de se laisser passer.
- Au clavier et au lecteur d'écran, chaque lettre a deux places nommées : « Au-dessus de la lettre 1, bâ », « Au-dessous de la lettre 1, bâ ».
- **Le lecteur d'écran dit ce que l'œil voit** : « bâ, un point dessous. tâ, deux points dessus. » Pendant que l'élève cherche, il ne dit que les noms : qu'une lettre n'ait pas de point, c'est à lui de le savoir. Une lettre réussie s'annonce, « tâ, deux points dessus : c'est juste », là où personne ne parle à l'écran (adolescent, adulte).
- **Un bouton garde sa hauteur, plus que celle d'un doigt** (52 points) ; c'est son texte qui se resserre, sur une seule ligne. Les tailles du jeu viennent de l'écran : l'Interface guidée ne les change pas.
- **Rien ne passe derrière une lettre** : les nuages dérivent à côté d'elles ou au-dessus ; le soleil se couche à droite d'elles sur un écran couché ; debout, il reste au-dessus d'elles, et s'efface le temps d'une lettre seule.
- Un point qui s'envole passe devant la phrase qui passe seule ; une phrase qui attend un toucher est un bouton, et reste devant.
- L'écran qui tourne en pleine partie ne perd rien.
- **Un appareil qui demande moins d'animations n'en a pas** : la mer et les nuages restent où ils sont ; le soleil change de place d'un coup, à chaque lettre ; rien ne saute, rien ne glisse ; la main ne passe pas, la place à viser s'éclaire. Vérifié le 24/12/2026 dans un vrai navigateur, sur 160 images d'une partie entière : une seule forme de la mer. Sans ce réglage, elle en prend quatre-vingt-douze.
- **La main qui montre se couche** quand la consigne est juste sous la lettre : droite, elle en couvrait un mot.
- Sur un téléphone couché, la consigne se lit dans le ciel : ni le soleil ni une étoile ne passent derrière elle.
- **En arabe, le nom d'une lettre l'écrit avec son point (« جيم ») : il donnerait la réponse.** Pendant « بلا مساعدة », les noms se cachent ; chacun revient avec la réponse : la lettre faite, la main qui montre, ou « هذا الحرف بلا نقاط ». Tous sont là à la fin (pilote, 26/12/2026). En français et en anglais, un nom ne dit rien des points : il reste.
- **En arabe** : le nom d'une lettre ou son numéro, dans une phrase, est isolé pour rester à sa place ; « الدرس 2 » tient sur une ligne, partout. Le piège à connaître ailleurs : un texte arabe mesuré sans largeur finie (dans un `FittedBox`) peut tomber sur deux lignes, parce que sa largeur est arrondie un dixième de point trop bas ; une largeur finie suffit.

`test/features/livres_classe/plan_points_test.dart` relit les treize jeux sur trente-huit écrans, du plus petit téléphone (320 de large, même dans un navigateur) au grand écran : rien ne se touche, rien ne sort.

## Les fichiers

| Fichier | Ce qu'il fait |
|---|---|
| `lib/core/livres_classe/partie_points.dart` | Les règles : quel point est posé où, juste ou pas |
| `lib/core/livres_classe/lettres_du_jeu.dart` | Les lettres de chaque leçon |
| `lib/core/livres_classe/jeu_points_donnees.g.dart` | Les dessins de Bilal, de Khadija et de la main, et la forme des lettres : ceux de la maquette. Écrit par `outils/supports-classe/jeu-personnages.mjs` et `points.py`, sur la branche `claude/supports-vivants` ; jamais corrigé à la main |
| `lib/features/livres_classe/histoire_points.dart` | L'histoire, une par âge |
| `lib/features/livres_classe/moteur_points.dart` | Ce qui bouge |
| `lib/features/livres_classe/{scene,personnages,phare}_points.dart` | Ce qui se voit |
| `lib/features/livres_classe/jeu_points_page.dart` | L'écran, et ses états : pas ouvert, pas joignable, en attente |

Les phrases : `assets/i18n/*.i18n.json`, sous `livresClasse.jeuPoints`. Les essais : `test/core/livres_classe/partie_points_test.dart`, `test/features/livres_classe/{jeu,plan,paroles,phare}_points_test.dart`, `lettre_sans_points_test.dart`.

## Les images

`docs/current/captures/E2E/JEU-LES-POINTS/` : le même moment sur cinq écrans (téléphone, tablette debout, tablette couchée, ordinateur 1280 et 1440) ; la planche 09, les deux plus petits ; les planches 10 et 11, en arabe, à 390, 768, 1024 et 1280 de large.

| Planche | Le moment |
|---|---|
| 01 | Un enfant regarde ses trois lettres |
| 02 | L'éternuement |
| 03 | La main montre |
| 04 | Sans aide |
| 05 | Une erreur |
| 06 | La fin : le phare |
| 07 | Un adolescent, une erreur |
| 08 | Un adulte, sans aide |
| 09 | Les deux plus petits écrans, aux trois âges : 320 sur 568 debout, 640 sur 360 couché |
| 10 | En arabe, un enfant : il regarde, la main montre, la fin |
| 11 | En arabe, un adulte : il regarde ; sans aide, les noms se cachent ; la fin |
| 12 | Une fenêtre large et basse (1280 sur 620), une petite tablette (600 sur 960) : les deux écrans corrigés le 24/12 au soir |
| 13 | Le phare des leçons 4 et 10, une fenêtre éteinte, sur cinq écrans : ghayn, khâ et 'ayn entiers (26/12) |

## À relire par un enseignant

- Les phrases, et les noms des lettres écrits en lettres latines.
- Faut-il, après l'éternuement, la louange de Bilal et la réponse de Khadija ? Le jeu n'en porte aucune en attendant : la question est au directeur, sur sa page de relecture.

## Pas fait

- La progression gardée, pour l'élève, sa famille et l'enseignant : lot à part.
- Les autres jeux : ablutions, prière, voyelles, sourates. Rien n'est commencé dans l'application.
