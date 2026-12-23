# Notre moteur d'images

Il remplace Remotion pour la mini-série. Pourquoi : Remotion n'est gratuit que pour trois personnes au plus (effectif total), voir `remotion.dev/docs/license/faq`, lu le 23/12/2026.
Le nôtre n'utilise que des outils libres : React et esbuild (MIT), le navigateur Chromium par Playwright (Apache 2.0), ffmpeg.

| Fichier | Ce qu'il fait |
| :--- | :--- |
| `moteur.tsx` | `useCurrentFrame`, `AbsoluteFill`, `Img`, `staticFile`, `Sequence` : mêmes noms, mêmes effets que dans Remotion, écrits par nous. Charge les polices de la marque |
| `outils/moteur.mjs` | assemble la page de tous les épisodes, la sert sur la machine, ouvre un navigateur par ouvrier, photographie l'image demandée, envoie tout à ffmpeg |
| `outils/planche.mjs`, `plans.mjs`, `boucles.mjs`, `rendre.sh` | les commandes n'ont pas changé |

Un épisode exporte toujours `EPISODES: { id, duree, Vue }[]`. Rien d'autre à déclarer.

## Le reprendre pour les vidéos courtes

Mêmes entrées, trois gestes : copier `moteur.tsx` et `outils/moteur.mjs` ; remplacer `from "remotion"` par `from "<chemin>/moteur"` ; donner la liste des vidéos à `demarrer()` (aujourd'hui il lit `prive/ep*.tsx`).
Ce que les vidéos courtes utilisent et que ce moteur n'a pas encore : `useVideoConfig`, `interpolate`, `random`, `spring`, `getStaticFiles` (quelques lignes chacun), `Audio` (chez nous le son est mélangé à part par
`outils/melange.py`, puis collé par ffmpeg) et `OffthreadVideo` (une vidéo dans la vidéo : 4 endroits). Ces deux derniers demandent un vrai travail. **Rien de cela n'est essayé sur une vidéo courte.**
