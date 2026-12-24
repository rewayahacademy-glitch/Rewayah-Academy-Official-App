# Direction visuelle du site public

Statut : brouillon (M-20), pas une référence de marque. Direction posée par le lot SITE-MOUV-1 du 21/10/2026 ; revue, mesures et dérogations dans `docs/current/UX_REVIEW_SITE-MOUV-1.md`. Règles de marque : `docs/current/marque/`.

## Deux ambiances

`content/direction.json`, clé `ambiance` :
- `clair` : fond blanc et lavande, clair ou sombre selon le système ;
- `violet` : l'essai demandé par le directeur le 21/10/2026, en cours. Fond violet en dégradé léger (lumière en haut à gauche, ombre en bas à droite), illustrations qui flottent sans fenêtre, halo qui suit la souris, texte et logo blancs. La dérogation au « sans dégradé » est inscrite au registre (O-16).

Clé `teinte` (directeur, 04/11/2026 : « le thème violet ne permet pas la lecture facile ») : `violet` (par défaut) ou `jour`. Avec `jour`,
la mise en page, les images, les mouvements et les lumières de l'ambiance `violet` ne changent pas ; seules les couleurs passent au mode clair de
l'application (`lib/core/theme/app_palette.dart`) : encre #110E20 sur la toile #F1EFF4, cartes blanches qui flottent, bandes lavande, pied de
page lavande, logo violet. Le violet plein ne reste qu'aux boutons principaux. Toujours clair, même si l'appareil est en mode sombre. Le bloc
« Teinte jour » est à la fin de `styles/site.css` ; revenir au violet, c'est remettre `teinte` à `violet`.

Le chemin de lumière (directeur, 04/11/2026), en teinte jour seulement : `styles/motion.js` (`preparerVoyage`) pose la classe `voyage-actif`
sur la racine, crée la couche de fond (`.voyage`) et le fil (`svg.chemin-fil`, avant `.site-main`), mesure la page au chargement et à chaque
changement de taille, puis ne lit plus que la position de défilement. Chaque section enfant de `.site-main` donne sa teinte par
`--teinte-voyage` (fin de `site.css`) ; le fil ne traverse la page que dans une bande vide sur toute la largeur, et suit le bord de l'écran au téléphone ; ce
qui s'atténue porte `data-attenue` (les titres `h2` seulement), « mais lisible » : jamais sous 7 pour 1 de contraste ni sous les quatre
cinquièmes de son encre. Une nouvelle section n'a rien à déclarer : elle prend la teinte de son rang.

## Le motif

Un seul motif : l'arche du symbole (M-21 : l'arche est le livre, la porte ouverte est l'accès, le cercle est la halqa). Aucune autre forme décorative ; aucun dégradé dans la version claire.

## Les images (lot du 23/12/2026)

Trois sortes d'images, et aucune autre (`content/images.json`) :

- **Les dessins**, au style Silhouette validé par le directeur le 04/11/2026 pour les publications (compétence `style-silhouette-rewayah`,
  chapitre « Publications » du design system). Une image = une fonction dans `dessins.py`, faite avec les pièces de `silhouettes.py` ; le tracé est
  posé dans la page, sans fichier. Un aplat par image (violet, lavande ou violet profond), des personnes en arches à l'encre, sans visage, deux
  bracelets au bras des femmes, le Coran toujours sur un pupitre ou tenu, et Bab : une seule fois par image, toujours la plus petite arche, un
  geste différent d'une image à la suivante, celui qui apprend et jamais l'enseignant. Aucun drapeau, aucun texte dans le dessin.
  `silhouettes.controler` refuse ce que le style interdit (`tests/test_silhouettes.py`).
- **Les captures de l'application**, toujours vraies, dans la langue de la page (français, arabe, anglais ; les pages espagnoles et portugaises
  montrent l'écran anglais et le disent), avec des données de démonstration. Elles se posent dans le téléphone, l'ordinateur ou la carte que le
  dessin leur trace ; rien ne passe devant. Une mention par page, sous la première. Comment les refaire :
  `docs/current/SITE-AMELIORATION-2026-12-23/captures-application/LIRE.md`.
- **Les photos des fondateurs**, fournies par le directeur, désaturées.

Ajouter une image : écrire sa fonction (`@scene("nom", 800, 1000)`), son texte de remplacement dans `images.json` (« dessins ») et ses quatre
traductions dans `ui.*.json`, puis la nommer dans `direction.json`. En arabe, le dessin se retourne (on avance vers la gauche) ; la fente de Bab,
qui est la porte du logo, et les captures ne se retournent jamais. La page du Coran ne se montre que dans la vraie salle, entière, sur la page Cours.

