# UX_REVIEW_TABLETTE-ORDINATEUR-6 : ce qu'on lit ne bouge plus tout seul (26/12/2026)

- **Ordre** : directeur, 19/11/2026, « rien ne pousse la page » ; 20/11/2026, « un petit message qui surgit du haut pour quelques
  secondes » ; 12/12/2026, « la barre du réseau coupé ne doit pas pousser le contenu ». Pilote, 25/12/2026 : le bandeau partagé ne
  prend plus de hauteur dans aucun des cinq endroits où il en prenait ; là où le cercle « Mon compte » n'est pas à l'écran, ou
  qu'un événement l'occupe, la tête dit « Vous êtes hors ligne » pendant toute la coupure, dans une ligne qui existe déjà, sans
  changer de hauteur ; lu une fois à la coupure, une fois au retour ; sur un téléphone debout, le message lu ne saute plus ; l'avis
  existant « Vous avez reçu un nouveau message. », à toutes les tailles, seulement quand on lit plus haut dans cette conversation,
  un seul même si cinq messages arrivent, le toucher descend au premier message non vu, il se retire quand on arrive en bas.
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `CONTRAT-COMPORTEMENT-2026-12-13.md` §2 (« Un seul canal de message : l'avis en haut » ; il
  ne pousse rien) ; `03_DESIGN_SYSTEM_ET_UX.md`, amendement du 26/12/2026 ; `lib/CLAUDE.md` (composants partagés) ;
  `MESSAGERIE-MATRICE.md`.
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot6/LIRE.md`.
- **Pages** : Messages (famille, enseignant, direction, candidat), la liste et la conversation ; la conversation d'un paiement
  (comptable) ; les Annonces (direction), l'annonce de l'enseignant à une classe ; les Notifications ; la Communauté.

## D'abord : ce qui est faux sur `main`, et ce qui n'est pas prouvé

Mesuré avec des données inventées, l'application entière dans un vrai navigateur (Chromium sans écran, sous Linux) : le même script
sur la tête de #1161 (`main` et cette demande, pas encore fusionnée), puis sur ce lot. Les trois défauts sont aussi sur `main`.

**On lit plus haut, un message arrive.** De combien bouge ce qu'on lit, en points :

| Appareil | Avant | Avec ce lot |
| :-- | :-- | :-- |
| Téléphone debout, 390 × 844, famille, enseignant et direction, clavier fermé ou ouvert, français et arabe | 96 | 0 |
| Le même, trois messages d'affilée | 288 | 0 |
| Le même, texte agrandi de moitié ; Mode Accessibilité | 128 ; 112 | 0 ; 0 |
| 740 × 360, 768 × 1024, 1280 × 800 | 0 | 0 |

**Et il se dit.** Avant, rien. Avec ce lot, dans ces mêmes cas et à 1440 × 900 : un seul avis, qu'il arrive un message ou cinq ; le
toucher mène au premier message reçu, entier à l'écran, et l'avis s'en va, comme quand on descend soi-même.

**Le réseau coupe, puis revient** : 73 vues (sept lieux ; 390 × 844, 740 × 360, 768 × 1024, 1024 × 768, 1280 × 800 et 1440 × 900 ;
clavier fermé ou ouvert ; texte normal, ×1,5 et ×2 ; Mode Accessibilité ; arabe ; sombre) :

| Ce qui est mesuré | Avant | Avec ce lot |
| :-- | :-- | :-- |
| Un texte bouge à la coupure | 73 vues sur 73, de 44 à 192 points | 0 sur 73 |
| La case où l'on écrit passe sous le clavier ou sous le bord | 5 vues : Messages et la conversation d'un paiement, 740 × 360 et 1024 × 768 | aucune |
| La coupure se lit à un seul endroit, tant qu'elle dure | non : deux sur un téléphone à barre basse (la bande et le cercle) | 65 vues sur 73 ; dans les 8 autres, nulle part après l'avis bref (voir plus bas) |

Au repos, réseau présent : 56 vues comparées point par point. 34 identiques ; 21 ne diffèrent que par les heures écrites (deux
enregistrements, deux moments) ; une par la barre de la conversation d'un paiement, clavier ouvert (n° 6 de `LIRE.md`).

- Statut : `présent dans le code`, `testé localement`, dans les essais et dans Chromium. Ni `testé sur staging`, ni `déployé`.
  **Non vérifié** : Safari et Firefox ; un vrai iPhone, un vrai téléphone Android, une vraie tablette ; un vrai lecteur d'écran (les
  essais lisent ce que l'application lui dit).
- Le lot ne touche ni une permission, ni un état du serveur : aucune migration, aucun mot nouveau ; deux phrases du bandeau des
  annonces, qui ne servent plus, sont retirées des trois langues.

## Les causes

- **Le message lu qui saute.** Au téléphone, la liste est posée à l'envers, ancrée à sa fin : c'est ce qui garde le dernier message à
  l'écran quand le clavier s'ouvre. Mais tout ce qui arrive dessous pousse alors ce qu'on lit, de sa hauteur.
- **Le bandeau.** Le 12/12, celui de la page commune a perdu sa hauteur. Les Messages, les Annonces, les Notifications, la
  Communauté et la conversation d'un paiement avaient le leur, à part.
- **La case sous le clavier.** Sur une vue basse, la case est au bout de la liste : tout ce qui se pose au-dessus la descend.

## Les propositions, confrontées aux règles

Sources lues en ligne le 26/12/2026 : W3C,
[CSS Scroll Anchoring](https://www.w3.org/TR/css-scroll-anchoring-1/) et
[Status Messages, WCAG 2.2](https://www.w3.org/WAI/WCAG22/Understanding/status-messages.html) ; Google,
[Optimize Cumulative Layout Shift](https://web.dev/articles/optimize-cls) ; Material 3,
[Snackbar](https://m3.material.io/components/snackbar/guidelines) ; Material 2,
[Offline states](https://m2.material.io/design/communication/offline-states.html), sans équivalent dans Material 3. GOV.UK exclu.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| Le message qu'on lit garde sa place quand un autre arrive | W3C : « Today, users of the web are often distracted by content moving around due to changes that occur outside the viewport. » | Conforme | La liste du téléphone tient le message lu, dans l'image même où la conversation change | Près de la fin (64 points), elle descend au message reçu, comme aujourd'hui |
| Un avis le dit, en haut, une seule fois ; le toucher y mène | Contrat du 13/12 §2 ; directeur, 20/11 ; Material 3 : « Only one snackbar may be displayed at a time. », « A snackbar can contain a single action. » ; WCAG 4.1.3 : dit au lecteur d'écran sans prendre le focus | Conforme, avec un écart | L'avis existant, sa phrase existante ; il se touche tout entier | Material 3 déconseille sur le web un avis qui part seul s'il porte une action. Celui-ci part en trois secondes (directeur, 20/11) ; le message, lui, reste dans la conversation |
| Le réseau coupe : rien ne bouge | Directeur, 12/12 ; web.dev : « Avoid inserting new content without a user interaction. » | Conforme | Le bandeau des cinq endroits est retiré | Aucun |
| « Vous êtes hors ligne » se lit tant que la coupure dure, dans une place déjà vide | Pilote, 25/12 ; Material 2 : « When possible, use the text label “offline” along with the icon. » | Conforme | Sous le nom de la personne, à la place du rôle ; sous le titre d'une page | Le rôle ne se lit plus pendant la coupure ; il reste dans le dossier, (i). L'icône est celle de l'application, pas le nuage de Material |
| La coupure se dit à un seul endroit | Décision du 04/10/2026, K-42 | Conforme | Là où le cercle « Mon compte » porte l'icône, la page ne le redit pas | Le cercle ne la porte pas encore partout : lot 7 |
| La barre d'une conversation ne se replie pas pendant une coupure | Même décision : le signal reste lisible | Conforme | En remontant, le nom et « Vous êtes hors ligne » restent en haut | 56 points de moins pour lire, le temps de la coupure |
| Le retour du réseau se voit et se dit une fois | WCAG 4.1.3 | Conforme | Les mots s'en vont ; « Réseau rétabli » est dit au lecteur d'écran seul | Aucun |

## Vu, laissé tel quel, avec la raison

- **Huit vues ne disent la coupure que par l'avis bref** : la liste des Messages chez la direction, à toutes les tailles, et ses
  Annonces sur un téléphone. Elles n'ont pas de titre sous lequel l'écrire. Et sur une tablette ou un ordinateur, une page qu'on fait
  défiler emporte son titre. Le lot 7 met l'icône sur le cercle partout.
- **« Lu » sans avoir été vu** : un message arrivé pendant qu'on lit plus haut compte comme lu. Le lot 8 s'en occupe.
- **Sur une tablette et un ordinateur, l'avis touché depuis le tout début d'une très longue conversation** (300 messages) : la liste
  se fige environ six dixièmes de seconde avant d'arriver. C'est le prix d'un long saut dans une liste paresseuse, le même que pour un
  message envoyé de là-haut. Au téléphone, la liste repart de sa fin : pas d'arrêt.
- **1024 × 768, clavier ouvert, Mode Accessibilité, texte doublé** : la page déborde de 68 points au repos, sans coupure. Ancien, sans
  lien avec ce lot.
- **Une conversation pas encore chargée, hors ligne, sur une tablette** : la liste et la conversation le disent chacune dans leur
  bloc.
- La salle et le scanneur gardent leur propre signal (`03_DESIGN_SYSTEM_ET_UX.md`).

## Ce qui garde ces règles

- `test/core/widgets/fil_lecture_tenue_telephone_test.dart` : au téléphone, ce qu'on lit ne bouge pas quand un message arrive,
  grandit, disparaît ou change de rang.
- `test/core/widgets/fil_nouveau_plus_bas_test.dart` et `test/features/com_messages/nouveau_message_plus_bas_test.dart` : un seul
  avis, où il mène, quand il s'en va ; de très haut, le toucher ne dessine pas toute la conversation.
- `test/features/com_messages/coupure_sans_bouger_test.dart` et `test/core/reseau/coupure_des_pages_test.dart` : à la coupure et au
  retour, aucun texte ne bouge, la tête garde sa hauteur, la case reste au-dessus du clavier, un seul signe, rien n'est recouvert, une
  annonce à la coupure et une au retour (`test/support/coupure.dart`).
