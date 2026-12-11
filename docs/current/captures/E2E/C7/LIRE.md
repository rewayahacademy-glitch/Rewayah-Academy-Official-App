# Captures R3 du lot C7 (reprise du 11/12/2026, PR #806)

Données de démonstration, polices du dépôt, rendu de tests de widgets (pas de navigateur). Tailles : 390x844, 1280x800, 1440x900 ; thèmes clair et sombre.

- `c7_avant_*` : `origin/main` au 11/12/2026 (`2a4580db5`). `c7_apres_*` : la branche après fusion de `main` et correctifs.
- `*_halo_<largeur>_<clair|sombre>[_menu].png` : bug 3, pastille du halo « À lire » sur le cercle du profil (au bas à droite de la barre du bas sur téléphone ; `_menu` = menu du pied de compte, ordinateur). Test : `test/capture/c7_bugs_capture_test.dart`. Le bas de la barre porte aussi l'ombre du bug 5 (téléphone).
- `*_impasse_<largeur>_<clair|sombre>.png` : bug 4, « La salle n'a pas pu s'ouvrir » : les deux boutons gardent 400 points sur ordinateur au lieu de 1392 avant. Test : `test/features/salle_test.dart`, « C7-BUGS 4 ».
- La salle est dessinée dans le registre inverse (`surfaceInverse`) par décision de conception : fond sombre quand le thème est clair, clair quand il est sombre. Ce n'est pas une erreur de capture. La bande « Votre présence » en haut reste étirée (zone salle, non corrigée ici).
- Il n'y a pas de capture du bug 1 (plantage) : non reproduit. Il n'y a pas de capture de l'éclair vert (bug 2) : c'est un défaut de durée, qu'une image fixe ne montre pas ; sa preuve est `test/features/pages_fluides_test.dart`, « C7-BUGS 2 ».
- Les captures de la première série (412x915, clair seulement) restent dans `../C7-BUGS/`.

Relancer : `CAPTURE_DIR=<dossier> C7_PHASE=apres flutter test test/capture/c7_bugs_capture_test.dart` puis `flutter test test/features/salle_test.dart --plain-name "C7-BUGS 4"`.
