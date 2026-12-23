# Les couvertures des livres de Rewayah

Demande du directeur, 23/12/2026 : « refaire les couvertures de tous ces supports à commencer par le Moushaf actuel, je veux des échantillons […] j'aime bien les polices زخرفة ». Le contexte et les règles :
`docs/current/MOUSHAF-ET-COUVERTURES-2026-12-23.md`. **Le style n'est pas encore choisi par le directeur.**

```
NODE_PATH=/opt/node22/lib/node_modules node collection.cjs <dossier> 2            # les huit livres, quatre styles, 1800 sur 2400
NODE_PATH=/opt/node22/lib/node_modules node collection.cjs <dossier> 1.6667 reliure   # un seul style, 1500 sur 2000 : la taille à déposer
```

| Fichier | Ce que c'est |
| :--- | :--- |
| `motifs.js` | Les ornements, calculés : feuilles, palmettes, rosaces, guirlandes, médaillons à lobes, étoiles à huit branches |
| `couv.cjs` | Les polices, et le calage d'un titre d'après son encre (jamais d'après sa boîte) |
| `styles.cjs` | Les styles : `reliure`, `jardin`, `etoiles`, `lettre`, et les palettes de violets |
| `collection.cjs` | Les huit livres : titre arabe, sous-titre, dessin, couleur. **C'est ici qu'on corrige un titre** |
| `polices/` | « Zakhrfa » (pleine et arabesque) et « Kufi », du complexe du roi Fahd ; leur licence est dans `polices/LICENCE.txt` |

Rien n'est dessiné à la main ni par une machine à images : une couverture refaite est identique au point près. Les images ne se rangent pas dans le dépôt tant que le directeur n'a pas choisi.
