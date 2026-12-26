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

Les pages d'avant sont toutes là, dans leur ordre, et **aucun de leurs mots ne change**. Leur numéro change ; leurs tailles aussi, pour une autre raison, dite juste après.

## Ce qui change d'un âge à l'autre

Directeur, 24/12/2026 : « quand tu cliques entre les différents types d'affichage, rien ne change sur l'écran. » La session des supports a refait toutes les pages de ces trois livres pour cela, le même jour (commit `42068995e` de la branche `claude/supports-vivants`, PR #1056). Le pilote a tranché : **une seule version, livrée ici**. Son travail est repris tel quel, et les pages neuves suivent la même règle.

| | Enfants | Adolescents | Adultes |
| :--- | :--- | :--- | :--- |
| Les mots arabes, les titres, les phrases | les plus grands | un cran de moins | encore un cran de moins |
| Le dessin | prend la place qui reste, au moins un cinquième de la page | plus grand | le plus grand |
| La personne dessinée | un enfant | un adolescent | un adulte |

- **À chaque âge, les mêmes pages, dans le même ordre** : le lecteur garde le numéro de la page quand on change d'âge.
- **Aucun mot ne change**, sauf « tu », dit à l'enfant, qui devient « vous ». Deux étapes de la pratique lui demandent aussi d'être avec un de ses parents.
- Dans une page neuve, ce qui s'adresse à l'enseignant garde la même taille à tous les âges : c'est lui qui le lit.
- Quand une page d'enfant est trop pleine, c'est l'annonce de la partie suivante qui rapetisse d'abord, jamais la parole en dessous de celle des adolescents.
- Preuves : sans le plan d'un livre, le moteur donne ses pages à elle, octet pour octet (dix-huit fichiers comparés) ; avec le plan, page par page, seul le numéro change ; et un contrôle refuse une page neuve dont les mots ne grandissent pas d'un âge à l'autre.
- `test/core/livres_classe/pages_par_age_test.dart` relit les fichiers servis : les mêmes pages, les mêmes mots, et sur chacune, dès la première, un titre, une parole et une phrase plus grands pour les plus petits. Il vient de la session des supports (#1128). Il prend un livre dès que ses pages sont refaites, c'est-à-dire dès qu'il est dans `pagesDAvant` ; les livres pas encore refaits ont leurs pages du 23/12.

## Quatre règles, tenues par un contrôle

1. **Un dessin se mélange, une parole jamais.** Dans une révision, les gestes sont dans le désordre ; une parole de la prière ou une invocation est entière et à sa place, ou bien cachée (« ? »), et l'élève la dit. Aucune n'est coupée, remplacée ni mise à côté d'une fausse.
2. **Rien de religieux en plus.** Une consigne ou une question ne dit que ce que dit déjà une page du livre. Les paroles et les dessins sont pris dans `illustres.json`, par leur nom ou leur rang ; le plan ne les recopie pas.
3. **Tout se fait à voix haute ou avec le corps.** Aucune case à cocher, rien à écrire, rien qui ressemble à un bouton.
4. **« Tu » aux enfants, « vous » aux autres et à l'enseignant**, comme dans le reste du livre.

`outils/supports-vivants/essais/structure.js` les vérifie sur les pages dessinées. Seize fautes faites exprès (une page oubliée, une parole changée de place, un mauvais numéro, les mêmes tailles à tous les âges…) : il les refuse toutes.

## Où cela s'écrit

- **Le plan d'un livre** : `outils/supports-classe/structure-<livre>.json`, écrit à la main, en français et en anglais (l'anglais est écrit, pas traduit ; il n'est pas servi tant qu'il n'est pas relu). `illustres.json`, les dessins et les textes relus ne sont pas touchés.
- **Le dessin de ces pages** : `outils/supports-vivants/moteur/structure.ts`. Sans fichier de plan, un livre sort comme si ce moteur n'existait pas.
- **La relecture du directeur** : `outils/supports-vivants/page/ajout-<livre>/AJOUT.md` dit ce qu'il y a à confirmer et, pour chaque phrase qui parle de religion, la page du livre qui le dit déjà et sa source. La session des supports le met sur sa page de relecture, dont elle est le seul auteur.
- **Pour changer une phrase** : corriger le plan, puis refaire les pages (`outils/supports-classe/LISEZ-MOI.md`). Le contrôle refuse une page qui déborde ou un texte trop petit.

## Une place gardée dans le livre

Un livre illustré gagne des pages : la page 5 d'hier n'est plus la page 5. Rien n'est effacé, aucune migration, et le lecteur s'ouvre sans erreur. **Mais tant que le lecteur ne lit pas la nouvelle table, il rouvre le livre quelques pages plus tôt que l'endroit où l'on s'était arrêté**, jamais plus loin.

La table est prête : `pagesDAvant`, à côté du catalogue (`lib/core/livres_classe/catalogue_classe.g.dart`), écrite par `outils/supports-classe/pages-davant.js`. Pour chaque livre changé : les empreintes des anciens fichiers, et la page d'aujourd'hui pour chaque page d'avant. Il reste une petite ligne au lecteur, dans un autre lot (il n'est pas touché ici) :

| Ce que l'appareil ou la classe a gardé | Ce que fait le lecteur aujourd'hui | Ce qu'il doit faire |
| :--- | :--- | :--- |
| Une place **avec** l'empreinte d'un ancien fichier (`…@e358d53f`) | Il cherche le même rang dans la table du livre : ce n'est plus la même leçon | Si l'empreinte est dans `empreintes` : ouvrir `pages[page - 1]` |
| Une place **sans** empreinte (gardée le 24/12 au matin, avant la PR #1098) | Il croit que les pages n'ont pas changé (`PlaceLivre.memesPages`) | La même table : ce raccourci n'est plus vrai pour un livre de `pagesDAvant` |
| La page retenue par une classe (`version` finit par les quatre premiers signes d'une ancienne empreinte) | Il rouvre le même numéro (`livres_en_salle.dart`) | La même table |

**La règle de stabilité.** « Une fois une édition publiée, une page et une ligne ne changent plus jamais de numéro » (`docs/current/pedagogie/CONTENUS-ATTENDUS.md`). Ces trois livres étaient en ligne depuis le matin du 24/12 seulement, et le directeur a demandé de les refaire le jour même : leurs numéros changent une fois. La table est là pour que personne n'y perde sa place.

`test/core/livres_classe/pages_d_avant_test.dart` prouve la table : chaque ancienne page se retrouve bien là où elle le dit, dans les six fichiers de chaque livre, avec et sans lecture sous l'arabe ; et aucun fichier servi aujourd'hui ne peut être pris pour un ancien.

## Si plusieurs branches des livres entrent

- Les trois livres partagent les mêmes premiers commits de moteur : ils se fusionnent dans n'importe quel ordre. Essayé à l'avance, les trois avec `main` : un seul conflit, la table à la fin du catalogue. Une commande le règle, lancée sur le fichier tel que Git le laisse : `node outils/supports-classe/pages-davant.js lib/core/livres_classe/catalogue_classe.g.dart && dart format lib/core/livres_classe/catalogue_classe.g.dart`.
- **La session des supports ne livre pas ces trois livres de son côté** (pilote, 24/12). Si ses dessins ou ses paroles changent encore, les six fichiers du livre se refont ici.
- **Les fichiers générés ne se fusionnent jamais à la main** (`web/livres/classe-*`, le catalogue) : la seconde branche à entrer refait les siens, puis `pages-davant.js`.
- Le catalogue entier ne se refait pas depuis ces branches : seules les fiches du livre changé en viennent, copiées mot pour mot du fichier que le programme écrit.

## Un détail pour les autres livres

L'application dessine les titres un peu plus étroits que ne le croyait le moteur des pages : un titre posé à gauche commençait un peu trop à droite. La session des supports l'a corrigé ; la correction est reprise ici, donc ces trois livres sont justes. Les livres de lecture et Juz 'Amma le seront le jour où leurs pages seront refaites : quelques points d'écart, aucun mot.
