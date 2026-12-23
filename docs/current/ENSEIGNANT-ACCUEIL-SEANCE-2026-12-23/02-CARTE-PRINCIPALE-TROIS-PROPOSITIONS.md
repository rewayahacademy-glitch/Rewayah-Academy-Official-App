# La carte principale de l'enseignant : trois propositions (23/12/2026)

**Décidé le 23/12/2026 (pilote, à qui le directeur a dit « à toi de voir tout ») : la carte 3, « Ses élèves ».** Le directeur la voit
avant toute mise en ligne. Code après la recharge du 24/12. Conditions : chaque fait vient du serveur et de ce que l'enseignant a noté
lui-même ; seulement des faits d'enseignement, neutres (à renforcer, absent la dernière fois, nouveau) ; jamais rien sur le paiement,
la santé, la famille ni la conduite ; un fait par élève au plus ; un élève sans fait n'a que son prénom ; au-delà de cinq élèves, la
carte se replie (« Lire la suite ») ; sur ordinateur, jamais une carte de téléphone étirée.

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
- **Règles** : cinq élèves au plus, ceux qui ont quelque chose à savoir d'abord, puis « Lire la suite : 2 autres élèves », qui déplie sur place. Si un élève a plusieurs faits, un seul s'affiche : nouveau, puis absent la dernière fois, puis à renforcer. Un fait que
  le serveur ne connaît pas ne s'écrit pas : le prénom seul. Une présence inconnue n'est jamais dite « absent ».
- **Remplaçant** : les prénoms seulement ; les faits restent à l'enseignant de la classe, sauf avis contraire du directeur.

## Tous les états

`cartes/etats-de-la-carte-3.png` (téléphone), `cartes/etats-ordinateur.png` (la carte à sa largeur de 1280),
`cartes/etats-chargement-vide-erreur.png`.

| État | Ce que montre la carte |
| :-- | :-- |
| Chargement | La forme de la carte, sans mot |
| Les faits ne se lisent pas | La carte entière, avec les prénoms seuls ; aucun fait supposé |
| Première séance | Ni page ni fait : l'heure et les prénoms |
| Hors connexion | Le bandeau de l'application, ce qui était déjà lu, et « Réessayer » à la place de « Rejoindre » |
| Vide, erreur | Les phrases d'aujourd'hui, inchangées |
| En retard, en cours | Les faits laissent la place à la présence : « En salle », « Pas encore arrivé ». Présence inconnue : rien |
| Remplacement | Les prénoms seulement ; les notes restent à l'enseignant de la classe |
| Annulée | Fond enfoncé, heure barrée, le motif |
