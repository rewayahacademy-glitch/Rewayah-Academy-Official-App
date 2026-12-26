# Les écrans de l'application montrés sur le site : d'où ils viennent, comment les refaire

Depuis le 24/12/2026, ce sont **les seules images du site**, avec les photos des fondateurs. Ce sont les vrais écrans de l'application (`lib/`), rendus
par ses propres outils de capture (`test/capture/`), avec les vraies polices, à la taille d'un téléphone (390 x 844, trois pixels par point) ou d'un
ordinateur (1280 x 800, deux pixels par point). Rien n'est dessiné ni retouché : on découpe, on réduit, on compresse. Les prénoms (Adam, Maryam, Ibrahim,
Yusuf, Ilyes, Idris ; chez les adultes Karim, Omar, Daoud, Moussa), les classes An-Nour et Bilal, les dates et les horaires sont des données de démonstration :
aucune vraie personne.

**Chaque écran a son film, et l'image fixe est la première image de ce film** : une seule prise donne les deux, ils ne peuvent plus se contredire (fiche `17`).

Le même cours est à 18:00, le lundi, le mercredi et le samedi, sur tous les écrans et dans les trois langues : une famille qui compare deux images lit
la même heure. La classe des adultes est à 20:00, le soir.

Les sourates s'écrivent comme dans l'application, langue par langue (`tc.coran.nomsSourates`, `assets/i18n/`) : « An-Nâs » en français, « An-Nas » en anglais.

| Nom sur le site | Écran de l'application | Où sur le site |
| :-- | :-- | :-- |
| `accueil` | Accueil du parent, la salle de l'enfant est ouverte | Accueil, premier écran ; Familles, haut de page |
| `profils` | Même écran, la rangée des profils, Adam choisi | L'académie |
| `travail` | Même écran : la page où l'on reprend, le passage à revoir ensemble | L'académie, même image |
| `profils-maryam` | Même écran, la rangée des profils, Maryam choisie | Accueil, « Toute la famille dans un seul compte » |
| `chemin` | Même écran, la carte « Le chemin » : cinq sourates sur dix-sept, puis la première étape d'Adam | Accueil, même image |
| `bibliotheque` | La Bibliothèque de l'élève : le Coran et les livres de classe | Cours, « Ce que l'élève apprend » |
| `rejoindre` | Accueil du parent sur un petit téléphone, défilé jusqu'au cours | Accueil, étape 3 ; Familles, « Un profil pour chaque élève » |
| `compte-rendu` | Compte rendu d'une séance, le cadre seul | Accueil, « Vous savez où en est votre enfant » ; Familles ; L'académie |
| `compte-rendu-page` | Compte rendu d'une séance, l'écran entier | Familles, haut de page |
| `classe` | L'accueil du parent quand la classe vient d'être annoncée, avant toute séance | Comment ça marche, étape 4 |
| `salle` | La salle sur un ordinateur, vue par un élève, caméras éteintes | Accueil, « Une petite classe » ; image de partage |
| `salle-telephone` | La même salle sur un téléphone | Accueil, même image, au téléphone |
| `salle-parole` | La salle sur un ordinateur, l'enseignant donne la parole | Cours, « Apprendre avec un enseignant » |
| `recitation` | La même chose sur un téléphone | Accueil, « Un enseignant qui écoute et corrige » ; Cours, au téléphone |
| `place` | Une place publiée | Accueil, étape 1 ; Cours, « Trois séances par semaine » |
| `places` | Le choix d'une place, l'écran entier | Comment ça marche, étape 3 |
| `jours` | Le choix des trois jours | Cours, « Trois séances par semaine » |
| `demande` | Le suivi d'une demande | Accueil, étape 2 |
| `attente` | « Votre demande est en cours », l'écran avec son titre | Comment ça marche, étape 2 |
| `pour-qui` | Une question de l'inscription | Comment ça marche, étape 1 |
| `question-niveau` | Une question de l'inscription | Cours, « Enfants et adultes » |
| `apprendre-enseigner` | La première question de l'application | Recrutement, « Votre candidature » |
| `accueil-adulte` | L'accueil d'un élève adulte, quatre minutes avant son cours, sur un grand téléphone (440 points) : son chemin s'y lit en entier | Apprendre à l'âge adulte, haut de page |
| `salle-adultes` | La salle d'une classe d'adultes, vue par l'un d'eux | Apprendre à l'âge adulte, à l'ordinateur |
| `question-niveau-moi` | La question du niveau, posée à celui qui s'inscrit lui-même | Apprendre à l'âge adulte, « Vous savez déjà lire un peu ? » |
| `langue-poular` | La langue des explications, le poular choisi ; en français, un téléphone de 412 points : aucune rangée coupée | Le Coran, expliqué en poular |

La page défile d'un rien avant la prise (`accueil`, `rejoindre`) : au-dessus du bouton « Rejoindre », aucune ligne n'est coupée. La classe annoncée se filme en arabe sur un téléphone de 402 points, où
l'heure et le compte à rebours tiennent sur une ligne.

