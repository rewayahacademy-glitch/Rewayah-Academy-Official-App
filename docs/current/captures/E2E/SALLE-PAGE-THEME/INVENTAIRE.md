# SALLE-PAGE-THEME : inventaire (phase 1, aucun code dans `lib/`)

Règle décidée (pilote, 12/12/2026) : la page suit le thème de la personne, partout, un ton plus claire que ce qui l'entoure
(page `surfaceRaised`, panneaux `surfaceCanvas`, fond `surfaceFondSalle`).

Captures du code actuel (390x844, sombre, vraies polices, démo) :
`bibliotheque-perso-390-sombre-coran-ouvert.png` (page sombre, cadre lavande) et
`salle-eleve-390-sombre-coran-ouvert.png` (page claire forcée). Test jetable : `test/features/salle/zz_captures_page_theme_test.dart`.

## 1. Comment la bibliothèque personnelle rend la page en sombre

| Ce qui est peint | fichier:ligne | Jeton |
| :-- | :-- | :-- |
| Fond de l'écran | `tc_mushaf/mushaf_page.dart:509` (`PageImmersive(surface: surfaceCanvas)`) | `surfaceCanvas` sombre `0xFF16161E` |
| Encre du texte | `tc_mushaf/page_madina_15.dart:413-415` (`papier ? surfaceRaised.onBackground : surfaceCanvas.onBackground`) | `0xFFF5F2FA` |
| Papier (lecteur seulement) | `page_madina_15.dart:613-621` (`surfaceRaised.background` + filet `borderResting`) et `vue_page_mushaf.dart:555` | `surfaceRaised` sombre `0xFF272734` |
| Signes/accents du texte | `page_madina_15.dart:844, 854, 1047` | `inkAccent` du thème |

Aucune force du clair dans `tc_mushaf/`. En sombre, `surfaceRaised` (272734) est plus claire que `surfaceCanvas` (16161E) : la règle de contraste « page la plus claire » tient déjà dans les deux thèmes ; seule la valeur change.

## 2. Les endroits de la salle qui forcent le clair

Tous : `Theme(data: AppTheme.pour(..., Brightness.light))`. Modification dans chaque cas : **retirer l'enveloppe `Theme` et lire le thème ambiant** (le `Builder` interne reste, la palette vient du contexte).

| # | fichier:ligne | Modification (une phrase) | Lignes |
| :-- | :-- | :-- | :-- |
| 1 | `salle_seance/zone_support.dart:150` (carte du support) | Supprimer le `Theme`, garder le `Builder` ; la palette ambiante donne `surfaceRaised` | -4/+0 |
| 2 | `salle_seance/zone_support.dart:451` (carte de la page, « la plus claire ») | Idem ; le commentaire « jamais inversées en sombre » devient faux, le réécrire | -4 |
| 3 | `salle_seance/rangement_support.dart:101` (copie de feuille qui s'envole) | Idem : la copie prend la palette ambiante (sinon elle claque en clair puis la page revient sombre) | -4 |
| 4 | `salle_seance/surface_page_fixe.dart:175` (mesure de la phrase vide, `hauteurConsigne`) | Utiliser `Theme.of(context).textTheme.bodyLarge` au lieu du thème clair fabriqué | -4/+1 |
| 5 | `salle_seance/telephone_plein_ecran.dart:456` (tableau libre) | Supprimer le `Theme`, garder `SurfacePageFixe` | -3 |
| 6 | `salle_seance/telephone_plein_ecran.dart:468` (page + marges) | Idem | -3 |
| 7 | `salle_seance/telephone_plein_ecran.dart:520` (`PapierPageSalle` qui arrive) | Idem (le papier est `surfaceQuran`, déjà défini en sombre : brun `0xFF2E2417`) | -3 |
| 8 | `salle_seance/barre_outils_salle.dart:~66` (`AppPalette.claire()` pour les pastilles de couleur) | Lire `AppPalette.of(context)` et passer la luminosité à l'encre (voir §3) | ~6 |
| 9 | `tool/verifier_jetons.dart:411-422` (budget `claire-hors-theme`) | Baisser les compteurs de `zone_support` (2), `rangement_support`, `surface_page_fixe`, `telephone_plein_ecran` (3) et `barre_outils_salle` | ~6 |

Hors périmètre, à ne pas toucher : `commande_salle.dart`, `bouton_couleur.dart`, `bouton_icone.dart` (leurs `Brightness.light` sont des exceptions déjà budgétées pour d'autres usages). **À vérifier avant code** : le fond de la salle ne doit plus rien supposer de « page claire » (`surfaceFondSalle` en sombre = `surfaceCanvas`, donc la page `surfaceRaised` reste d'un ton plus claire : à confirmer à la capture, ce ton est faible, 272734 sur 16161E).

## 3. Les encres (le vrai risque)

État actuel :
- Intentions (à apprendre, à revoir, à renforcer, à entretenir, évaluation) : `CouleurIntention.encre(palette, intention)` (`tc_outils/couleur_intention.dart:50-63`), via les jetons `inkAccent/inkSuccess/inkWarning/inkAlert` **de la palette passée**. Ce mécanisme suit déjà le thème : la palette est celle de l'appelant. Seule exception : le neutre = `AppNuancierTrait.ardoise` fixe `0xFF3A3A4A` (ligne 60).
- Six franches : `encreFranche(couleur)` (`couleur_intention.dart:70-78`) lit des constantes fixes `AppNuancierTrait` (`app_palette.dart:1183-1194`) mesurées sur page claire. **Aucune variante sombre n'existe** (vérifié : `encreFranche`, `CouleurIntention.encre`, `AppInkColor` n'ont pas de paramètre de luminosité).
- Un seul point de rendu pour les traits : `_Trace.tracer(... palette ...)` (`tc_dock/couche_annotation.dart:784-800`) et les marqueurs (`:894`), qui reçoivent déjà `palette` ; la palette est celle du contexte de la page (`couche_annotation.dart:309`). Aperçus de pastille : `barre_outils_salle.dart:74, 85` et `ecriture_seance.dart:298`.
- La couleur enregistrée voyage comme valeur (`CouleurFranche.valeurSql`, `IntentionPedagogique.valeurSql`), jamais comme RGB : **choisir la variante au rendu ne change aucun message ni aucune base** (aucune migration).

