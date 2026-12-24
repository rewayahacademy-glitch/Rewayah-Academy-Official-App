# Le Coran, les livres et le haut de la Bibliothèque sur tablette et ordinateur (24/12/2026)

Le directeur : « pour chaque appareil, les éléments doivent être dessinés pour cet appareil […] surtout pour les
tablettes » (24/12/2026).

## D'abord : ce qui n'est pas prouvé

- Personne n'a encore tenu une vraie tablette. Les images viennent des tests de l'application, avec les vraies polices et
  des personnes inventées. Le doigt qui tourne la page est vérifié par des essais automatiques.
- Rien n'est en ligne tant que la demande n'est pas fusionnée. Elle ne dépend d'aucune autre : la Bibliothèque (#1112),
  qu'elle retouche, est déjà fusionnée.

## Ce qui change, sans que rien ne change de place

| N° | Où | Avant → après | Image |
| :-- | :-- | :-- | :-- |
| 1 | Coran, « Deux pages », tablette couchée et ordinateur | Le choix était allumé et une seule page s'affichait. → Deux pages, dans deux cadres de la même largeur. Le texte n'est pas étiré : il reste au milieu de son cadre | `avant/coran-eleve-1024`, `apres/coran-eleve-*`, `apres/coran-93-*` (les deux pages qui diffèrent le plus) |
| 2 | Coran, « Lecture agrandie », tablette debout | Le nom du choix était écrit sur six lignes. → Tout tient sur une ligne | `avant/coran-agrandi-768`, `apres/coran-agrandi-768` |
| 3 | Coran, la page | Une bande blanche dépassait d'un seul côté. → Elle a disparu | `avant/coran-eleve-1024`, `apres/coran-eleve-1024` |
| 4 | Coran, « Lecture agrandie », tablette | Seules les flèches tournaient la page. → Le doigt aussi ; les flèches restent | le geste ne se voit pas sur une image |
| 5 | Livres de classe, tablette | Seules les flèches tournaient la page. → Le doigt aussi ; les flèches restent | `apres/livre-*` : l'image est la même, c'est le geste qui change |
| 6 | Bibliothèque | Le titre et le chemin restaient collés en haut pendant qu'on descendait. → Ils partent avec les livres | `apres/bibliotheque-haut-*`, `apres/bibliotheque-defilee-*` |

Sur téléphone, seul le point 6 change quelque chose.

## Deux effets gardés

- Sur tablette, en « Lecture agrandie », le doigt sert à tourner la page : on ne sélectionne plus le texte par un appui
  long. C'est déjà ainsi sur le téléphone. Pour copier un verset, on le touche en « Une page » ou « Deux pages » ; à la
  souris, rien ne change.
- Sur tablette, une page de livre glisse au lieu de se fondre : elle suit le doigt, comme sur le téléphone.

Les images se refont avec `CAPTURE_DIR=<dossier> flutter test test/capture/tablette_ordinateur_lecteur_capture_test.dart`.
