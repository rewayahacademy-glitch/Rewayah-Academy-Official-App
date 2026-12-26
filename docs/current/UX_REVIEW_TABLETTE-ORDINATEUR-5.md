# UX_REVIEW_TABLETTE-ORDINATEUR-5 : des noms entiers dans Messages, et une page qui reste où l'on en était (25/12/2026)

- **Ordre** : directeur, 24/12/2026, « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas
  adaptés… surtout pour les tablettes » ; 21/11/2026, sur ordinateur, jamais une carte ou une colonne de téléphone étirée.
  Pilote, 25/12/2026 : « sur ordinateur la place existe, le nom doit être entier ; dessine la ligne pour l'ordinateur, pas la
  ligne du téléphone élargie » ; « le champ qui passe sous l'écran quand le clavier se referme » ; la page ne suit la case que
  si le clavier a grandi ; « corrige l'alerte de la direction ». Après une relecture indépendante, le même jour : la case qui se
  voyait reste visible sous un bandeau et quand l'appareil tourne ; le clavier ne dérange ni l'arrivée d'anciens messages, ni un
  envoi ; un nom arabe long.
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `DECISION-LISTES-2026-10-23.md` ; `CONTRAT-COMPORTEMENT-2026-12-13.md` (la page ne
  fait rien que la personne n'a pas demandé) ; `lib/CLAUDE.md` (composants partagés) ; `MESSAGERIE-MATRICE.md`.
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot5/LIRE.md`.
- **Pages** : la liste des conversations à côté de l'une d'elles, et la conversation (famille, enseignant, direction) ; la
  conversation d'un paiement (comptable) ; le choix des conversations d'essai de Praxis ; toute page dont la tête défile avec le
  corps ; toute page où l'on écrit, quand un bandeau arrive ou que l'appareil tourne ; toute page de la direction quand une alerte
  urgente arrive ou est réglée.
- Un seul changement de disposition : la hauteur d'une ligne au nom long. Ni une place, ni une largeur, ni un mot ne changent.

## D'abord : ce qui est faux sur `main`, et ce qui n'est pas prouvé

Mesuré avec des données inventées.

**Les noms de la liste.** La ligne coupait le nom à une ligne à 1024, 1280 et 1440 et sur un téléphone couché, à deux sur une
tablette debout. Trois rôles, cinq tailles (844, 932, 1024, 1280 et 1440), texte ×1, ×1,3, ×1,5 et ×2 : aucun nom coupé dans 12
cas sur 60 avec le code de `main`, dans les 60 avec ce lot. En production, le serveur nomme une famille par ses enfants :
quand le nom était coupé, on ne les voyait pas tous.

**Un téléphone couché, une conversation, le clavier se referme.** 378 cas en essai (quatre téléphones, trois à cinq hauteurs de
clavier, texte ×1, ×1,5 et ×2 ; d'un coup, par pas, ou d'un coup sur un appareil lent) :

| Rôle | `main` : « Écrire un message » entier à l'écran | Avec ce lot |
| :-- | :-- | :-- |
| Famille | 0 sur 126 | 126 sur 126 |
| Enseignant | 0 sur 126 | 126 sur 126 |
| Direction | 0 sur 126 | 126 sur 126 |

Le comptable, dans la conversation d'un paiement, sur huit cas : 2 sur `main`, 8 avec ce lot.

**Une alerte urgente arrive chez la direction.** La page ouverte était reconstruite :

| Page | `main` | Avec ce lot |
| :-- | :-- | :-- |
| Élèves, à 390, 768, 1024, 1280 et 1440, liste lue à 300 points | 0 | 300 |
| Le texte commencé, sur Élèves, Familles, Classes, Nouvelle offre et Accès des agents, à 1280 | perdu cinq fois sur cinq | gardé cinq fois sur cinq |
| Messages, à 768, 844, 932 et 1280, un message commencé | gardé, mais le curseur sort de la case | gardé, le curseur reste, on continue de taper |

Les mêmes résultats quand l'alerte est réglée (liste et texte). Sans alerte, les pages ont la même géométrie : images identiques à
l'octet à 768, 1024, 1280 et 1440.

**D'anciens messages arrivent pendant qu'on lit plus haut, ou l'on envoie un message sans être à la fin.** Tablette et ordinateur,
défaut trouvé en croisant le clavier et l'arrivée des messages. Une conversation aux messages courts et longs, chez l'enseignant,
à 768 × 1024 et 1024 × 690, en essai :

| Ce qui est mesuré | `main` | Avec ce lot |
| :-- | :-- | :-- |
| D'anciens messages arrivent, clavier immobile, qui s'ouvre ou se referme : le message qu'on lit reste au même endroit, à un point près | 0 sur 30 | 30 sur 30 |
| On envoie un message, le clavier bouge ou d'anciens messages arrivent : il se voit en entier, la liste est à sa fin | 7 sur 28 | 28 sur 28 |
| Le même envoi, depuis le haut, dans un navigateur qui peine (une image toutes les 50 ou 100 millièmes de seconde) ; la liste ne reste pas vide plus d'une image | 3 sur 30 | 30 sur 30 |
| On lit à la fin ou 60 points plus haut, le clavier s'ouvre ou se referme : rien d'autre ne bouge | 3 sur 8 | 8 sur 8 |

**Dans un vrai navigateur**, l'application compilée, les mêmes personnes inventées : Chromium sans écran, sous Linux.

| Ce qui est mesuré | `main` | Avec ce lot |
| :-- | :-- | :-- |
| Les noms de la liste, à côté de la conversation (768, 1024, 1280 et 1440), trois rôles, texte ×1, ×1,5 et ×2 : aucun nom coupé | 0 vues sur 30 | 30 sur 30 |
| Téléphones couchés (667, 740, 844 et 932), trois rôles, texte ×1, ×1,5 et ×2, clavier refermé, champ gardé ou quitté : la case se voit entière | 0 sur 72 | 72 sur 72 |
| Tablettes (768 × 1024, 1024 × 768 et 1024 × 690), trois rôles, longue conversation lue à la fin ou plus haut, champ gardé ou quitté : le même message au même endroit, à un point près, clavier ouvert puis refermé | 6 sur 36 | 36 sur 36 |
| Réglé comme un iPhone, famille et direction, texte ×1 et ×1,5, clavier refermé : la case se voit entière | 0 sur 32 | 32 sur 32 |
| Processeur six fois plus lent, famille et direction, clavier refermé : la case se voit entière | non mesuré | 16 sur 16 |
| Le clavier s'ouvre (lot 4), trois rôles, texte ×1 et ×1,5 : la case se voit entière | 24 sur 24 | 24 sur 24 |
| Une alerte arrive, puis elle est réglée : la liste et la recherche d'Élèves restent (768, 1024, 1280 et 1440) ; dans Messages, on continue d'écrire sans retoucher la case (667, 740, 768, 844, 932 et 1280) | 0 sur 10 | 10 sur 10 |
| Une alerte arrive pendant qu'on écrit, clavier ouvert (Messages à quatre tailles ; Élèves et Nouvelle offre à 390 × 844 et 740 × 360 ; Accès des agents à 390 × 844) : la ligne qu'on écrit se voit, entière ou autant que la place le permet | 6 sur 9 | 9 sur 9 |
| On tourne une tablette, clavier ouvert, en écrivant un message : la ligne qu'on écrit se voit | 1 sur 2 | 2 sur 2 |

Le fil d'une conversation, dans le même navigateur : 300 messages d'une à dix lignes, servis par pages de 50. Le clavier reste
immobile, s'ouvre ou se referme ; la page de messages plus anciens arrive 60 millièmes de seconde avant lui, en même temps, 40 ou
160 millièmes après.

| Geste | Tailles (hauteur du clavier) | Rôle, vitesse | `main` | Avec ce lot |
| :-- | :-- | :-- | :-- | :-- |
| On lit plus haut, d'anciens messages arrivent : le message lu reste au même endroit, à un point près | 768 × 1024 (330), 1024 × 690 (400) | enseignant | 0 sur 18 | 18 sur 18 |
| On envoie un message depuis le haut, avec ou sans anciens messages : il se voit en entier | les mêmes | enseignant | 0 sur 24 | 24 sur 24 |
| On envoie un message depuis la fin ; le clavier reste fermé, reste ouvert, se referme ou s'ouvre | les mêmes | enseignant | 5 sur 8 | 8 sur 8 |
| On ouvre la conversation, puis le clavier bouge : elle reste à sa fin | les mêmes | enseignant | 4 sur 6 | 6 sur 6 |
| Un doigt se pose 0 à 160 millièmes de seconde après l'envoi : la liste s'arrête sous lui | les mêmes | enseignant | 10 sur 10 | 10 sur 10 |
| L'envoi depuis la fin | les mêmes | enseignant, processeur quatre fois plus lent | 5 sur 8 | 8 sur 8 |
| Les quatre autres gestes | les mêmes | enseignant, processeur quatre fois plus lent | non mesuré | 58 sur 58 |
| Lecture, envoi depuis le haut, ouverture | 768 × 1024 (330), 1024 × 768 (400) | famille ; direction | non mesuré | 32 sur 32 ; 32 sur 32 |
| L'envoi depuis le haut | 768 × 1024 (330), 1024 × 768 (400) | famille, processeur quatre fois plus lent | non mesuré | 16 sur 16 |
| Lecture, envoi depuis le haut, ouverture, sans clavier | 1280 × 800, 1440 × 900 | enseignant | non mesuré | 8 sur 8 |
| Lecture, envoi depuis le haut, ouverture, téléphone debout | 390 × 844 (300) | famille ; enseignant, processeur quatre fois plus lent | non mesuré | 16 sur 16 ; 16 sur 16 |
| L'envoi depuis la fin | 390 × 844 (300) ; 1280 × 800 et 1440 × 900 sans clavier | famille ; direction | 4 sur 4 ; 2 sur 2 | 4 sur 4 ; 2 sur 2 |
| Lecture sans clavier, ouverture puis clavier, téléphone couché | 740 × 360 (180), 844 × 390 (200) | famille | non mesuré | 6 sur 6 |

Après un envoi depuis le haut, la liste, sautée un peu trop loin, est parfois vide le temps d'une image, puis revient à sa fin ; chez
la famille, cela arrive deux fois dans 4 cas sur 32.

Sur les tablettes, avant ce lot, clavier refermé, conversation lue à la fin : debout, le dernier message finit 314 points plus bas
que la liste, pour les trois rôles ; couchée, 384 points pour la direction ; pour la famille et l'enseignant, 66 points sous la
barre du navigateur et 4 seulement en plein écran. Lue plus haut, clavier ouvert : la conversation se décale de 82 points à
1024 × 690 et de 4 à 1024 × 768 ; debout, elle ne bougeait pas.

- Statut : `présent dans le code`, `testé localement`, dans les essais et dans Chromium. Ni `testé sur staging`, ni `déployé`.
  **Non vérifié** : Safari et Firefox ; un vrai iPhone, un vrai téléphone Android, une vraie tablette. Vérifiés dans les essais
  seulement, pas dans Chromium : le réseau coupé pendant qu'on écrit une annonce, les noms arabes.
- Le lot ne touche ni une permission, ni un état du serveur, ni un texte : aucune migration, aucun mot nouveau.

## Les causes

- **Les noms** : la ligne du téléphone, une ligne pour le nom, servait à toutes les tailles.
- **La liste des messages** : le fil retirait à la liste la hauteur du clavier quand il se refermait, pour suivre ce qu'il avait
  ajouté à l'ouverture. Mais une liste qui grandit revient d'elle-même à sa fin : la hauteur était retirée une fois de trop, et la
  case, posée au bout de la liste sur une vue basse, passait sous l'écran. Sur une tablette, la case est sous la liste et reste là :
  ce sont les derniers messages qui sortaient.
- **La page** : sur une vue très basse, la page fait défiler sa tête avec son corps. Elle réessayait la tête fixe à chaque
  changement de fenêtre : elle revenait à son début, et la case passait sous l'écran, au texte doublé. Et clavier ouvert, tout ce qui
  lui prenait de la hauteur, un bandeau compris, la ramenait à la case.
- **L'ouverture, sur une tablette sous la barre du navigateur** (1024 × 690) : la liste ne reçoit sa hauteur qu'à la deuxième ou à
  la troisième image ; lue plus haut, la conversation reculait de 82 points.
- **Les anciens messages** : la liste ne mesure que les lignes qu'elle montre. Le fil revenait à ce qu'on lisait en ajoutant la
  longueur de la page reçue, qui n'est alors qu'une estimation : des messages courts et longs suffisaient à l'égarer.
- **L'envoi** : la liste glissait vers une fin estimée elle aussi, et le clavier, en bougeant, l'arrêtait en route. Et un navigateur
  dit une animation finie après la mise en page de l'image, l'application native avant : la fin de la liste venait d'être repoussée,
  la liste ne se croyait pas arrivée. Les essais courants imitent l'application native ; ce défaut ne s'est vu que dans Chromium.
- **L'alerte** : la coquille de la direction ne posait la zone du bandeau que lorsqu'une alerte était ouverte. La page changeait de
  place dans l'arbre, et Flutter en construisait une neuve.

## Les propositions, confrontées aux règles

Sources lues en ligne les 24 et 25/12/2026 : Material 3,
[Lists](https://m3.material.io/components/lists/guidelines),
[Panes](https://m3.material.io/foundations/layout/scaffold/panes) et
[Large and extra-large](https://m3.material.io/foundations/layout/breakpoints/large-extra-large) ; Apple,
[Virtual keyboards](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards) ; Android,
[Handle input method visibility](https://developer.android.com/develop/ui/views/touch-and-input/keyboard-input/visibility).
GOV.UK exclu.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| À partir de 600, le nom est entier, sur autant de lignes qu'il faut | Pilote, 25/12 ; Material 3 : « If the text doesn't fit on one line, it can wrap or be truncated » ; « On larger screens, lists can show more content » | Conforme | Une ligne au nom long passe de 72 à 88 ou 96 points | La hauteur des lignes n'est plus la même partout : un nom caché coûte plus qu'une ligne de moins |
| L'heure reste au bout de la première ligne du nom | Material 3 : « Use trailing text for supplemental details, like a price, count, or date » ; « Place supporting visuals and primary text in the same position in each list item » | Conforme | Alignée sur la ligne de base de la première ligne, plus au milieu du nom | Tablette debout, et texte à partir de 150 % : dessous, comme dans le lot 4 |
| La liste garde ses 360 points | Material 3 : « The recommended custom widths are: 360dp, 412dp » ; 412 par défaut sur un grand écran | 360 gardé | Aucune : à 412, les noms de l'essai prenaient encore deux lignes, et la conversation perdait 52 points | Une des deux largeurs recommandées, pas celle par défaut |
| Ce qu'on lit au bas de la conversation y reste, clavier ouvert puis refermé ; la fin reste à l'écran si elle y était | Pilote, 25/12 ; Apple : « keep important parts of your interface visible while the virtual keyboard is onscreen » ; Android : c'est à l'application de dire comment utiliser la place qui reste | Conforme | Le fil part de la hauteur de la liste, jamais de celle du clavier, pendant quatre images ; il part de l'endroit où elle est, il ne rejoue jamais une place | Aucun |
| Un message part ou arrive pendant que le clavier change de hauteur : la liste va jusqu'à lui | Même règle : la partie importante de l'écran reste visible | Conforme | Rien n'arrête une liste qui descend d'elle-même vers sa fin, sauf la personne, et elle rejoint sa vraie fin en arrivant | Une image, parfois deux, restent vides en route |
| D'anciens messages arrivent pendant qu'on lit plus haut : le message lu reste au même endroit | Contrat de comportement : la page ne bouge pas à la place de la personne | Conforme | Le fil retient le dernier message qui commence dans la fenêtre, et l'y remet, sans estimer de longueur | Pendant une ou deux images (moins de 40 millièmes de seconde), d'autres messages passent ; un doigt qui fait défiler à cet instant est arrêté, comme aujourd'hui |
| Le doigt qui fait défiler garde la main | Contrat de comportement : la page ne bouge pas à la place de la personne | Conforme | La correction s'arrête dès qu'un doigt fait défiler la liste | Aucun |
| Une page dont la tête défile garde sa forme et sa place quand la fenêtre change ; un clavier qui s'ouvre la mène à la case | Même règle | Conforme | Dans la page commune | Aucun : la page a la même géométrie qu'avant dès que le corps tient |
| Un bandeau arrive, ou l'appareil tourne : la ligne où l'on écrit, si elle se voyait, se voit encore ; sinon la page ne bouge pas | Pilote, 25/12 ; Apple, même phrase | Conforme | Dans la page commune : elle regarde si la ligne se voyait à l'image d'avant ; là où il reste moins de place qu'une ligne et son air, la ligne passe d'abord | Aucun |
| Une alerte urgente pousse la page, sans rien y changer | Même règle ; la coquille le promettait déjà : « pousse la page vers le bas sans jamais la recouvrir » | Conforme | Dans la coquille de la direction : la zone du bandeau est toujours posée, vide sans alerte ; la rangée des icônes de tête suit la même règle | Aucun |

## Vu, laissé tel quel, avec la raison

| Où | Ce qui reste | Pourquoi |
| :-- | :-- | :-- |
| Direction, 667 × 375 et 740 × 360, clavier et alerte ouverts | le bandeau et les icônes de tête ne laissent que 12 à 34 points à la page, selon le clavier : on lit la ligne qu'on écrit, entière (24 points au texte normal) ou coupée, et rien d'autre ; de même à 844 × 390 à partir de 130 % | la place manque : une conversation n'a pas la page entière sur un téléphone couché ; lot à part |
| Direction, téléphone couché, texte à partir de 130 %, avant d'avoir touché la case | la case est plus bas que l'écran à l'ouverture de la conversation ; à 150 %, un doigt posé sur les messages ne la fait pas venir, il faut partir du nom | comme aujourd'hui ; même lot à part |
| Direction, 740 × 360, texte ×1,5, clavier de 240 | la page n'a plus que 56 points pour une case de 68 | comme dans le lot 4 : ce que l'on écrit s'y lit |
| Direction, un téléphone que l'on tourne | la page ouverte repart de zéro, le texte commencé est perdu | comme aujourd'hui : sous 600 points, la coquille a une autre construction ; lot à part |
| Messages, trois rôles, un téléphone que l'on tourne | la conversation revient à sa fin ; le message commencé reste écrit, mais le curseur sort de la case et le clavier se ferme | comme aujourd'hui : debout, la conversation prend tout l'écran, une autre construction ; même lot à part |

## Ce qui garde ces règles

- `test/core/widgets/ligne_conversation_test.dart` et le groupe « chaque nom de la liste est entier » de
  `test/features/com_messages/messages_tablette_test.dart` : les noms, trois rôles, et deux noms arabes longs avec l'heure à côté.
  `test/features/pages_par_appareil_test.dart` ne tolère plus un nom coupé à partir de 600.
- `test/features/com_messages/messages_tablette_test.dart` : clavier refermé, la case se voit entière (trois rôles, quatre
  téléphones couchés et une tablette, texte ×1, ×1,5 et ×2, trois façons ; champ quitté d'abord aussi) ; une longue conversation,
  lue à la fin puis plus haut, à 768 × 1024, 1024 × 768 et 1024 × 690 : le même message au même endroit, à un point près ; un
  message part et le clavier se referme aussitôt : le message et la case se voient ; le doigt garde la main ; ensuite, les
  messages ne bougent que si on les fait défiler.
- `test/core/widgets/fil_lecture_tenue_test.dart` : des messages d'une à dix lignes, trois tailles de fenêtre, lus en quatre
  endroits ; une page plus ancienne arrive, ou deux de suite, ou une page et des messages neufs : le message lu ne bouge pas.
  `test/features/com_messages/clavier_et_anciens_messages_test.dart` : la même chose dans la vraie page, pendant que le clavier
  s'ouvre ou se referme ; un message envoyé se voit en entier, que le clavier bouge ou que d'anciens messages arrivent, y compris
  dans un navigateur qui peine (`test/support/image_du_navigateur.dart` rend une image comme lui) ; deux messages coup sur coup ;
  le doigt ou la molette arrête la liste qui descend, et elle reste là.
- `test/features/comptable/beneficiaires/voir_fil_test.dart` : le comptable, trois téléphones couchés.
- `test/widgets/page_shell_hauteur_corps_test.dart` : la page garde sa place et sa forme ; rouvrir le clavier pendant qu'une
  animation tourne ne la fait pas changer de forme ; un bandeau arrive, clavier ouvert, à 390 × 844 et 740 × 360 : la ligne qu'on
  voyait se voit encore, la page qu'on lit plus loin ne bouge pas ; l'appareil tourne, téléphone et tablette, dans les quatre ordres
  où il peut annoncer son écran et son clavier. `test/features/com_annonces/publieur_clavier_test.dart` : les mêmes règles sur la
  vraie page où l'on écrit une annonce, quand le réseau tombe (enseignant et direction) et quand le téléphone tourne.
- `test/features/alertes/alerte_page_ouverte_test.dart` : l'alerte arrive, puis elle est réglée (liste, texte de cinq pages,
  message en cours) ; elle arrive clavier ouvert, à 390 × 844 et 740 × 360 (cinq pages, et Messages à 740, 844 et 932) : la ligne
  qu'on écrit se voit. `test/widgets/admin_shell_test.dart` : la barre d'état d'une tablette ne se compte qu'une fois au-dessus de
  la page, avec ou sans bandeau.
- Chacune de ces règles, retirée du code, fait échouer un essai au moins.
