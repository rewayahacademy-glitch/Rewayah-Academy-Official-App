# Un livre au téléphone : tout l'écran pour la page ; couché, des flèches et le numéro (25/12/2026)

## D'abord : ce qui n'est pas prouvé

Personne ne l'a encore essayé sur un vrai téléphone. Les images viennent de l'application construite, dans un navigateur
réglé comme un téléphone : couché, à 568, 740, 844 et 932 points de large ; debout, à 390 × 664 et 360 × 560, la place que
Safari et Chrome laissent vraiment à la page. L'image du crayon vient de la vraie barre, dessinée seule avec les vraies
polices. La personne est inventée.

## Ce qui bouge par rapport à l'application actuelle

| Où | Avant → après | Pourquoi | Image |
| :-- | :-- | :-- | :-- |
| Un livre de classe ouvert, sur un téléphone, debout ou couché | La barre du bas de l'application restait sous le livre. Dans Safari, la page ne prenait que 69 % de la largeur d'un iPhone ; sur un petit téléphone, 58 %. → La barre s'efface tant que le livre est ouvert : la page prend 81 % et 71 %. La flèche du haut ramène d'où l'on vient, et la barre revient | Le directeur, le 22/12 : « des mots hyper grands » ; le pilote, le 25/12, 22 h 50 : oui, « les lettres sont le but du livre » | `debout-avant-apres`, `apres-fr` (le premier) |
| Un livre de classe, téléphone couché | Ni flèche, ni « Page 5 sur 194 » : on tournait au doigt, et rien ne le disait. → Une flèche de chaque côté, posée sur la marge blanche de la page ; le numéro se lit sous le titre, avant la leçon | Le directeur, le 25/12 : « sans moyen d'afficher les autres pages » ; le pilote, le même jour : « la page du livre ne doit pas rapetisser […] pas une rangée en bas qui mange la hauteur » | `avant-apres-740`, `apres-fr`, `apres-ar` |
| Le même, quand un parent lit avec son enfant | « Avec Aïcha », puis la leçon. → « Avec Aïcha », le numéro de la page, puis la leçon, sur la même ligne | Le numéro ne chasse pas le nom de l'enfant | `avec-aicha` |
| La barre de l'élève, l'onglet « Apprendre », sur tous les appareils | La même toque que « Ma classe » : au téléphone, un enfant voyait deux dessins pareils, sans leur nom. → Le crayon. « Ma classe » garde la toque, le Coran garde le livre ouvert | Décidé le 04/12/2026 : « Icônes : une icône, un sens dans toute l'application (C5, PR #797). Le Coran garde le livre ouvert, « Apprendre » prend le crayon (pencil-line) » (`docs/current/REFONTE-ESPACES/ORCHESTRATION-2026-12-03.md`) ; le pilote, le 26/12 : « mets ce seul dessin dans la demande des flèches » | `crayon-avant-apres` |

Rien d'autre ne change de place. Sur une tablette et sur un ordinateur, seul le dessin d'« Apprendre » change. Le Coran et
les autres documents gardent la barre du bas. En séance, rien ne change : la salle n'a pas cette barre.

L'élève adulte prend le même crayon ; sa barre n'avait pas de doublon, celle de la famille non plus. Le candidat garde la
toque à « Académie » : son onglet empruntait le dessin d'« Apprendre » et serait devenu un crayon.

## Le livre plein écran : les conditions du pilote

- **La flèche du haut est toujours là.** C'est la page qui porte sa flèche qui efface la barre, jamais son adresse : un livre
  qui n'arrive pas à se charger garde la barre, sa seule sortie.
- **La barre revient dès qu'on quitte le livre.** Essayé dans la vraie coquille, sur huit écrans ; tourner le téléphone ne la
  ramène pas.
- **Un message s'annonce toujours en haut**, par-dessus le livre. Un cours en route se montre déjà en haut de tout. La lumière
  « La salle est ouverte » n'a jamais existé dans la Bibliothèque : l'annonce en haut est confiée à la session de
  l'application.
- Sur un iPhone, la rangée « Page 5 sur 194 » reste au-dessus de la barre du système.

## Vérifié

- **Aucune lettre n'est couverte.** Le texte le plus proche du bord a été mesuré sur chaque page de chaque livre, aux trois
  âges : il commence à 49,7 millièmes de la largeur ; les flèches s'arrêtent à 49. Le contrôle des pages
  (`outils/supports-vivants/essais/classe.js`) refuse désormais tout mot placé sous une flèche : un livre remis en page ne
  peut pas l'oublier.
- La page suivante est à gauche, comme dans un livre arabe, en toute langue ; elle s'ouvre par le haut. À la première et à la
  dernière page, la flèche qui ne mènerait nulle part n'est pas là.
- Glisser le pouce à partir d'une flèche fait défiler la page ; toucher la flèche la tourne.
- Sur le plus petit téléphone, le disque fait 40 points et le doigt garde ses 48.
- Le numéro tient sur une ligne, entier, sur chaque page de chaque livre, en français, en anglais et en arabe, à 568 de large.
- On redresse le téléphone, puis on le recouche : c'est toujours la même page.
- Aucune barre, pour aucun rôle ni aucune présentation, ne montre deux fois le même dessin : un essai le garde
  (`test/router/navigation_test.dart`).
