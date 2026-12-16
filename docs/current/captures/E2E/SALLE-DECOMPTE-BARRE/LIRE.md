# SALLE-DECOMPTE-BARRE : captures avant / après

Demande du directeur (16/12/2026, capture du téléphone de l'enseignant) :
« Le décompte s'affiche à la place du compteur principal qui ne sert plus à
rien lorsque la séance est terminée. Donc toute la barre joue le rôle de
décompte […] qui se déplie horizontalement […] J'ai dit qu'il est interdit
d'afficher des choses sur un document, au milieu de la page. »

- `avant/` : le code de `main` (b69e6e8f2) ; `apres/` : la branche
  `claude/salle-decompte-barre`.
- La vraie page `/salle` (`SallePage`, faux moteur), téléphone 390 x 844,
  densité 3, vraies polices, à « 0:06 » avant la coupure.
- `decompte_page_*` : la page 42 du Coran présentée à la classe (le cas de la
  capture du directeur), commandes masquées ; `decompte_scene_*` : sans page,
  la scène des visages (la mention « Visite de contrôle possible. » partage
  la rangée de la barre chez l'élève : la phrase ne tient pas, « 0:06 » reste
  seul, la phrase est lue au lecteur d'écran).
- Enseignant et élève, français et arabe.

Captures de test, pas de la vraie application : horloge figée, faux moteur,
données fictives. Elles ne prouvent ni le rendu sur un vrai téléphone ni le
déroulé réel d'une fin de séance. Produites par
`test/capture/salle_decompte_barre_capture_test.dart` (`CAPTURE_DIR`).
