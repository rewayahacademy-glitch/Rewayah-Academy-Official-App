# Les écrans de l'application montrés sur le site : d'où ils viennent, comment les refaire

Depuis le 24/12/2026, ce sont **les seules images du site**, avec les photos des fondateurs. Ce sont les vrais écrans de l'application (`lib/`), rendus
par ses propres outils de capture (`test/capture/`), avec les vraies polices, à la taille d'un téléphone (390 x 844, trois pixels par point) ou d'un
ordinateur (1280 x 800, deux pixels par point). Rien n'est dessiné ni retouché : on découpe, on réduit, on compresse. Les prénoms (Adam, Maryam, Ibrahim,
Yusuf, Ilyes, Idris), la classe An-Nour, les dates et les horaires sont des données de démonstration : aucune vraie personne.

Le même cours est à 18:00, le lundi, le mercredi et le samedi, sur tous les écrans et dans les trois langues : une famille qui compare deux images lit
la même heure.

| Nom sur le site | Écran de l'application | Où sur le site |
| :-- | :-- | :-- |
| `accueil` | Accueil du parent, la salle de l'enfant est ouverte | Accueil, premier écran ; Familles, haut de page |
| `profils` | Même écran, la rangée des profils | Accueil, « Toute la famille dans un seul compte » ; L'académie |
| `travail` | Même écran, « Avant le prochain cours » | Accueil, même image ; L'académie |
| `revision` | Même écran, la Bibliothèque et « Avant le prochain cours » | Cours, « Ce que l'élève apprend » |
| `rejoindre` | Accueil du parent sur un petit téléphone, défilé jusqu'au cours | Accueil, étape 3 ; Familles, « Un profil pour chaque élève » |
| `compte-rendu` | Compte rendu d'une séance, le cadre seul | Accueil, « Vous savez où en est votre enfant » ; Familles ; L'académie |
| `compte-rendu-page` | Compte rendu d'une séance, l'écran entier | Familles, haut de page |
| `classe` | Classe annoncée au parent | Comment ça marche, étape 4 |
| `salle` | La salle sur un ordinateur, vue par un élève, caméras éteintes | Accueil, « Une petite classe » ; image de partage |
| `salle-telephone` | La même salle sur un téléphone | Accueil, même image, au téléphone |
| `salle-parole` | La salle sur un ordinateur, l'enseignant donne la parole | Cours, « Apprendre avec un enseignant » |
| `recitation` | La même chose sur un téléphone | Accueil, « Un enseignant qui écoute et corrige » ; Cours, au téléphone |
| `place` | Une place publiée | Accueil, étape 1 ; Cours, « Trois séances par semaine » |
| `places` | Le choix d'une place, l'écran entier | Comment ça marche, étape 3 |
| `jours` | Le choix des trois jours | Cours, « Trois séances par semaine » |
| `demande` | Le suivi d'une demande | Accueil, étape 2 |
| `attente` | « Votre demande est en cours » | Comment ça marche, étape 2 |
| `pour-qui` | Une question de l'inscription | Comment ça marche, étape 1 |
| `niveau` | Une question de l'inscription | Cours, « Enfants et adultes » |
| `apprendre-enseigner` | La première question de l'application | Recrutement, « Votre candidature » |

Chaque écran existe en français (heure de Paris), en arabe (heure de Riyad) et en anglais (heure de Londres). L'application n'existe pas en
espagnol ni en portugais : ces pages montrent l'écran anglais, et la mention sous l'image le dit.

## Refaire les captures (quand un de ces écrans change dans l'application)

1. Copier les six fichiers `.dart.txt` de ce dossier à leur place, sans le `.txt` : les cinq `site_*_test.dart` dans `test/capture/`, `salle_site.dart`
   dans `test/support/`. Ils ne restent pas dans `test/` : ils ne servent qu'ici.
2. Lancer, une fois par langue (`fr` et `Europe/Paris`, `ar` et `Asia/Riyadh`, `en` et `Europe/London`) :
   `SITE_LANGUE=fr TZ=Europe/Paris CAPTURE_DIR=/chemin/rendus flutter test --no-pub test/capture/site_famille_test.dart test/capture/site_inscription_test.dart test/capture/site_suite_test.dart`,
   puis une seule fois, pour les trois langues :
   `CAPTURE_DIR=/chemin/rendus flutter test --no-pub test/capture/site_classe_test.dart test/capture/site_attente_test.dart`.
3. `python3 decouper.py /chemin/rendus` : découpe, réduit, écrit les fichiers dans `site-public/assets/` et reporte leurs tailles dans
   `site-public/content/images.json`. Un écran qui a bougé demande de revoir son cadre dans `ECRANS`, langue par langue.
4. Relire `site-public/content/images.json` (« captures ») : le texte de remplacement doit dire ce que l'écran montre, dans les cinq langues.
5. `python3 site-public/partage.py` si la salle a changé : elle est sur l'image envoyée avec un lien.

## Refaire les films (fiche `17`)

1. Refaire d'abord les images fixes, ci-dessus : la première image d'un film est l'image fixe.
2. Copier à leur place, sans le `.txt` : `site_film_test.dart` et `site_film_accueil_test.dart` dans `test/capture/`, `pellicule.dart` et `salle_site.dart` dans `test/support/`.
3. Tourner, une fois par langue (mêmes fuseaux que ci-dessus), environ 45 secondes :
   `SITE_LANGUE=fr TZ=Europe/Paris CAPTURE_DIR=/chemin/prises flutter test --no-pub test/capture/site_film_test.dart test/capture/site_film_accueil_test.dart`.
4. Monter : `python3 monter.py /chemin/prises fr`. Il découpe comme `decouper.py`, pose le doigt, ferme la boucle, écrit les deux formats dans `site-public/assets/`, et dit
   l'écart avec l'image fixe : au-dessus de 2 en moyenne, l'image et le film ne montrent plus la même chose.
5. `python3 -m unittest test_films` depuis `site-public/tests/`.

## Ce qu'on ne montre pas, et pourquoi

- **« Demande envoyée »** : l'application y annonce encore « Premier mois à payer : à venir » après l'enseignant, alors que le premier mois se paie avec la demande.
- **« Votre chemin »** (la courbe des semaines prévues) : ses deux libellés se posent sur la courbe et se lisent mal.
- **« Programme »** : les noms des étapes y restent en français, même en arabe et en anglais.
- **« Nos enseignants »** : des drapeaux, que le directeur ne veut pas.
- **Tout écran avec un prix** : il change, et le site le lit dans la base. **Toute page du Coran** : aucun verset sur une image du site.
- **Praxis** : les écrans de l'inscription sont découpés sous lui. Dans le film du premier écran, il se voit une seconde sur « Avant la classe » (question posée au pilote le 24/12).

## Un défaut de l'application vu en faisant ces images

Dans la salle, en arabe, le rond d'un enseignant qui a un titre (« سيد إبراهيم ») est vide : le texte arabe `salle.seance.enseignantTitre` entoure chaque mot
de signes invisibles, et l'application prend le premier signe pour l'initiale. Sur nos images arabes, l'enseignant n'a donc pas de titre dans la salle.
