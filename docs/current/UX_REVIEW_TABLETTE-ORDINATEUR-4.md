# UX_REVIEW_TABLETTE-ORDINATEUR-4 : la barre de défilement au bord de la fenêtre, et des noms entiers quand le texte est agrandi (24/12/2026)

- **Ordre** : directeur, 24/12/2026, « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas
  adaptés… surtout pour les tablettes » ; 01/11/2026, « La liste doit être la page, et partout où il y a du contenu qui a
  besoin de scroll ». Pilote, 24/12/2026 : la barre de défilement est un lot à part ; dans Messages, « un nom coupé est un
  défaut », deux lignes à partir de 150 %, « aussi sur téléphone », et le téléphone reste identique au texte normal et à 130 %.
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `DECISION-DEFILEMENT-2026-11-01.md` (« Il n'y a qu'une barre de défilement par écran :
  celle de la page ») ; `lib/CLAUDE.md` (composants partagés) ; `DECISION-ANTI-GENERIQUE-2026-12-03.md` §3 ;
  `MESSAGERIE-MATRICE.md`.
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot4/LIRE.md`.
- **Pages** : toutes les pages de l'application sur un ordinateur (la règle est dans la page commune, `PageShell`) ; la liste
  des Messages au texte agrandi, sur tous les appareils (la règle est dans la ligne commune, `LigneConversation`).

## D'abord : ce qui est faux sur `main`, et ce qui n'est pas prouvé

Mesuré sur `main` (`f49d76039`) avec les lots 2 et 3, des données inventées, et la souris d'un ordinateur sous Windows :

| Page | Fenêtre | La barre, à partir du bord de la fenêtre |
| :-- | :-- | :-- |
| Élèves, Familles, Classes, Inscriptions | 1280, 1440, 1920 | 32 points avant, sur le bord des lignes |
| Bibliothèque de la famille et de l'enseignant | 1280, 1440 | 32 points avant, sur les livres |
| Bibliothèque de la famille et de l'enseignant | 1920 | 264 points avant, sur les livres |
| Toute autre page | plus de 1488 | dans le vide, au bord de la colonne : 216 points avant à 1920 ; la molette ne fait rien dans les marges |
| Toute autre page | jusqu'à 1488 | au bord, comme il faut |

Et dans la liste des Messages, le nom d'une personne partage sa ligne avec la date : au texte agrandi de moitié, « Mariam-Yasm… » ;
au texte doublé, « Fatima, … ». Vrai sur téléphone, tablette couchée et ordinateur.

- Statut : `présent dans le code`, `testé localement`. Ni `testé sur staging`, ni `déployé`. Aucun vrai ordinateur : la barre
  est celle que Flutter dessine sous Windows, dans les essais.
- Le lot ne touche ni une permission, ni un état du serveur, ni un texte : aucune migration, aucun mot nouveau.

## La cause

La page commune donnait à ce qui défile la largeur du contenu, puis posait les marges autour. La barre se dessine au bord de ce
qui défile : elle tombait donc au bord du contenu. Les pages simples avaient déjà leurs marges à l'intérieur jusqu'à 1488 ; les
pages dont la liste défile elle-même, jamais.

## Les propositions, confrontées aux règles

Sources lues en ligne le 24/12/2026 : Microsoft,
[Scroll viewer controls](https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/scroll-controls) ; Apple,
[Typography](https://developer.apple.com/design/human-interface-guidelines/typography) ; WCAG 2.2,
[1.4.4 Resize Text](https://www.w3.org/WAI/WCAG22/Understanding/resize-text.html). GOV.UK exclu.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| La barre est au bord de la fenêtre, sur toutes les pages | Directeur, 01/11 : la liste est la page ; Microsoft : la barre se pose sur le contenu, « ensure that no interactive content is obscured by this overlay » | Conforme | Ce qui défile prend toute la largeur, les marges passent dedans. Une liste qui défile elle-même confie sa barre à la page | Aucun : le contenu garde sa largeur et sa place, au point près |
| La molette défile aussi au-dessus des marges | Directeur, 01/11, même phrase | Conforme | Même changement ; pour une liste qui défile elle-même, la page lui passe la molette | Aucun |
| Une page à deux colonnes garde une barre par colonne | La liste des conversations et la conversation défilent chacune ; une seule barre ne pourrait pas dire laquelle | Conforme | La page ne prend la barre que d'une liste aussi large qu'elle | « Une barre par écran » ne vaut pas pour ces pages : c'était déjà le cas, rien ne bouge |
| Au texte agrandi de moitié ou plus, le nom a toute sa ligne, deux au plus, et la date passe dessous | Pilote, 24/12 ; Apple : « Keep text truncation to a minimum as font size increases », et quand la place manque « consider using a stacked layout where text appears above secondary items » ; WCAG 1.4.4 : « without loss of content or functionality » | Conforme | Une seule règle, celle du texte agrandi de l'application (`SeuilsTexteAgrandi`, 150 %) | **La date change de place** à partir de 150 %, déclaré au tableau « Ce qui bouge » n° 3. Une ligne de plus par conversation |
| Élargir la liste avec le texte | Essayé, puis retiré | Écartée | Aucune | À partir de 1600 points, panneau d'informations ouvert, la conversation perdait la place gagnée par la liste |

## Vu, laissé tel quel, avec la raison

| Où | Ce qui reste | Pourquoi |
| :-- | :-- | :-- |
| Messages, sous 150 % | un nom long s'arrête au bout de sa ligne, à côté de la date | le téléphone ne doit pas bouger au texte normal ni à 130 % (pilote, 24/12) ; une règle par appareil ferait deux lignes différentes pour la même conversation |
| Messages, à partir de 150 % | un nom suivi d'une longue fonction (« …, Enseignante de la Classe ») s'arrête à deux lignes | le nom est entier ; la fonction se lit en tête de la conversation |
| Conversation de la direction, téléphone, texte agrandi | « Enseignant en cours d'inscription » s'arrête au bout de sa ligne, sous le nom | comme aujourd'hui ; la tête de la conversation est hors de ce lot |
| Tablette et téléphone | aucune barre à tirer | ils n'en ont pas, comme aujourd'hui |

## Ce qui garde ces règles

- `test/core/widgets/barre_de_page_test.dart` : la barre au bord de la fenêtre sur une page simple, une page dont la liste
  défile et la Bibliothèque ; à gauche en arabe ; tirée à la souris ; la molette au-dessus des marges ; deux colonnes, deux
  barres ; le contenu à la même place ; rien sur tablette ni téléphone.
- `test/core/widgets/ligne_conversation_test.dart` et `test/features/com_messages/messages_tablette_test.dart` : à 150 et 200 %,
  chaque nom est entier, sur téléphone, tablette couchée et ordinateur, pour les trois rôles ; à 100 et 130 %, une ligne et la
  date à la fin.
- `test/features/pages_par_appareil_test.dart` : les pages réelles des lots 1 à 4, là où leurs essais ne regardaient pas
  (demandé par la relecture du lot 2).
