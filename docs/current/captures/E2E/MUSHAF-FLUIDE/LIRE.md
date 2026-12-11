# MUSHAF-FLUIDE : captures et mesures (10/12/2026)

Signalement du directeur (10/12/2026, iPad Safari et téléphone) : « le changement de page du Moushaf
est devenu plus lourd, comme de l'élastique [...] une sorte de blocage comme si ça plantait un peu
avant d'afficher l'autre page ; c'est maintenant 100 fois pire » ; puis « les bornes qui contiennent
les numéros de versets ou de pages en violet, toujours difficiles à lire ».

## Ce qui n'est pas prouvé

- Rien n'a été essayé sur un vrai iPad ni sur un vrai téléphone. Les mesures viennent de Chromium
  sans écran (Playwright, 390 x 844, tactile, agent iPhone, donc physique iOS), sur une page de
  mesure qui monte le vrai lecteur (`MushafPage`) sur les vrais livres du site, sans compte.
- Le « 100 fois pire » n'a pas été reproduit : sur la page de mesure, `main` du 04/12 (d7d540169,
  avant #819 et CHARGEMENT-CODE-1) et `main` du 10/12 ont les mêmes images longues. #819 n'atteint
  pas le feuilletage du lecteur (il n'est pas dans une `PageShell`) : test
  `test/core/app_defilement_pagine_test.dart` et première mesure ci-dessous.

## Fluidité : la cause mesurée, et la correction

Profil du navigateur pendant quatre tours : une image longue par tour, **au premier point du
glisser**. Le `PageView` monte alors la page N+2 (elle entre dans la zone qu'il prépare) et la
compose mot par mot (`mesurerLignesMadina15`, un `TextPainter` par mot, une centaine par page),
alors qu'elle ne peut pas paraître pendant un tour d'une page.

Correction : la page montée pendant le glisser hors de la vue reste un papier vide et se compose
quand le mouvement s'arrête (`PageConstruiteAuRepos`) ; les mesures d'une page vivent hors des
écrans (`MesuresMadina15`) ; la salle mesure la précédente et la suivante après le tour
(`PreparationPagesMadina15`) ; le feuilletage pose lui-même la physique native
(`AppDefilement.feuilletage`), même dans une `PageShell`.

Mesures (pichenette de 120 px en 128 ms, page 1 vers 2, 3, 4..., Chromium sans ralentissement) :

| | pire image pendant le glisser et l'animation | image longue | fin de l'animation |
| :--- | :--- | :--- | :--- |
| `main` (4ed124789) | 35 à 86 ms (8 tours) | au 1er point du glisser (≈ 105 ms avant le lâcher) | 690 à 726 ms |
| `claude/mushaf-fluide` | 3 à 9 ms pendant le glisser, 12 à 20 ms pendant l'animation | à l'arrêt, 720 à 750 ms après le lâcher (34 à 68 ms) | 761 à 818 ms (dernière image comprise) |

Sur un téléphone, ces images longues sont quatre à cinq fois plus longues (ralentissement x4 :
133 à 293 ms) ; elles ne tombent plus dans le geste.

- `glisser_avant_100ms.png`, `glisser_apres_100ms.png` : 100 ms après le lâcher.
- `glisser_avant_1000ms.png`, `glisser_apres_1000ms.png` : la page suivante, posée.

## Salle : l'élastique de `GlisserPage` (second temps, 10/12/2026)

Avant : la page suivait le doigt à 35 % (`suivi = 0.35`), revenait au centre au lâcher
(`AnimatedSlide` vers 0) et, dans la même image, l'action changeait la page : la nouvelle page
apparaissait d'un coup.

Désormais (`lib/features/salle_seance/glisser_page.dart`) :
- la page suit le doigt à 1:1 ;
- lâchée au-delà du seuil (18 % de la largeur, ou 320 pt/s dans le sens du geste), elle continue de
  sortir dans le sens du geste (`AppMouvement.navigation`, courbe `entree`) pendant qu'une feuille
  vide au papier de la page (`PapierPageSalle`, `surfaceQuran`, même arrondi et mêmes marges)
  arrive du côté opposé ; l'action n'est appelée qu'une fois la page sortie ; la page partie reste
  dehors jusqu'à ce que la page suivante soit là (`cle` = numéro de la page), qui prend le centre
  dans la même image ; sans page suivante en 2 s (`AppDelais.pageGlisseeSansReponse`), la page
  revient ;
- sous le seuil, elle revient à sa place ;
- mouvement réduit : changement immédiat, aucun déplacement animé.

**Pas fait : la vraie page voisine pendant le geste.** La page du Coran de la salle passe par
`SurfacePageFixe` (calque des notes, réconciliation des traits) et `PageCoranSalle` (lecture des
voisines, délais) : en monter une seconde à côté lirait N+2 (« pas plus loin », PAGES-FLUIDES) et
doublerait le calque des notes. La feuille qui arrive est donc un papier vide de la couleur de la
page ; la page suivante y apparaît en fondu (`FonduAuChangement`, déjà là).

Mesure dans la vraie salle de l'enseignant au téléphone (test
`test/capture/mushaf_fluide_salle_capture_test.dart`, 390 x 844, page 42, temps simulé, une
image toutes les 16 ms), décalage de la page en points :

```
doigt   40 | 60 | 80 | 100 | 120 | 140              (1:1, seuil de 18 pt compris)
lâcher  16 ms 140 | 32 ms 191 | 48 ms 238 | 64 ms 276 | 80 ms 306 | 96 ms 330 | 112 ms 347
        | 128 ms 360 | 144 ms 370 | 160 ms 377 | 176 ms 383 | 192 ms 386 | 208 ms 389
        | 224 ms 390 (sortie, action) | 240 ms 0 (page 43 au centre)
```

Aucune image ne repasse par 0 avant l'action (test `glisser_page_test.dart`, « lâché au-delà du
seuil ») ; aucune page n'est mesurée pendant le geste (0). Clair et sombre identiques.

