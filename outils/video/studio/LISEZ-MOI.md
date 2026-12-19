# Studio vidéo Rewayah : le modèle des publicités

Format unique : 1080 × 1920, 30 images par seconde, sans musique (la voix et les effets s'ajoutent après).

- `src/Gabarit.tsx` : la démonstration complète. Une nouvelle publicité copie ce fichier, change les plans et les répliques, garde `Fin`.
- `src/composants/` : `Plan` (plan filmé, étalonnage maison, zones défocalisées), `SousTitres`, `Telephone` et `ecrans/` (écrans de l'application recréés), `Praxis`, `Fin` (carton de fin), `Grain`. Les props de chacun sont décrites en tête de fichier.
- `src/marque/` : couleurs, polices, zones à ne pas couvrir.
- `public/` : copies des polices (`assets/fonts/`), du logo blanc (`assets/brand/logo/blanc/`) et des plans. Ne jamais redessiner le logo ni Praxis.

Commandes :

```
npm ci
npx remotion studio                       # régler à l'œil
npx remotion render Gabarit sortie.mp4    # environ 2 minutes pour 20 secondes, sans carte graphique
npx remotion still ApercuPraxis praxis.png --frame=75
npx tsc --noEmit
```

Si Remotion ne trouve pas son navigateur : ajouter `--browser-executable=<chrome-headless-shell de /opt/pw-browsers>`.
