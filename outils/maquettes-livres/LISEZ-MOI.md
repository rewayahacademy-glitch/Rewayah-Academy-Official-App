# La page de maquettes « Vos livres dans l'application »

Demandée par le directeur (relayée par le pilote, 23/12/2026) : « j'attends toujours les maquettes pour les livres y compris le catalogue, comment il va afficher les livres (ça doit être dans la vidéo, y compris la gamification) ».

Page privée, sur le compte du directeur : https://claude.ai/artifact/QQLi96Ni3nwZV9itQMjUFc (`bd847132-a152-4eec-8e0b-43c330b6d48b`). Images fixes. Rien n'est en ligne dans l'application.

**Son choix de couverture** est gardé sur cette page : document `choix/couvertures`, champ `style` = `conseil` (reliure pour les deux Corans, jardin pour les six autres), `reliure`, `jardin` ou `lettre`.

## Ce qui est vrai, ce qui est dessiné

| Image | Source |
| :--- | :--- |
| Les pages à lire | vraies, prises dans l'essai (`outils/moushaf-essai/`) |
| Le jeu des lettres | vrai, pris dans la page de la session des supports avec son robot (`outils/supports-vivants/essais/robot.js`, `VUES=…`, `PARLE=1`, `deviceScaleFactor` 2) |
| La classe | vraie (`classe/lettres-enfants-*.webp` de la même page) ; les nouvelles couvertures sont posées dessus par `ecrans.cjs` |
| Le catalogue (élève, famille, enseignant ; téléphone et ordinateur) | dessiné avec les styles des maquettes validées (`docs/current/REFONTE-ESPACES/`) |
| L'écran du parent | dessiné ; les mots « Acquis » et « À renforcer », et ce que reçoit l'enseignant, viennent de `SUPPORTS-BIBLIOTHEQUE/SCENARIO-LETTRES.md` |

## Refaire

```bash
export NODE_PATH=/opt/node22/lib/node_modules
node ../couvertures/collection.cjs <png> 1 tous fr      # puis les convertir en webp, un seul dossier : <couvertures webp>/<style>-<livre>.webp
node ecrans.cjs <copie de l'application> <couvertures webp> <ecrans> <classe/lettres-enfants-prof.webp>
node lire.cjs <dossier de l'essai construit> <ecrans>
python3 images.py <ecrans> <captures du jeu> <classe> <page>/images   # et langue-<fr|en|es|pt|ar>.webp : une couverture dans les cinq langues
cp page.html <page>/index.html          # et DM Sans, Plus Jakarta Sans dans <page>/polices/
node voir.cjs <page> <vues>             # quatre tailles, clair et sombre, agrandir, choisir ; doit finir par « erreurs [] »
```

Les images ne sont pas dans ce dépôt. S'il choisit un autre style : `STYLE=jardin node ecrans.cjs …` (ou `reliure`, `lettre`), puis la suite ; garder les mêmes noms de fichiers, la fabrique du film des parents lit ces images par leur nom.
