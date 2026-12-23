# Les écrans de l'application montrés sur le site : d'où ils viennent, comment les refaire

Ce sont les vrais écrans de l'application (`lib/`), rendus par ses propres outils de capture (`test/capture/`), avec les vraies polices, à la
taille d'un téléphone (390 x 844, trois pixels par point) ou d'un ordinateur (1280 x 800, deux pixels par point). Rien n'est dessiné ni retouché :
on découpe, on réduit, on compresse. Les prénoms (Adam, Maryam, Ibrahim, Yusuf), la classe An-Nour, les dates et les horaires sont des données de
démonstration : aucune vraie personne.

| Nom sur le site | Écran de l'application | Où sur le site |
| :-- | :-- | :-- |
| `accueil` | Accueil du parent, la salle de l'enfant est ouverte | Accueil, premier écran |
| `profils` | Même écran, la rangée des profils | Accueil, « Un espace pour toute la famille » |
| `compte-rendu` | Compte rendu d'une séance, le cadre seul | Accueil, « Suivre son parcours » |
| `compte-rendu-page` | Compte rendu d'une séance, l'écran entier | Familles, « Suivre le parcours de votre enfant » |
| `salle` | La salle, vue par un élève : l'enseignant et trois camarades, caméras éteintes, sans page du Coran (pilote, 23/12 : aucun verset sur une image du site) | Cours, « Apprendre avec un enseignant » |
| `arrivee` | Premier écran de l'inscription, avec Praxis | Comment ça marche, étape 1 |
| `places` | Choix d'un horaire publié | Comment ça marche, étape 2 |
| `classe` | Classe annoncée au parent | Comment ça marche, étape 4 |

Chaque écran existe en français (heure de Paris), en arabe (heure de Riyad) et en anglais (heure de Londres). L'application n'existe pas en
espagnol ni en portugais : ces pages montrent l'écran anglais, et la mention sous l'image le dit.

## Refaire les captures (quand un de ces écrans change dans l'application)

1. Copier les quatre fichiers `.dart.txt` de ce dossier à leur place, sans le `.txt` : `site_salle_test.dart`, `site_famille_test.dart` et
   `site_inscription_test.dart` dans `test/capture/`, `salle_site.dart` dans `test/support/`. Ils ne restent pas dans `test/` : ils ne servent qu'ici.
2. Lancer, une fois par langue pour la famille et l'inscription (`fr` et `Europe/Paris`, `ar` et `Asia/Riyadh`, `en` et `Europe/London`) :
   `SITE_LANGUE=fr TZ=Europe/Paris CAPTURE_DIR=/chemin/rendus flutter test --no-pub test/capture/site_famille_test.dart test/capture/site_inscription_test.dart`,
   puis, **une langue à la fois**, la salle :
   `CAPTURE_DIR=/chemin/rendus flutter test --no-pub test/capture/site_salle_test.dart --plain-name 'salle_ordi_ar'`.
   Dans une suite de rendus, les commandes de la salle se cachent d'elles-mêmes et manquent sur l'image : regarder que le micro, la caméra et la
   vignette vidéo sont là.
3. `python3 decouper.py /chemin/rendus` : découpe, réduit et écrit les fichiers dans `site-public/assets/`.
4. Relire `site-public/content/images.json` (« captures ») : le texte de remplacement doit dire ce que l'écran montre, dans les cinq langues.

## Ce qu'on ne montre pas

L'écran « Demande envoyée » de l'application annonce encore « Premier mois à payer : à venir » après l'enseignant, alors que le premier mois se
paie avec la demande. Il n'est pas sur le site tant que l'application ne dit pas la règle en vigueur.
