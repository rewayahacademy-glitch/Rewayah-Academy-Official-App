# FLUIDITÉ-1, défilement : suivi (PR #819)

Lot ouvert après les deux vidéos du directeur du 03/12/2026 sur son téléphone. Ce fichier
dit ce qui est branché, ce qui ne l'est pas, ce qui n'est pas prouvé, la mesure, et la
preuve que le directeur doit faire.

## Ce qui n'est PAS prouvé, ou PAS couvert (à lire d'abord)

1. **Une page de moins de 3,4 écrans arrive encore au bout : le plafond n'y change rien.**
   Avec le plafond, un lancer parcourt au plus 2 217 points. Une page arrive donc à sa fin tant
   que son contenu ne dépasse pas l'écran plus 2 217 points, soit environ 3,4 hauteurs d'un
   écran de 915 points. Ce plafond n'est pas un correctif pour les pages courtes. C'est une
   limite connue (arbitrage du pilote du 04/12/2026), et aucun code n'est prévu pour elle.
2. **On ne sait pas si le plafond corrige le geste filmé.** La vitesse réelle des gestes du
   directeur n'est pas connue : elle n'a jamais été mesurée sur son téléphone. Si son petit
   geste part sous 4 000 points par seconde, le plafond ne change rien pour lui.
3. **Les écrans hors de `PageShell` ne sont pas couverts** :
   - la salle et le lecteur du Coran (`MushafPage`, et le lecteur de l'Interface guidée dans
     `coran_accessibilite.dart`) ;
   - les feuilles du bas (`AppBottomSheet`, ouvertes dans leur propre route), dont la feuille
     de reprise du cahier de la vidéo 2 ;
   - les boîtes de dialogue ;
   - 32 fichiers `*_page.dart` de `lib/features` ne citent pas `PageShell` eux-mêmes. Ils
     peuvent la recevoir d'un composant intermédiaire : ils n'ont pas été vérifiés un par un.
4. **L'arrêt net en butée** de la vidéo 1 ne change pas : le bord reste celui de `main`.
5. Les mesures viennent des tests et de la simulation du SDK, pas d'un téléphone.

## Ce qui est branché (arbitrages du pilote, 04/12/2026, consigne 34)

- **La physique.** `PhysiqueLancerPlafonne` est dans `lib/core/theme/app_defilement.dart`,
  avec une constante nommée, `PhysiqueLancerPlafonne.plafond = 4000`. Elle plafonne la vitesse
  d'un lancer deux fois :
  - à la mesure du geste (`maxFlingVelocity`) ;
  - au lancement de la simulation. Sur iOS, l'élan qui s'ajoute d'un lancer au suivant
    (`carriedMomentum`) est donc ramené à 4 000 lui aussi.

  Le reste ne change pas : le bord, la décélération et les seuils restent ceux de la
  plateforme.
- **Où elle est posée.** `AppDefilement.plafonner` pose un `ScrollConfiguration` autour de
  toute `PageShell` (`lib/core/widgets/page_shell.dart`, à la fin de `build`). Ce
  `ScrollConfiguration` garde le comportement en vigueur (barres de défilement, débordement,
  appareils) et n'ajoute que le plafond.
- **Ce qui est couvert, sur Android et iOS, web mobile compris** : tout défilement d'une page
  `PageShell`, vertical comme horizontal.
  - Le défilement principal, sur les pages qui se tirent pour actualiser comme sur les autres.
  - Les listes des pages qui portent leur propre défilement (`defilante: false`) : listes de
    gestion, Élèves, Comptes, Familles, Messages, Studio, accueil du candidat.
  - Les rangées de filtres et les champs de texte de plusieurs lignes d'une page.
  - Dans tout `lib/`, seuls trois défilements posent une physique (relevé du 04/12/2026) :
    les deux défilements principaux de `PageShell` (`AlwaysScrollableScrollPhysics` quand la
    page se tire, comme sur `main`) et `DataCollection` en bloc
    (`NeverScrollableScrollPhysics`, qui ne défile pas). Aucun ne fixe sa propre vitesse
    maximale : tous les défilements d'une page reçoivent le plafond.
