# UX_REVIEW_TABLETTE-ORDINATEUR-1 : les accueils, « Classes » et la salle prennent la place qu'ils reçoivent (24/12/2026)

- **Ordres** : directeur, 24/12/2026, « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas
  adaptés… surtout pour les tablettes » ; 21/11/2026, « sur ordinateur, jamais une carte ou une colonne de téléphone étirée
  sur toute la largeur ».
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `DEFINITION-PAGE-ORDINATEUR-2026-11-06.md` (B1 à B10) ;
  `DECISION-ANTI-GENERIQUE-2026-12-03.md` §3 (rien ne se déplace) ; `DECISION-DEFILEMENT-2026-11-01.md`.
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot1/LIRE.md`.
- **Hors de ce lot** : le Coran, la Bibliothèque, « Apprendre » et les livres de classe (branche
  `claude/tablette-ordinateur-lecteur`, confiée à la session du lecteur) ; les pages de la direction (lot 2).

## D'abord : ce qui n'est pas prouvé

- Statut : `présent dans le code`, `testé localement`. Ni `testé sur staging`, ni `déployé`. Aucune vraie tablette.
- Les captures sont des captures de test : vraies polices, données inventées. La salle et « Classes » ont aussi été vues dans
  un vrai navigateur (Chromium, données de démonstration) ; les accueils, non.
- Le lot ne touche ni une permission, ni un état du serveur, ni un texte : aucune migration, aucun mot nouveau.

## La cause commune

Les écrans décidaient sur la largeur de **l'écran** ou sur un nombre de colonnes écrit en dur. Or la navigation prend 80
points sur tablette et 256 sur ordinateur (`AppGabarit.largeurBarreLaterale`). Ce que le contenu reçoit vraiment :

| Écran | Navigation | Reçu par le contenu |
| :-- | :-- | :-- |
| 768 (tablette debout) | rail 80 | 640 |
| 1024 (tablette couchée) | rail 80 | 896 |
| 1280 | barre 256 | 960 |
| 1440 | barre 256 | 1120 |

## Les propositions, confrontées aux règles

Sources lues en ligne le 24/12/2026 : Flutter, [Large screen devices](https://docs.flutter.dev/ui/adaptive-responsive/large-screens) ;
Flutter, [Best practices for adaptive design](https://docs.flutter.dev/ui/adaptive-responsive/best-practices) ; Android,
[Use window size classes](https://developer.android.com/develop/ui/compose/layouts/adaptive/use-window-size-classes). GOV.UK
exclu.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| Le nombre de colonnes se calcule sur la place reçue (`AppGabarit.colonnes`) | Flutter : « The number of columns should be based on the size of the window and not the size of the physical device » | Conforme, et plus strict : la place reçue par la grille, navigation déduite | Colonnes = combien de cartes de 300 tiennent, au texte de l'usager ; trois au plus | Aucun |
| « Classes » de l'enseignant en grille plutôt qu'étirées (`GrilleCartes`) | Flutter : « neither text nor boxes should take up the full screen width » ; B5 ; directeur, 21/11 | Conforme | 2 par rangée à 768, 1280 et 1440 ; cartes d'une rangée de même hauteur ; 16 entre elles (K-55) | 1024 : une colonne, voir plus bas |
| « Commun à toutes vos classes » cède 40 points à 1280 | B8 ; rien ne se déplace | Conforme | 320 au lieu de 360, seulement si cela suffit à ranger deux classes | Aucun |
| Les deux cartes de l'accueil de l'élève côte à côte dès 600 | B5 (une carte seule sur sa rangée : 800 au plus) ; directeur, 21/11 | Conforme | La même grille ; l'ordre de lecture reste cours, puis Coran ; l'attente prend la même forme (`Skeleton.grille`) | Aucun |
| Un titre et son « Voir tout » sur une ligne, le lien au bord de la carte (`TitreEtLien`) | Gestalt, continuité ; `lib/CLAUDE.md`, « on corrige le composant partagé » | Conforme | Le titre prend ce que le lien lui laisse, au lieu des deux tiers. Le bouton reste `ActionPrincipale` à toutes les largeurs ; `affleurantEnFin` est le miroir d'`affleurant` | Sous 600 : inchangé |
| Dans une colonne étroite (302 points), le titre et le lien de la famille prennent la taille du téléphone | Le lien reste en face de ce qu'il ouvre ; à texte agrandi, il passe sous le titre | Conforme | `EnteteSection` mesure ses textes et choisit la plus grande forme qui tient | Aucun |
| La pastille du temps, dans la salle, prend la largeur de ses mots dès 600 | Décision du 12/12 (`REPRISE-2026-12-11/LIRE-EN-PREMIER.md` §SALLE-ELEVE, points 3 et 9) | Conforme | `Align` au coin de début, même place ; miroir en arabe vérifié | Aucun |
| « Suivi » de la famille : la colonne de l'état s'élargit | B4 ; une durée ne se sépare pas de son état | Conforme | Parts 2, 3, 3 au lieu de 3, 4, 3 | Aucun |
| Le logo guidé au milieu de sa cible | Alignement sur les icônes de la même colonne | Conforme | `BrandLogo` centre le dessin dans sa cible | Téléphone : inchangé |

## Vu, laissé tel quel, avec la raison

| Où | Ce qui reste | Pourquoi |
| :-- | :-- | :-- |
| Salle de l'élève, 1024 | micro, caméra et « quitter » couvrent un morceau de la dernière ligne, alors que 237 points restent vides de chaque côté | les poser dans la marge les déplace : ordre du directeur |
| « Classes », 1024 | une seule colonne de 512, à côté de « Commun » | le bloc devrait passer en haut, comme à 768 : ordre du directeur |
| Accueil de l'élève, carte du Coran | la flèche s'arrête 40 points avant le bord de la carte à 1280, 120 à 1440 | le contenu de la carte tient dans 400 points, décision existante et testée |
| Téléphone | « Durée » 4 points plus haut que sa valeur ; 12 points au lieu de 16 au-dessus de la Bibliothèque | B10, « le téléphone ne change pas » : à corriger dans un lot du téléphone |

## Ce qui garde ces règles

- `test/core/widgets/grille_cartes_test.dart` : colonnes selon la place, texte agrandi, rangées égales, arabe.
- `test/core/widgets/action_principale_affleurante_test.dart` : le texte du bouton touche le bord, français et arabe.
- `test/features/tablette_ordinateur_lot1_test.dart` : 45 cas, un critère par défaut, aux quatre largeurs.
- `test/features/dynamique_chrono_salle_test.dart` : la pastille à 768 et 1024, français et arabe ; le téléphone inchangé.
- **Manque** : le garde-fou permanent (`test/web_bureau/garde_bureau_test.dart`) ne regarde que 1440. Rien ne surveille
  encore toutes les routes à 768, 1024 et 1280.
