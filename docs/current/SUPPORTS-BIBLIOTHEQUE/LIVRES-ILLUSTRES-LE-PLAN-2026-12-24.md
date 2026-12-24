# Les livres illustrés : une ouverture, des parties, des révisions, une pratique

24 décembre 2026. Vaut pour « Les ablutions », « La prière » et « Les invocations quotidiennes » : une PR en brouillon par livre, sur le même moteur. **Personne n'a encore essayé ces pages sur un vrai téléphone, et aucun enseignant ne les a relues.**

Directeur, 24/12/2026 : « annonce les chapitres […]. Donne une page de début qui annonce, qui montre, qui résume, qui donne des consignes à l'élève et à l'enseignant, bien joli. Et à la fin de chaque chapitre, il y a des révisions. […] et il refait les autres livres. »
Pilote, le même jour : « Aucun mot relu par le directeur ne change ; aucun texte transmis n'est ajouté ni inventé dans ce lot. »

## Ce qu'un livre illustré a en plus

| Page | Ce qu'on y trouve |
| :--- | :--- |
| « Avant de commencer » | Les parties du livre, chacune avec son dessin et sa page ; trois consignes à l'élève, trois à l'enseignant |
| L'annonce d'une partie | Son nom, ce qu'on y apprend en deux ou trois lignes, le nombre de pages, une consigne à l'élève, une à l'enseignant |
| La révision d'une partie | Les mêmes gestes, dans le désordre, ou les mêmes paroles, dont une est cachée ; une à trois questions ; les pages où vérifier ; en bas, la partie qui vient |
| « La pratique complète » | Tout le livre en une page de dessins, à faire trois fois : avec la page, livre fermé, puis chez soi ou dans la journée |

Les pages d'avant sont toutes là, dans leur ordre. Comparées une à une, trait pour trait et mot pour mot, dans les six fichiers de chaque livre : seul le numéro de la page change.

## Quatre règles, tenues par un contrôle

1. **Un dessin se mélange, une parole jamais.** Dans une révision, les gestes sont dans le désordre ; une parole de la prière ou une invocation est entière et à sa place, ou bien cachée (« ? »), et l'élève la dit. Aucune n'est coupée, remplacée ni mise à côté d'une fausse.
2. **Rien de religieux en plus.** Une consigne ou une question ne dit que ce que dit déjà une page du livre. Les paroles et les dessins sont pris dans `illustres.json`, par leur nom ou leur rang ; le plan ne les recopie pas.
3. **Tout se fait à voix haute ou avec le corps.** Aucune case à cocher, rien à écrire, rien qui ressemble à un bouton.
4. **« Tu » aux enfants, « vous » aux autres et à l'enseignant**, comme dans le reste du livre.

`outils/supports-vivants/essais/structure.js` les vérifie sur les pages dessinées. Quatorze fautes faites exprès (une page oubliée, une parole changée de place, un mauvais numéro…) : il les refuse toutes.

## Où cela s'écrit

- **Le plan d'un livre** : `outils/supports-classe/structure-<livre>.json`, écrit à la main, en français et en anglais (l'anglais est écrit, pas traduit ; il n'est pas servi tant qu'il n'est pas relu). `illustres.json`, les dessins et les textes relus ne sont pas touchés.
- **Le dessin de ces pages** : `outils/supports-vivants/moteur/structure.ts`. Sans fichier de plan, un livre sort exactement comme avant, au caractère près.
- **Pour changer une phrase** : corriger le plan, puis refaire les pages (`outils/supports-classe/LISEZ-MOI.md`). Le contrôle refuse une page qui déborde ou un texte trop petit.

## Une place gardée dans le livre

Un livre illustré gagne des pages : la page 5 d'hier n'est plus la page 5. Rien n'est effacé, aucune migration, et le lecteur s'ouvre sans erreur. **Mais tant que le lecteur ne lit pas la nouvelle table, il rouvre le livre quelques pages plus tôt que l'endroit où l'on s'était arrêté**, jamais plus loin.

La table est prête : `pagesDAvant`, à côté du catalogue (`lib/core/livres_classe/catalogue_classe.g.dart`), écrite par `outils/supports-classe/pages-davant.js`. Pour chaque livre changé : les empreintes des anciens fichiers, et la page d'aujourd'hui pour chaque page d'avant. Il reste une petite ligne au lecteur, dans un autre lot (il n'est pas touché ici) :

| Ce que l'appareil ou la classe a gardé | Ce que fait le lecteur aujourd'hui | Ce qu'il doit faire |
| :--- | :--- | :--- |
| Une place **avec** l'empreinte d'un ancien fichier (`…@e358d53f`) | Il cherche le même rang dans la table du livre : ce n'est plus la même leçon | Si l'empreinte est dans `empreintes` : ouvrir `pages[page - 1]` |
| Une place **sans** empreinte (gardée le 24/12 au matin, avant la PR #1098) | Il croit que les pages n'ont pas changé (`PlaceLivre.memesPages`) | La même table : ce raccourci n'est plus vrai pour un livre de `pagesDAvant` |
| La page retenue par une classe (`version` finit par les quatre premiers signes d'une ancienne empreinte) | Il rouvre le même numéro (`livres_en_salle.dart`) | La même table |

`test/core/livres_classe/pages_d_avant_test.dart` prouve la table : chaque ancienne page se retrouve bien là où elle le dit, dans les six fichiers de chaque livre, avec et sans lecture sous l'arabe ; et aucun fichier servi aujourd'hui ne peut être pris pour un ancien.

## Si plusieurs branches des livres entrent

- Les trois livres partagent le même premier commit de moteur : ils se fusionnent dans n'importe quel ordre.
- **Les fichiers générés ne se fusionnent jamais à la main** (`web/livres/classe-*`, le catalogue) : la seconde branche à entrer refait les siens, puis `pages-davant.js`.
- Le catalogue entier ne se refait pas depuis ces branches : seules les fiches du livre changé en viennent, copiées mot pour mot du fichier que le programme écrit.

## Un détail vu en passant, laissé tel quel

L'application dessine les titres un peu plus étroits que ne le croit le moteur des pages. Un titre posé à gauche commence donc un peu trop à droite, dans tous les livres. Les pages ajoutées ici sont mesurées comme l'application les dessine ; les anciennes ne bougent pas, sinon chaque page de chaque livre changerait d'empreinte. À reprendre le jour où tout se refait.
