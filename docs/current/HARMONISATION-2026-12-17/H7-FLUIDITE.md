# H7 : des pages qui s'ouvrent vite, un défilement sans saccade, aucun trait fugitif

Directeur, 17/12/2026 : « Les pages se chargent très difficilement. Les scrolls glitch. […] Surtout côté admin. Les pages
côté admin sont très lourdes, surtout la page d'accueil, la page dashboard. Et il y a aussi des petits glitches qui
affichent des traits à quelques millisecondes sur les écrans autour de la dashboard ou bien autour de la séance dans les
salles. Ce sont des lignes qui traversent l'écran du bas vers le haut ou bien de gauche à droite, très fines, très
désagréables, comme s'il y avait un contenu en dessous qui se bat avec la première couche pour s'afficher. […] Peut-être
que c'est lié à mon téléphone, mais en tout cas […] elle doit être bien pensée. »

Côté serveur, les fonctions lentes sont du lot H9 (`H9-BASE.md` §1 : `com_lister_fils` à 1 s en moyenne). Ce lot traite
le client.

## 1. Temps 1 : mesurer et trouver la cause, avant toute correction (`H7-DIAGNOSTIC.md`)

1. **Tableau de bord de la direction** (`lib/features/admin_tableau/`, `bento_vivant.dart`) et coquille de la direction
   (`admin_shell.dart`, `nav_shell.dart`) : la liste exacte des appels au serveur au chargement et pendant que la page
   reste ouverte (fichier, fonction, fréquence). Toute lecture périodique (`Timer.periodic`, `Stream.periodic`, relecture
   à chaque reconstruction, `ref.invalidate` en boucle, `.stream()` en double) est nommée. Les compteurs de la barre
   (messages non lus, cloche) : qui les relit, combien de fois par minute.
2. **Les traits fugitifs.** Hypothèses à confirmer ou écarter, une par une, avec une preuve :
   - bords anti-crénelés de couches empilées à des positions fractionnaires (rapport de pixels non entier des téléphones,
     ex. 2,625 ou 2,75) : `ClipRRect` / `Clip.antiAlias` sur un contenu qui défile, cartes de même couleur que le fond
     posées bord à bord, en-tête collant au-dessus d'une liste, ombres ou fonds peints en deux couches ; la couche du
     dessous apparaît un instant à travers le bord (« un contenu en dessous qui se bat ») ;
   - la lumière animée `HaloLumiere` (`lib/core/widgets/halo_lumiere.dart`, `MaskFilter.blur`, tour animé) et les
     animations qui repeignent sans `RepaintBoundary` ;
   - dans la salle, la vidéo LiveKit sur le web est un élément HTML (vue de plateforme) : CanvasKit découpe l'écran en
     plusieurs toiles au-dessus et au-dessous de la vidéo ; aux bords de ces toiles, sur un rapport de pixels
     fractionnaire, des lignes d'un pixel apparaissent quand les commandes flottantes bougent ;
   - toute autre cause trouvée dans le code.
   Méthode : construire l'application pour le web en local (`flutter build web --profile` avec `PLAYGROUND=true` et les
   données de démonstration, ou les tests de widget), l'ouvrir dans Chromium (Playwright est installé) avec
   `deviceScaleFactor` 2,625 et 2,75, faire défiler le tableau de bord et une page de la salle de démonstration image par
   image, et comparer les images (une ligne d'un pixel d'une autre couleur qui n'existe pas à l'arrêt). Joindre les
   images qui montrent le trait, et les mêmes après la correction.
3. **Défilement** : DevTools ou `flutter run --profile` sur le web ne sont pas disponibles sur cette machine sans écran :
   mesurer avec Playwright (`performance.now()` entre images pendant un défilement scripté) le nombre d'images au-dessus
   de 16,7 ms, avant et après.

## 2. Temps 2 : corriger

- Une seule lecture par donnée et par écran ; plus aucune lecture périodique là où un signal existe (`com_signaux`,
  Realtime) ; les compteurs de la barre se relisent sur signal, pas sur horloge.
- Le tableau de bord affiche son premier contenu sans attendre la fin de toutes les lectures (chaque bloc a son état
  chargement, jamais la page entière bloquée) ; 3 appels au plus avant le premier contenu.
- Les traits : corriger **la cause trouvée**, une fois, dans le composant commun (jamais écran par écran) ; rien ne se
  déplace, rien ne change d'aspect à l'arrêt (le directeur l'interdit sans son ordre).

## 3. Objectifs et preuves

DIR-1 et DIR-2 (00-LIRE-D-ABORD §2). Avant / après chiffrés (appels, temps du premier contenu, images lentes), images des
traits avant / après, tests de widget des blocs touchés, la liste « Vérifier avant de dire que c'est fait » de CLAUDE.md.

## 4. Zone

`lib/features/admin_tableau/`, `lib/core/widgets/` (coquilles, lumière, composants de liste et de défilement), fournisseurs
des compteurs de la barre ; la salle seulement pour la cause des traits (pas de changement de mise en page). Pas de
migration (le serveur est le lot H9). Démarre **après** la fusion de H5-H6 (même coquille).
