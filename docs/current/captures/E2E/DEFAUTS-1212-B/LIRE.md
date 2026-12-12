# DEFAUTS-1212-B : trois défauts de la salle (12/12/2026)

Vraie `SallePage`, vraies polices, données de démonstration, faux moteur. Test : `test/features/salle_seance/captures_defauts_1212_b_test.dart`
(saute sans `CAPTURE_DIR` ; `CAPTURE_PHASE=avant` ou `apres`). Tailles : 390x844, 1024x1366, 1194x834 ; clair et sombre ; enseignant (`ens`) et élève (`eleve`).
Le tuteur en visite n'est pas capturé. Images `avant-*` et `apres-*`, même nom.

## 1. Loupe de la page sur tablette (corrigé)
- Constaté : élève, 1024x1366 portrait (`avant-eleve-1024-clair-1-ouverte`) : la pilule de la loupe est posée en haut à droite et couvre le cadre du haut de la page (le trait de l'en-tête est coupé).
- Ne se reproduit pas : téléphone (pas de loupe), 1194x834 (la loupe est dans la bande de côté, hors page), enseignant en 1024 et 1194 (salle ordinateur, loupe dans la marge).
- Changé : hors bande de côté, la loupe se pose debout au milieu du bord de fin, dans la marge blanche de la page, à hauteur du texte (`telephone_plein_ecran.dart`, `_commandesEleve`). La page ne bouge pas, rien d'autre ne se déplace. Image : `apres-eleve-1024-clair-1-ouverte`.

## 2. Poignée de la capsule repliée (corrigé en partie)
- Le composant est `LanguetteBord` (poignée de la vignette de l'enseignant vue par l'élève, `VignetteAimantee`). La capsule de l'enseignant au téléphone (`CapsuleVideoTelephone`) n'a ni état replié ni poignée : rien à corriger.
- Constaté : en sombre, la languette (fond sombre de la couche de la salle, filet `borderHairline`) se confond avec la page sombre ; son bord n'est plus visible (`avant-eleve-390-sombre-1-ouverte`, `-3c-apres-toucher`). En clair, elle se voit bien.
- Changé : filet `borderStrong` (jeton existant) dans `lib/core/widgets/languette_bord.dart`. Taille (32x48 visible, cible 48x48) et alignement inchangés : ils n'ont pas de défaut sur les captures.
- NON changé, à trancher par le directeur : tant que la vignette est rangée, la languette s'efface avec les commandes au bout du délai (captures `*-3-capsule-repliee`). Le §3 de `LIRE-EN-PREMIER.md` demande que tout s'efface ensemble ; le point 7 du lot SALLE-ELEVE demande une poignée toujours visible. Les deux se contredisent : rien n'a été modifié.

## 3. Surlignage orange terne en sombre (corrigé)
- Constaté : le surligneur orange du tableau d'écriture, posé à 32 % sur la page sombre, tournait au brun (`avant-surligneur-390-sombre`). Je n'ai trouvé aucun autre surlignage orange (le verset touché utilise l'accent violet).
- Changé : jeton `AppNuancierTrait.orangeSurligneurSombre` (`app_palette.dart`) et opacité 0,5 pour cet orange en sombre seulement (`couche_annotation.dart`, `couleur_intention.dart`). Le clair, les autres couleurs et l'encre orange du stylet ne changent pas. Contraste du texte sur le surlignage : 4,5:1 au moins, mesuré dans `test/theme/nuancier_trait_test.dart`. Image : `apres-surligneur-390-sombre`.
