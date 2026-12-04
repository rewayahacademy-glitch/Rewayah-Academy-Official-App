# FLUIDITÉ-1, défilement et butée : suivi (PR #819)

Lot ouvert après les deux vidéos du directeur du 03/12/2026 sur son téléphone Android.
Ce fichier dit ce qui est corrigé, ce qui ne l'est pas, et le diagnostic du symptôme principal.

## Ce qui n'est PAS corrigé (à lire d'abord)

1. **Un petit geste amène la page à son bout** (vidéo 1, à 6,5 s, 8,4 s, 15,5 s et 18 s). Pas
   corrigé par la PR #819. Diagnostic ci-dessous ; aucun correctif n'est branché.
2. **La feuille de reprise du cahier** (vidéo 2, à 1,55 s) : pas traitée. Elle s'ouvre par
   `AppBottomSheet.ouvrir` (`lib/features/cahier/selecteur_reprise.dart:87`), hors de
   `PageShell`, et garde l'arrêt net d'avant. Raison (pilote, 04/12/2026, choix B) : poser la
   butée dans `AppBottomSheet` toucherait toutes les feuilles de l'application, et la fermeture
   d'une feuille au doigt n'a pas été mesurée avec une butée élastique.
3. **La butée élastique ne s'applique presque nulle part dans l'application.** Toute page qui
   défile est tirable pour actualiser (`RelectureGenerale`, `lib/app.dart:172`, puis
   `page_shell.dart:562`). Depuis l'arbitrage du 04/12/2026, une page tirable garde la physique
   de `main` (`AppDefilement.page`, `lib/core/theme/app_defilement.dart:60`). La butée élastique
   ne vaut donc que pour une `PageShell` qui ne se tire pas : en pratique, un test ou une page
   montée hors de l'application. L'arrêt net en butée filmé par le directeur reste donc tel quel
   en production.

## Ce que fait le code de la PR

| Où | Avant (`main`) | Après (PR #819) |
| :--- | :--- | :--- |
| Page qui se tire pour actualiser (toutes les pages qui défilent dans l'application), Android | `AlwaysScrollableScrollPhysics()` : `ClampingScrollPhysics`, arrêt net | Identique à `main` |
| `PageShell` qui ne se tire pas, Android, sans mouvement réduit | Arrêt net | Butée élastique (`PhysiqueButeeElastique`) : même lancer, même image d'arrivée, dépassement amorti puis retour |
| iOS, ordinateurs, mouvement réduit | Physique de la plateforme | Identique |
| Feuilles (`AppBottomSheet`), `PageView` du mushaf et des visages, champs de texte, listes | Physique de la plateforme | Identique |

## Diagnostic : un petit geste amène la page à son bout

**Cause la plus probable : la physique du lancer d'Android, sur des pages courtes.** Ce n'est
pas un défaut de code de l'application : c'est le comportement de `ClampingScrollPhysics`
appliqué à des pages de une à deux hauteurs d'écran. Non prouvé sur le téléphone du directeur :
la vitesse réelle de ses gestes n'a jamais été mesurée.

### Le chemin dans le code

- `lib/core/widgets/page_shell.dart:1236` et `:1284` : le défilement principal de la page.
  Sur Android, sa physique est `ClampingScrollPhysics` (celle de `MaterialScrollBehavior`),
  avant comme après la PR.
- SDK Flutter 3.47.9, `packages/flutter/lib/src/widgets/scroll_physics.dart:895`
  (`ClampingScrollPhysics.createBallisticSimulation`) : au lâcher du doigt, la vitesse mesurée
  lance une `ClampingScrollSimulation` (`widgets/scroll_simulation.dart:164`, durée calculée à
  la ligne 218).
- `packages/flutter/lib/src/gestures/constants.dart:95` : vitesse de lancer plafonnée à 8 000
  points par seconde (`kMaxFlingVelocity`). Seuil de lancer : 50 (`:90`).

### La mesure (simulation du SDK, 04/12/2026, sans appareil)

Distance parcourue par un lancer, selon la vitesse au lâcher du doigt :

| Vitesse (points/s) | Distance (points) | Durée | En 100 ms |
| ---: | ---: | ---: | ---: |
| 500 | 58 | 276 ms | 38 |
| 1 000 | 194 | 459 ms | 86 |
| 1 500 | 393 | 618 ms | 134 |
| 2 000 | 647 | 764 ms | 182 |
| 3 000 | 1 309 | 1 029 ms | 280 |
| 4 000 | 2 157 | 1 272 ms | 379 |
| 6 000 | 4 361 | 1 715 ms | 576 |
| 8 000 | 7 186 | 2 119 ms | 774 |

La distance croît bien plus vite que la vitesse : doubler la vitesse multiplie la distance par
environ 3,3. Si un geste court mais vif du pouce part entre 2 000 et 4 000 points par seconde
(ordre de grandeur supposé, non mesuré), il parcourt de 0,7 à 2,4 hauteurs d'un écran de 915
points : sur une page de 1,5 écran (contenu de 457 points sous l'écran), il arrive au bout.
`test/core/app_defilement_test.dart` lance à 1 500 points par seconde, après un glissé de 120
points, sur une page de 1,5 écran : la page atteint sa fin.

### Les quatre pistes demandées

| Piste | Verdict | Preuve |
| :--- | :--- | :--- |
| Physique | **Cause probable** | Tableau ci-dessus : à vitesse courante, la distance dépasse la hauteur d'une page de l'application |
| Vitesse de lancer | **Inconnue, à mesurer** | Aucune mesure sur le téléphone du directeur. La trace `TraceLancer` (`app_defilement.dart:328`) ne marche qu'en build debug local : ni la PWA publiée (`flutter build web`, `.github/workflows/flutter-deploy.yml:150`), ni l'aperçu Vercel, ni une APK ne l'écrivent. On ne sait pas non plus si le navigateur du téléphone surestime la vitesse |
| Hauteur de page | **Aggrave, à confirmer** | Plus la page est courte, plus un lancer donné l'amène au bout. La hauteur des pages filmées n'a pas été mesurée (vidéos non relues image par image par cet agent) |
| Contenu qui arrive en retard | **Écartée faute d'indice** | `_defileurPour` (`page_shell.dart:1099`) garde la position quand la page change de mode ; aucun saut vers la fin n'a été trouvé dans le code. Non prouvé par une vidéo image par image |

### Ce qu'il faut pour trancher, puis corriger

1. Mesurer la vitesse réelle des gestes du directeur : rendre la trace lisible dans la PWA
   publiée (aujourd'hui impossible, voir ci-dessus), ou filmer à 60 images par seconde et
   compter les images entre le lâcher et l'arrêt.
2. Correctif prêt, non branché : `PhysiqueLancerPlafonne` (`app_defilement.dart:281`, plafond
   de 4 000 points par seconde, soit 2 157 points au plus au lieu de 7 186). Il change le geste
   de toutes les pages : il ne se branche que sur ordre du directeur, dans un lot à lui.
