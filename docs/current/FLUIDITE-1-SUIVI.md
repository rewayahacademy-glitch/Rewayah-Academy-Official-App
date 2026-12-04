# FLUIDITÉ-1, défilement : suivi (PR #819)

Ce lot répond aux deux vidéos que le directeur a filmées le 03/12/2026 sur son téléphone.
Ce fichier dit ce qui est branché, ce qui n'est pas prouvé, la mesure, et la preuve que le
directeur doit faire.

## Ce qui n'est PAS prouvé (à lire d'abord)

1. **On ne sait pas si le plafond corrige le geste filmé.** La vitesse réelle des gestes du
   directeur n'est pas connue : elle n'a jamais été mesurée sur son téléphone. Si son petit
   geste part sous 4 000 points par seconde, le plafond ne change rien pour lui.
2. **Une page courte arrive encore au bout.** Avec le plafond, un lancer parcourt au plus
   2 217 points, soit environ 2,4 hauteurs d'un écran de 915 points. Mesuré : sur une page de
   2 écrans, un lancer à 4 000 comme à 8 000 points par seconde atteint encore la fin
   (`test/core/app_defilement_test.dart`, groupe (a)).
3. **La feuille de reprise du cahier** (vidéo 2, à 1,55 s) n'est pas traitée. Elle s'ouvre par
   `AppBottomSheet.ouvrir` (`lib/features/cahier/selecteur_reprise.dart:87`), en dehors de
   `PageShell`. Le pilote a fait le choix B le 04/12/2026 : poser une physique dans
   `AppBottomSheet` toucherait toutes les feuilles.
4. **L'arrêt net en butée** de la vidéo 1 ne change pas. Le bord reste celui de `main`.

## Ce qui est branché (arbitrage du pilote, 04/12/2026, consigne 34)

`PhysiqueLancerPlafonne` est dans `lib/core/theme/app_defilement.dart`. Le plafond est écrit
dans une constante nommée, `PhysiqueLancerPlafonne.plafond = 4000`. Cette physique est posée
sur le défilement principal de `PageShell` (`lib/core/widgets/page_shell.dart:1236` et
`:1284`) par `AppDefilement.page`.

- **Ce qu'elle change** : elle plafonne la vitesse d'un lancer à 4 000 points par seconde.
  Elle le fait deux fois : à la mesure du geste (`maxFlingVelocity`) et au lancement de la
  simulation. Sur iOS, l'élan qui s'ajoute d'un lancer au suivant ne dépasse donc pas non plus
  le plafond.
- **Où elle s'applique** : sur Android et iOS, web mobile compris, car la plateforme est celle
  du système du téléphone. Elle vaut pour les pages qui se tirent pour actualiser comme pour
  les autres. Elle reste aussi en mouvement réduit, parce que c'est plus sûr : il y a moins de
  mouvement.
- **Ce qui ne change pas** :
  - le bord, qui reste celui de la plateforme (`ClampingScrollPhysics` sur Android,
    `BouncingScrollPhysics` sur iOS) ;
  - un lancer plus lent que 4 000, qui parcourt la même distance qu'avant ;
  - le geste « tirer pour actualiser » ;
  - les ordinateurs (souris, molette, pavé tactile), où rien n'est posé ;
  - le `PageView` du mushaf et des visages, les feuilles, les champs de texte, et les listes
    qui posent leur propre physique.
- **Ce qui est retiré** : la butée élastique des versions précédentes de la PR
  (`PhysiqueButeeElastique`). Elle n'était plus appliquée nulle part en production. Ses tests
  sont retirés avec elle.

## La mesure : distance d'un lancer avant et après

Ce sont des points, mesurés par la simulation du SDK (`ClampingScrollSimulation`,
`scroll_physics.dart:895`, Flutter 3.47.9), sans appareil. Les tests mesurent un peu plus
(par exemple 2 217 au lieu de 2 157 à 4 000), parce qu'ils ajoutent le petit glissé de 60
points du doigt avant le lâcher.

| Vitesse au lâcher (points/s) | Avant (`main`) | Après (plafond 4 000) |
| ---: | ---: | ---: |
| 1 500 | 393 | 393 (inchangé) |
| 3 000 | 1 309 | 1 309 (inchangé) |
| 4 000 | 2 157 | 2 157 (inchangé) |
| 6 000 | 4 361 | 2 157 |
| 8 000 | 7 186 | 2 157 |

Dans les tests, avec le glissé de 60 points :
- à 8 000 points par seconde, 7 246 points sans plafond contre 2 217 avec ;
- à 1 500 points par seconde, 453 points dans les deux cas.

## Ce que le directeur doit refaire sur son téléphone (preuve, après fusion)

1. Refaire les gestes de la vidéo 1, sur les mêmes pages et de la même façon (6,5 s, 8,4 s,
   15,5 s et 18 s).
2. Regarder où la page s'arrête :
   - si elle s'arrête maintenant avant le bout, le plafond corrige le geste ;
   - si elle arrive encore au bout, le geste part sous 4 000, ou la page fait moins de
     2,4 hauteurs d'écran : le plafond ne suffit pas, et il faudra mesurer la vitesse réelle
     de son geste (point 1 ci-dessous).
3. Vérifier que « tirer pour actualiser » se fait comme avant.
4. Ne pas refilmer la feuille de reprise du cahier : elle n'a pas changé.

## Pour aller plus loin, si le plafond ne suffit pas

1. Mesurer la vitesse réelle des gestes du directeur. La trace `TraceLancer`
   (`app_defilement.dart`) ne marche qu'en build debug local. Elle ne marche ni dans la PWA
   publiée (`flutter build web`, `.github/workflows/flutter-deploy.yml:150`), ni dans
   l'aperçu Vercel, ni dans une APK. Une autre façon de mesurer : filmer à 60 images par
   seconde et compter les images entre le lâcher et l'arrêt.
2. Baisser le plafond, ou toucher à la décélération. Les deux se décident seulement sur ordre
   du directeur.

## Diagnostic du symptôme (rappel)

| Piste | Verdict |
| :--- | :--- |
| Physique (`ClampingScrollPhysics` d'Android) | **Cause probable.** La distance d'un lancer croît d'environ 3,3 fois quand la vitesse double (tableau ci-dessus) |
| Vitesse de lancer | **Inconnue.** Elle n'a jamais été mesurée sur le téléphone du directeur, et on ne sait pas si le navigateur du téléphone la surestime |
| Hauteur de page | **Aggrave, à confirmer.** Plus une page est courte, plus un lancer donné l'amène au bout. La hauteur des pages filmées n'a pas été mesurée |
| Contenu qui arrive en retard | **Écartée faute d'indice.** `_defileurPour` (`page_shell.dart:1099`) garde la position quand la page change de mode |
