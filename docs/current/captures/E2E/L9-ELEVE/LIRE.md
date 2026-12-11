# Captures R3 du lot L9 (espace de l'élève), 11/12/2026

`avant/` : `origin/main` (cb3e754f6). `apres/` : la branche `claude/maquettes-l9-eleve`. Mêmes données de démonstration pour
les deux séries.

Nom : `<écran>-<largeur>-<clair|sombre>.png`.

- Écrans : `choix` (« Qui apprend aujourd'hui ? », trois profils fictifs Mariam, Yusuf, Aïcha, appareil sans code), `pin`
  (profil Mariam touché, deux chiffres entrés : création du code), `guide` (Accueil de l'enfant en Interface guidée, vraie
  route `/eleve`, démonstration Mariam), `adulte` (Accueil de l'adulte en affichage standard, démonstration `/demo/adulte`,
  salle ouverte).
- Tailles : 390x844, 768x1024, 1280x800, 1440x900 (la fenêtre, pas la page entière).
- Régénérer : `CAPTURE_DIR=<dossier> flutter test test/capture/l9_eleve_capture_test.dart`.

Limites : le jeu de données est celui des démonstrations (avatars neutres : la couleur de chaque profil ne se voit pas ; pas de
photo) ; le thème sombre du choix et du code vient du thème de l'application, la maquette dessine un fond sombre propre à
l'appareil partagé. Le code d'un profil déjà doté d'un code (« Entre ton code »), les erreurs, l'ouverture, hors ligne et
l'état sans classe sont couverts par des tests, pas par des captures.