- `salle_glisser_{light,dark}_1_doigt.png` : doigt à 140 pt, la feuille arrive à gauche.
- `salle_glisser_{light,dark}_2_sortie.png` : 96 ms après le lâcher, la page sort à droite.
- `salle_glisser_{light,dark}_3_suivante.png` : la page 43 posée.

## Bornes des versets et numéro de page

Le contraste mesuré passait déjà : chiffre violet (`inkAccent`) 5,68:1 en clair, 9,41:1 en sombre.
Ce qui gênait : un chiffre fin, 12 à l'échelle 1, violet. Désormais, sur les bornes violettes du
mushaf (lecteur et salle, `RosaceVerset` avec une encre de page) : chiffre à l'encre forte du texte
(`inkStrong`) **16,61:1 en clair, 16,24:1 en sombre**, en gras, 14 à l'échelle 1 ; le cercle garde le
violet de la marque (5,68:1, au-dessus des 3:1 d'un élément graphique). Les rosaces grises des autres
rendus ne changent pas (l'empreinte du texte coranique, `texte_coran_inchange_test`, reste identique).

Calcul (WCAG 2.x, luminance relative) sur les jetons de `lib/core/theme/app_palette.dart` :
`#6538E4` / `#F1EFF4` = 5,68 ; `#110E20` / `#F1EFF4` = 16,61 ; `#C9AEFF` / `#16161E` = 9,41 ;
`#F5F2FA` / `#16161E` = 16,24.

- `bornes_avant_*.png`, `bornes_apres_*.png` : pages 1 et 50, 390 x 844 et 1440 x 900, clair et
  sombre (rendus des goldens `test/features/tc_mushaf/goldens/mushaf_15l/`).

## Refaire la mesure

```
flutter build web --release -t tool/mesure_mushaf/main.dart -o <dossier>
python3 -m http.server 8701 -d <dossier>
```

puis `node tool/mesure_mushaf/glisser.js http://localhost:8701/ /tmp/mesure 1` (Playwright,
événements tactiles CDP, images relevées par `requestAnimationFrame`).
