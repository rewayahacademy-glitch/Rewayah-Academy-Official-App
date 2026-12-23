# La carte principale de l'enseignant : trois propositions (23/12/2026)

**Maquettes, rien n'est codé.** Demande du directeur (23/12) : « Pour l'enseignant n'oublie pas l'interface […] pour rendre les
cartes plus intéressantes. » Seule la grande carte est dessinée ; tout le reste de chaque image est l'application actuelle,
photographiée sur la copie locale. Prénoms des comptes d'essai ; heures, pages et faits sur les élèves inventés pour l'exemple.

## Ce qui ne va pas aujourd'hui

- L'heure est petite, dans un cadre gris ; « dans 10 min » est noyé dans une phrase.
- « Élèves : 3 élèves » occupe un bloc entier et n'apprend rien. Aucun visage, aucun prénom.
- La carte est la même d'une semaine à l'autre : elle ne dit ni où l'on reprend, ni ce qui a changé.
- « Signaler mon absence » pèse presque autant que « Rejoindre la salle ».

## Les trois propositions

| | L'idée | Son point fort | Son point faible |
| :-- | :-- | :-- | :-- |
| **1. Le rendez-vous** | L'heure en très grand, le temps qui reste à côté | Se lit de loin, en un quart de seconde | Beau, mais ne prépare pas le cours |
| **2. La page où l'on reprend** | Le Coran de la bibliothèque, la page marquée dessus | L'objet du cours devient visible | Sans page connue (première séance), la carte se vide |
| **3. Ses élèves** | Chaque élève par son prénom, avec la seule chose à savoir : absent la dernière fois, à renforcer, nouveau | Change à chaque séance ; il entre en sachant à qui parler | Plus haute : le bouton descend |

**Ma recommandation : la 3.** C'est la seule qui sert avant d'entrer, et elle continue de servir une fois le cours commencé : la
même ligne dit alors « En salle » ou « Pas encore arrivé ». Elle garde l'heure et la page de reprise en tête.

Images : `cartes/telephone-les-trois.png`, puis `cartes/ordinateur-1280-N.png` et `cartes/ordinateur-1440-N.png`.
Les six états de la 3 (plus tard, salle ouverte, en retard, en cours, remplacement, annulée) : `cartes/etats-de-la-carte-3.png`.

## Ce qui bouge par rapport à l'application actuelle

Phrase du directeur : « rendre les cartes plus intéressantes ».

| Élément | Aujourd'hui | Proposé (carte 3) |
| :-- | :-- | :-- |
| Heure et temps qui reste | Cadre gris, puis une phrase | En haut à droite, à côté du nom de la classe |
| Durée | « 1 h 30 » dans le cadre gris | Retirée de la carte ; elle reste dans « Ma journée » à côté |
| Genre de la classe, numéro de séance | Deux lignes | Une ligne |
| « Avant de rentrer », « Élèves » | Un titre et un nombre, tout en bas | Remplacés par les élèves eux-mêmes |
| Page de reprise | Une ligne en bas, quand elle est connue | Sous le nom, dans le cadre gris |
| « Rejoindre la salle » | Bouton clair | Bouton plein violet, celui d'« Avant la classe » |
| « Signaler mon absence » | Lien long et une phrase | Lien court sous le bouton (à gauche sur ordinateur) ; la phrase passe dans la feuille qui s'ouvre |
| Carte, coins, couleurs, barre, « Ma journée », « À terminer » | | Ne bougent pas |

## Ce qu'il faudrait avant de coder

- **Déjà là** : l'heure, le nom, le genre, le numéro, la page de reprise, la présence en direct, le retard, l'annulation et son motif.
- **À écrire côté serveur** : une lecture, pour l'enseignant de la classe seulement, de ce qu'il y a à savoir sur chaque élève (absent
  à la dernière séance, à renforcer, nouveau). Ces faits sont déjà enregistrés ; rien de nouveau à saisir.
- **Règles** : trois élèves au plus, ceux qui ont quelque chose à savoir d'abord, puis « et 3 autres » qui ouvre la classe. Un fait que
  le serveur ne connaît pas ne s'écrit pas : le prénom seul. Une présence inconnue n'est jamais dite « absent ».
- **Remplaçant** : les prénoms seulement ; les faits restent à l'enseignant de la classe, sauf avis contraire du directeur.

## À décider par le directeur

1. Laquelle des trois ?
2. Les faits sur un élève (« absent la dernière fois », « à renforcer ») peuvent-ils s'afficher sur l'accueil, donc à la vue de qui passe
   derrière l'enseignant ? S'il préfère non, la carte garde les prénoms et la page.
