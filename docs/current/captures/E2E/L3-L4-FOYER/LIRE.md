# Captures R3 des lots L3 (foyer) et L4 (fiche d'un enfant), 11/12/2026

`avant/` : `origin/main` (adaec3bc1). `apres/` : la branche `claude/maquettes-l3-l4-foyer`.
Mêmes données de démonstration pour les deux séries : le foyer fictif de la Finance (Aïcha, Ibrahim, Mariam ; Ibrahim à
régulariser), une couleur par profil (pêche, lavande, menthe), une dette de la famille de 15 $, une classe pour deux profils,
le titulaire (« Inviter ma conjointe » dans « Actions utiles »).

Nom : `<foyer|fiche>-<largeur>[-page]-<clair|sombre>.png`, et `foyer-etat-<vide|erreur|hors-ligne>-<largeur>-sombre.png`.

- Tailles : 390x844, 768x1024, 1280x800, 1440x900 (la fenêtre) ; `-page` = même largeur, hauteur agrandie pour voir toute la page.
- Fiche : celle de Mariam (couleur menthe).
- Régénérer : `CAPTURE_DIR=<dossier> flutter test test/features/foyer/l3_l4_capture_test.dart`.

Limites : pas de photos ; matricule absent (sa lecture n'est pas simulée) ; pas de capture « chargement » ; arabe et texte agrandi
non capturés (couverts par les tests de mise en page de `test/features/foyer/`). Le jeu ne montre pas le titulaire adulte
(« Ma famille »), vérifié par `ma_famille_adulte_test.dart`.
