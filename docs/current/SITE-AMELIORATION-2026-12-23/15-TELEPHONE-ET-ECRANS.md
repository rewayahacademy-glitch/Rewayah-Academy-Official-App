# Le site au téléphone : apparitions, défilement, écrans animés, page « Vérifier »

Ordre du directeur du 24/12/2026, regardé sur son téléphone : « Les apparitions sont très bien [sur ordinateur]. Mais sur le téléphone, il n'y a pas d'effet, alors
que, disons, 90 % vont utiliser sur téléphone » ; « Le scroll crée un peu de glitch » ; les écrans « pourraient être animés, montrer quelque chose » ; la page de
vérification : « Les boutons en haut, la caméra en bas, c'est mélangé, c'est une page très ancienne ».

Les points 1 et 2 sont **en ligne depuis le 24/12, 17 h 54 UTC** (#1119, qui contient aussi #1114) ; le site servi est identique à `main`, 302 fichiers sur 302. Le point 4 est dans la
branche `claude/site-verifier` (#1122, fiche `16`), le point 3 dans `claude/site-ecrans-animes` (fiche `17`).

## D'abord, ce qui n'est pas prouvé

- Tout est mesuré sur un **téléphone simulé** (390 x 760, vrais gestes du pouce, processeur ralenti quatre fois), jamais sur un vrai. Les chiffres comparent avant et
  après ; ils ne disent pas ce que fait le téléphone du directeur au millième près.
- Un iPhone qui n'a pas la dernière version de Safari n'a pas les animations liées au défilement : il garde les apparitions, sans le fil qui avance.

## La cause, prouvée (site en ligne le 24/12, version `f8e3e1cd8`)

**1. Pourquoi rien ne se voit au téléphone.** Ni une question d'économie de données (le site ne la lit nulle part), ni d'animations réduites (le héros, lui, bouge). Deux causes :

- Les deux grandes scènes de l'ordinateur, la porte qui s'ouvre et les trois chapitres, sont **coupées sous 840 points de large** (`motion.js`, `scenePorte` et `sceneChapitres`),
  et rien ne les remplace. Sur l'accueil, après le premier écran, il y a **3,8 écrans de suite sans aucune apparition**, là où sont les plus belles images.
- Les autres blocs s'animent **trop bas et trop tôt** : dès que leur premier point touche le bas de l'écran, pendant 0,2 seconde, sur 12 à 16 points, alors que la page, elle, a bougé de
  139 points sous le pouce. On ne voit que **26 % de chaque apparition** (12 % en défilant doucement). **11 blocs sur 39 s'animent entièrement hors de l'écran** : dans une liste
  empilée, tous partent quand le premier arrive.

**2. Pourquoi le défilement accroche.** À chaque image, un script relit la position de la page et redessine le décor.

| Ce qu'on mesure, douze gestes du pouce sur l'accueil | Site d'aujourd'hui | Le même, sans ce script |
| :--- | ---: | ---: |
| Images sautées | 93 | 0 |
| Images en retard | 249 sur 1 137 | 11 sur 1 128 |
| Tâches trop longues pour une image | 139 | 3 |

- Le fil violet est un seul dessin **haut comme toute la page** (15 511 points) : il est refait à chaque image.
- L'en-tête a un fond « fixe » : il est repeint à chaque image lui aussi, 281 fois en huit gestes.
- Quand la barre d'adresse du navigateur se cache ou revient, le script **remesure toute la page** : 263 à 442 millièmes de seconde pendant lesquels plus rien ne répond. C'est l'accroc
  qu'on sent en changeant de sens.
- Aucun décalage de mise en page (0) : les images réservent bien leur place. Ce n'est pas la cause.

## Fait : les points 1 et 2 (24/12, 17 h UTC)

![Le même geste du pouce, aux mêmes instants, avant et après](captures/telephone/apparitions-avant-apres-390.webp)

| Accueil, téléphone simulé | Avant | Après |
| :--- | ---: | ---: |
| Part de chaque apparition réellement vue (médiane) : pouce lent, normal, rapide | 14 %, 20 %, 36 % | **100 %** aux trois vitesses |
| Blocs dont l'apparition se joue entièrement hors de l'écran | 10 à 13 sur 39 | **0 sur 72** |
| La plus longue suite sans aucune apparition, après le premier écran | 3,8 écrans | **0,9** (Tarifs : 1,8, puis 1,0, le simulateur de prix) |
| Images sautées en douze gestes, selon les passages | 25 à 105 | **0** |
| Images en retard, sur 1 000 à 1 400 | 174 à 322 | **45 à 63** |
| Travail du script pendant ces douze gestes | 1,9 à 2,6 s | **0,1 s** |
| Blocage quand la barre d'adresse se cache ou revient | 0,26 à 0,44 s | **aucun** |
| Décalages de mise en page | 0 | 0 |
| Premier affichage (réseau 4G lent) | 0,62 s | 0,64 s |
| Blocage du premier chargement | 0,49 s | **0,21 s** |
| Poids de la première visite | 210,0 Ko | 208,6 Ko |

Sur la page Tarifs : 15 images sautées et 147 en retard avant, 0 et 45 après.

Vérifié aussi : 190 arrêts du pouce sur neuf pages et quatre langues, au téléphone tenu debout seulement, aucun bloc resté caché (sur une tablette, une phrase des Tarifs manquait :
fiche `20`) ; un navigateur sans ces animations, les animations réduites, le téléphone tourné puis
remis, un lien vers une section, le script absent ou en panne, une page sans JavaScript : tout le texte est là dans chaque cas.

### Ce qui bouge par rapport au site actuel

| Ce qui change | Où | La phrase du directeur |
| :--- | :--- | :--- |
| Un titre se lève ligne par ligne, une image s'ouvre comme une porte, un texte ou une carte monte de 36 points au lieu de 16 | Téléphone, toutes les pages | « travaille bien les apparitions, comme le héros » |
| Ce qui n'avait aucune entrée en a une : les trois chapitres, « Une petite classe » et la salle (accueil), le simulateur (Tarifs), l'appel de l'Aide, le sommaire des articles | Téléphone | « sur le téléphone, il n'y a pas d'effet » |
| La teinte du fond change en 0,4 seconde quand une section arrive, au lieu de suivre chaque point du défilement | Téléphone | « le scroll crée un peu de glitch » |
| Le grain du fond (invisible à cette densité) et le halo de la souris ne sont plus deux calques de plus | Téléphone | la même |
| Rien d'autre : même fil, mêmes lumières, mêmes textes, mêmes places | Téléphone | |
| **Rien** : comparé point par point sur l'accueil, Tarifs, Cours, Familles et l'accueil arabe, à 1024, 1280 et 1440 : aucun écart (seul le fond de l'en-tête hésitait entre deux nuances voisines ; il en garde une) | Ordinateur | « les apparitions sont très bien » |

### Où c'est écrit

`site-public/styles/motion.js` (`preparerGestes`, `voyageAuPouce`, `preparerEnteteAuPouce`), la fin de `site-public/styles/site.css` (« Au téléphone »), et les contrôles
`site-public/tests/test_telephone.py`. Les commentaires des scripts ne partent plus chez la famille (`alleger_script`) : ils pesaient un quart du fichier.

## Deux remarques de la relecture de #1119, corrigées après (branche `claude/site-verifier`)

- **Réseau lent.** Une porte pouvait s'ouvrir sur une image pas encore arrivée : l'arrêt du pouce l'ouvrait au bout de 0,45 seconde, quoi qu'il en soit. Maintenant elle attend son
  image, d'où que vienne l'ordre de s'ouvrir. Essayé avec des images qui mettent 2,2 secondes : les quatre premières portes s'ouvrent image prête. Une image qui ne vient pas ouvre la porte
  aussitôt ; une qui traîne sans fin, après quatre secondes.
- **Téléphone tourné.** Couché, le téléphone prend les entrées de l'ordinateur ; redressé, il n'avait plus aucune apparition jusqu'au bas de la page. Il les reprend, sauf pour ce qui est à
  l'écran ou au-dessus, déjà vu. Essayé : 46 blocs gardent leur entrée après un aller et retour, aucun ne reste caché à l'écran, jusqu'en bas.

## Le plan, dix lignes par chantier

### 1. Les apparitions au téléphone

1. La personne fait défiler ; un bloc arrive ; elle doit **le voir** entrer, une fois, sans attendre.
2. Un bloc part quand il est déjà dans l'écran (son haut à 12 % du bas), pas quand son premier point le touche.
3. Chaque bloc est suivi **seul** : dans une liste empilée, chacun entre quand il arrive.
4. Trois gestes, ceux du héros : un titre se lève ligne par ligne ; une image s'ouvre comme la porte, de bas en haut ; un texte ou une carte monte.
5. Les trois chapitres, la phrase et la classe de l'accueil, sans rien aujourd'hui, reçoivent ces gestes, au téléphone seulement.
6. Durée : 0,4 seconde au plus, la règle du site ; c'est la place et l'ampleur qui changent, pas la lenteur.
7. Si la page s'arrête, tout ce qui est à l'écran apparaît : jamais un vide au repos, jamais un texte qu'on attend.
8. Sans script, animations réduites, impression : tout est là, immobile, comme aujourd'hui.
9. L'ordinateur ne change pas : le directeur l'a trouvé très bien.
10. Preuve : la part de chaque apparition réellement vue, avant et après, et un film à 390.

### 2. Le défilement

1. Le pouce doit commander la page seul : aucun travail du script à chaque image, au téléphone.
2. Le fil est dessiné une fois ; une fenêtre fixe le découvre jusqu'à la ligne de lecture, et le navigateur la fait glisser lui-même.
3. Les lumières, la teinte du fond et la pointe du fil suivent le même moyen, natif, sans script.
4. L'en-tête prend un fond simple ; il se cache et revient selon le sens du pouce, pas selon un calcul par image.
5. Le grain du fond et le halo de la souris, invisibles au doigt, ne sont plus des couches de plus au téléphone.
6. La barre d'adresse ne fait plus rien remesurer : on ne remesure que si la largeur ou le contenu change.
7. Cette mesure se fait par petits morceaux, quand la page est au repos.
8. Le dessin ne change pas : même fil, même lumière, mêmes teintes.
9. Un navigateur trop ancien garde le fil entier et immobile.
10. Preuve : le même tableau que plus haut, avant et après, plus le poids et le temps du premier affichage.

### 3. Les écrans animés

1. La famille voit l'application **faire** quelque chose, 3 à 5 secondes, sans rien toucher.
2. Filmé sur la vraie application d'aujourd'hui, avec ses propres outils de capture et ses données de démonstration.
3. Dans la langue de la page : français, arabe, anglais ; l'espagnol et le portugais montrent l'anglais, et la mention le dit, comme aujourd'hui.
4. Aucun vrai nom, aucun visage, aucune page du Coran, aucun son.
5. L'image d'aujourd'hui reste dans la page ; le film se pose dessus, et sa première image est la même : rien ne saute.
6. Rien ne se télécharge avant que l'écran soit visible ; le film s'arrête dès qu'il sort de l'écran.
7. Animations réduites, économie de données, vieux navigateur : l'image seule.
8. Deux formats (WebM et MP4), quelques centaines de Ko au plus chacun ; un bouton permet de l'arrêter (une boucle de plus de cinq secondes l'exige).
9. D'abord trois écrans de l'accueil, montrés au pilote avant les autres.
10. Preuve : les trois films, leur poids, et le premier affichage qui n'a pas grossi.

### 4. « Vérifier un document »

1. Une personne tient un papier ; elle veut savoir s'il est vrai. Un seul geste.
2. Un seul cadre, en haut, au même endroit pour tout : la caméra, l'attente, la réponse.
3. Au départ, le cadre invite à scanner ; la caméra ne s'ouvre que si la personne le demande, et la permission se demande à ce moment-là.
4. Le code tapé vient en second, juste dessous.
5. La caméra ouverte, tout tient dans l'écran : rien ne défile pour atteindre ce qu'on fait.
6. La réponse remplace la caméra, au même endroit : une phrase vraie (quel document, à qui, quand), puis les lignes à comparer.
7. Un lien venu d'un QR code (`?c=`) ouvre la page directement sur la réponse.
8. Tous les états : permission refusée, pas de caméra, code inconnu, annulé, remplacé, échu, altéré, trop d'essais, hors ligne.
9. Cinq langues, l'arabe de droite à gauche ; le style du héros ; ni « lèvre » ni motif générique ; la page reste légère (elle s'ouvre dans la rue).
10. Les planches à 390 et à 1280 d'abord ; le code après l'accord du pilote.
