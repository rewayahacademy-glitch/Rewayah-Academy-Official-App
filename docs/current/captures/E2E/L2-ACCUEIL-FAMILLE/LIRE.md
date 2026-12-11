# Captures R3 du lot L2 (accueil de la famille), 11/12/2026

`avant/` : `origin/main` (adaec3bc1). `apres/` : la branche `claude/maquettes-l2-accueil-famille`.
Mêmes données de démonstration (foyer fictif A, séance fictive) pour les deux séries.

Nom : `accueil-<état>-<largeur>[-page]-<clair|sombre>.png`.

- États : `a-faire` (aucun appareil prêt, séance dans 50 min, un travail à préparer : la pile s'ouvre),
  `salle-ouverte` (séance dans 10 min : « Essayer la caméra et le micro »), `calme` (séance dans 2 jours, rien à faire :
  la pile n'existe pas).
- Tailles : 390x844, 768x1024, 1280x800, 1440x900 (la fenêtre) ; `-page` = même largeur, hauteur agrandie pour voir toute
  la page (une capture n'est que la fenêtre).
- Régénérer : `CAPTURE_DIR=<dossier> flutter test test/features/accueil_famille_test.dart --plain-name "captures L2"`.

Limites : le jeu de données est celui des tests (peu de profils, pas de photos, pas de WhatsApp à donner) ; la couleur de
chaque profil et les lumières se voient mal avec ces données. Le conseil « La Mecque » et le réseau ne sont pas montrés.
