# Les écrans animés : trois films sur l'accueil, avant les autres

**Faits et branchés le 24/12/2026 (#1124).** Le pilote a regardé les trois films image par image et les accepte ; les autres écrans suivent dans une autre demande, une fois celle-ci en ligne.
Mots du directeur :
« Ces écrans pourraient être animés, montrer quelque chose, quelques actions, peut-être de 3 à 4 secondes ou 5, en format GIF ou bien au format que tu penses être meilleur pour les
sites. »

## D'abord, ce qui n'est pas prouvé

- **Aucun vrai téléphone, et pas Safari.** Un iPhone lira le MP4, qui n'a été essayé que sous sa forme de fichier : le navigateur d'essai lit le WebM.

Décidé par le pilote le 24/12 : **Praxis reste.** Il se voit une seconde dans le premier film, sur « Avant la classe », tel que l'application le montre : « c'est le vrai écran, et il est le
visage de l'académie ».

## Ce qu'une famille voit

| Écran | L'action, en vrai dans l'application | Durée | Poids au plus |
| :--- | :--- | ---: | ---: |
| 1. Le premier écran | Le parent touche « Rejoindre la salle avec Adam », puis « Rejoindre la salle » ; la classe est là, l'enseignant parle | 4,7 s | 175 Ko |
| 2. La classe, au téléphone | L'enseignant attend, la classe entre, il parle, Yusuf répond | 5,1 s | 55 Ko |
| 2. La classe, à l'ordinateur | L'enseignant attend, les trois élèves entrent l'un après l'autre, il parle | 5,2 s | 75 Ko |
| 3. La récitation | « C'est à vous de réciter » : l'élève ouvre son micro, on l'entend, l'enseignant répond | 4,4 s | 81 Ko |

![Les trois écrans au téléphone](captures/films/films-1-telephone-390.webp)

![La classe à l'ordinateur](captures/films/films-2-ordinateur-1280.webp)

![En arabe](captures/films/films-3-arabe-390.webp)

Les fichiers à regarder : `site-public/assets/film-<écran>-<langue>.mp4`. Chacun est filmé dans l'application en français, en arabe et en anglais ; l'espagnol et le portugais montrent
l'anglais, et la mention sous l'image le dit déjà. Aucun vrai nom, aucun visage, aucune page du Coran, aucun son. Seul ajout : un rond qui montre où le doigt touche.

## Ce qui bouge par rapport au site actuel

| Aujourd'hui | Maintenant | Pourquoi |
| :--- | :--- | :--- |
| Trois images fixes sur l'accueil | Les mêmes images ; un film se pose dessus quand on les regarde, et sa première image est la même | Ordre du directeur (24/12) ; rien ne saute |
| Rien | Un petit rond au coin de l'image arrête tous les films, et les relance ; la page suivante s'en souvient | Un mouvement de plus de cinq secondes doit pouvoir s'arrêter |

Rien d'autre ne change de place ni d'aspect.

## Les règles

- **Rien ne se télécharge avant qu'on regarde** : la page est chargée, et l'écran est visible aux deux tiers depuis un instant.
- Le film s'arrête dès qu'on passe, et quand la page n'est plus à l'écran. À l'ordinateur, celui du premier écran s'arrête quand on a passé la porte ; celui de la récitation joue une fois
  chaque fois que son chapitre arrive.
- **Aucun film** si les animations sont réduites, si la personne économise ses données, sur un réseau 2G, ou si l'appareil refuse de le jouer (un iPhone qui économise sa batterie) :
  l'image reste, sans bouton.

## Ce que cela coûte

| Accueil français, téléphone quatre fois plus lent, réseau lent | Site en ligne | Avec les films |
| :--- | ---: | ---: |
| Premier affichage | 544 et 560 ms | 540 et 552 ms |
| Ce qui se télécharge à l'arrivée | 208,6 Ko | 210,2 Ko |
| Images sautées, douze gestes du pouce (deux passages) | 0 et 0 | 0 et 0 |
| Descendre jusqu'aux trois films, en plus | 0 | environ 310 Ko |

## Ce qui a été essayé

À 390 et à 1280 points : chaque film joue, montre son bouton, s'arrête quand on passe ; le bouton arrête tout, la page suivante s'en souvient et permet de relancer ; animations réduites,
données comptées, réseau 2G et appareil qui refuse laissent l'image seule ; aucune erreur. L'écart entre la première image de chaque film et l'image en ligne : moins de 1,3 sur 255 en
moyenne. Les règles sont gardées par `site-public/tests/test_films.py`.

## Ensuite : tous les autres écrans (accordé par le pilote le 24/12)

Chaque écran du site a son action, toujours réelle, toujours de 3 à 5 secondes, aux mêmes conditions : rien ne se charge avant qu'on regarde, on peut l'arrêter, un poids comparable. Dans une
demande suivante, une fois #1124 en ligne.

| Écran | Où | L'action proposée |
| :--- | :--- | :--- |
| `profils` | Accueil, L'académie | Le parent passe d'Adam à Maryam |
| `travail`, `revision` | Accueil, Cours, L'académie | La Bibliothèque passe de la grille à la liste ; un livre s'ouvre, une page tourne (jamais une page du Coran) |
| `compte-rendu` | Accueil, Familles | Le compte rendu se déroule jusqu'à « À préparer » |
| `place`, `places`, `jours` | Accueil, Cours, Comment ça marche | On choisit ses jours, puis une place |
| `demande`, `attente` | Accueil, Comment ça marche | La demande avance d'une étape |
| `pour-qui`, `niveau`, `apprendre-enseigner` | Comment ça marche, Cours, Recrutement | On touche une réponse, la question suivante arrive |
| `salle-parole` | Cours | L'enseignant donne la parole, l'élève ouvre son micro |

## Pour le prochain agent

- Refaire un film quand son écran change dans l'application : `captures-application/LIRE.md`, « Refaire les films ». L'image fixe d'abord, le film ensuite.
- Un écran s'anime dès que sa scène est dans `SCENES_ANIMEES` (`build_site.py`) et que ses fichiers existent ; sinon l'image reste.
- Dans le navigateur d'essai, servir les fichiers avec un serveur qui rend un morceau de fichier (réponse 206), comme l'hébergeur : sans cela un film ne se déplace pas dans le temps.
