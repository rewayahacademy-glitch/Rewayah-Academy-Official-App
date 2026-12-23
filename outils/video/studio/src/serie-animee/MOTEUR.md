# Notre moteur d'images

Il remplace Remotion pour la mini-série. Pourquoi : Remotion n'est gratuit que pour trois personnes au plus (effectif total), voir `remotion.dev/docs/license/faq`, lu le 23/12/2026.
Le nôtre n'utilise que des outils libres : React et esbuild (MIT), le navigateur Chromium par Playwright (Apache 2.0), ffmpeg.

| Fichier | Ce qu'il fait |
| :--- | :--- |
| `moteur.tsx` | `useCurrentFrame`, `AbsoluteFill`, `Img`, `staticFile`, `Sequence` : mêmes noms, mêmes effets, écrits par nous. Charge les polices de la marque |
| `outils/moteur.mjs` | assemble la page, la sert sur la machine, ouvre un navigateur par ouvrier, photographie l'image demandée, envoie tout à ffmpeg |
| `outils/planche.mjs`, `plans.mjs`, `boucles.mjs`, `rendre.sh` | les commandes de la mini-série : elles n'ont pas changé |
| `compatible.tsx`, `outils/courte.mjs`, `outils/sons_courtes.py` | **les vidéos courtes avec notre moteur** (ci-dessous) |

Un épisode exporte `EPISODES: { id, duree, Vue }[]`. Rien d'autre à déclarer.

## Les vidéos courtes : mêmes fichiers, mêmes identifiants

Rien à changer dans `src/pubs/`, `src/composants/`, `src/marque/` ni `src/Root.tsx`. Depuis `outils/video/studio` :

```
node src/serie-animee/outils/courte.mjs liste                                     # toutes les vidéos de Root.tsx, avec leur durée
node src/serie-animee/outils/courte.mjs S-v05 planche.png "0.5,3,10" 540          # des images fixes
node src/serie-animee/outils/courte.mjs S-v05 film.mp4                            # le film fini : image, son, niveau (-14 LUFS)
```

Avant : les voix en place (`serie-voix/restaurer.sh`), aucun enregistrement de voix en cours. Un son absent est un silence, comme avant.

Comment : au moment d'assembler la page, `compatible.tsx` prend la place du mot « remotion ». Il porte les noms que nos vidéos emploient, et seulement ceux-là : `AbsoluteFill`, `Audio`, `cancelRender`, `Composition`, `continueRender`,
`delayRender`, `Folder`, `getStaticFiles`, `Img`, `interpolate`, `OffthreadVideo`, `random`, `registerRoot`, `Sequence`, `spring`, `staticFile`, `useCurrentFrame`, `useVideoConfig`. Un nom nouveau dans une vidéo donne une erreur claire à
l'assemblage : l'ajouter dans `compatible.tsx`, d'après son mode d'emploi public (ne jamais recopier le code de Remotion).

## Ce qui est mesuré (23/12/2026)

| Essai | Images | Ressemblance (1 : identique) | Le reste |
| :--- | :--- | :--- | :--- |
| Mini-série, premier soir en entier | 2 632 | moyenne 0,991 ; la plus basse 0,975 (l'ancien film avait un morceau plus vieux) | même durée, même son ; 793 s de calcul contre 557 à 687 s avec l'ancien outil |
| Vidéo courte `S-v05` en entier | 1245 | moyenne 0,995 ; la plus basse 0,992 | même son (corrélation 0,9997) ; **55 s de calcul, son fini compris**, contre 61 s sans la finition |
| Ressort, droites | | mêmes nombres, écart 0 | |
| `LaSelle`, avec de vrais plans filmés | 4 images | de 0,94 à 0,99 : l'écart est le grain, posé au hasard | la bonne image au bon instant |
| Les 144 vidéos de `Root.tsx`, 4 images chacune | 576 | toutes s'ouvrent, aucune erreur | 17 s |

**Comparées en entier aux films publiés (session des vidéos courtes, 23/12/2026)** : `S-v36` (1 028 images) et `S-v69` (988) : ressemblance moyenne 0,999, la plus basse 0,998 ; son superposable (0,9998), même volume ; 48 s chacune.
Quatre défauts trouvés et corrigés : un éclair noir à la fin de chaque plan filmé (passé la dernière image, ffmpeg ne rendait rien) ; `trimBefore` ignoré ; couleurs un cran trop bas (`accurate_rnd`) ; vidéos courtes 42 % trop lourdes (`crf` 18).
Pour voir tout réglage que le moteur ne connaît pas : `paths: { "remotion": ["src/serie-animee/compatible.tsx"] }` dans le tsconfig, puis `npx tsc --noEmit -p .`.

Ce qui diffère, et qu'il faut savoir : `random` ne rend pas les mêmes nombres (un grain ou une poussière tombe ailleurs) ; les couleurs du fichier sont écrites en BT.709, alors que l'ancien outil, sans réglage, n'écrit pas comment les lire : un
téléphone peut éclaircir ses films d'environ 4 sur 255.
