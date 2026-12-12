# STYLET-IPAD (12/12/2026)

Ce lot ne change pas l'image : il change ce qui se recalcule quand un stylet (Apple Pencil, environ 240 événements par
seconde) touche le Coran ou le tableau. La preuve est donc chiffrée, pas dessinée. Elle vient des tests
`test/features/tb_recette/stylet_ipad_test.dart` (STY-01 à STY-08).

| Mesure, 2 000 déplacements de stylet | Avant | Après |
| :-- | :-- | :-- |
| Reconstructions de la surface, Écrire désarmé (STY-03) | 2 000 | au plus 3 |
| Points d'un trait (STY-02) | sans limite | 1 500 au plus, le geste continue sur un nouveau trait |
| Paquets « trait en cours » envoyés (STY-05) | 333 | 1 toutes les 16 ms au plus |

Ce qui n'est pas prouvé : que le gel réel sur iPad a disparu. Seul un essai sur la tablette le dira.
