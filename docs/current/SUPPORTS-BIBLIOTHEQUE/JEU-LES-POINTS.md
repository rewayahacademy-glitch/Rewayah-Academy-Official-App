# Le jeu « Les points »

État au 24/12/2026 : écrit et essayé, **pas en ligne**. C'est le premier vrai jeu de l'application.

**Ce qui n'est pas prouvé** : personne n'y a joué sur un vrai téléphone ni une vraie tablette ; sa fluidité sur un appareil modeste est inconnue ; aucun enseignant n'a relu ses phrases ni les noms des lettres.

Directeur, 24/12/2026 : chaque support « en texte et en version jouée » ; « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas adaptés […] surtout pour les tablettes […] rien ne doit déborder ». Pilote, 24/12/2026 : « UN premier jeu, vrai, dans l'application, sur « Apprendre à lire » (les lettres), repris de la maquette que le directeur a vue, pas inventé. »

## Où il est

Dans « Apprendre à lire », partie « Les lettres », la barre du bas porte **« Jouer »**. Un toucher ouvre le jeu de la leçon qu'on lit ; « Revenir au livre » ramène à la même page. Ailleurs (les trois autres parties, les autres livres), il n'y a pas de jeu, et la barre du bas ne change pas. Qui peut ouvrir le livre peut jouer ; un livre fermé ferme aussi son jeu.

Il ne se joue pas dans la salle : l'enseignant y partage les pages du livre.

## Ce qui s'y passe

Trois lettres de la leçon, avec leurs points. Les points s'en vont. On les remet.

| Âge choisi dans le livre | L'histoire |
|---|---|
| 6 à 13 ans | Bilal éternue, les points s'envolent. Il loue Allah, Khadija lui répond (les deux paroles en arabe, avec leurs voyelles, comme dans « Les invocations quotidiennes »). Une main montre, l'enfant fait une lettre à la fois. Bilal éternue encore : cette fois, sans aide. À la fin, un phare : une fenêtre allumée par lettre remise du premier coup |
| 14 à 17 ans | Khadija enlève les points et le met au défi. Il les remet de mémoire |
| Adulte | On montre, on enlève, on remet. Vouvoiement |

- **Une erreur se corrige.** La lettre fait non de la tête, une phrase dit quoi regarder (« dessus, ou dessous ? »), le point rentre à sa place. À la deuxième erreur, la main montre. Jamais de rouge, jamais de croix, jamais « raté ».
- **À la fin, on dit ce qui est vrai** : « Deux fenêtres allumées. Rejoue pour allumer la troisième. » Une lettre qui a demandé de l'aide porte « À renforcer », le mot des bilans de l'académie.
- **Une erreur pendant qu'on lui montre ne compte pas.**
- **Ni chronomètre, ni points gagnés, ni classement, ni musique.**
- **Aucun son.** La lecture des lettres viendra d'une voix humaine, celle du directeur, pas encore enregistrée. Le jeu ne prononce rien et ne promet rien.
- **Rien n'est gardé** de la partie, ni sur l'appareil ni sur le serveur : la progression est un lot à part, et l'écran n'en parle pas.

## Quelles lettres

Vingt-cinq jeux : la page de l'alphabet, les seize leçons, les huit révisions. `lib/core/livres_classe/lettres_du_jeu.dart` les écrit une par une : celles de la leçon, avec leurs sœurs déjà vues (« jîm, ḥâ, khâ »). **Jamais une lettre que le livre n'a pas encore montrée** : un essai le relit sur la table du livre.

Le dessin d'une lettre vient de la police du Coran, qui n'est ni modifiée ni redessinée : on cache ses points par-dessus, et on pose les nôtres, ronds. Un essai compare, lettre par lettre, l'image sans points à l'image de la police : pas un reste de point, pas un trait mangé.

## Quatre mises en place, pas une étirée

`lib/features/livres_classe/plan_points.dart` dit où va chaque chose ; rien d'autre ne calcule une place.

| Appareil | Ce qui change |
|---|---|
| Téléphone debout | La lettre et ses points prennent l'écran ; Khadija et Bilal, petits, dans les coins du bas ; les points à poser entre eux, sur deux rangs au plus ; ce qu'on lit juste au-dessus |
| Téléphone couché | Ce qu'on lit passe dans la barre du haut ; toute la hauteur va aux lettres |
| Tablette debout | Une seule bande en bas : Khadija, la consigne et les points, Bilal ; les lettres ont les trois quarts de l'écran |
| Tablette couchée, ordinateur | La mer va d'un bord à l'autre ; Khadija et Bilal, chacun de son côté, leur bulle au-dessus d'eux ; la consigne, en grand, reste en haut |

- Un point se prend sur au moins 48 points d'écran, partout. Pris, il grossit, il a une ombre, il passe devant les mots ; à la souris, le curseur change. Au doigt, il se tient au-dessus du doigt.
- On peut aussi toucher le dessus ou le dessous d'une lettre : le point suivant y va seul.
- Au clavier et au lecteur d'écran, chaque lettre a deux places nommées : « Au-dessus de la lettre 1, bâ », « Au-dessous de la lettre 1, bâ ».
- L'écran qui tourne en pleine partie ne perd rien.
- **Un appareil qui demande moins d'animations n'en a pas** : la mer et les nuages restent où ils sont ; le soleil change de place d'un coup, à chaque lettre ; rien ne saute, rien ne glisse ; la main ne passe pas, la place à viser s'éclaire. Vérifié le 24/12/2026 dans un vrai navigateur, sur 160 images d'une partie entière : une seule forme de la mer, six places du soleil. Sans ce réglage, la mer en prend quatre-vingt-douze.
- **La main qui montre se couche** quand la consigne est juste sous la lettre : droite, elle en couvrait un mot.
- Sur un téléphone couché, la consigne se lit dans le ciel : ni le soleil ni une étoile ne passent derrière elle.

`test/features/livres_classe/plan_points_test.dart` relit les vingt-cinq jeux sur trente-cinq écrans, du plus petit téléphone (320 de large, même dans un navigateur) au grand écran : rien ne se touche, rien ne sort.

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

Les phrases : `assets/i18n/*.i18n.json`, sous `livresClasse.jeuPoints`. Les essais : `test/core/livres_classe/partie_points_test.dart`, `test/features/livres_classe/{jeu,plan}_points_test.dart`, `lettre_sans_points_test.dart`.

## Les images

`docs/current/captures/E2E/JEU-LES-POINTS/` : le même moment sur cinq écrans (téléphone, tablette debout, tablette couchée, ordinateur 1280 et 1440) ; la dernière planche, les deux plus petits.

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

## À relire par un enseignant

- Les phrases, et les noms des lettres écrits en lettres latines.
- L'éternuement : Bilal loue Allah, Khadija répond. La réponse de Bilal à Khadija (« Qu'Allah vous guide… »), qui est dans « Les invocations quotidiennes », n'est ni dans la maquette ni dans le jeu. Pilote, 24/12/2026, 09 h 53 UTC : pas sans une relecture ; elle est sur la page que relit le directeur.

## Pas fait

- La progression gardée, pour l'élève, sa famille et l'enseignant : lot à part.
- Le son des lettres : quand la voix du directeur sera enregistrée.
- Les autres jeux : ablutions, prière, voyelles, sourates. Rien n'est commencé dans l'application.
