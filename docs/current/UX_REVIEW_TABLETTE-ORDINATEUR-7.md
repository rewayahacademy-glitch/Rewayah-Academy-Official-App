# UX_REVIEW_TABLETTE-ORDINATEUR-7 : le réseau coupé se lit sur le cercle « Mon compte », partout (26/12/2026)

- **Ordre** : décision du 12/12/2026 (l'engrenage du cercle « Mon compte » devient « hors ligne » tant que la coupure dure) ; pilote,
  25/12/2026, « l'icône du cercle Compte partout où elle manque (panneau tablette et ordinateur, direction, Mode Accessibilité) ; au
  repos, rien ne change ».
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `REPRISE-2026-12-11/LIRE-EN-PREMIER.md` (le cercle Compte : une seule icône, celle de ce qui
  arrive ; entière, jamais coupée) ; `03_DESIGN_SYSTEM_ET_UX.md`, « Hors ligne se dit une seule fois » (04/10/2026) et son amendement du
  26/12/2026 ; `lib/CLAUDE.md` (composants partagés).
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot7/LIRE.md`.
- **Pages** : toutes celles qui ont le cercle, dans les six rôles (famille, élève adulte, enseignant, contrôleur, comptable, direction).
  L'icône est dans la navigation, pas dans la page.

## D'abord : ce qui est faux sur `main`, et ce qui n'est pas prouvé

Mesuré avec des données inventées, l'application entière dans un vrai navigateur (Chromium sans écran, sous Linux) : le même script sur
le lot 6, puis sur ce lot. Le réseau est coupé depuis sept secondes, l'avis bref est parti.

| 46 écrans, sept secondes après la coupure | Avec #1161 et le lot 6 | Avec ce lot |
| :-- | :-- | :-- |
| L'icône « hors ligne » est sur le compte (cercle, icône du compte ou Menu) | 4 : le téléphone, en mode standard | 45 |
| « Vous êtes hors ligne » est écrit dans la page, et le compte ne dit rien | 13 | 1 : une conversation ouverte en plein écran sur le téléphone de la direction, où le compte ne se voit pas |
| Rien ne le dit | **29** | **0** |
| Écrans où un texte change de place à la coupure | 2 | 2, les mêmes : « Mon compte », où la carte « Version de l'application » change de phrase (24 points) |

Ces 46 écrans : la famille, l'enseignant et la direction ; 360, 390 et 740 × 360 (téléphones), 768 et 1024 (tablettes), 1280 et 1440
(ordinateurs) ; le Mode Accessibilité, l'arabe, le sombre, le texte à 150 et 200 %. Avant la coupure et après le retour du réseau, les
46 images sont identiques, point par point, sans ce lot et avec lui. Aucune erreur de page.

- Statut : `présent dans le code`, `testé localement`, dans les essais et dans Chromium. Ni `testé sur staging`, ni `déployé`.
  **Non vérifié** : Safari et Firefox ; un vrai appareil ; un vrai lecteur d'écran (les essais lisent ce que l'application lui dit).
- Le lot ne touche ni une permission, ni un état du serveur : aucune migration, aucun mot nouveau.

## La cause

Le 12/12, le bandeau de la page a perdu sa hauteur, et l'icône du cercle a pris le relais. Mais elle remplaçait l'engrenage, qui n'existe
que sur le cercle de la barre du téléphone, en mode standard. La colonne, la case du Mode Accessibilité et la direction n'ont pas
d'engrenage : elles n'ont rien reçu.

## Les propositions, confrontées aux règles

Sources lues en ligne le 26/12/2026 : Material 3, [Badges](https://m3.material.io/components/badges/guidelines) ; Material 2,
[Offline states](https://m2.material.io/design/communication/offline-states.html), sans équivalent dans Material 3 ; W3C, WCAG 2.2,
[Non-text Contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html). GOV.UK exclu.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| L'icône « hors ligne » sur le cercle, dans la colonne, chez la direction, dans le Mode Accessibilité | Material 3 : « Badges show notifications, counts, or status information on navigation items and icons », « They are placed on the ending edge of icons » | Conforme | La pastille du téléphone, à la place et à la taille de celle d'un événement ; à gauche en arabe | Elle reste même quand la page du compte est ouverte : elle dit l'état de l'appareil, pas quelque chose à lire là |
| Elle ne se pose que pendant la coupure | Pilote, 25/12 ; Material 2 : « Only show this icon when the product is offline. » | Conforme | Pas d'engrenage ajouté là où il n'y en a pas | Aucun |
| L'icône seule, sans mots | Material 2 : « When possible, use the text label “offline” along with the icon. » | Écart assumé | L'avis « Réseau coupé » le dit d'abord en mots ; le lecteur d'écran lit « Mon compte. Vous êtes hors ligne » | Le cercle n'a pas la place d'une phrase. Là où il ne se voit pas, la page l'écrit |
| Un seul signe à l'écran | Décision du 04/10/2026, K-42 | Conforme | Là où le cercle porte l'icône, « Vous êtes hors ligne » ne s'écrit plus sous le titre | Aucun |
| Un événement garde le cercle | Règle du 11/12/2026 : une icône, sans alternance | Conforme | L'icône attend ; la page l'écrit sous son titre, là où elle sait le faire | Accueil, Classes et les autres pages n'ont alors que l'avis bref |
| L'icône se lit sur son fond | WCAG 1.4.11 : « at least 3:1 against adjacent color(s) » | Conforme : 14,8 pour 1, en clair comme en sombre | Les couleurs de l'engrenage, inchangées | Aucun |
| Elle n'est jamais coupée | Material 3 : « Don’t let the badge get cut off or collide with another element » ; règle du 11/12 | Conforme | Elle tient tout entière dans la cible du compte | Aucun |

## Vu, laissé tel quel, avec la raison

- **Sur une fenêtre très basse, ou le clavier ouvert, le cercle est plus bas que l'écran.** Les Messages, les Annonces, les
  Notifications et la Communauté l'écrivent alors sous leur titre ; les autres pages non.
- **Une page dont rien n'est chargé, hors ligne**, dit seulement ce qui manque (« Réessayez quand la connexion revient ») : le cercle dit
  pourquoi.
- La salle et le scanneur gardent leur propre signal (`03_DESIGN_SYSTEM_ET_UX.md`).

## Ce qui garde ces règles

- `test/core/reseau/coupure_au_cercle_test.dart` : six rôles, deux modes, cinq tailles. À la coupure, le cercle porte l'icône et la
  dit ; rien ne bouge ; un seul signe ; elle tient dans la cible du compte ; au retour, plus rien. Un événement garde sa place. Une
  fenêtre trop basse, le clavier, le Menu de la direction.
- `test/core/reseau/coupure_des_pages_test.dart` et `test/features/com_messages/coupure_sans_bouger_test.dart` : la page ne le redit pas
  là où le cercle le dit.
