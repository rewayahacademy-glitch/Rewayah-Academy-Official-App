# DOSSIER-CLASSE-SOMBRE : bandeau du dossier de classe, thème sombre

Fichier corrigé sur place : `lib/features/fiche_groupe/fiche_groupe_page.dart`, `_BandeauClasse`. Aucun fichier neuf.
Captures `avant-*` / `apres-*`, 390 et 1440, clair et sombre, données de démonstration (`EcranEnseignantDemo`, fenêtre
ouverte), vraies polices (test `test/features/fiche_groupe/ecarts_dossier_classe_capture_test.dart`).

## Défaut
En sombre, le bandeau teinté se confondait avec le fond de la page : An-Nour, fond du bandeau `#15152D` contre la page
`#16161E`, contraste fond sur fond **1,01 : 1**.

## Cause
`teinteClasse` choisit en sombre les teintes « douces » (luminosité du fond 0,2 au plus). Ces fonds sont presque aussi
sombres que `surfaceCanvas` (rapport de 1,0 à 1,4). Dans « Classes », la même teinte se lit parce que le bandeau est
l'en-tête d'une carte à surface relevée et à filet ; le dossier la posait nue sur la page.

## Correction (sombre seulement, 20 lignes)
Même règle que la carte de « Classes » : le bandeau repose sur `surfaceRaised` teinté à moitié par la teinte de la classe,
et un filet de la teinte (`teinte.onBackground`) l'entoure sur ses **quatre** côtés (pas de lèvre). Clair : branche
inchangée (`teinte.background`, sans filet). Aucune couleur en dur, aucun élément déplacé.

## Contraste mesuré (pixels de la capture 390 sombre, An-Nour)
| | avant | après |
| :-- | :-- | :-- |
| fond du bandeau / page | 1,01 : 1 | 1,10 : 1 |
| filet du bandeau / page | aucun | 4,64 : 1 (`#7878D2` sur `#16161E`, au-dessus de 3 : 1) |
| titre (`#F5F2FA`) sur le bandeau | 16,11 : 1 | 14,77 : 1 |
| sous-titre (`#AEB1CE`) sur le bandeau | 8,48 : 1 | 7,77 : 1 |
Texte : AA (4,5 : 1) tenu avec marge.

## Limites
- Le bandeau se détache surtout par son filet ; le remplissage seul reste proche de la page (1,10 : 1). Pour les teintes
  sombres plus claires (jaune, vert) le remplissage se détache davantage.
- Clair : `390` identique au pixel ; `1440` diffère d'une colonne de 1 px au bord du bandeau (anticrénelage dû à la
  nouvelle imbrication), aucune différence visible.
- Rien n'est prouvé en production ; captures sur démonstration.
