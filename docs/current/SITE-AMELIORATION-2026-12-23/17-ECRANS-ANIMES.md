# Les écrans animés : chaque écran du site montre une action

**L'accueil (trois écrans) est en ligne depuis le 24/12/2026 à 19 h 33 UTC (#1124). Tous les autres sont prêts dans la demande #1137, à relire par le pilote.**
Mots du directeur : « Ces écrans pourraient être animés, montrer quelque chose, quelques actions, peut-être de 3 à 4 secondes ou 5, en format GIF ou bien au format que tu penses être
meilleur pour les sites. »

## D'abord, ce qui n'est pas prouvé

- **Aucun vrai téléphone, et pas Safari.** Un iPhone lira le MP4, qui n'a été essayé que sous sa forme de fichier : le navigateur d'essai lit le WebM.
- **Aucune personne dont c'est la langue** n'a relu les écrans arabes et anglais. Leurs mots sont ceux de l'application.
- **Une famille qui économise ses données peut quand même charger les films** : Safari et Firefox ne disent pas aux sites que l'économie de données est activée. Et en 3G, les films se
  lancent ; seule la 2G les arrête.

## Ce qu'une famille voit

À l'ordinateur, quelques images ont deux écrans : ils jouent **l'un après l'autre**, un seul geste à la fois.

| Page | Image | L'action, en vrai dans l'application | Durée | Poids au plus |
| :--- | :--- | :--- | ---: | ---: |
| Accueil | Le premier écran | Le parent touche « Rejoindre la salle avec Adam », puis « Rejoindre la salle » ; la classe est là, l'enseignant parle | 4,7 s | 143 Ko |
| Accueil | Une petite classe | L'enseignant attend, la classe entre, il parle ; au téléphone, Yusuf répond | 5,1 s | 63 Ko |
| Accueil | Un enseignant qui écoute et corrige | L'élève ouvre son micro, on l'entend, l'enseignant répond | 4,4 s | 55 Ko |
| Accueil | Toute la famille dans un seul compte | Le parent touche Maryam, son travail à elle arrive ; il revient à Adam | 4,0 s | 103 Ko |
| Accueil | Vous savez où en est votre enfant | On remonte le compte rendu : il était là, à l'heure ; on redescend à ce qu'il doit préparer | 4,2 s | 122 Ko |
| Accueil | Étape 1, une place | On touche une place, elle est choisie | 3,1 s | 55 Ko |
| Accueil | Étape 2, la demande | L'élève entre dans la classe, puis les cours ont commencé | 3,8 s | 66 Ko |
| Accueil | Étape 3, le cours | Dans quatre minutes, trois, deux, « Cours imminent » ; on touche, « Avant la classe » s'ouvre | 3,9 s | 101 Ko |
| Cours | Ce que l'élève apprend | La Bibliothèque passe de la grille à la liste, puis revient | 4,0 s | 149 Ko |
| Cours | Apprendre avec un enseignant | À l'ordinateur : l'élève ouvre son micro, récite, l'enseignant répond | 4,4 s | 40 Ko |
| Cours | Enfants et adultes | On répond, la question suivante arrive | 3,8 s | 96 Ko |
| Cours | Trois séances par semaine | Le mercredi ne va plus, ce sera le jeudi ; à l'ordinateur, on touche ensuite une place | 3,5 et 3,1 s | 57 et 55 Ko |
| Familles | En haut de la page | Le parent rejoint la classe ; à l'ordinateur, il relit ensuite le compte rendu | 4,7 et 4,2 s | 143 et 181 Ko |
| Comment ça marche | 1. Quelques questions | On répond, la question suivante arrive, le prénom s'écrit | 4,5 s | 65 Ko |
| Comment ça marche | 2. La direction vous répond | La réponse arrive, le compte est ouvert | 3,6 s | 105 Ko |
| Comment ça marche | 3. Vos jours et votre heure | On touche une place, on continue, on vérifie avant d'envoyer | 4,6 s | 145 Ko |
| Comment ça marche | 4. Votre classe | Les jours passent, puis la salle est ouverte | 4,3 s | 73 Ko |
| Recrutement | Votre candidature | On touche « Enseigner », la candidature s'ouvre, Praxis accueille | 4,1 s | 80 Ko |
| Apprendre à l'âge adulte (fiche `28`) | En haut de la page | Karim touche « Rejoindre », lit « Votre caméra est fermée. Personne ne vous voit », puis entre ; à l'ordinateur, sa classe : l'enseignant lui donne la parole, il ouvre son micro et lit | 4,7 et 5,0 s | 142 et 99 Ko |
| Apprendre à l'âge adulte | Vous savez déjà lire un peu ? | On change de réponse : « Je reconnais les lettres », la question suivante arrive | 3,9 s | 97 Ko |
| Le Coran, expliqué en poular (fiche `28`) | En haut de la page | Le poular est choisi ; la question suivante propose une deuxième langue, on touche le français | 3,9 s | 121 Ko |

