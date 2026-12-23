# Les couvertures des livres de Rewayah

Demande du directeur, 23/12/2026 : « refaire les couvertures de tous ces supports à commencer par le Moushaf actuel, je veux des échantillons […] j'aime bien les polices زخرفة ». Le contexte et les règles :
`docs/current/MOUSHAF-ET-COUVERTURES-2026-12-23.md`. **Le style est choisi : « Le jardin »** (le directeur, sur la page de maquettes, 23/12/2026, 22 h 00 UTC).

- **Les six images à employer : `images/`** (1500 sur 2000). **Ce que l'application y ajoute : `POUR-L-APPLICATION.md`.**

```
export NODE_PATH=/opt/node22/lib/node_modules
node collection.cjs <dossier>                     # les images, la bande vide : <dossier>/image/jardin-<livre>.png
node collection.cjs <dossier> 1 jardin toutes     # et un aperçu avec le nom posé, dans chaque langue
node collection.cjs <dossier> 1 tous fr           # les deux styles écartés aussi (reliure, lettre)
```

## Ce que le directeur a demandé ensuite (23/12/2026, vers 21 h 50 UTC, relayé par le pilote)

« c'est bien mais tu dois ajouter une traduction pour chaque nom en petits caractères sauf si l'app est en arabe, là pas besoin. Utilise des couleurs différentes pour chaque livre. »

- **Un seul livre pour apprendre à lire** (décision du pilote, 22 h 21) : « Apprendre à lire » remplace « Les lettres », « Les voyelles » et « Lire dans le Coran », et prend la terre cuite des lettres. L'essai à toucher montre
  encore, sous cette couverture, les pages des lettres seulement : elles seront refaites après le choix du directeur sur les pages intérieures.
- **La lisibilité** (22 h 05, sur « Le jardin » : « il faut juste augmenter un peu la lisibilité des noms ») : le titre arabe prend tout le cadre, la lettre est épaissie d'un trait de sa couleur (`gras`), et l'arabesque dessinée dans la lettre est en ton
  léger. Regardé à la taille réelle d'un téléphone (carte de 182 points), en clair et en sombre. Ne pas remonter la couleur de l'arabesque : c'est elle qui rendait le nom gris en petit.
- **La traduction** n'est pas dans l'image : l'application la pose dans la bande vide, selon la langue de la personne (décision du pilote : une seule image par livre, toujours nette, et un nom se corrige sans refaire une image).
- **Les couleurs** ne sont pas inventées : ce sont des paires de la table `teintesIdentite` de l'application (`lib/core/theme/app_palette.dart`), celle que `teinteCouverture` emploie déjà pour les couvertures calculées, plus deux
  violets de la marque. Le violet reste au Coran : profond pour le Coran complet, clair pour les grands mots.

| Livre | Fond | Filets | Texte sur le fond |
| :--- | :--- | :--- | :--- |
| Le Coran | `#4E2983` | `#DCCAFD` | 10,7 |
| Juz 'Amma en grands mots | `#DCCAFD` | `#4E2983` | 7,1 |
| Apprendre à lire | `#A44422` | `#F8D9CE` | 6,1 |
| Les ablutions | `#1F6B97` | `#CEE9F8` | 5,8 |
| La prière | `#197A5A` | `#CEF8EA` | 5,3 |
| Les invocations quotidiennes | `#2444AE` | `#AFBFF4` | 8,4 |


| Fichier | Ce que c'est |
| :--- | :--- |
| `motifs.js` | Les ornements, calculés : feuilles, palmettes, rosaces, guirlandes, médaillons à lobes, étoiles à huit branches |
| `couv.cjs` | Les polices, et le calage d'un titre d'après son encre (jamais d'après sa boîte) |
| `styles.cjs` | Les styles : `reliure`, `jardin`, `etoiles`, `lettre`, et les couleurs |
| `collection.cjs` | Les six livres : titre arabe, dessin, couleur, et le nom dans chaque langue. **C'est ici qu'on corrige un titre** |
| `polices/` | « Zakhrfa » (pleine et arabesque) et « Kufi », du complexe du roi Fahd ; leur licence est dans `polices/LICENCE.txt` |

Rien n'est dessiné à la main ni par une machine à images : une couverture refaite est identique au point près.
