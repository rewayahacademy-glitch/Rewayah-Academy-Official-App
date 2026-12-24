# Le Coran, les livres de classe et « Apprendre » sur tablette et ordinateur : huit corrections (24/12/2026)

Le directeur : « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas adaptés… surtout pour les
tablettes » (24/12/2026) ; « sur ordinateur, jamais une carte ou une colonne de téléphone étirée sur toute la largeur »
(21/11/2026).

## D'abord : ce qui n'est pas fait, ou pas prouvé

- **Rien n'est en ligne.** Ces huit corrections attendent sur une branche à part. La session qui refait le lecteur de livres
  les reprend dans ses lots.
- **Personne n'a encore tenu une vraie tablette.** Les images viennent des tests de l'application : les vraies polices, mais
  des personnes et des documents inventés. Le doigt qui tourne la page est vérifié par des essais automatiques.
- **« Apprendre », Programme, reste étiré** sur toute la largeur aux quatre tailles d'écran (`avant/apprendre-programme-*`).
  Il n'est pas corrigé ici.

## Ce qui bouge par rapport à l'application actuelle

Aucun élément ne change de place. Ce qui change, c'est la largeur, le nombre de colonnes et la taille.

| N° | Élément | Avant → après | Phrase du directeur |
| :-- | :-- | :-- | :-- |
| 1 | Coran, « Deux pages » | Tablette couchée et ordinateur : « Deux pages » était allumé et l'écran n'en montrait qu'une. → Deux pages en regard, presque aussi grandes que la page seule d'avant. Tablette debout : le choix n'est toujours pas proposé | PDF du 01/12, p. 12 : « l'affichage à deux page doit resté, mais à combiner avec celui d'une page par écran et améliorer les deux » |
| 2 | Coran, la rangée sous le titre | Tablette debout, en « Lecture agrandie » : le choix était écrasé, son nom écrit sur six lignes, et la page poussée vers le bas. → Tout tient sur une ligne. Quand la place manque, « Réduire le texte » et « Agrandir le texte » deviennent deux loupes, au même endroit | 24/12 : « dessinés pour cet appareil, pas adaptés… surtout pour les tablettes » |
| 3 | Coran, le papier de la page | Une bande blanche dépassait d'un seul côté du cadre. → Elle a disparu ; le texte, le cadre et leurs mesures n'ont pas bougé | PDF du 01/12, p. 1 : « il faut que la page du coran se détache un peu de l'arrière plan » |
| 4 | Coran, « Lecture agrandie » sur tablette | Seules les flèches tournaient la page. → Le doigt la tourne aussi, comme dans « Une page » ; les flèches restent | 24/12, même phrase |
| 5 | Livres de classe sur tablette | Seules les flèches tournaient la page. → Le doigt la tourne aussi ; les flèches restent | 24/12, même phrase |
| 6 | Bibliothèque de l'enseignant | Un document par rangée, étiré sur toute la largeur. → Deux par rangée sur tablette, trois sur ordinateur | 21/11 : « jamais une carte ou une colonne de téléphone étirée sur toute la largeur » |
| 7 | « Apprendre », les couvertures | Tablette couchée : trois couvertures géantes, presque un seul rang à l'écran. → Quatre par rangée | 24/12, même phrase |
| 8 | « Apprendre », la liste | Un document par rangée, étiré ; le « i » hors de la carte, donc un bord de travers ; rien ne disait si on était en grille ou en liste. → Deux par rangée sur tablette, trois sur ordinateur ; le « i » dans la carte ; le bouton choisi se voit | 21/11, même phrase |

**Sur téléphone, rien ne change**, sauf le bouton « grille » ou « liste » d'« Apprendre » qui montre enfin lequel est choisi.

**Deux effets à connaître :**

- sur tablette, en « Lecture agrandie », le doigt sert maintenant à tourner la page ; on ne sélectionne plus le texte par
  un appui long (à la souris, rien ne change) ;
- sur tablette, une page de livre de classe glisse quand on la tourne, au lieu de se fondre.

## Les images

`avant/` montre l'application d'aujourd'hui, `apres/` montre ces corrections. Le nom finit par la largeur : 768 (tablette
debout), 1024 (tablette couchée), 1280 et 1440 (ordinateurs).

| Image | Ce qu'il faut regarder | Correction |
| :-- | :-- | :-- |
| `coran-eleve-*` | une page puis deux ; la bande blanche à droite du cadre | 1, 3 |
| `coran-agrandi-*` | la rangée sous le titre | 2 |
| `livre-*` (seulement dans `apres/` : l'image est la même, c'est le geste qui change) | le livre de classe | 5 |
| `bibliotheque-enseignant-*` | les colonnes | 6 |
| `apprendre-eleve-*` | la taille des couvertures à 1024 | 7 |
| `apprendre-liste-*` | les colonnes, le « i », le bouton choisi | 8 |
| `apprendre-programme-*` (seulement dans `avant/`) | la carte étirée, non corrigée | aucune |

## Pour la session du lecteur

Une correction, un commit. Le premier commit, « Socle », porte la grille partagée ; la branche
`claude/tablette-ordinateur-lot1` part du même commit, donc les deux branches se fusionnent sans conflit.

| Correction | Demande avant elle |
| :-- | :-- |
| 1. « Deux pages » | rien |
| 2. La rangée sous le titre | 1 |
| 3. La bande blanche | rien |
| 4. Le doigt, « Lecture agrandie » | 1 et 2 |
| 5. Le doigt, livres de classe | rien |
| 6. Bibliothèque de l'enseignant | Socle |
| 7. « Apprendre », couvertures | Socle |
| 8. « Apprendre », liste | Socle et 7 |

- Critères : `test/features/tc_mushaf/coran_tablette_test.dart` (1, 2, 4), les images de référence de
  `test/features/tc_mushaf/goldens/mushaf_15l/` (3), `test/features/livres_classe/lecteur_livre_test.dart` (5),
  `test/features/tc_catalogue/bibliotheque_tablette_test.dart` (6), `test/features/apprendre/planche_tablette_test.dart`
  (7, 8). Les tailles d'écran sont dans `test/support/ecrans_larges.dart`.
- Images : `CAPTURE_DIR=<dossier> flutter test test/capture/tablette_ordinateur_lecteur_capture_test.dart`, puis réduites à
  la densité 1 et à 128 couleurs.
- Vu, laissé tel quel : à deux pages, les deux cadres n'ont pas toujours la même largeur (456 et 487 à 1440), parce que
  chaque page prend celle de sa ligne la plus longue ; à 768, la page est décalée de quelques points, parce que la marge du
  quart de hizb reste réservée (`docs/current/REFONTE-ESPACES/mushaf/SPEC.md`). Les deux étaient déjà ainsi.
- « Programme » : une seule carte de 896, 960 et 1120 de large. La règle B5 de
  `docs/current/DEFINITION-PAGE-ORDINATEUR-2026-11-06.md` en demande 800 au plus.