Les mêmes films servent ailleurs : L'académie (la famille, et à l'ordinateur le compte rendu), Familles (le cours, puis le compte rendu, plus bas dans la page).

Au téléphone, l'accueil puis Cours, puis Comment ça marche et Recrutement :

![Accueil au téléphone, la suite](captures/films/films-4-accueil-390.webp)

![Cours au téléphone](captures/films/films-5-cours-390.webp)

![Comment ça marche et Recrutement au téléphone](captures/films/films-6-comment-390.webp)

![À l'ordinateur](captures/films/films-7-ordinateur-1280.webp)

![En arabe](captures/films/films-8-arabe-390.webp)

Les trois premiers, déjà acceptés : [au téléphone](captures/films/films-1-telephone-390.webp), [à l'ordinateur](captures/films/films-2-ordinateur-1280.webp),
[en arabe](captures/films/films-3-arabe-390.webp).

Les fichiers à regarder : `site-public/assets/film-<écran>-<langue>.mp4`. Chacun est filmé dans l'application en français, en arabe et en anglais ; l'espagnol et le portugais montrent
l'anglais, et la mention sous l'image le dit déjà. Aucun vrai nom, aucun visage, aucune page du Coran, aucun son. Seuls ajouts : un rond qui montre où le doigt touche, et un fondu quand
des jours passent entre deux écrans.

## Ce qui bouge par rapport au site actuel

| Aujourd'hui | Maintenant | Pourquoi |
| :--- | :--- | :--- |
| Seize écrans fixes sur l'accueil, Cours, Familles, Comment ça marche, L'académie et Recrutement | Les mêmes images ; un film se pose dessus quand on les regarde, et sa première image est la même | Ordre du directeur (24/12) ; rien ne saute |
| Cours, « Ce que l'élève apprend » : un morceau de l'accueil, où la Bibliothèque n'est qu'une carte | La Bibliothèque elle-même, sur un téléphone, avec ses couvertures. Ses fichiers changent de nom (`bibliotheque`) : le navigateur garde une image un jour, un visiteur de la veille aurait vu l'ancienne, rognée | On y voit les livres de la classe ; c'est là qu'on change la grille en liste, comme demandé. La page qui tourne a été retirée le 25/12 (voir « Les règles ») |
| Comment ça marche, étape 2 : la carte « Votre demande est en cours » | Le même écran, avec son titre « Votre compte » | La réponse de la direction ouvre un autre écran : il lui faut la place |
| Les autres images fixes, prises un autre jour que les films | Refaites d'une seule prise avec leur film ; pareilles à l'œil (le choix des jours, en français, perd 4 points en bas) | Rien ne saute quand un film démarre |

Rien d'autre ne change de place ni d'aspect. Le petit rond qui arrête tous les films est le même que sur l'accueil : un par image, même quand elle a deux écrans.

## Les règles

- **Un film ne se télécharge que quand on regarde son écran** : la page est chargée, et l'écran est visible aux deux tiers depuis un instant.
- Le film s'arrête dès qu'on passe, et quand la page n'est plus à l'écran. À l'ordinateur, celui du premier écran s'arrête quand on a passé la porte ; ceux des chapitres jouent une fois
  chaque fois que leur chapitre arrive.
- **Un seul geste à la fois** : deux écrans jouent à tour de rôle. Une seule exception, voulue : on touche le profil de Maryam, et son travail change au même instant dans la carte
  d'à côté. C'est un seul geste, vu à deux endroits.
- **L'image reste, sans film ni bouton**, si les animations sont réduites, si l'appareil refuse de jouer (un iPhone qui économise sa batterie), sur un réseau 2G, ou si l'économie de données est
  activée dans un navigateur qui le dit aux sites (Chrome et ses cousins sur Android).
- **Les films se chargent quand même** en 3G, et dans Safari et Firefox même si la famille économise ses données : ces navigateurs ne le disent pas aux sites.
- **Aucun livre ne s'ouvre** : la Bibliothèque passe à la liste, puis revient. Jusqu'au 25/12, « Apprendre à lire » s'ouvrait dans le film français ; l'en-tête d'un livre montre depuis #1128 un
  petit personnage à côté de l'âge, et le site n'en montre aucun (directeur, 24/12 ; pilote, 25/12 : « pas de petit personnage, même deux secondes »). En arabe et en anglais, il ne s'ouvrait déjà
  pas : les cinq livres n'existent qu'avec des explications en français.
- **Praxis reste** (pilote, 24/12) : « c'est le vrai écran, et il est le visage de l'académie ». Il se voit sur « Avant la classe », et il accueille le candidat.

## Ce que cela coûte

Téléphone quatre fois plus lent, réseau lent, pages françaises.

| | Site en ligne | Avec les vingt films |
| :--- | ---: | ---: |
| Accueil, premier affichage (deux passages) | 604 et 636 ms | 624 et 624 ms |
| Accueil, ce qui se télécharge à l'arrivée | 210,2 Ko | 210,6 Ko |
| Cours, premier affichage | 624 et 644 ms | 616 et 624 ms |
| Cours, ce qui se télécharge à l'arrivée | 177,1 Ko | 200,7 Ko |
| Comment ça marche, à l'arrivée | 178,7 Ko | 185,4 Ko |
| Images sautées en descendant l'accueil et Cours, quatorze gestes du pouce | 0 | 0 |
| Regarder **tous** les films de l'accueil jusqu'en bas, en plus | 311 Ko (trois films) | 582 Ko (neuf films) |

- **La page Cours pèse environ 24 Ko de plus à l'arrivée** (Comment ça marche, 7 Ko) : c'est la nouvelle image de la Bibliothèque, dont les couvertures sont très ornées. Le temps du premier
  affichage reste dans l'écart de la mesure, une vingtaine de millisecondes.
- **Les MP4, ceux des iPhone, sont au niveau 4.0** : un ancien appareil les lit avec son propre décodeur.
- **Les films sont compressés en deux passes** : la même netteté pour un tiers à la moitié de poids en moins. Les quatre films déjà en ligne en profitent (le premier passe de 175 à 143 Ko) ; ils
  montrent la même chose, image par image. Sans cela, les neuf films de l'accueil pèseraient 829 Ko.
- Regarder toute la page Cours : 332 Ko de films ; Comment ça marche : 389 Ko ; Familles : 313 Ko. Un film déjà vu ne se télécharge pas une seconde fois dans la journée.
- Le dépôt grossit d'environ 15 Mo : 8,6 Mo pour les 120 fichiers de films, 4,5 Mo pour une première version des MP4, le reste pour les images fixes et les planches.

## Ce qui a été essayé

- Dans un navigateur, à 360, 375, 390 et 1280 points, en français, arabe, anglais et portugais : chaque film joue, un seul geste à la fois, un seul bouton par image, s'arrête quand on passe ;
  le profil de Maryam et son travail changent au même instant ; à l'ordinateur, chaque chapitre joue une fois et se rejoue si on y revient ; animations réduites, économie de données (Chrome), réseau 2G et
  appareil qui refuse laissent l'image seule ; aucune erreur.
- **L'application a changé pendant ce travail** (écrans de tablette et d'ordinateur, #1113) : les 4 532 images des prises ont été refaites sur la version de 21 h, aucune n'a changé.
- Chaque image fixe est maintenant, au point près, la première image de son film. 48 d'entre elles viennent donc d'être refaites : à l'œil elles sont pareilles ; seules les lueurs vertes
  autour du rond du compte et du bouton « Rejoindre » sont prises à leur début.
- Les règles sont gardées par `site-public/tests/test_films.py` : un écran sans film, un film trop lourd, trop long, avec du son, ou deux gestes en même temps font échouer l'essai.

## Pour le prochain agent

- Un écran change dans l'application : refaire son image et son film, d'une seule prise (`captures-application/LIRE.md`, « Refaire un écran »).
- Un écran s'anime dès que ses deux fichiers existent dans la langue de la page ; sinon l'image reste. Un écran nouveau doit avoir son film : `site-public/tests/test_films.py` le demande.
- Deux écrans dans une image : donner un `tour` au second (`cadres.py`). Un essai refuse deux gestes en même temps.
- Dans le navigateur d'essai, servir les fichiers avec un serveur qui rend un morceau de fichier (réponse 206), comme l'hébergeur : sans cela un film ne se déplace pas dans le temps.
