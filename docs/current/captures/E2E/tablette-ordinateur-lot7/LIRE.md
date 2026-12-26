# Tablette et ordinateur, lot 7 : le réseau coupé se lit sur le cercle « Mon compte », partout (26/12/2026)

Règle du 11/12/2026 sur le cercle « Mon compte » : quand quelque chose arrive, son icône prend la place de l'engrenage, entière, jamais
coupée. Décision du 12/12 : réseau coupé, l'engrenage devient l'icône « hors ligne ». C'était fait sur le téléphone, sauf chez la
direction et dans le Mode Accessibilité ; ni sur la tablette, ni sur l'ordinateur.

## D'abord : ce qui est faux aujourd'hui, et ce qui n'est pas prouvé

- **Aujourd'hui, en ligne, sur une tablette et un ordinateur, rien ne dit plus que le réseau est coupé après trois secondes**, sur
  presque toutes les pages : Accueil, Aujourd'hui, Classes, Suivi. « Réseau coupé » passe en haut, puis s'en va ; si l'on
  regardait ailleurs, on ne le sait pas, et on touche des boutons qui n'aboutissent pas. La même chose chez la direction, sur tous ses
  appareils, et dans le Mode Accessibilité, téléphone compris.
- **Rien n'est prouvé en production, et personne n'a encore essayé ce lot sur un vrai appareil.** L'application entière a été ouverte dans
  un vrai navigateur (Chromium, la base de Chrome), réglé comme chacun de ces appareils. Safari n'a pas été essayé. Les personnes et les
  messages des images sont inventés.
- **Ce que l'on perd.** Le lot 6 écrit « Vous êtes hors ligne » sous le titre des Messages, des Annonces, des Notifications et de la
  Communauté. Là où le cercle porte l'icône, ces mots ne s'écrivent plus : la coupure ne se dit qu'à un seul endroit. L'icône est petite,
  en bas à gauche de l'écran sur une tablette et un ordinateur.

## Ce qui bouge par rapport à l'application actuelle

**Tant que le réseau est là, rien ne change** : aucun mot, aucune place, aucune couleur. 46 écrans ont été
photographiés avant la coupure, puis après le retour du réseau, sans ce lot et avec lui : les images sont identiques, point par point.

| N° | Où, pendant une coupure | Avant → après | Phrase du directeur |
| :-- | :-- | :-- | :-- |
| 1 | Famille, élève adulte, enseignant, contrôleur et comptable, tablette et ordinateur : le cercle au pied de la colonne de gauche | Rien. → L'icône « hors ligne » sur le bord du cercle, jusqu'au retour du réseau | Aucune ; décision du 12/12 : l'engrenage du cercle devient « hors ligne » |
| 2 | Direction : le cercle au pied de la colonne ; sur un téléphone, l'icône du compte, en haut à droite | Rien. → La même icône | La même |
| 3 | Mode Accessibilité : la case « Compte » en bas du téléphone, le cercle de la colonne | Rien. → La même icône | La même |
| 4 | Direction, Mode Accessibilité, sur un téléphone, quand la barre du haut n'a plus la place du compte (les alertes y sont, ou l'écran est étroit) : il est dans le Menu | Rien. → Le Menu porte l'icône | La même |
| 5 | Messages, Annonces, Notifications, Communauté, là où le cercle se voit | « Vous êtes hors ligne » sous le titre (lot 6). → Le cercle le dit seul | Aucune ; règle du 04/10 : une coupure se dit une seule fois |

Un lecteur d'écran lit le cercle « Mon compte. Vous êtes hors ligne ».

## Ce qui reste imparfait

- **Quand une séance à rejoindre ou une notification occupe le cercle, elle garde sa place** (règle du 11/12). Dans les Messages, les
  Annonces, les Notifications et la Communauté, « Vous êtes hors ligne » s'écrit alors sous le titre. Sur les autres pages, seul l'avis
  bref le dit, comme aujourd'hui.
- **Le clavier ouvert cache le cercle**, et une fenêtre très basse peut le laisser plus bas que l'écran : la même chose vaut alors.

## À essayer, une fois le lot en ligne

1. Une tablette, « Accueil » : la mettre en mode avion. « Réseau coupé » passe en haut ; l'icône reste sur le cercle, en bas à gauche.
   Rien ne bouge. Quitter le mode avion : elle s'en va.
2. La direction sur un ordinateur : couper le Wi-Fi, changer de page. L'icône reste sur « Mon compte ». Puis sur un téléphone : elle est
   en haut à droite.
3. Le Mode Accessibilité, sur un téléphone et une tablette : la même chose.

## Les images

`avant/` montre l'application avec les demandes précédentes (#1161 et le lot 6), qui attendent encore ; `apres/`, la même avec ce lot. Le
réseau est coupé depuis sept secondes. Le nombre du nom est la largeur : 390 (téléphone debout), 768 (tablette debout), 1024 (tablette
couchée), 1280 et 1440 (ordinateurs).

**À regarder d'abord : `cercle-avant-apres.png`.** Cinq appareils, et le coin du compte vu de près. Sur l'Accueil de la direction, deux
phrases disent que des nombres n'ont pas pu être lus : cet essai n'a pas de données pour cette page.

| Images | Ce qu'on y voit |
| :-- | :-- |
| `famille-768-accueil`, `famille-1280-accueil`, `enseignant-768-aujourdhui`, `enseignant-1024-classes`, `enseignant-1440-classes` | La tablette et l'ordinateur. Avant, rien ne dit la coupure ; après, l'icône est sur le cercle, en bas à gauche |
| `famille-768-accueil-arabe`, `enseignant-1024-classes-sombre` | En arabe, la colonne est à droite et l'icône passe à gauche du cercle. En sombre, l'icône est claire |
| `direction-768-messages`, `direction-1440-messages`, `direction-390-messages` | La direction : le cercle en bas à gauche ; au téléphone, l'icône du compte, en haut à droite |
| `famille-390-accessibilite`, `famille-768-accueil-accessibilite`, `direction-390-accessibilite` | Le Mode Accessibilité |
| `direction-360-accessibilite-menu` | Un téléphone étroit : le compte est dans le Menu, l'icône est sur le Menu |
| `famille-768-conversation`, `enseignant-1024-conversation`, `direction-1440-conversation`, `enseignant-1280-messages`, `direction-1024-notifications` | Avant, « Vous êtes hors ligne » sous le nom ou sous le titre ; après, le cercle le dit seul, et la classe de l'enfant reste sous le nom |

## Pour les agents

- **L'icône** (`lib/core/widgets/halo_compte.dart`) : `PastilleHaloCompte.coupure()`, à côté de `.reglages()` ; `HaloCompte` la pose sur
  toute photo du compte. Même place et même taille que l'icône d'un événement. `nomLuDuCompte` : le nom lu.
- **Où la dire** (`offline_banner.dart`) : une coquille annonce par `CoupureDiteAuCercle` si l'on voit le cercle ; `SelonLaCoupure` ne
  l'écrit dans une page que sinon. La colonne des rôles (`_AvecColonne`, `nav_shell.dart`) mesure la vraie place du cercle : sur un écran
  bas, elle défile. Celle de la direction garde son pied à l'écran, clavier compris (`enBas: false`).
- **Les images** : l'application entière, compilée pour le navigateur sur des données inventées, jouée par un script dans Chromium sans
  écran. 128 couleurs.
- Les mesures et les essais : `docs/current/UX_REVIEW_TABLETTE-ORDINATEUR-7.md`.