Proposition (une seule règle, au rendu, selon le thème de celui qui regarde) :
1. `AppNuancierTrait` : ajouter pour chaque encre sa variante sombre, même teinte, plus claire (7 constantes : noir, ardoise, bleu, turquoise, orange, rose, marron). Valeurs de départ, mesurées (ratio sur `surfaceRaised` sombre 272734 ; ancien ratio du noir ou des franches claires sur ce même fond : 1,1 à 2,6) :

   | Encre | Clair (inchangé) | Sombre proposé | Ratio sur 272734 |
   | :-- | :-- | :-- | :-- |
   | noir | `1F1F24` | `F2F0F7` | 13,0 |
   | ardoise (neutre) | `3A3A4A` | `D9D7E6` | 10,4 |
   | bleu | `1F5BD6` | `82A5ED` | 6,0 |
   | turquoise | `00756A` | `5CD6CB` (le `70FFF2` calculé est trop fluo, à ajuster au rendu) | > 8 |
   | orange | `B83E0B` | `F79E78` | 7,1 |
   | rose | `B0175F` | `EE81B4` | 5,9 |
   | marron | `7A4A1E` | `E3B68C` | 7,9 |
2. `encreFranche(CouleurFranche c)` devient `encreFranche(CouleurFranche c, {required bool sombre})` ; `CouleurIntention.encre` prend la variante sombre du neutre quand `palette.estSombre` (`app_palette.dart:358` existe déjà) ; les intentions colorées lisent déjà la palette de l'appelant.
3. Appelants : `couche_annotation.dart:800` (`palette.estSombre`), `barre_outils_salle.dart:85`, et la pastille de la barre (§2 ligne 8).
4. Limite à dire : le **noir** de l'enseignant devient quasi blanc chez un élève en sombre (même sens, autre pixel) ; l'enseignant en clair voit toujours le sien en noir. Le surligneur (opacité 0,35) doit être revu à la capture en sombre.
5. Le texte de la page (signes en accent, `inkAccent`) suit déjà le thème : rien à faire.

Fichiers touchés : `app_palette.dart`, `couleur_intention.dart`, `couche_annotation.dart`, `barre_outils_salle.dart`. Aucun fichier neuf dans `lib/`.

## 4. Tests à adapter

| Test | Changement |
| :-- | :-- |
| `test/theme/nuancier_trait_test.dart` | Mesurer le nuancier sur **les deux pages** : clair sur `surfaceRaised`/`surfaceCanvas` claires (inchangé), sombre sur `surfaceRaised`/`surfaceCanvas` sombres (3:1 pour tous, 4,5:1 pour les six franches) ; « dix couleurs toutes différentes » dans chaque thème |
| `test/features/salle_seance/salle_eleve_test.dart:219` (« le trait neutre est une encre sombre, clair et sombre », `luminance < 0.05`) | Réécrire : sombre sur page claire, claire sur page sombre (luminance relative à la page, ratio ≥ 3) |
| `test/features/salle_seance/bibliotheque_actions_test.dart:293-345` (« la page la plus claire ») | Ajouter le cas sombre : `surfaceRaised` plus claire que le fond de la salle |
| `test/features/salle_200_test.dart:439` et tests de `zone_support`/`rangement_support`/`telephone_plein_ecran` qui supposent une carte claire en thème sombre | À passer en revue (grep `Brightness.dark` + `salle`) ; ceux qui lisent des couleurs précises changent |
| `tool/verifier_jetons.dart` (`claire-hors-theme`) | Compteurs à la baisse (ligne 9 du §2) |
| Test neuf (dans un fichier de test existant) | Un trait de l'enseignant en clair, rendu dans la palette sombre : couleur lisible (≥ 3:1) |
| Goldens / captures | Régénérer les goldens salle en sombre s'ils existent ; recapturer élève 390 et 1280, sombre, Coran ouvert, avec un trait de chaque couleur |

## 5. Total estimé

Environ 45 lignes retirées (enveloppes `Theme`), 40 ajoutées (variantes d'encre, paramètre `sombre`, appelants), 30 de tests : **~120 lignes, 7 fichiers `lib/` plus `tool/verifier_jetons.dart`, 0 fichier neuf, 0 migration.**

## Ce qui reste incertain ou non prouvé

- Le contraste page / fond de la salle en sombre (272734 sur 16161E) est faible : le « ton plus clair » demandé tient sur le papier mais peut paraître plat ; à juger à la capture après le lot, pas avant.
- Les valeurs sombres des encres sont calculées, non vues à l'écran.
- La vue du tuteur en visite et l'enseignant en sombre n'ont pas été capturés ici.
- Rien n'est prouvé en production.
