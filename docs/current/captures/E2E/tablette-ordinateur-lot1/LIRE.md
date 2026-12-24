# Tablette et ordinateur, lot 1 : les accueils, « Classes », le temps restant de la salle (24/12/2026)

Le directeur : « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas adaptés… surtout pour les
tablettes » (24/12/2026) ; « sur ordinateur, jamais une carte ou une colonne de téléphone étirée sur toute la largeur »
(21/11/2026).

## D'abord : ce qui n'est pas fait ou pas prouvé

- **Rien n'est prouvé en production.** Les images viennent des tests de l'application : les vraies polices, mais des
  personnes, des classes et des séances inventées. Personne n'a encore tenu une vraie tablette avec ce lot.
- **Le Coran, la Bibliothèque, « Apprendre » et les livres de classe** ont leurs propres défauts sur tablette. Ils ne sont
  pas dans ce lot : huit corrections sont prêtes à part et confiées à la session du lecteur.
- **Dans la salle, tablette couchée**, le micro, la caméra et « quitter » cachent encore un morceau de la dernière ligne
  de la page. Il y a de la place vide à côté, mais y mettre ces boutons les déplacerait : il faut un ordre du directeur.
- **« Classes » de l'enseignant, tablette couchée** : toujours une seule colonne de classes, parce que le bloc « Commun à
  toutes vos classes » occupe le côté. Le bouger demande un ordre du directeur.
- **Le téléphone garde deux petits défauts** que ce lot corrige seulement à partir de la tablette : « Durée » écrit un peu
  plus haut que « 45 min », et deux cartes un peu trop proches. Le téléphone ne devait pas bouger dans ce lot.
- **Accueil de l'élève, sur ordinateur** : la flèche de la carte du Coran s'arrête encore avant le bord de sa carte. C'est
  une décision existante sur cette carte ; elle n'a pas été changée.
- **Les pages de la direction** (Élèves, Familles, Classes, Inscriptions) sont le lot suivant.

## Ce qui bouge par rapport à l'application actuelle

L'ordre et l'emplacement ne changent pas. Ce qui change, c'est la largeur, le nombre de colonnes et l'alignement.

| N° | Écran, appareil | Avant → après | Phrase du directeur |
| :-- | :-- | :-- | :-- |
| 1 | « Classes » de l'enseignant, tablette debout et ordinateur de 1280 | Une classe par rangée, étirée. → Deux par rangée | 21/11 : « jamais une carte ou une colonne de téléphone étirée sur toute la largeur » |
| 2 | Salle de l'élève, tablette | Le temps restant était une bande qui couvrait le haut de la page : plus des trois quarts de la largeur debout, près de la moitié couchée. → Une petite pastille à la taille de ses mots, au même coin | Décision du 12/12 sur les bandeaux étirés de la salle : la largeur suit le contenu, à sa place actuelle |
| 3 | Accueil de l'élève, tablette et ordinateur | Deux cartes de téléphone étirées sur toute la page, la flèche du Coran au milieu du vide. → Les deux cartes côte à côte, dans le même ordre | 21/11, même phrase ; 24/12 : « dessinés pour cet appareil, pas adaptés » |
| 4 | Accueil de l'adulte et page d'une classe, tablette couchée et petit ordinateur | « Ressources de la classe » coupé en deux lignes à côté de « Voir tout ». → Une ligne ; « Voir tout » finit au bord de la carte | 24/12, même phrase |
| 5 | Accueil de la famille, tablette couchée et petit ordinateur | « Voir tout » tombait sous « Avant le prochain cours », de travers. → Sur la même ligne, au bord de la carte | 24/12, même phrase |
| 6 | Navigation de la présentation guidée, tablette et ordinateur | Le logo n'était pas au milieu de sa colonne. → Il l'est | 24/12, même phrase |
| 7 | « Suivi » de la famille, tablette debout | « Présence partielle · 23 min » sur deux lignes, à côté d'une colonne presque vide. → Une ligne | 24/12, même phrase |
| 8 | Accueils, tablette et ordinateur | « Durée » plus haut que sa valeur ; la Bibliothèque un peu trop près de la carte du dessus. → Même hauteur ; le même espace qu'entre les autres cartes | 24/12, même phrase |

**Sur téléphone, rien ne change** : les cinq écrans d'accueil et de suivi ont été comparés point par point, avant et après,
sur une largeur de téléphone (390) ; ils sont identiques.

**Un effet à connaître** : sur un ordinateur de 1280, la colonne « Commun à toutes vos classes » est un peu moins large (320
au lieu de 360), pour laisser la place à deux classes.

Une seule barre de défilement par écran, celle de la page : inchangé.

## À essayer, une fois le lot en ligne

1. Une tablette debout, un compte élève : l'accueil montre ses deux cartes côte à côte.
2. La même tablette, pendant un cours : toucher la page, le temps restant est une petite pastille en haut.
3. Un compte enseignant, « Classes » : deux classes par rangée.
4. Un compte famille, tablette couchée : « Avant le prochain cours » et « Voir tout » sur la même ligne.

## Les images

`avant/` montre l'application telle qu'elle est aujourd'hui, `apres/` montre ce lot. Le nom finit par la largeur : 768 (tablette debout),
1024 (tablette couchée), 1280 et 1440 (ordinateurs).

| Image | Ce qu'il faut regarder | N° |
| :-- | :-- | :-- |
| `classes-enseignant-*` | deux classes par rangée à 768 et 1280 ; rien ne change à 1024 ni à 1440 | 1 |
| `salle-eleve-*` | le temps restant, en haut, à 768 et 1024 ; rien ne change à 1280 ni à 1440 | 2 |
| `accueil-eleve-*` | les deux cartes côte à côte | 3 |
| `accueil-adulte-*` | « Ressources de la classe » à 1024 et 1280 ; « Durée » en face de « 45 min » | 4, 8 |
| `accueil-famille-*` | « Avant le prochain cours » à 1024 et 1280 ; l'espace au-dessus de « Bibliothèque » | 5, 8 |
| `accueil-eleve-guide-*` | le logo, en haut de la navigation | 6 |
| `suivi-famille-*` | « Présence partielle · 23 min » à 768 | 7 |

## Pour les agents

- Images : `CAPTURE_DIR=<dossier> flutter test test/capture/tablette_ordinateur_lot1_capture_test.dart` (le même fichier rend
  « avant » sur `main`, ici `d49bd3fe7`), puis réduites à la densité 1 et à 128 couleurs.
- Les réglages partagés : `AppGabarit.colonnes` et `GrilleCartes` (`pile_cartes.dart`), le commit « Socle » que ce lot
  partage avec la branche `claude/tablette-ordinateur-lecteur` ; `TitreEtLien` (`section_header.dart`) ;
  `ActionPrincipale.affleurantEnFin`, le miroir d'`affleurant` ; `Skeleton.grille`, l'attente de cartes côte à côte.
- Critères : `test/features/tablette_ordinateur_lot1_test.dart`, `test/core/widgets/grille_cartes_test.dart`,
  `test/core/widgets/action_principale_affleurante_test.dart`, `test/features/dynamique_chrono_salle_test.dart`.
- Revue : `docs/current/UX_REVIEW_TABLETTE-ORDINATEUR-1.md`.
