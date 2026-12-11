# ABSENCE-PERIODE : captures de recette (R3)

Ligne A3 du guide de l'enseignant (partie 6), migration `20261211294700_absence_periode.sql`. **Données de démonstration** (`test/features/absences_periode/absences_periode_test.dart`, groupe « Captures ABSENCE-PERIODE ») : aucun nom réel, aucun appel au serveur, ports fictifs. fr, ar et en ; 390 px (clair) et 1440 px (sombre). Les captures sont rendues avec les vraies polices de l'application (`chargerPolicesDuDepot`), depuis le 11/12/2026 (COHERENCE-VISUELLE) : les premières, sans elles, montraient tout le texte en blocs pleins (police de test), ce que le directeur a pris pour un écran en « carrés noirs ». L'écran lui-même était correct.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `absence_periode_enseignant_<langue>_<largeur>_<thème>.png` | « Mes absences » de l'enseignant : la règle du guide (prévenir avant, perte de la Classe au non-retour), le formulaire (date de départ, date de retour, au calendrier), « Annoncer mon absence », deux absences annoncées (à venir, en cours) |
| `absence_periode_direction_<langue>_<largeur>_<thème>.png` | la section « Absences annoncées » du planning de la direction : un enseignant non revenu à la date (la Classe à confier, en tête), un enseignant absent en cours |

Régénérer : `CAPTURE_DIR=<dossier> flutter test test/features/absences_periode/absences_periode_test.dart --plain-name "Captures ABSENCE-PERIODE"`.

Ce que ces captures ne montrent pas : la feuille « Avancer mon retour » / « Annuler cette absence » (preuve par le test de rendu du même fichier), la ligne « Mes absences » du Compte, les notifications de la direction (preuve par les tests de `contenuNotificationPour`), le serveur (scénario `supabase/tests/scenarios_absence_periode.sql`). Non prouvé : ni sur un téléphone, ni en production, ni par le directeur.