Chaque écran existe en français (heure de Paris), en arabe (heure de Riyad) et en anglais (heure de Londres). L'application n'existe pas en
espagnol ni en portugais : ces pages montrent l'écran anglais, et la mention sous l'image le dit.

## Refaire un écran, quand il change dans l'application

1. Copier à leur place, sans le `.txt` : les quatre `site_film_*_test.dart` dans `test/capture/` ; `pellicule`, `foyer_site`, `bibliotheque_site`, `salle_site` et `adultes_site` dans
   `test/support/`.
   Ils ne restent pas dans `test/` : ils ne servent qu'ici.
2. Tourner, une fois par langue (`fr` et `Europe/Paris`, `ar` et `Asia/Riyadh`, `en` et `Europe/London`), environ trois minutes :
   `SITE_LANGUE=fr TZ=Europe/Paris CAPTURE_DIR=/chemin/prises flutter test --no-pub test/capture/site_film_famille_test.dart test/capture/site_film_inscription_test.dart test/capture/site_film_salle_test.dart test/capture/site_film_pages_test.dart`.
   Une prise est un dossier : ses images, et `repere.txt`, qui dit où est le doigt, et ce que la découpe fait quand une carte change de place : elle la suit (`suivre`), saute avec elle
   (`sauter`), ou fond une carte dans l'autre, sur place (`fondre`).
3. Les images fixes : `python3 decouper.py /chemin/prises [écrans...]`. Découpe, réduit, écrit dans `site-public/assets/` et reporte les tailles dans
   `site-public/content/images.json`. Un écran qui a bougé demande de revoir son cadre dans `ECRANS`, langue par langue.
4. Les films : `python3 monter.py /chemin/prises fr [écrans...]`, puis `ar` et `en`. Même découpe ; pose le doigt, ferme la boucle, écrit les deux formats, et dit l'écart avec l'image
   fixe : au-dessus de 3 en moyenne, ils ne montrent plus la même chose.
5. **Regarder le film image par image**, dans les trois langues : un texte coupé, un écran vide pendant un passage, un bouton qui n'a rien à faire là ne se voient que comme cela.
   Puis `python3 bords.py` : il nomme les films où du texte touche un bord. Le titre coupé de la question du niveau, en anglais, avait échappé à l'œil (25/12).
6. Relire `site-public/content/images.json` (« captures ») : le texte de remplacement dit ce que l'image montre, dans les cinq langues.
   Pas besoin de la renommer : son adresse suit son contenu (`adresse_image`, dans `build_site.py`), un visiteur de la veille voit la nouvelle.
7. `python3 site-public/partage.py` si la salle a changé : elle est sur l'image envoyée avec un lien. Puis `python3 -m unittest test_films test_cadres` depuis `site-public/tests/`.

**Savoir si un écran a changé, sans rien regarder** : la même application donne les mêmes images. Après les étapes 3 et 4, si `git status` ne montre que des `.webm`, rien n'a changé : les
images fixes et les `.mp4` se refont à l'octet près, un `.webm` porte un numéro tiré au hasard ; ne pas l'enregistrer. Seule la Bibliothèque peut bouger d'une nuance invisible (vérifié le 24/12
après #1113 et #1121 : 4 532 images, aucune différence qu'on puisse voir).

Dans trois films, un fondu relie deux moments que la vie sépare : les jours avant l'ouverture (`classe`), la réponse de la direction (`attente`), la demande qui avance (`demande`). Dans
`rejoindre`, les minutes passent plus vite qu'en vrai. Chaque écran, lui, est le vrai.

## Ce qu'on ne montre pas, et pourquoi

- **« Demande envoyée »** : l'application y annonce encore « Premier mois à payer : à venir » après l'enseignant, alors que le premier mois se paie avec la demande.
- **« Votre chemin »** (la courbe des semaines prévues) : ses deux libellés se posent sur la courbe et se lisent mal.
- **« Programme »** : jusqu'au 25/12, ses étapes restaient en français, même en arabe et en anglais. Elles sont traduites depuis #1149 : il peut se montrer un jour.
- **« Nos enseignants »** : des drapeaux, que le directeur ne veut pas.
- **Tout écran avec un prix** : il change, et le site le lit dans la base. **Toute page du Coran** : aucun verset sur une image du site.
- **Praxis** : les images fixes de l'inscription sont découpées sous lui. Dans les films, il se voit en entier quand l'écran où il est s'ouvre (« Avant la classe », la candidature) :
  « c'est le vrai écran, et il est le visage de l'académie » (pilote, 24/12).
- **Un livre de classe ouvert** : son en-tête montre un petit personnage à côté de l'âge (« 6 à 13 ans »), et le site n'en montre aucun (directeur, 24/12 ; pilote, 25/12). Ses explications
  n'existent aussi qu'en français. Le film passe de la grille à la liste, puis revient.
