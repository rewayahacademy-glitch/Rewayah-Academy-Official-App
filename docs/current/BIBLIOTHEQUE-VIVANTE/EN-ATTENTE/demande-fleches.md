<!-- Le texte pret de la demande des fleches. Titre : Le livre au téléphone : tout l'écran pour la page ; couché, une flèche de chaque côté et le numéro ; « Apprendre » prend le crayon ; branche : claude/livre-telephone-couche -->

**Ce qui n'est pas prouvé d'abord.** Personne n'a essayé ces pages sur un vrai téléphone. Les images viennent de l'application construite, dans un navigateur réglé comme un téléphone, avec une personne inventée. L'essai complet n'est pas encore passé sur cette tête.

Pilote, 25/12/2026, 14 h 14 : « Flèches et « Page N sur M » sur téléphone couché […] dans une demande à part, juste après #1115 […] la page du livre ne doit pas rapetisser (flèches de chaque côté), pas une rangée en bas qui mange la hauteur. » Directeur, le même jour : « sans moyen d'afficher les autres pages ».

Pilote, 25/12/2026, 22 h 50, sur l'image avant et après : le livre plein écran au téléphone, « OUI (les lettres sont le but du livre) », avec quatre conditions, suivies une par une plus bas.

## Ce qui bouge par rapport à l'application actuelle

| Où | Avant | Après |
| :-- | :-- | :-- |
| Un livre de classe ouvert, sur un téléphone | La barre du bas de l'application restait sous le livre. Dans Safari, la page ne prenait que 69 % de la largeur d'un iPhone ; sur un petit téléphone, 58 % | La barre s'efface tant que le livre est ouvert : la page prend 81 % et 71 %. La flèche du haut ramène d'où l'on vient, et la barre revient |
| Un livre de classe, téléphone couché | Ni flèche, ni numéro de page : on tournait au doigt, et rien ne le disait | Une flèche de chaque côté, sur la marge blanche de la page ; « Page 5 sur 194 » sous le titre |
| Le même, quand un parent lit avec son enfant | « Avec Aïcha », puis la leçon | « Avec Aïcha », le numéro de la page, puis la leçon, sur la même ligne |
| La carte « Reprendre » | Une page lue sur un autre appareil ne se voyait qu'une fois le document ouvert | « Lu ailleurs : page 9 », sur la carte |
| La barre de l'élève, « Apprendre », sur tous les appareils | La même toque que « Ma classe » : au téléphone, un enfant voyait deux dessins pareils, sans leur nom | Le crayon ; « Ma classe » garde la toque |

Le crayon est décidé depuis le 04/12/2026 (`docs/current/REFONTE-ESPACES/ORCHESTRATION-2026-12-03.md`) : « Icônes : une icône, un sens dans toute l'application (C5, PR #797). Le Coran garde le livre ouvert, « Apprendre » prend le crayon (pencil-line). » Seul ce dessin est pris de #797, avec les mêmes lignes. L'élève adulte le prend aussi. Le candidat garde la toque à « Académie » : à reprendre dans #797, qui la changerait en crayon.

Rien d'autre ne change de place. Sur une tablette et sur un ordinateur, seul le dessin d'« Apprendre » change. Le Coran et les autres documents gardent la barre du bas. En séance, rien ne change : la salle n'a pas cette barre. Rien en base.

## Les quatre conditions du pilote, pour le livre plein écran

- **La flèche du haut toujours visible.** C'est la page qui porte sa flèche qui efface la barre, jamais son adresse : un livre qui n'arrive pas à se charger garde la barre, sa seule sortie ; un lecteur sans flèche aussi.
- **La barre revient dès qu'on quitte le livre.** Essayé dans la vraie coquille, sur huit écrans, de 320 à 568 de large ; tourner le téléphone ne la ramène pas.
- **Un message reste annoncé en haut**, par-dessus le livre : un essai le garde. Un cours en route se montre déjà en haut de tout.
- **Rien ne change en séance.**

## Vérifié

- Aucune lettre n'est couverte : mesuré sur chaque page de chaque livre, aux trois âges. Le contrôle des pages (`outils/supports-vivants/essais/classe.js`) refuse désormais tout mot placé sous une flèche.
- Le numéro tient sur une ligne, entier, sur chaque page de chaque livre, en français, en anglais et en arabe, à 568 de large.
- La page suivante est à gauche, en toute langue ; à la première et à la dernière page, la flèche qui ne mènerait nulle part n'est pas là. Le doigt garde 48 points.
- On redresse le téléphone, puis on le recouche : c'est toujours la même page.
- Aucune barre, pour aucun rôle ni aucune présentation, ne montre deux fois le même dessin : un essai le garde.

Images, debout (390 × 664, 360 × 560) et couché (568, 740, 844 et 932) : `docs/current/captures/E2E/livre-telephone-couche/`, et `docs/current/captures/E2E/reprendre/` pour la carte.

Rien ne fusionne sans le pilote.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

https://claude.ai/code/session_0163Kjrvhgw9vMEQ5SQagJeT

