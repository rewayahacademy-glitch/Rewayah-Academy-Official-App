# FEUILLE-CONTRASTE : captures avant et après

Défaut : dans une feuille du bas, une carte à lignes se fondait dans la feuille (même surface, en clair comme en sombre).
Correction : la feuille prend `surfaceCanvas` (fond de page) ; les cartes gardent `surfaceRaised`.

Dossiers : `avant/` (code de `main`) et `apres/`. 390 x 844, densité 2, clair et sombre, données de démonstration.

| Fichier | Feuille | Espace |
| :--- | :--- | :--- |
| `fiche_eleve_enseignant_<light ou dark>.png` | Fiche d'un élève (`ouvrirFicheEleve`) | Enseignant |
| `famille_reglages_notifications_<light ou dark>.png` | Réglages des notifications sur l'appareil | Famille (page Notifications) |
| `eleve_accessibilite_<light ou dark>.png` | Compte > Accessibilité | Élève |

Régénérer : `CAPTURE_DIR=$PWD/docs/current/captures/E2E/FEUILLE-CONTRASTE/apres flutter test --no-pub test/capture/feuille_contraste_capture_test.dart`
