# SALLE-CONFORT-ELEVE : captures avant / après (12/12/2026)

Salle de l'élève (page présentée, caméra de l'enseignant allumée, caméra de l'élève allumée, données de démonstration, plateforme iOS), 390 x 844 et 1024 x 1366, clair et sombre. Générées par `test/capture/salle_confort_eleve_capture_test.dart` (`CAPTURE_DIR`, `CAPTURE_PHASE=avant|apres` ; « avant » sur `c49c1e53a`, « après » sur la branche).

- `*-1-barre` : les commandes visibles. Après : le bouton « Changer de caméra » (deux flèches en cercle) entre la caméra et Quitter. Avant : absent.
- `*-2-repos` : la vignette de l'enseignant rangée au bord, puis les commandes effacées au délai. Après : la languette reste au bord, par-dessus la page, sans la pousser. Avant : la page seule, aucune poignée.
- `apres-320-…-3-echec`, `apres-390-…-3-echec` : un échec du basculement ; la phrase vraie (cause, ce qui reste, quoi faire) se pose au-dessus de la barre, le bouton reste. Pas d'avant : le bouton n'existait pas.

Non prouvé : le basculement réel de la caméra sur un vrai téléphone ou iPad (faux moteur seulement). L'icône est `AppIcons.reconnexion` (flèches circulaires), faute d'icône « caméra retournée » dans le jeu d'icônes.
