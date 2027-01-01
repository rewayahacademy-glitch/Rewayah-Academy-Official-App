# Le cadre des documents sans image

Un document déposé sans image portait un carré de couleur vive avec une lettre. Il porte maintenant le cadre des livres (« Le jardin », choisi par le directeur le 23/12/2026), son titre écrit dedans, et une couleur par sorte. Idée de la session des supports ; accord du pilote le 24/12/2026, 17 h 41.

| Sorte | Fond | Filets | Blanc sur le fond |
|---|---|---|---|
| Document (texte, PDF, leçon) | `#78194C` | `#EF8FC2` | 10,3 |
| Image | `#547217` | `#DDF4AF` | 5,5 |
| Audio | `#A92385` | `#F8CEED` | 6,4 |
| Vidéo | `#0C0C3B` | `#7070EB` | 18,6 |
| Lien | `#737318` | `#F8F8CE` | 5,0 |

Ces couleurs sont des encres d'identité de l'application (`teintesIdentite`), et aucune n'est celle d'un des six livres. L'image ne porte aucun mot : l'application écrit le titre, dans sa langue et dans son sens, trois lignes au plus, et pose le signe du type dans le médaillon.

```
export NODE_PATH=/opt/node22/lib/node_modules
node cadres.cjs <dossier> 1
python verser.py <dossier> <application>/web/livres/cadres
```

`motifs.js` est celui de `outils/couvertures/`, sur la branche `claude/peaceful-babbage-kw51qm`, sans une retouche ; le tracé du cadre aussi. Deux différences : le grand cadre descend jusqu'en bas, et le dessin du livre laisse sa place au médaillon.
