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
