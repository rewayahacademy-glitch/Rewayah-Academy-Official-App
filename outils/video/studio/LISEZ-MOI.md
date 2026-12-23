# Studio vidéo Rewayah : le modèle des publicités

Format unique : 1080 × 1920, 30 images par seconde, sans musique (la voix et les effets s'ajoutent après).

- `src/Gabarit.tsx` : la démonstration complète. Une nouvelle publicité copie ce fichier, change les plans et les répliques, garde `Fin`.
- `src/composants/` : `Plan` (plan filmé, étalonnage maison, zones défocalisées), `SousTitres`, `Telephone` et `ecrans/` (écrans de l'application recréés), `Praxis`, `Fin` (carton de fin), `Grain`. Les props de chacun sont décrites en tête de fichier.
- `src/marque/` : couleurs, polices, zones à ne pas couvrir.
- `public/` : copies des polices (`assets/fonts/`), du logo blanc (`assets/brand/logo/blanc/`) et des plans. Ne jamais redessiner le logo ni Praxis.

Commandes :

```
npm ci
node src/serie-animee/outils/courte.mjs liste                                  # toutes les vidéos, avec leur durée
node src/serie-animee/outils/courte.mjs Gabarit planche.png "0.5,3,10" 540     # des images fixes, pour régler à l'œil
node src/serie-animee/outils/courte.mjs Gabarit sortie.mp4                     # le film fini : image, son, volume
npx tsc --noEmit
```

Depuis le 23/12/2026, c'est notre moteur, gratuit (`src/serie-animee/MOTEUR.md`). Nos fichiers écrivent toujours `from "remotion"` : le moteur met le sien à la place, l'ancien outil n'est plus appelé.
