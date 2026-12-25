# UX_REVIEW_TABLETTE-ORDINATEUR-4 : des noms entiers dans Messages, la case où l'on écrit au-dessus du clavier, et la barre de défilement au bord de la fenêtre (25/12/2026)

- **Ordre** : directeur, 24/12/2026, « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas
  adaptés… surtout pour les tablettes » ; 01/11/2026, « La liste doit être la page, et partout où il y a du contenu qui a
  besoin de scroll ». Pilote, 24 et 25/12/2026 : la barre de défilement est un lot à part ; dans Messages, « un nom coupé est
  un défaut », deux lignes à partir de 150 %, « aussi sur téléphone », et le téléphone reste identique au texte normal et à
  130 % ; puis le nom coupé de la tablette de 768 debout, et le champ sous le clavier d'un téléphone couché.
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `DECISION-DEFILEMENT-2026-11-01.md` (« Il n'y a qu'une barre de défilement par écran :
  celle de la page ») ; `lib/CLAUDE.md` (composants partagés) ; `DECISION-ANTI-GENERIQUE-2026-12-03.md` §3 ;
  `MESSAGERIE-MATRICE.md`.
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot4/LIRE.md`.
- **Pages** : la liste des Messages (la règle est dans la ligne commune, `LigneConversation`) ; toutes les pages où l'on écrit,
  téléphone couché, et toutes les pages sur un ordinateur (la règle est dans la page commune, `PageShell`).

## D'abord : ce qui est faux sur `main`, et ce qui n'est pas prouvé

Mesuré sur `main` avec des données inventées.

**Les noms.** Dans la liste des Messages, le nom d'une personne partage sa ligne avec la date. Sur une tablette debout, la liste
a 272 à 318 points : « Sayyida M… », « Mariam-Yasmin… » au texte normal, pour les trois rôles. Au texte agrandi de moitié,
« Mariam-Yasm… », et au texte doublé, « Fatima, … », sur téléphone, tablette couchée et ordinateur.

**Le clavier.** Un téléphone couché, une conversation ouverte, on touche « Écrire un message », le clavier s'ouvre. 168 cas
(quatre téléphones, trois à cinq hauteurs de clavier, texte ×1 et ×1,5, clavier ouvert d'un coup ou par pas) :

| Rôle | `main` : champ entier, coupé, sous le clavier | Avec ce lot |
| :-- | :-- | :-- |
| Famille | 4, 5, 47 | 55, 1, 0 |
| Enseignant | 4, 5, 47 | 55, 1, 0 |
| Direction | 52, 4, 0 | 54, 2, 0 |

Les quatre champs encore coupés : un point du cadre, au bas du champ (932 × 430, texte ×1,5), et, chez la direction, 740 × 360
au texte ×1,5 avec un clavier de 240 : la page n'a plus que 56 points de haut pour un champ de 68. Ce que l'on écrit se lit
dans les quatre.

**La barre**, avec la souris d'un ordinateur sous Windows :

| Page | Fenêtre | La barre, à partir du bord de la fenêtre |
| :-- | :-- | :-- |
| Élèves, Familles, Classes, Inscriptions | 1280, 1440, 1920 | 32 points avant, sur le bord des lignes |
| Bibliothèque de la famille et de l'enseignant | 1280, 1440 | 32 points avant, sur les livres |
| Bibliothèque de la famille et de l'enseignant | 1920 | 264 points avant, sur les livres |
| Toute autre page | plus de 1488 | dans le vide, au bord de la colonne : 216 points avant à 1920 ; la molette ne fait rien dans les marges |
| Toute autre page | jusqu'à 1488 | au bord, comme il faut |

- Statut : `présent dans le code`, `testé localement`. Ni `testé sur staging`, ni `déployé`. Aucun vrai appareil : la barre est
  celle que Flutter dessine sous Windows, dans les essais ; le clavier est une hauteur retirée à la page. **Non vérifié** : un
  vrai iPhone, où Safari peut aussi déplacer la page de lui-même.
- Le lot ne touche ni une permission, ni un état du serveur, ni un texte : aucune migration, aucun mot nouveau.

## Les causes

- **Les noms** : la ligne n'avait qu'une disposition, le nom à côté de la date, pensée pour une liste de 360.
- **Le clavier** : Flutter montre une fois le champ où l'on écrit, quand le clavier s'ouvre. Sur une vue très basse, la page
  commune change encore de forme aux images suivantes (sa tête se met à défiler, son corps reçoit la hauteur qui lui manque, la
  liste revient à sa fin) et le champ finissait dessous.
- **La barre** : la page commune donnait à ce qui défile la largeur du contenu, puis posait les marges autour. La barre se
  dessine au bord de ce qui défile : elle tombait donc au bord du contenu. Les pages simples avaient déjà leurs marges à
  l'intérieur jusqu'à 1488 ; les pages dont la liste défile elle-même, jamais.

## Les propositions, confrontées aux règles

Sources lues en ligne les 24 et 25/12/2026 : Microsoft,
[Scroll viewer controls](https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/scroll-controls) ; Apple,
[Typography](https://developer.apple.com/design/human-interface-guidelines/typography) et
[Virtual keyboards](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards) ; Android,
[Handle input method visibility](https://developer.android.com/develop/ui/views/touch-and-input/keyboard-input/visibility) ;
WCAG 2.2, [1.4.4 Resize Text](https://www.w3.org/WAI/WCAG22/Understanding/resize-text.html). GOV.UK exclu.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| Au texte agrandi de moitié ou plus, le nom a toute sa ligne, deux au plus, et la date passe dessous | Pilote, 24/12 ; Apple : « Keep text truncation to a minimum as font size increases », et quand la place manque « consider using a stacked layout where text appears above secondary items » ; WCAG 1.4.4 : « without loss of content or functionality » | Conforme | Une seule règle, celle du texte agrandi de l'application (`SeuilsTexteAgrandi`, 150 %) | **La date change de place**, déclaré au tableau « Ce qui bouge » n° 2. Une ligne de plus par conversation |
| Même disposition dans une liste plus étroite que voulu, à côté de la conversation (tablette debout) | Directeur, 24/12, « surtout pour les tablettes » ; pilote, 25/12 ; Apple, même phrase | Conforme | La colonne dit à ses lignes si elle est resserrée (`listeResserree`) ; aucune largeur nouvelle | **La date change de place** au texte normal aussi, n° 1. Environ huit conversations vues au lieu de dix à 768 |
| Le champ où l'on écrit se montre jusqu'à ce que la page soit posée | Pilote, 25/12 ; Apple : « keep important parts of your interface visible while the virtual keyboard is onscreen » ; Android : le système « might not get it right », c'est à l'application de dire comment utiliser la place qui reste | Conforme | Dans la page commune, 400 ms au plus après chaque changement de hauteur ; ensuite, la page ne bouge que sous le doigt | Aucun : un champ déjà visible ne fait rien bouger |
| La barre est au bord de la fenêtre, sur toutes les pages | Directeur, 01/11 : la liste est la page ; Microsoft : la barre se pose sur le contenu, « ensure that no interactive content is obscured by this overlay » | Conforme | Ce qui défile prend toute la largeur, les marges passent dedans. Une liste qui défile elle-même confie sa barre à la page | Aucun : le contenu garde sa largeur et sa place, au point près |
| La molette défile aussi au-dessus des marges | Directeur, 01/11, même phrase | Conforme | Même changement ; pour une liste qui défile elle-même, la page lui passe la molette, seulement quand elle peut défiler : le glissement de côté reste au navigateur | Aucun |
| Une page à deux colonnes garde une barre par colonne | La liste des conversations et la conversation défilent chacune ; une seule barre ne pourrait pas dire laquelle | Conforme | La page ne prend la barre que d'une liste aussi large qu'elle | « Une barre par écran » ne vaut pas pour ces pages : c'était déjà le cas, rien ne bouge |
| Élargir la liste avec le texte | Essayé, puis retiré | Écartée | Aucune | À partir de 1600 points, panneau d'informations ouvert, la conversation perdait la place gagnée par la liste |

## Vu, laissé tel quel, avec la raison

| Où | Ce qui reste | Pourquoi |
| :-- | :-- | :-- |
| Messages, téléphone, tablette couchée et ordinateur, sous 150 % | un nom long s'arrête au bout de sa ligne, à côté de la date | le téléphone ne doit pas bouger au texte normal ni à 130 % (pilote, 24/12) ; la liste y a sa pleine largeur |
| Messages, nom sur deux lignes | un nom suivi d'une longue fonction (« …, Enseignant en cours d'inscription ») peut s'arrêter à deux lignes | le nom est entier ; la fonction se lit en tête de la conversation |
| Conversation de la direction, téléphone, texte agrandi | « Enseignant en cours d'inscription » s'arrête au bout de sa ligne, sous le nom | comme aujourd'hui ; la tête de la conversation est hors de ce lot |
| Téléphone couché, le clavier se referme | la liste ne revient pas à sa fin : une fois sur deux environ, le champ est plus bas que l'écran, il faut faire glisser | comme aujourd'hui, mesuré identique avant et après ; retenir la liste à sa fin touche l'arrivée d'un message et la position gardée, à faire dans un lot à part |
| Direction, téléphone couché, texte à partir de 130 %, clavier fermé | le champ est plus bas que l'écran à l'ouverture | comme aujourd'hui |
| Tablette et téléphone | aucune barre à tirer | ils n'en ont pas, comme aujourd'hui |

## Ce qui garde ces règles

- `test/core/widgets/ligne_conversation_test.dart` et `test/features/com_messages/messages_tablette_test.dart` : chaque nom est
  entier, pour les trois rôles, à 744, 768, 820 et 834 debout au texte normal, et à 150 et 200 % sur téléphone, tablette
  couchée et ordinateur ; ailleurs, à 100 et 130 %, une ligne et la date à la fin. À 768, la bascule entre deux colonnes et une
  surface, à 6 et 8 % d'agrandissement.
- `test/core/communications/espace_travail_adaptatif_test.dart` : la liste sait si elle est resserrée, tablette tournée
  comprise ; jamais sur un téléphone couché.
- `test/features/com_messages/messages_tablette_test.dart` et `test/widgets/page_shell_hauteur_corps_test.dart` : le champ reste
  au-dessus du clavier sur quatre téléphones couchés et une tablette, texte jusqu'à ×2 ; ensuite, la page ne bouge que sous le
  doigt.
- `test/core/widgets/barre_de_page_test.dart` : la barre au bord de la fenêtre sur une page simple, une page dont la liste
  défile et la Bibliothèque ; à gauche en arabe ; tirée à la souris ; la molette au-dessus des marges, le glissement de côté
  laissé au navigateur ; deux colonnes, deux barres ; le contenu à la même place ; rien sur tablette ni téléphone.
- `test/features/pages_par_appareil_test.dart` : les pages réelles des lots 1 à 4, là où leurs essais ne regardaient pas
  (demandé par la relecture du lot 2).
