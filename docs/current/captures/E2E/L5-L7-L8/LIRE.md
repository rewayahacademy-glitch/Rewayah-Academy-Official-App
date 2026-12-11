# Captures R3 des lots L5, L7 et L8 (11/12/2026)

Maquettes de référence : `docs/current/REFONTE-ESPACES/famille/maquettes/{classe,historique,compte}.html`.
Texte du lot : `docs/current/REFONTE-ESPACES/L5-L7-L8.md` (la liste de ce qui n'est pas tranché y est en premier).

- `avant/` : `main` du 11/12/2026 (commit d5e97905e), même jeu de données, même test.
- `apres/` : la branche `claude/maquettes-l5-l7-l8`.

Nommage : `<lot>-<écran>-<largeur>-<clair|sombre>.png`, largeurs 390 (390x844), 768 (768x1024), 1280 (1280x800), 1440 (1440x900).
Écrans : `L5-classe` (la classe fictive A, avec « Où en est »), `L7-historique` (cinq séances : présent, retard, présence partielle,
cours annulé, cours non tenu), `L8-compte` (foyer de démonstration : un profil à régulariser, une dette de 15 $).
États (sombre, 390 et 1280) : `L7-historique-etat-{vide,erreur,horsligne}`, `L8-compte-etat-{sans-source,erreur,horsligne}`,
`L5-classe-etat-horsligne`.

Données de démonstration seulement. Ce n'est pas une preuve en production : la preuve est celle du directeur.

Regénérer (avant : copier `test/features/maquettes_l5_l7_l8/capture_l5_l7_l8_test.dart` sur une copie propre de `main`) :
`CAPTURE_DIR=<dossier> flutter test test/features/maquettes_l5_l7_l8/capture_l5_l7_l8_test.dart`.