## Valeurs

- Couleurs, rayons, ombres, durées et courbes : les jetons de l'app (`lib/core/theme/`), recopiés dans `styles/site.css` avec leur nom d'origine en commentaire. Clair par défaut, sombre selon le système (jetons LT-THEME, O-05 ouverte).
- Polices : DM Sans pour les titres, Plus Jakarta Sans pour le reste. Polices locales, quatre fichiers.
- L'espace entre les mots : celui de Plus Jakarta Sans ne vaut que 0,17 em, les mots se touchaient (directeur, 23/12/2026 : « il y a certains
  textes, c'est difficile de les lire ») ; `word-spacing: .07em` sur le texte courant le ramène à 0,24, comme DM Sans et Noto.
- Arabe : Noto Sans Arabic pour le texte et les petits titres (`h3`, questions, cartes) ; **Uthman Taha Naskh pour les titres et toute grande
  ligne**, le naskh des affiches validées par le directeur le 29/11/2026 (il refuse la police d'interface en grand, 06/11) ; Reem Kufi pour les
  seules lettres décoratives des arches de Cours (M-31), jamais pour un titre : elle confond des lettres.
- Seuils : 600, 840 et 1200 px, ceux de `app_gabarit.dart`.

## Composition

- La direction de chaque page tient dans `content/direction.json` : image du haut et son côté, champ, cadre (`libre` pour le panorama), gabarit, images de section, bande d'image, bande d'appel finale.
- Le haut des pages alterne droite et gauche d'une page à l'autre ; dans une page, les images de section alternent d'une section à l'autre (`alternance()` dans `build_site.py`).
- Hauts de page (`haut` dans `direction.json`) :
  - **scène**, le texte sur 6 colonnes et l'illustration en grand sur 6 ;
  - **gros plan** (Familles), une grande arche qui déborde du bord de l'écran ;
  - **parcours** (Cours), les quatre arches qui montent ; dans chacune, ce que l'élève lit à cette étape, en arabe (`parcours_arabe`, décoratif) ;
  - **prix** (Tarifs), les deux prix en grand ; au téléphone, ils passent avant l'image ;
  - **texte** (Comment ça marche), le titre à gauche, la phrase et le bouton à droite, les étapes juste dessous ;
  - **panorama** (L'académie), le titre et sa phrase sur une ligne, puis une arcade sur toute la largeur ;
  - **document**, pour les pages légales : le titre traverse la page.
- Une section sans image garde son titre collé pendant la lecture ; deux sections sans image qui se suivent sont posées côte à côte, en deux champs ; une section avec image pose le texte et la scène côte à côte, dès la tablette.
- Un dessin n'appartient qu'à un endroit du site, sauf celui d'un article, qu'on reconnaît de sa carte à sa page.
- Fonds (`fonds` dans `direction.json`) : une section par page passe sur la lavande de la salle, une autre sur le prune profond, sur toute la largeur. Une bande sans image est une phrase seule, en grand, sur son fond.
- Aucune ombre floue sous un dessin : la seule ombre est celle, plate, d'un saut ou d'une carte.
- La bande d'appel finale porte un mot géant sur l'accueil seulement ; les pages intérieures ferment sur une bande sobre.
- Téléphone : le texte d'abord, l'image ensuite. Le titre de la page fait 1,6 à 1,8 fois un titre de section (24 px) et tient en deux lignes dès 360 px.
- Tablette (600 à 839 px) : ce n'est pas un téléphone étiré. Le haut de page, les étapes et les paires de sections tiennent en deux colonnes ; une arche ne prend jamais tout l'écran.

## Les preuves (lot du 23/12/2026)

- **La note des familles** : les étoiles se remplissent à la vraie moyenne (4,6 ne remplit pas la cinquième). En une ligne sous les boutons de l'accueil,
  en grand au-dessus des avis. Rien avant cinq avis (`AVIS_MOYENNE_MIN`). `bloc_avis.py` et `styles/avis.js` posent le même balisage.
- **Les avis** : trois cartes sur ordinateur, deux côte à côte de 600 à 1099 px, deux l'une sous l'autre au téléphone, puis « Lire tous les avis ».
- **Les durées** (Cours) : une barre par âge, à la même échelle. Le violet dit la durée prévue, le lavande ce qui reste jusqu'à la date limite. Les nombres
  sont toujours écrits. Source : `content/programme.json`, copie de `docs/current/pedagogie/REGLAGES.md` (un test compare les deux).
- **Le prix d'une séance**, sous « par mois », en gris : calculé depuis le prix que donne la base.

## Texte courant

- Coupure ordinaire (`text-wrap: wrap`), qui remplit chaque ligne. Chrome coupait trop tôt en mode `pretty` : sur l'accueil en grand écran, 38 coupures précoces avant le changement ; 5 après, toutes voulues (titres équilibrés, phrases posées sur deux lignes). `balance` reste réservé aux titres, aux phrases de bande et aux paragraphes centrés (23/12/2026 : sans bord pour guider l'œil, une dernière ligne d'un mot se voit).
- Un mot court ne se coupe pas à son trait d'union (« peut-il », « rendez-vous »), ni une durée (« 1 h 30 ») : `typographie_finale`, à la toute fin.
- Espaces insécables posés au build (`texte_html`) : petits mots liés au mot suivant, nombres à leur unité, dernier mot jamais seul. Un bloc insécable ne dépasse pas 24 signes, et le dernier mot ne rejoint le bloc qui le précède que si l'ensemble fait 20 signes au plus.
- Un lien fléché garde sa flèche contre son dernier mot ; une adresse e-mail garde le droit de se couper.

## Une page dans sa langue (lot du 23/12/2026)

- Les textes s'écrivent dans la langue, sans suivre l'ordre du français. Mêmes faits, mêmes chiffres. Vocabulaire : `docs/current/SITE-AMELIORATION-2026-12-23/04-LANGUES.md`.
- Un montant : « 55 $ » en français, espagnol, portugais et arabe ; « $55 » en anglais. Les centimes : une virgule, un point en anglais et en arabe. `bloc_tarifs.fmt_montant` et `styles/site.js` écrivent pareil (un test compare).
- Les guillemets : « » avec espaces en français seulement ; «» en arabe, espagnol, portugais ; “ ” en anglais.
- En arabe, ce qui regarde le texte se retourne : arrondi d'un portrait, d'une carte d'étape, d'un article. Écrire `border-start-start-radius` ou `border-start-end-radius`, jamais un coin « gauche » ou « droit ».
- En arabe, un groupe qui commence par un nombre et finit en lettres latines (« 2026-12-v1 », « 71-75 Shelton Street ») s'afficherait à l'envers : `typographie_finale` l'entoure de deux signes invisibles. Rien à écrire dans les textes.
- `tests/test_langues.py`, classe `ChaqueLangueSuitSesRegles`, vérifie tout cela sur chaque page.

## Un lien partagé (lot du 23/12/2026)

- Une image par langue, la même pour toutes les pages de la langue : `assets/partage-<langue>.jpg`, 1200 × 630, moins de 300 Ko. Aplat violet, logo blanc, le titre de l'accueil, une petite classe.
- Tout est centré : des messageries n'en gardent que le carré du milieu, où le titre français, le titre arabe et Bab tiennent en entier.
- `python3 site-public/partage.py` les refait (Chromium et Pillow ; la construction du site n'en a pas besoin). Le titre est écrit dans chaque fichier : un test le compare à celui de la page.
- WhatsApp et Facebook n'annoncent aucune langue : pour `rewayahacademy.com`, ils lisent `/langue`, qui porte l'image française.

## La mise en forme de chaque page (lot du 23/12/2026)

- `styles/site.css` reste la seule source. La construction (`feuille.py`) écrit dans chaque page les seules règles qui peuvent y jouer. Rien à déclarer.
- Un script qui pose une classe l'écrit en entier (`'est-visible'`), ou lui donne un début qui finit par un tiret (`'etat--' + nom`). Un nom assemblé autrement serait perdu.
- La page introuvable garde la feuille entière : sa langue change une fois ouverte.
- Une police ou une image se garde un jour dans le navigateur. Pour qu'un changement se voie tout de suite, donner un nouveau nom au fichier.

## Mouvement

`styles/motion.js`, sans bibliothèque. Le défilement reste natif ; les scènes lisent la position de la page et posent des variables CSS.

- Accueil : la porte. L'arche grandit au défilement, puis la classe s'ouvre dans sa lumière. La pièce finit par un bas arrondi, en miroir de la bande d'appel.
- Accueil : les chapitres. La fenêtre reste, les dessins changent, un seul à la fois. En mouvement réduit ou sans script, rien n'est épinglé : chaque chapitre porte son dessin.
- Entrées des sections : 220 ms, échelon de 35 ms, au plus 400 ms. Les titres de haut de page montent ligne par ligne.
- Dessins : les silhouettes se lèvent l'une après l'autre, en 395 ms au plus ; au survol, Bab fait signe une fois. Les captures ne bougent pas.
- En-tête : il s'efface en descendant et revient en remontant.
- Pied de page : en rideau (version claire seulement).

Sans JavaScript, en mouvement réduit et à l'impression, tout le contenu est là, immobile. Le logo ne change jamais.
