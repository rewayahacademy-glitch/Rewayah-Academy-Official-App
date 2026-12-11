# Captures R3 des lots L10 à L13 (11/12/2026)

Maquettes de référence : `docs/current/REFONTE-ESPACES/enseignant/maquettes/`. Texte du lot : `docs/current/REFONTE-ESPACES/L10-L13-ENSEIGNANT.md` (ce qui n'est pas tranché y est en premier).

- `avant/` : `main` du 11/12/2026 (commit dd759aceb), même jeu de données, même test.
- `apres/` : la branche `claude/maquettes-l10-l13-enseignant`.

Nommage : `<lot>-<écran>-<largeur>-<clair|sombre>.png`, largeurs 390 (390x844), 768 (768x1024), 1280 (1280x800), 1440 (1440x900), vraie taille d'écran (pas en pleine hauteur).
Écrans : `L10-aujourdhui`, `L11-classes`, `L11-dossier-classe`, `L12-fiche-eleve`, `L12-point-fin-seance` (non modifié), `L13-remplacements`, `L13-revenus` (non modifié), `L13-compte`, `L13-disponibilites` (non modifié).
États (sombre, 390 et 1280) : `L10-aujourdhui`, `L11-classes`, `L13-revenus` en `etat-vide` et `etat-horsLigne`.

Données de démonstration seulement (celles de `test/support/demo`). Ce n'est pas une preuve en production : la preuve est celle du directeur.

Regénérer (avant : copier `test/features/maquettes_l10_l13/capture_l10_l13_test.dart` sur une copie propre de `main`) :
`CAPTURE_DIR=<dossier> flutter test test/features/maquettes_l10_l13/capture_l10_l13_test.dart`.
