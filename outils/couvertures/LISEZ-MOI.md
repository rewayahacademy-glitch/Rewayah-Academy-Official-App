# Les couvertures des livres de Rewayah

Demande du directeur, 23/12/2026 : « refaire les couvertures de tous ces supports à commencer par le Moushaf actuel, je veux des échantillons […] j'aime bien les polices زخرفة ». Le contexte et les règles :
`docs/current/MOUSHAF-ET-COUVERTURES-2026-12-23.md`. **Le style n'est pas encore choisi par le directeur.**

```
export NODE_PATH=/opt/node22/lib/node_modules
node collection.cjs <dossier> 2                        # les huit livres, trois styles, en français, 1800 sur 2400
node collection.cjs <dossier> 1.6667 reliure toutes    # un seul style, les cinq langues, 1500 sur 2000 : la taille à déposer
```

Les images sortent dans `<dossier>/<langue>/<style>-<livre>.png` (langues : `fr`, `en`, `es`, `pt`, `ar`).

## Ce que le directeur a demandé ensuite (23/12/2026, vers 22 h UTC, relayé par le pilote)

« c'est bien mais tu dois ajouter une traduction pour chaque nom en petits caractères sauf si l'app est en arabe, là pas besoin. Utilise des couleurs différentes pour chaque livre. »

- **La traduction** est sous le titre arabe, en DM Sans. Elle prend la place de la petite ligne arabe ; en arabe, cette ligne revient. Le Coran garde sa ligne (« برواية حفص عن عاصم ») dans toutes les langues. Une image par langue : l'application
  doit donc choisir l'image selon la langue de la personne.
- **Les couleurs** ne sont pas inventées : ce sont des paires de la table `teintesIdentite` de l'application (`lib/core/theme/app_palette.dart`), celle que `teinteCouverture` emploie déjà pour les couvertures calculées, plus deux
  violets de la marque. Le violet reste au Coran : profond pour le Coran complet, clair pour les grands mots.

| Livre | Fond | Filets | Texte sur le fond |
| :--- | :--- | :--- | :--- |
| Le Coran | `#4E2983` | `#DCCAFD` | 10,7 |
| Juz 'Amma en grands mots | `#DCCAFD` | `#4E2983` | 7,1 |
| Les lettres | `#A44422` | `#F8D9CE` | 6,1 |
| Lire avec les voyelles | `#A92385` | `#F8CEED` | 6,4 |
| Lire dans le Coran | `#737318` | `#F8F8CE` | 5,0 |
| Les ablutions | `#1F6B97` | `#CEE9F8` | 5,8 |
| La prière | `#197A5A` | `#CEF8EA` | 5,3 |
| Les invocations quotidiennes | `#2444AE` | `#AFBFF4` | 8,4 |

Les noms sont dans `NOMS` (`collection.cjs`). Le français et l'anglais reprennent les mots de l'application (« Lire avec les voyelles », « Reading with vowels »…) ; **l'espagnol et le portugais n'ont été relus par personne**.

| Fichier | Ce que c'est |
| :--- | :--- |
| `motifs.js` | Les ornements, calculés : feuilles, palmettes, rosaces, guirlandes, médaillons à lobes, étoiles à huit branches |
| `couv.cjs` | Les polices, et le calage d'un titre d'après son encre (jamais d'après sa boîte) |
| `styles.cjs` | Les styles : `reliure`, `jardin`, `etoiles`, `lettre`, et les couleurs |
| `collection.cjs` | Les huit livres : titre arabe, traductions, dessin, couleur. **C'est ici qu'on corrige un titre** |
| `polices/` | « Zakhrfa » (pleine et arabesque) et « Kufi », du complexe du roi Fahd ; leur licence est dans `polices/LICENCE.txt` |

Rien n'est dessiné à la main ni par une machine à images : une couverture refaite est identique au point près. Les images ne se rangent pas dans le dépôt tant que le directeur n'a pas choisi.