- **Comportement stable.** Le comportement plafonné est le même objet d'une reconstruction de
  la page à l'autre (mis en cache par comportement parent, et `PhysiqueLancerPlafonne` a un
  `==`). Un clavier qui s'ouvre, ou un provider qui reconstruit la page pendant un lancer, ne
  recrée plus les positions de défilement et ne coupe plus le lancer (test (g) ; sur la tête
  `98e5096a`, ce lancer s'arrêtait à 60 points au lieu de 2 217).
- **Mouvement réduit** : le plafond reste, parce que c'est plus sûr (moins de mouvement).
- **Ce qui ne change pas** :
  - le bord (`ClampingScrollPhysics` sur Android, `BouncingScrollPhysics` sur iOS) ;
  - un lancer de 4 000 points par seconde ou moins ;
  - le geste « tirer pour actualiser » ;
  - les ordinateurs (souris, molette, pavé tactile), où rien n'est posé ;
  - les écrans hors de `PageShell` (voir plus haut).
- **Ce qui est retiré** :
  - la butée élastique des premières versions de la PR, qui ne servait plus nulle part ;
  - la trace des lancers `TraceLancer`, qui ne marchait qu'en build debug local et restait
    morte en production.

## La mesure : distance d'un lancer, avant et après

Distances en points. La première colonne vient de la simulation du SDK
(`ClampingScrollSimulation`, Flutter 3.47.9), lâcher seul. Les tests ajoutent un petit
glissé de 60 points du doigt avant le lâcher. Ils vérifient les valeurs à 2 % près :
2 217 avec le plafond, 7 246 sans plafond à 8 000, et 453 à 1 500. Si une montée de Flutter
les change, le test devient rouge et ce tableau se corrige.

| Vitesse au lâcher (points/s) | SDK, `main` | SDK, plafond | Tests, `main` | Tests, plafond |
| ---: | ---: | ---: | ---: | ---: |
| 1 500 | 393 | 393 | 453 | 453 |
| 3 000 | 1 309 | 1 309 | non mesuré | non mesuré |
| 4 000 | 2 157 | 2 157 | 2 217 | 2 217 |
| 8 000 | 7 186 | 2 157 | 7 246 | 2 217 |

Les mêmes valeurs sont mesurées dans une `DataCollection` de 400 lignes, posée dans une page
`defilante: false` : 2 217 points avec le plafond à 4 000 comme à 8 000, et 7 246 sans
plafond à 8 000.

## Ce que le directeur doit refaire sur son téléphone (preuve, après fusion)

1. Refaire les gestes de la vidéo 1, sur les mêmes pages et de la même façon (6,5 s, 8,4 s,
   15,5 s et 18 s), puis sur une liste de gestion (Élèves, par exemple).
2. Regarder où la page s'arrête.
   - **Sur une page de moins de 3,4 écrans de contenu, elle arrivera encore au bout** : c'est
     attendu, le plafond n'y change rien.
   - Sur une page plus longue, si elle s'arrête maintenant avant le bout, le plafond corrige
     le geste.
   - Si une longue page arrive encore au bout, son geste part sous 4 000 : il faudra mesurer
     la vitesse réelle de son geste (voir plus bas).
3. Vérifier que « tirer pour actualiser » se fait comme avant.
4. Ne pas refilmer la feuille de reprise du cahier : elle n'a pas changé.

## Pour aller plus loin, si le plafond ne suffit pas

1. Mesurer la vitesse réelle des gestes du directeur. Aucun outil n'est branché. On peut
   filmer à 60 images par seconde et compter les images entre le lâcher et l'arrêt.
2. Baisser le plafond, ou toucher à la décélération. Ces deux choix ne se font que sur ordre
   du directeur.

## Diagnostic du symptôme (rappel)

| Piste | Verdict |
| :--- | :--- |
| Physique (`ClampingScrollPhysics` d'Android, `ClampingScrollPhysics.createBallisticSimulation` du SDK) | **Cause probable.** La distance croît d'environ 3,3 fois quand la vitesse double |
| Vitesse de lancer | **Inconnue.** Elle n'a jamais été mesurée sur le téléphone du directeur |
| Hauteur de page | **Aggrave.** En dessous de 3,4 écrans de contenu, même un lancer plafonné atteint la fin. La hauteur des pages filmées n'a pas été mesurée |
| Contenu qui arrive en retard | **Écartée faute d'indice.** `_defileurPour` (`page_shell.dart`) garde la position quand la page change de mode |
