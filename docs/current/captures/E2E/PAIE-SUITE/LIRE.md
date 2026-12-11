# PAIE-SUITE : captures de recette (R3)

L'écran des revenus de l'enseignant (`lib/features/revenus_enseignant/revenus_enseignant_page.dart`) avec ce que rendent les deux migrations du lot : `20261211260000_paie_suite_correction_decembre.sql` (une séance de décembre payée sous l'ancienne règle, corrigée : « Montant corrigé selon le guide en vigueur au 1er décembre 2026 : 1,99 $ avant, 2,85 $ maintenant. ») et `20261211261000_paie_suite_minimum_remplacant.sql` (les gains de remplacement gardés sous le montant minimum fixé par la direction). fr, ar et en, 390x844 (clair) et 1440x900 (sombre). **Données de démonstration** (`test/features/revenus_enseignant/paie_suite_test.dart`, groupe « Captures PAIE-SUITE ») : aucun nom réel, aucun appel au serveur. Les textes latins sont rendus avec la police de test, comme les autres captures de ce dossier.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `paie_suite_remplacements_<langue>_<taille>_<thème>.png` | le haut de la page : « À recevoir ce mois-ci », puis « Gains de remplacement gardés pour plus tard : 1,90 $. Ils vous sont envoyés quand ils atteignent 30 $, le montant minimum fixé par la direction. » |
| `paie_suite_correction_<langue>_<taille>_<thème>.png` | une Classe dépliée : la séance du 2 décembre, son montant (2,85 $) et la phrase de la correction sous le montant |

Régénérer : `CAPTURE_DIR=<dossier> flutter test test/features/revenus_enseignant/paie_suite_test.dart --plain-name "Captures PAIE-SUITE"`.

Ce que ces captures ne montrent pas : le relevé de la direction (le montant à verser et le champ `remplacement` sont rendus par le serveur, l'écran de la direction ne les dit pas encore), le geste qui fixe le minimum (aucun écran), et la phrase « Compris dans ce total, gains de remplacement gardés les mois précédents » (preuve par le test du même fichier). Non prouvé : ni sur un téléphone, ni en production, ni par le directeur.
