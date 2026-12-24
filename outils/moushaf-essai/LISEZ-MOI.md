# L'essai du Moushaf et de la bibliothèque

Un essai à toucher, pour montrer au directeur ce qu'il a demandé le 23/12/2026. **Ce n'est pas du code de l'application** : c'est la description exacte, qui marche, de ce qui est proposé. Quoi, où et pourquoi :
`docs/current/MOUSHAF-ET-COUVERTURES-2026-12-23.md`.

```
python3 batir.py <sortie> <couvertures> <livres>          # les couvertures viennent de ../couvertures, les livres de l'exporteur de la session des supports
node voir.cjs 390 760 <vues> <sortie>                     # joue tout l'essai comme un doigt, photographie chaque écran
node essai-recherche.cjs                                  # la recherche : 212 noms, 61 phrases
```

`chercher.js` se lit seul : c'est la recherche à porter dans l'application. `programme.js` : les écrans et leurs gestes, avec les noms de livres approuvés le 23/12 (l'essai en ligne, construit avant, dit encore « Le Coran aux grands mots » et « Les invocations »). `page.html` : les couleurs et les tailles, reprises du thème sombre de l'application.
