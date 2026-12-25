# Deux défauts du site en ligne, trouvés et corrigés le 25/12/2026

Trouvés en relisant le site après la mise en ligne de #1137 et #1138, à des largeurs et à des adresses que je n'avais pas essayées.

## D'abord, ce qui n'est pas prouvé

- **Aucune vraie tablette, aucun vrai téléphone couché** : ce sont des écrans simulés.
- **La règle des adresses n'a pas été jouée par Vercel** : elle l'a été par l'outil qu'il publie pour lire ces règles (`@vercel/routing-utils` 6.6.6), qui redonne aussi le comportement
  d'aujourd'hui. À vérifier sur le vrai site après la mise en ligne.

## 1. Tarifs : une phrase ne s'affichait jamais sur une tablette

« Le prix d'une séance est calculé sur 13 séances par mois, en moyenne. » Sur une tablette tenue debout ou un téléphone couché (à partir de 600 à 720 points de large selon la langue, jusqu'à 839),
cette phrase restait invisible, dans les cinq langues : la famille lisait « soit 4,23 $ la séance » sans savoir sur quoi c'est calculé. Au téléphone tenu debout et sur ordinateur, elle s'affichait bien. Une ligne de la page
Cours en arabe avait le même défaut sur un téléphone couché.

**C'est un défaut de #1119**, en ligne depuis le 24/12 à 17 h 54 UTC. Je n'avais contrôlé les apparitions qu'au téléphone tenu debout.

**La cause, prouvée.** Avant d'apparaître, un texte attendait 36 points plus bas que sa place. Le haut de la page Tarifs coupe ce qui dépasse, à 777 points ; la phrase attendait à 784, donc
dehors. Le navigateur, qui prévient quand un texte arrive à l'écran, ne la voyait jamais.

**La correction.** Un texte attend maintenant à sa vraie place, et le décalage ne se joue qu'au moment d'entrer. Le mouvement est le même, image par image, et il part au même endroit de l'écran.

![La page Tarifs sur une tablette tenue debout](captures/deux-defauts/tarifs-tablette-debout.webp)

## 2. Une adresse qui finit par une barre menait à « page introuvable »

`rewayahacademy.com/fr/cours/` répondait « page introuvable », comme toutes les pages sauf les accueils. Beaucoup d'annuaires, de messages et de personnes écrivent une adresse avec cette barre à
la fin. Elle mène maintenant à la page, sans la barre, et Google comprend que c'est la même.

## Ce qui bouge par rapport au site actuel

| Où | Aujourd'hui | Proposé |
| :--- | :--- | :--- |
| Tarifs, sur une tablette tenue debout et un téléphone couché, cinq langues | La phrase « calculé sur 13 séances » manque | Elle s'affiche, comme sur les autres écrans |
| Cours en arabe, téléphone couché | La ligne « قصار السور » manque | Elle s'affiche |
| `/fr/cours/` et toute page suivie d'une barre | Page introuvable | La page |

Rien d'autre ne bouge : ni un texte, ni une place, ni l'ordinateur.

## Ce qui a été vérifié

| Contrôle | Site en ligne | Corrigé |
| :--- | ---: | ---: |
| Dix pages, cinq langues, sept largeurs de tablette debout (350 vues) : vues où un texte ne s'affiche jamais | 28 | **0** |
| Neuf pages, cinq langues, téléphone couché (135 vues) | 15 | **0** |
| Toutes les pages du site, cinq largeurs de 360 à 834 (580 vues, 15 001 apparitions) | non mesuré | **0** |
| Images sautées en douze gestes du pouce sur l'accueil, processeur ralenti quatre fois | 0 | 0 |
| Hauteur de l'écran où un texte commence à entrer (médiane, accueil) | 81 % | 81 % |

- Neuf pages, cinq langues, douze largeurs de 320 à 1920 (540 vues) : aucun texte caché, rien qui dépasse, aucune image cassée.
- 142 arrêts du pouce au téléphone, sur six pages : rien ne reste caché.
- Vingt et une adresses jouées avec les règles d'aujourd'hui et les nouvelles : seules changent celles qui finissent par une barre. L'application, les liens de promotion et les autres noms ne bougent
  pas.
- Toute la suite du site, deux fois, avec et sans la vraie base : 357 essais réussis. Les deux nouveaux échouent sur le site d'aujourd'hui.

## Une idée, sur ordre seulement

`rewayahacademy.com/tarifs`, sans la langue, part vers l'application, qui n'a pas cette page et répond « page introuvable ». Une personne à qui l'on dit l'adresse à voix haute la tape ainsi. Le
site pourrait la mener à sa page, dans la langue de son navigateur.
