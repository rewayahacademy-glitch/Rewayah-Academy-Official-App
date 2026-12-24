# UX_REVIEW_TABLETTE-ORDINATEUR-2 : les quatre listes de la direction, dessinées pour la tablette et tenues sur l'ordinateur (24/12/2026)

- **Ordres** : directeur, 24/12/2026, « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas
  adaptés… surtout pour les tablettes » ; 21/11/2026, « sur ordinateur, jamais une carte ou une colonne de téléphone étirée
  sur toute la largeur », chaque écran vérifié à 1280 et 1440.
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `DECISION-LISTES-2026-10-23.md` (tableau à partir de 1200, une rangée de
  commandes, lignes denses, rien de coupé) ; `DEFINITION-PAGE-ORDINATEUR-2026-11-06.md` (B1 à B10) ;
  `DECISION-ANTI-GENERIQUE-2026-12-03.md` §3 ; `DECISION-DEFILEMENT-2026-11-01.md`.
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot2/LIRE.md`.
- **Pages** : Élèves, Familles, Classes, Inscriptions. Les autres pages de la direction ne sont pas dans ce lot.

## D'abord : ce qui est faux sur `main`, et ce qui n'est pas prouvé

Mesuré sur `main` (`2718ce1d2`) avec les données inventées des tests, l'heure de La Mecque comprise :

| Où | Défaut |
| :-- | :-- |
| Classes, 1200 à 1440 | une classe « Pas encore commencée » déborde de sa colonne (73 points à 1200, 55 à 1280, 36 à 1366, 19 à 1440) ; son nom s'écrit une lettre par ligne |
| Classes, 1200 et 1280 | des noms de classe et « Sans enseignant » coupés dans un mot |
| Élèves, 1200 à 1440 | la date d'entrée coupée dans l'année (à 1440, dès le 10 du mois) ; à 1200, les menus de la tête débordent de 55 points (67 en anglais), davantage quand « Absences répétées » est choisi (169 ; 89 à 1280) |
| Élèves, toutes les largeurs d'ordinateur | choisir un suivi allume aussi le menu « Paiement » |
| Familles, 768 et 1024 | « Noms à vérifier » hors de l'écran, derrière une barre de défilement |
| Inscriptions, 1200 et 1280 | « À décider » coupé en deux lignes dans sa pastille |

- Statut : `présent dans le code`, `testé localement`. Ni `testé sur staging`, ni `déployé`. Aucune vraie tablette.
- Le lot ne touche ni une permission, ni un état du serveur, ni un texte : aucune migration, aucun mot nouveau.

## La cause commune

1. **Une ligne de tablette était une ligne de téléphone élargie.** Sous 1200, `DataCollection` empile tout sous le nom ;
   640 à 896 points de large n'y changeaient rien.
2. **Chaque commande prenait sa rangée**, étirée par sa colonne : quatre rangées avant la première ligne.
3. **Au-dessus de 1200, les colonnes se partageaient la place sans savoir ce qu'elles portent** : une pastille plus large
   que sa colonne écrasait le nom.

## Les propositions, confrontées aux règles

Sources lues en ligne le 24/12/2026 : Flutter, [Large screen devices](https://docs.flutter.dev/ui/adaptive-responsive/large-screens)
et [Best practices for adaptive design](https://docs.flutter.dev/ui/adaptive-responsive/best-practices) ; Android,
[Use window size classes](https://developer.android.com/develop/ui/compose/layouts/adaptive/use-window-size-classes) ; Nielsen
Norman Group, [Data Tables: Four Major User Tasks](https://www.nngroup.com/articles/data-tables/) (P. Laubheimer, 03/04/2022).
GOV.UK exclu.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| Les commandes d'une liste sur une rangée, deux au plus quand la place manque (`RangeeCommandes`) | `DECISION-LISTES` §5 ter.3, « une seule rangée de commandes » ; Flutter : « neither text nor boxes should take up the full screen width » | Conforme | Chaque commande garde la largeur de ses mots ; la recherche prend le reste, jusqu'à 640 ; ce qui ne tient pas passe entier à la rangée suivante, jamais de défilement en largeur | « Réglages des classes » garde sa rangée à 768 ; de 600 à 743, trois rangées |
| Les filtres se voient ou se rangent sous « Plus » | NN/g : les filtres doivent être « discoverable, quick, and powerful » ; FILTRES-1 | Conforme | Les deux filtres de Familles se voient à toutes les largeurs dès 768 ; aucune barre de défilement | À 768, « Mes dossiers » et « Langue » passent sous « Plus ». Élèves, de 1366 à 1475 environ, « Mes dossiers » et « Fuseau à confirmer » aussi, puis « Fuseau à confirmer » seul jusqu'à 1590 : `main` montrait « Mes dossiers » à 1440, trente points manquent pour le garder sans couper l'aide de la recherche |
| Sur une tablette, l'état se lit à côté du nom (`partTablette`) | NN/g : les points à comparer « in close proximity » ; lignes denses de `DECISION-LISTES` §5 ter.5 | Conforme | Une zone par colonne à pastilles, au même endroit d'une ligne à l'autre ; vide, elle garde sa place ; trop étroite (nom sous 232, pastilles sous 136), elle n'est pas posée | Au texte agrandi de plus de 30 % et en présentation guidée, la ligne empilée reste |
| La première colonne garde un nom lisible | `DECISION-LISTES` §5 quater.5, « le nom sur une ligne […], l'état dessous » ; NN/g : « first column should be a human-readable record identifier » | Conforme | `AvatarNom.finSousLeNom` : la pastille passe sous le nom au lieu de le serrer | Les lignes concernées ont 72 à 80 points au lieu de 56 |
| Une colonne ne descend pas sous son mot le plus long (`largeurMin`) | `DECISION-LISTES`, « jamais tronqué » ; WCAG 2.2, 1.4.4 (texte agrandi) | Conforme | Les colonnes sans besoin se partagent le reste ; un en-tête n'est jamais plus étroit que son mot | À 1200, « Sous le minimum », « Sans enseignant » et « Pas encore commencée » passent sur deux lignes dans leur pastille ; la date d'arrivée (Inscriptions) et un nom de titulaire long (Familles) aussi ; toujours entre leurs mots, sans hauteur de plus pour ces deux derniers |
| « Créer une classe » dans la tête de la page dès la tablette | `lib/CLAUDE.md`, « aucun élément ne recouvre un contenu à lire » ; `DECISION-LISTES` §5 quater : une action pleine dans la tête (3), le disque flottant « au téléphone » (7) | Conforme | La même place que sur ordinateur ; le disque reste au téléphone debout | **Un déplacement**, déclaré au tableau « Ce qui bouge » n° 4 |
| Les actions d'une page ne débordent plus sur celles de l'application (`PageShell`) | `lib/CLAUDE.md`, « aucun élément ne recouvre un contenu à lire » | Conforme | Les actions de la page reçoivent la place qui reste ; la rangée de filtres y range sous « Plus » ce qui dépasse | Aucun |
| « Grille » : deux cartes par rangée sur tablette ; « Par horaire » : deux dès 1024 | B5 ; directeur, 21/11 ; relecture du lot 1 : pas de retour à une colonne entre deux largeurs | Conforme | `GrilleCartes` du lot 1 remplace la grille propre à la page, qui est supprimée ; deux cartes voisines ont la même hauteur | « Par horaire » garde une carte à 768 : elle dit sept nombres |
| La barre des lignes cochées sur une ligne dès 640 | Relecture C-17, « une seule ligne » (dite dans `barre_selection.dart`) | Conforme | Le seuil se compare à la barre entière, plus à son intérieur : à 768, il lui manquait 32 points. La barre est partagée : « Comptes » la reçoit aussi (104 → 56 points de haut à 768) | Aucun |

## Ce que chaque largeur montre

Haut de la première ligne, et lignes entières visibles, en français :

| Page | 768 × 1024 | 1024 × 768 | 1280 × 900 | 1440 × 900 |
| :-- | :-- | :-- | :-- | :-- |
| Élèves | 344, 5 → 232, 10 | 344, 3 → 232, 7 | 7 → 9 lignes | 9 → 9 |
| Familles | 452, 7 → 380, 10 | 432, 4 → 300, 7 | 7 → 8 | 7 → 8 |
| Classes | 412, 7 → 296, 9 | 412, 5 → 236, 8 | 7 → 9 | 8 → 9 |
| Inscriptions | 284, 11 → 228, 12 | 284, 7 → 168, 9 | 10 → 10 | 10 → 10 |

`DECISION-LISTES` vise « environ dix lignes entières » à 1440 × 900 : neuf ou dix, sauf Familles (huit), que le bandeau
« Prochains changements d'heure » pousse de cent points vers le bas. Le bandeau n'est pas touché.

Les deux pertes : Inscriptions à 600 × 844 commence 4 points plus bas et montre sept demandes au lieu de huit ; Classes à
1200 et 1280 avec un texte agrandi de 30 % montre une classe de moins (six et sept).

## Vu, laissé tel quel, avec la raison

| Où | Ce qui reste | Pourquoi |
| :-- | :-- | :-- |
| Familles, toutes les largeurs | le bandeau « Prochains changements d'heure » prend cent points même quand il n'annonce rien | le retirer ou le réduire change ce que la page dit : ordre du directeur |
| « Par horaire » | les sept nombres d'une carte se rangent sur deux ou trois lignes, sans colonnes communes | comme aujourd'hui ; une vraie table des horaires serait un autre lot |
| Barre de navigation | Classes et Pédagogie portent la même icône | hors du lot |
| Élèves | « Mes vues » avant « Imprimer la liste » sur tablette, après sur ordinateur | l'ordre de chaque appareil est celui d'aujourd'hui |
| Élèves, Inscriptions | cocher une première ligne fait descendre la liste de la hauteur de la barre (68 points à 768, 116 avant ce lot) : un second appui au même endroit tombe sur la même ligne | comme aujourd'hui ; réserver la place de la barre serait une autre règle de `BarreSelection` |
| « Projection sur grand écran », ouverte à 390 | « Souleymane » et « Youssouf » coupés dans leur carte | une page faite pour un écran de salle ; comme aujourd'hui |

## Le téléphone

- **Debout** (390) : les quatre listes sont identiques avant et après, à l'octet, en français et en arabe.
- **Couché** : au-delà de 600 points de large, `AppGabarit.de` répond « tablette » ; ce n'est pas ce lot qui le décide. Les
  quatre pages y prennent donc les commandes groupées, l'état à côté du nom quand il a sa place, et « Créer une classe » en
  haut.

## Ce qui garde ces règles

- `test/features/tablette_ordinateur_lot2_test.dart` : les quatre pages dans leur vraie coquille, à huit largeurs en
  français, quatre en arabe et en anglais, texte ×2, vides et en erreur ; aucun mot coupé, rien hors de l'écran, aucune
  commande perdue ; le haut de la première ligne et le nombre de lignes ; « Grille » et « Par horaire » à sept largeurs dans
  les trois langues.
- `test/core/widgets/rangee_commandes_test.dart`, `test/core/widgets/data_collection_tablette_test.dart`,
  `test/widgets/page_shell_actions_tete_test.dart` ; des cas ajoutés à `avatar_nom_test`, `selecteur_section_test` et
  `barre_selection_test`.
- **Manque** : le garde-fou permanent (`test/web_bureau/garde_bureau_test.dart`) ne regarde que 1440, pour toutes les autres
  pages.
