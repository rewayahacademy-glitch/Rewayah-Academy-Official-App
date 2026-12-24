# Tablette et ordinateur, lot 4 : la barre de défilement au bord de la fenêtre, et des noms entiers quand le texte est agrandi (24/12/2026)

Le directeur : « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas adaptés » (24/12/2026), et « La
liste doit être la page, et partout où il y a du contenu qui a besoin de scroll » (01/11/2026).

## D'abord : ce qui est faux aujourd'hui, et ce qui n'est pas prouvé

- **Aujourd'hui, en ligne, sur un ordinateur, la barre de défilement passe sur les cartes.** Dans Élèves, Familles, Classes,
  Inscriptions et dans la Bibliothèque, elle est posée sur le bord des lignes ou des livres, avant la marge, au lieu d'être au
  bord de la fenêtre. Sur un très grand écran, elle flotte au milieu du vide sur toutes les autres pages aussi ; et si la
  souris est dans ce vide, la molette ne fait rien.
- **Quand le texte de l'appareil est très agrandi, les noms sont coupés dans la liste des Messages** : « Sayyida … »,
  « Mariam… ». C'est vrai sur ordinateur, sur tablette et sur téléphone.
- **Rien n'est prouvé en production, et personne n'a encore essayé ce lot sur un vrai ordinateur.** Les images viennent des
  tests de l'application : les vraies polices, mais des personnes et des messages inventés.
- **Ce que l'on perd.** Quand le texte est très agrandi, l'heure passe sous le nom : chaque conversation prend une ligne de
  plus, on en voit donc un peu moins à la fois.

## Ce qui bouge par rapport à l'application actuelle

Aucun mot n'est nouveau. Les pages gardent leur largeur et leur place.

| N° | Où | Avant → après | Phrase du directeur |
| :-- | :-- | :-- | :-- |
| 1 | Toutes les pages, sur un ordinateur | La barre de défilement était au bord du contenu, sur les cartes. → Au bord de la fenêtre, à gauche en arabe. On peut toujours la tirer avec la souris | 01/11 : « La liste doit être la page, et partout où il y a du contenu qui a besoin de scroll » |
| 2 | Toutes les pages, sur un ordinateur | La molette ne faisait rien dans les marges, à gauche et à droite du contenu. → La page défile où que soit la souris | 01/11, même phrase |
| 3 | Messages, la liste, quand le texte est agrandi de moitié ou plus, sur tous les appareils | Le nom et l'heure se partageaient la ligne, le nom était coupé. → Le nom a toute la ligne, et une deuxième s'il le faut ; l'heure est dessous | 24/12 : « dessinés pour cet appareil, pas adaptés » |

Une page faite de deux colonnes qui défilent chacune (la liste des conversations et la conversation, par exemple) garde une
barre par colonne, au bord de sa colonne.

## Et le téléphone ?

**Au texte normal, et agrandi jusqu'à 30 %, rien n'a bougé.** À partir de la moitié, c'est le n° 3 : les noms sont entiers.
Un téléphone et une tablette n'ont pas de barre de défilement à tirer : les n° 1 et 2 ne les concernent pas.

## À essayer, une fois le lot en ligne

1. Un ordinateur, « Élèves » : tourner la molette. La barre apparaît tout au bord de la fenêtre, plus sur les lignes.
2. Attraper cette barre avec la souris et la tirer : la liste suit.
3. Un très grand écran, « Accueil » : mettre la souris dans le vide, à droite du contenu, et tourner la molette. La page
   défile.
4. Un téléphone : agrandir le texte dans ses réglages, ouvrir « Messages ». Les noms sont entiers, l'heure est dessous.
5. Le même téléphone, texte normal : rien n'a bougé.

## Les images

`avant/` montre l'application telle qu'elle est aujourd'hui, `apres/` montre ce lot. Le nombre du nom est la largeur : 390
(téléphone), 1024 (tablette couchée), 1280, 1440 et 1920 (ordinateurs).

**Commencer par `la-barre-avant-apres.png`** : le bord de la fenêtre, avant et après, sur trois pages.

| Image | Ce qu'il faut regarder | N° |
| :-- | :-- | :-- |
| `barre-eleves-1280`, `barre-familles-1440` | la petite barre grise, à droite : sur les lignes avant, au bord de la fenêtre après | 1 |
| `barre-bibliotheque-famille-1440`, `barre-bibliotheque-enseignant-1920` | la même barre, dans la Bibliothèque | 1 |
| `barre-direction-accueil-1920` | l'accueil de la direction sur un très grand écran : la barre quitte le vide | 1, 2 |
| `messages-famille-390-texte-150`, `messages-famille-390-texte-200` | le téléphone, texte agrandi de moitié puis doublé : le nom entier, l'heure dessous | 3 |
| `messages-enseignant-1024-texte-200`, `messages-direction-1440-texte-200` | la même chose sur une tablette couchée et un ordinateur | 3 |
| `messages-famille-390`, `messages-famille-390-texte-130` | rien : avant et après sont identiques | |

## Pour les agents

- Images : `CAPTURE_DIR=<dossier> flutter test test/capture/tablette_ordinateur_lot4_capture_test.dart` (le même fichier rend
  « avant » sur le code de `main`), puis réduites à 128 couleurs. Un ordinateur sous Windows, la molette au milieu de la page.
- 328 images des lots 1 à 4 et du lecteur, rendues avec et sans ce lot et comparées à l'octet : 284 identiques. Les 44 autres
  sont celles que ce lot vise : 24 de Messages, toutes à 150 et 200 % ; 20 d'un ordinateur, où les seuls points qui changent
  sont ceux de la barre, à son ancienne et à sa nouvelle place (et, sur l'accueil de la direction, l'heure écrite par la
  démonstration).
- La barre est dans la page commune, `lib/core/widgets/page_shell.dart` : ce qui défile prend toute la largeur, les marges
  passent dedans. Une liste qui défile elle-même (`defilante: false`) confie sa barre à la page si elle en a la largeur.
- Le nom sur deux lignes est dans la ligne commune, `lib/core/widgets/ligne_conversation.dart`, à partir du seuil du texte
  agrandi (`SeuilsTexteAgrandi`, 150 %).
- Critères : `test/core/widgets/barre_de_page_test.dart`, `test/core/widgets/ligne_conversation_test.dart`,
  `test/features/com_messages/messages_tablette_test.dart`, et `test/features/pages_par_appareil_test.dart` (seize pages réelles,
  aux tailles que les lots 1 à 3 ne regardaient pas).
- Revue : `docs/current/UX_REVIEW_TABLETTE-ORDINATEUR-4.md`.
