# GUIDE-PRIME : captures de recette (R3)

Le panneau de la cloche avec les trois notifications du lot (migration `20261211212000_guide_prime_assiduite.sql`) : l'avertissement d'assiduité de l'enseignant (« Avertissement 1 sur 2 : vous avez été remplacé sans avoir prévenu… »), la classe à confier à un autre enseignant et l'enseignant sorti de la salle (direction). fr, ar et en, 390x844 (clair) et 1440x900 (sombre). **Données de démonstration** (`test/features/notifications/guide_prime_notifications_test.dart`, groupe « Captures GUIDE-PRIME ») : aucun nom réel, aucun appel au serveur, montées sur la coquille de démonstration de la cloche (`support_cloche.dart`). Les textes latins sont rendus avec la police de test (blocs), comme les autres captures de ce dossier.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `guide_prime_notifications_<langue>_<taille>_<thème>.png` | la feuille (390) ou le panneau (1440) de la cloche, trois lignes : avertissement, classe à confier, enseignant sorti ; en arabe, les noms isolés (U+2068, U+2069) |

Régénérer : `CAPTURE_DIR=<dossier> flutter test test/features/notifications/guide_prime_notifications_test.dart --plain-name "Captures GUIDE-PRIME"`.

Ce que ces captures ne montrent pas : la sortie de l'enseignant après 30 secondes (logique sans écran nouveau : l'écran du retour existant « Vous êtes sorti de la salle », `lib/features/salle_seance/resultat_seance.dart`, non modifié ; preuve par `test/core/tc_classe/garde_hors_application_test.dart`), la liste des entretiens avec l'arabe (preuve par `test/features/admin_candidatures/entretiens_premier_test.dart`) et le texte du questionnaire corrigé. Non prouvé : ni sur un téléphone, ni en production, ni par le directeur.
