# La page de maquettes « Vos livres dans l'application »

Demandée par le directeur (relayée par le pilote, 23/12/2026) : « j'attends toujours les maquettes pour les livres y compris le catalogue, comment il va afficher les livres (ça doit être dans la vidéo, y compris la gamification) ».

Page privée, sur le compte du directeur : https://claude.ai/artifact/QQLi96Ni3nwZV9itQMjUFc (`bd847132-a152-4eec-8e0b-43c330b6d48b`). Images fixes. Rien n'est en ligne dans l'application.

**Son choix de couverture : « Le jardin »** (document `choix/couvertures` de cette page, 23/12/2026, 22 h 00 UTC). La page ne montre plus que ce style, avec une couleur par livre et le nom posé dans la bande.

**Les six noms : tous approuvés par le directeur, le 23/12/2026 à 23 h 19 UTC.** Comment la page les lui faisait relire, si un nom change un jour : « C'est bon », ou le crayon « À corriger » et un mot. Un document par livre dans la collection `noms` (`moushaf`, `amma`, `apprendre`, `ablutions`, `priere`,
`invocations`) : `etat` = `bon` ou `corriger`, `texte` = sa correction. Une correction se fait dans `../couvertures/collection.cjs`. Titre arabe : refaire l'image. Traduction : corriger aussi `../couvertures/POUR-L-APPLICATION.md` et prévenir
la session qui tient la carte. Puis `batir.cjs`, et la page.

## Ce qui est vrai, ce qui est dessiné

| Image | Source |
| :--- | :--- |
| Les pages à lire | les lettres, le Coran en grands mots et les invocations : pages définitives de la session Supports, dans les formes choisies par le directeur (`docs/current/SUPPORTS-BIBLIOTHEQUE/images/pages/`, branche `claude/supports-vivants`), posées dans l'écran de l'essai (`outils/moushaf-essai/`). Les ablutions et la prière montrent encore les pages d'avant |
| Le jeu des lettres | vrai, pris dans la page de la session des supports avec son robot (`outils/supports-vivants/essais/robot.js`, `VUES=…`, `PARLE=1`, `deviceScaleFactor` 2) |
| La classe | vraie (`classe/lettres-enfants-*.webp` de la même page) ; les nouvelles couvertures sont posées dessus par `ecrans.cjs` |
| Le catalogue (élève, famille, enseignant ; téléphone et ordinateur) | dessiné avec les styles des maquettes validées (`docs/current/REFONTE-ESPACES/`) |
| L'écran du parent | dessiné ; les mots « Acquis » et « À renforcer », et ce que reçoit l'enseignant, viennent de `SUPPORTS-BIBLIOTHEQUE/SCENARIO-LETTRES.md` |

## Refaire

```bash
export NODE_PATH=/opt/node22/lib/node_modules
node ecrans.cjs <copie de l'application> <ecrans> <classe/lettres-enfants-prof.webp>   # les couvertures viennent de ../couvertures/images
node lire.cjs <copie de l'essai construit> <ecrans>    # y copier d'abord les pages de Supports : pages/lettres-1, amma-3, invocations-1, invocations-9 (.webp)
node ../couvertures/collection.cjs <apercus> 1 jardin toutes
python3 images.py <ecrans> <captures du jeu> <classe> <apercus> <page>/images
node batir.cjs <page>                   # page.html et les noms ; mettre DM Sans, Plus Jakarta Sans et Uthman Taha Naskh dans <page>/polices/
node voir.cjs <page> <vues>             # quatre tailles, clair et sombre, agrandir ; doit finir par « erreurs [] »
node essai-noms.cjs <page> <vues>       # approuver, corriger, panne, brouillon gardé, tout approuver
```

`livre-<livre>.webp` (240 sur 320) et `avant-`, `apres-` viennent des aperçus de `collection.cjs`. Les captures ne sont pas dans ce dépôt. Garder les noms des fichiers : la fabrique du film des parents lit ces images par leur nom (`cat-eleve-tel`, `lire-lettres`). **Un livre n'a qu'un nom** : la légende sous la couverture
est lue dans `../couvertures/collection.cjs`, jamais réécrite à la main (le 24/12, « Juz 'Amma en grands mots » portait encore « Le Coran aux grands mots » dessous).
