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
- Relecture indépendante du 24/12/2026 (tête `e949b1476`) : fusionnable après retouches, aucun bloquant. Les retouches
  sont dans ce document : « Classes » à une seule règle, une largeur pour « La séance est finie », la flèche de « Voir
  tout » gardée partout, « Foyer » sur la grille commune, le téléphone debout séparé du téléphone couché.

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
| Le nombre de colonnes se calcule sur la place reçue (`AppGabarit.colonnes`, `GrilleCartes`, « Foyer » compris) | Flutter : « The number of columns should be based on the size of the window and not the size of the physical device » | Conforme, et plus strict : la place reçue par la grille, navigation déduite | Colonnes = combien de cartes de 300 tiennent, au texte de l'usager ; trois au plus | Aucun |
| « Classes » de l'enseignant en grille plutôt qu'étirées (`GrilleCartes`) | Flutter : « neither text nor boxes should take up the full screen width » ; B5 ; directeur, 21/11 | Conforme | Deux par rangée de 744 à 1440 points d'écran, sans retour à une seule ; cartes d'une rangée de même hauteur ; 16 entre elles (K-55) | À côté de « Commun », le minimum d'une carte est 256 au lieu de 300 : 268 mesurés à 1024, 260 à 1200, aucun mot coupé en français, anglais et arabe. La pastille « Aucune séance prévue » passe sur deux lignes à 1200 |
| « Commun à toutes vos classes » cède 40 points à 1024, et de 1200 à 1280 | B8 ; rien ne se déplace | Conforme | 320 au moins (son titre tient sur une ligne), 360 dès que les cartes ont leurs 300 | Aucun |
| Les deux cartes de l'accueil de l'élève côte à côte dès que deux cartes de 300 tiennent : 616 points de contenu, soit environ 744 d'écran | B5 (une carte seule sur sa rangée : 800 au plus) ; directeur, 21/11 | Conforme | La même grille ; l'ordre de lecture reste cours, puis Coran ; l'attente prend la même forme (`Skeleton.grille`) | De 600 à 743 : l'une sous l'autre, comme aujourd'hui |
| Un titre et son « Voir tout » sur une ligne, le lien au bord de la carte (`TitreEtLien`) | Gestalt, continuité ; `lib/CLAUDE.md`, « on corrige le composant partagé » | Conforme | Le titre prend ce que le lien lui laisse, au lieu des deux tiers. Le bouton reste `ActionPrincipale` à toutes les largeurs ; `affleurantEnFin` est le miroir d'`affleurant` | Sous 600 : inchangé |
| Dans une colonne étroite, le titre, le lien et sa flèche restent sur une ligne | Le lien reste en face de ce qu'il ouvre ; rien ne disparaît à une seule largeur | Conforme | `EnteteSection` mesure ses textes : les écarts se resserrent d'abord (1280), le titre et son icône prennent la taille du téléphone ensuite (1024, 302 points) ; à texte agrandi, le lien passe sous le titre. La flèche n'est jamais retirée | Aucun |
| La pastille du temps, dans la salle, prend la largeur de ses mots dès 600 | Décision du 12/12 (`REPRISE-2026-12-11/LIRE-EN-PREMIER.md` §SALLE-ELEVE, points 3 et 9) | Conforme | `Align` au coin de début, même place ; miroir en arabe vérifié | Aucun |
| « La séance est finie » a une seule largeur, que la personne soit déjà là ou qu'elle entre après l'heure | Le même état se montre de la même façon à tous ; les messages de la fin (« La séance est finie », « La salle ferme dans… », le décompte) gardent une même barre, sans sauter de l'un à l'autre | Conforme | La largeur ne dépend plus d'une barre mesurée avant la fin : 480 au plus dès 840, la colonne à 1280 avec une page | Sous 840 : inchangé, toute la largeur utile (décision du décompte) |
| « Suivi » de la famille : la colonne de l'état s'élargit | B4 ; une durée ne se sépare pas de son état | Conforme | Parts 2, 3, 3 au lieu de 3, 4, 3 | Aucun |
| Le logo guidé au milieu de sa cible | Alignement sur les icônes de la même colonne | Conforme | `BrandLogo` centre le dessin dans sa cible | Téléphone debout : inchangé |

## Vu, laissé tel quel, avec la raison

| Où | Ce qui reste | Pourquoi |
| :-- | :-- | :-- |
| Salle de l'élève, 1024 | micro, caméra et « quitter » couvrent un morceau de la dernière ligne, alors que 237 points restent vides de chaque côté | les poser dans la marge les déplace : ordre du directeur |
| Salle, 768 | « La séance est finie » prend toute la largeur de la page (608), pour tous | sous 840, la barre de la fin suit la décision du décompte du téléphone ; la raccourcir sur une tablette debout demande un ordre |
| Accueil de l'élève, carte du Coran | la flèche s'arrête 40 points avant le bord de la carte à 1280, 120 à 1440 | le contenu de la carte tient dans 400 points, décision existante et testée |
| Téléphone debout | « Durée » 4 points plus haut que sa valeur ; 12 points au lieu de 16 au-dessus de la Bibliothèque | B10, « le téléphone ne change pas » : à corriger dans un lot du téléphone |

## Le téléphone

- **Debout** (390) : neuf écrans rendus avant et après, en français, l'accueil de l'élève et la salle aussi en arabe.
  Aucun point de différence avant réduction des images.
- **Couché** : au-delà de 600 points de large, `AppGabarit.de` répond « tablette » (rail sur le côté, marges de 24) ; ce
  n'est pas ce lot qui le décide. Ce qui y change donc : les deux cartes de l'accueil de l'élève et deux « Classes » par
  rangée dès environ 744 points, la pastille du temps restant et la largeur de « La séance est finie », la colonne de l'état
  de « Suivi », le logo guidé, la hauteur commune de deux cartes voisines de « Foyer » ; plus bas dans la page, « Voir
  tout » au bord de sa carte, « Durée » et l'écart de 16 au-dessus de la Bibliothèque.

## Ce qui garde ces règles

- `test/core/widgets/grille_cartes_test.dart` : colonnes selon la place, texte agrandi, rangées égales, arabe.
- `test/core/widgets/action_principale_affleurante_test.dart` : le texte du bouton touche le bord, français et arabe.
- `test/features/tablette_ordinateur_lot1_test.dart` : 57 cas, un critère par défaut, aux quatre largeurs ; « Classes »
  à sept largeurs avec sa marge, puis tous les 12 points de 744 à 1700 ; la flèche de « Voir tout » tous les 12 points de
  600 à 1440, dans les trois langues.
- `test/features/salle_decompte_barre/decompte_dans_la_barre_test.dart` : « La séance est finie », déjà là ou arrivé après,
  de 390 à 1280, français et arabe, avec et sans page. Le même essai échoue sur `main` (12 cas sur 28).
- `test/features/dynamique_chrono_salle_test.dart` : la pastille à 768 et 1024, français et arabe ; le téléphone debout inchangé.
- **Manque** : le garde-fou permanent (`test/web_bureau/garde_bureau_test.dart`) ne regarde que 1440. Rien ne surveille
  encore toutes les routes à 768, 1024 et 1280.
