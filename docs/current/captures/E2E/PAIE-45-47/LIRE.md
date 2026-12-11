# PAIE-45-47 : captures de recette (R3)

Écran « Mes revenus » de l'enseignant (`/enseignant/revenus`), fr, ar et en, 390x844 (clair) et 1440x900 (sombre). **Données de démonstration, fixtures de test** (`test/features/revenus_enseignant/paie_45_47_test.dart`, groupe « Captures PAIE-45-47 ») : aucune donnée réelle, aucun appel au serveur. Elles montrent ce que l'écran affiche quand le serveur rend les motifs (`mes_motifs_paie_enseignant`) ; la preuve que le serveur les calcule bien est dans `supabase/tests/scenarios_paie_45_47.sql`, pas ici.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `paie_45_47_seances_<langue>_<taille>_<thème>.png` | le détail d'une Classe : par élève le motif (« Présent, 60 min », « Absent, mois payé : moitié », « Absent, mois non payé : rien », « Présence partielle, 9 min, ... »), sa part rendue par le serveur, puis le total de la séance ; la phrase d'une classe où personne n'est venu (« Séance comptée : vous étiez dans la salle 60 minutes ») |
| `paie_45_47_regle_<langue>_<taille>_<thème>.png` | la règle en une phrase sous « Par classe » (seuil de 10 minutes lu du serveur) et « Comment c'est calculé » déplié : cinq étapes, dont « Une présence courte compte absente » et « Une classe où personne ne vient » (seuil de 15 minutes lu du serveur) |

Régénérer : `CAPTURE_DIR=<dossier> flutter test test/features/revenus_enseignant/paie_45_47_test.dart --plain-name "Captures PAIE-45-47"`.

Non prouvé : ni sur un téléphone, ni en production, ni par le directeur. La mise en page à 1440 est celle de la page existante (colonne principale et colonne annexe), non refaite par ce lot.
