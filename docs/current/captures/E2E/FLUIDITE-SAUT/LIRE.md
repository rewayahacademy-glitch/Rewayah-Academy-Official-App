# FLUIDITE-SAUT : preuve

Le défaut (la page saute en fin de chargement quand le squelette est plus haut que le contenu) est un mouvement : une image fixe ne le montre pas. La preuve est le test `test/core/mouvement/bascule_etat_saut_test.dart` (position de défilement stable pendant et après le fondu), plus les deux tests que la première tentative (#867) avait cassés et qui doivent rester verts : `test/features/comptable/paiements/paiements_page_test.dart` et `test/features/tc_mushaf/chargement_code_1_test.dart`.

Non prouvé : à l'œil, sur le téléphone du directeur.
