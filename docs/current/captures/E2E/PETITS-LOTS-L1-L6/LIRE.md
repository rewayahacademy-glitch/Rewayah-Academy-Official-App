# Captures PETITS-LOTS-L1-L6 (L1, L6, reste de R-04), 11/12/2026

Ordre du directeur (11/12/2026) : finir tous les lots ; il testera à la fin. Rendu par des tests de widgets avec les
polices du dépôt, densité 1, données de démonstration (prénom fictif « Amina » ou « Yusuf »). Tailles : 390x844,
844x390, 768x1024, 1024x768, 1280x800, 1440x900.

Relancer :

    CAPTURE_DIR=docs/current/captures/E2E/PETITS-LOTS-L1-L6 flutter test --no-pub \
      test/capture/petits_lots_l1_l6_capture_test.dart \
      test/features/suivi_demandes/refuser_tailles_test.dart

| Fichier | Ce qu'il montre | Ce qu'il ne prouve pas |
| :--- | :--- | :--- |
| `pin_clavier_*` | Le pavé du code après deux chiffres tapés au clavier physique (rangée du haut puis pavé numérique) : deux pastilles pleines, la phrase « Tape ton code ou touche les chiffres » (ordinateur seulement, plateforme de test Linux). Sur 844x390, la page défile : seule la partie haute est dans la vue. | Un vrai clavier sur un vrai navigateur (le test envoie des événements de touche) ; l'anneau de focus clavier n'est pas dessiné par ces captures ; l'écran de connexion de l'élève complet (le pavé est monté seul) |
| `demande_refuser_*` | La carte d'une demande qui porte un autre créneau : « Accepter ce créneau » et « Refuser ce créneau » à 52 points de haut. Sous 480 points de large, les deux boutons sont empilés à pleine largeur ; au-delà, côte à côte. | L'écran réel avec le serveur ; le bouton qui débordait est celui de la maquette HTML : le composant réel ne débordait pas (voir ci-dessous) |
| `parcours_soi_age_*` | La première question du parcours d'offres quand l'adulte s'inscrit pour lui-même : « Quel est votre âge ? » (et non « Quel âge a Amina ? »). | Toutes les pages du parcours en capture : les autres états sont couverts par `test/parcours/parcours_offres_test.dart` (texte seulement) |

## Ce qui a été trouvé

- **L6.** Le composant réel de la demande (`carte_contre_proposition.dart`) ne débordait pas : mesuré à 36 combinaisons
  (3 langues x 6 tailles x texte à 100 % et 200 %), aucune boîte ne sort de la carte. Ce qui était faux : les deux
  boutons étaient au format « compact », 34 points visibles (la cible tactile de 44 était invisible). Corrigé : hauteur
  pleine, empilés à pleine largeur sous 480 points.
- **L1.** Entrée ne fait rien : le code se valide à la quatrième pastille, comme au toucher, donc il n'y a jamais de code
  complet en attente. Le collage n'est pas possible (aucun champ de texte).
- **R-04.** `bloc_parcours.dart` (le bloc de l'accueil, qui liste plusieurs apprenants du foyer) reste à la troisième
  personne : il nomme chaque personne, c'est voulu.
