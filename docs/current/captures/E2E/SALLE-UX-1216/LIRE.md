# SALLE-UX-1216 — avant-salle, avant / après (16/12/2026)

Données fictives, vraies polices, produites par
`test/features/salle_ux_1216/salle_ux_1216_capture_test.dart`
(`CAPTURE_DIR=… PREFIXE_CAPTURE=avant-|apres- flutter test …`), deux caméras et deux micros simulés.

- `avant-*` : code de `main` (b69e6e8f2). « Rejoindre la salle » lavande claire, aligné à droite ;
  « Changer de caméra », « Changer de micro » et « Arrêter l'essai » (lien texte) empilés à droite, loin de ce qu'ils changent.
- `apres-*` : « Rejoindre la salle » plein violet (style principal affirmé), toute la largeur de sa carte au téléphone,
  à droite de sa carte sur ordinateur ; chaque choix d'appareil sous l'interrupteur qu'il change, aligné à gauche ;
  « Arrêter l'essai » en action secondaire (bouton bordé), à gauche, en bas de la carte. Aucune barre de couleur sur un côté.
- Largeurs : 390 (hauteur 1500 pour montrer toute la page), 1280 × 800, 1440 × 900 ; enseignant et élève.

## Point 2, dernière page (16/12/2026)

`point2-avant978-*` (code be6713109, entrée directe) et `point2-apres978-*` (code b69e6e8f2, avant-salle puis « Rejoindre ») : enseignant 390, seul, faux serveur qui rend la page 494. Arrivée (`-1-arrivee`) : la scène avec « Bibliothèque », identique ; Plus (`-2-plus`) : « Reprendre : Coran, Mushaf de Médine — La classe s'était arrêtée page 494. », identique. Le défaut n'est pas reproduit au rendu.

## Chrono avant le début officiel (vérificateur indépendant, 16/12/2026)

`chrono-avant-*` (T0 − 3 min, « Début à 18:30 ») et `chrono-apres-*` (T0 + 1 min, « Reste … ») : île du téléphone (`390-ile`),
en-tête de l'ordinateur (`1440-entete`), salle réduite (`salle-reduite`), clair et sombre. Avant le début, la phrase est dans la
même capsule que le décompte (`ChronoVivant`, anneau vide) : même hauteur peinte, même fond, même encre, vérifiés par
`test/features/salle_ux_1216/chrono_avant_capture_test.dart` et `test/features/salle_seance/barre_reduite_dynamique_test.dart`.
Observé, non changé : dans la salle réduite, avant le début, la pastille « En direct » n'affiche que son point.

## Suite (SALLE-UX-SUITE-1216, 16/12/2026)

- B : `suite-B-avant-correctif-debut-390-ile-*` (code de #980) : « Début à 18:30 » 11 px plus haut que « Reste 59:00 » (`chrono-apres-390-ile-*`). `chrono-avant-390-ile-*`, régénérées après le correctif : même ligne.
- A : rien ne change à l'écran (les nœuds sémantiques ne se voient pas). La preuve, ce sont les rectangles relevés par `test/features/salle_ux_suite/zone_commandes_test.dart` : enseignant 390 (16,16,374,88) pour l'île et (16,760,374,828) pour la barre ; élève 390 (16,764,374,828) ; élève 1280 (992,720,1264,784). Avant : (0,0,390,844) et (0,0,1280,800).
