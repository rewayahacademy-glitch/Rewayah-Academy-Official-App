# MUSHAF-L18-L20 : captures (11/12/2026)

Lots L18 à L20 de `docs/current/REFONTE-ESPACES/LOTS-MAQUETTES-SUITE-2026-12-04.md` (ligne R-19 de
`docs/current/REPRISE-2026-12-10/LOTS.md`), spécification `docs/current/REFONTE-ESPACES/mushaf/SPEC.md`.

## D'abord : ce qui est faux, non fait ou non prouvé

- **Rien n'est prouvé en production.** Ces images sont rendues par `flutter test` (vraies polices, vrai thème), pas
  dans un navigateur ni sur un téléphone. Le geste (suivi 1:1, une pichenette = une page) est prouvé par des tests
  widget au téléphone couché, pas au doigt du directeur.
- **Tablette debout (768 x 1024) : la page reste à sa hauteur, environ 545 points de large, pas les 740 de la
  spécification.** La page de Médine composée ici a un rapport d'environ 1,7 (quinze lignes à 1,95 corps) : à 740 de
  large, elle demanderait 1 270 points de haut. Il faudrait la faire défiler ou serrer l'interligne ; non décidé.
- **Lecture agrandie : papier et cadre oui, cartouche de sourate non.** Le texte continu est un seul paragraphe
  (MUSHAF-MODES, règles g et h, tests de `mushaf_modes_test.dart`) : y insérer un cartouche casserait ces règles.
- **« Aller à » garde la pleine hauteur** (FLUIDITE-2, 03/12) ; la feuille de 62 % de la maquette n'est pas faite :
  à arbitrer par le directeur. Les sourates ne s'ouvrent pas sur la sourate lue.
- **Marque-pages gardés sur l'appareil seulement** (aucune table en base, aucune migration écrite, consigne du
  pilote). Un autre appareil ne les voit pas ; la feuille le dit.
- L'onglet s'appelle « Signets » en français (« Marque-pages » ne tenait pas à 390 : le sélecteur passait en menu
  déroulant). Les autres textes disent « marque-page ».
- Non faits : encre renforcée (question 1 de la spécification), élargissement des mots de 4 % (correctif 3.3, question
  2), écran gardé allumé, écoute d'un verset.
- La borne de marge suit la règle de la spécification, **non vérifiée sur un mushaf imprimé** ; sans signe ۞ dans
  la ligne, elle se pose sur la première ligne de texte après le cartouche (page 467 : début de Ghâfir).

## Les images

`avant_*` : `main` du 11/12 (70e9255fd). `apres_*` : cette branche. Page 467 (fin d'Az-Zumar, début de Ghâfir,
« نصف الحزب ٤٧ »).

| Image | Ce qu'elle montre |
| :-- | :-- |
| `avant_page467_844x390_clair` | Le défaut 1 : téléphone couché, deux pages de 150 points |
| `apres_page467_844x390_{clair,sombre}` | Une page à la largeur de l'écran ; en-tête d'une ligne |
| `apres_couche_defile_844x390_clair` | La même page, défilée vers le bas (le feuilletage ne bouge pas) |
| `apres_page467_390x844_*` | Téléphone : papier clair, cadre fermé, le demi-hizb dans la tête |
| `avant_page467_768x1024_clair`, `apres_page467_768x1024_*` | Tablette debout : une page, borne dans la marge |
| `apres_page467_1024x768_*`, `1280x800_*`, `1440x900_*` | Deux pages, papier, cadre fermé, borne dans la marge extérieure |
| `apres_une_page_1440x900_clair` | « Une page » choisi au bureau |
| `apres_agrandie_*` | Lecture agrandie sur le papier, dans le cadre |
| `avant_aller_a_390x844_clair`, `apres_aller_a_*` | « Aller à » : trois onglets (la table servie par le corpus du dépôt) |
| `apres_aller_a_juz_*` | La grille des 30 juz |
| `apres_aller_a_signets_*` | Les marque-pages, « Gardés sur cet appareil seulement » |
| `apres_menu_verset_*` | Un verset touché : surligné, menu (marque-page, lire en grand, copier 40:5) |
| `apres_page2_390x844_clair` | Page 2 centrée : 2:5 n'est plus écartelé |

Relire : `CAPTURE_DIR=$PWD/docs/current/captures/E2E/MUSHAF-L18-L20 flutter test
test/capture/mushaf_l18_l20_capture_test.dart` (`--dart-define=PREFIXE=avant` sur `main`).
