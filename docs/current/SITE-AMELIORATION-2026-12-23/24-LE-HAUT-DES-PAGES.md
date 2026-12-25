# Le haut des pages : ce qui se perdait, ce qui arrivait trop tard, ce qui sautait

25/12/2026. Trois défauts trouvés en refaisant les contrôles de vitesse et d'accessibilité, que je n'avais plus passés sur tout le site depuis l'arrivée des écrans animés.

## Ce qui n'est pas prouvé, d'abord

- Rien n'a été essayé sur un vrai téléphone. Les temps viennent d'un navigateur bridé au rythme d'un téléphone modeste sur un réseau lent.
- Aucun vrai lecteur d'écran (VoiceOver, NVDA) et aucune personne aveugle n'a essayé la page.
- La police arabe d'un iPhone n'est pas libre : je n'ai pu essayer que celle d'Android.

## Les trois défauts

1. **Sur un ordinateur, le premier écran de l'accueil disparaissait pour un lecteur d'écran** dès qu'on descendait : plus de titre principal, plus de bouton « Commencer mon inscription ». Au clavier, impossible d'y
   revenir.
2. **Au téléphone, l'accueil et Familles téléchargeaient des images que personne n'y voit** : celles de la version pour ordinateur. L'image visible, elle, était demandée en dernier.
3. **En arabe, la page sautait d'une ligne** quand la police des titres arrivait : le titre n'avait pas le même nombre de lignes avant et après.

## Ce qui bouge par rapport au site actuel

| Où | Aujourd'hui | Proposé |
| :--- | :--- | :--- |
| Accueil, sur un ordinateur, avec un lecteur d'écran ou au clavier | Le titre et les liens du premier écran disparaissent dès qu'on descend | Ils sont toujours là ; au clavier, la page remonte les montrer. À l'œil, rien ne change |
| Accueil et Familles, au téléphone | 23 Ko et 46 Ko d'images jamais vues | Aucune : la page ne demande que l'image qu'elle montre, et tout de suite |
| Familles et L'académie en arabe, au téléphone | Le titre laisse un mot ou deux sur une deuxième ligne | Une ligne, à la taille du titre de l'accueil ; tout ce qui suit remonte |
| Familles en arabe, sur une tablette debout | Le titre sur deux lignes | Une ligne |
| Accueil en arabe, sur un petit téléphone (moins de 370 points de large) | Le titre sur trois lignes | Deux, comme sur les autres téléphones, où rien ne change |
| Tous les titres arabes, pendant le chargement | Une police plus large tient la place de la vraie | La même, un peu plus petite : le titre prend tout de suite ses lignes définitives |

![Quatre hauts de page arabes, avant et après, au téléphone](captures/premier-chargement/titres-arabes.webp)

## Ce que cela donne, mesuré

Réseau lent, processeur ralenti, valeur du milieu de trois ou cinq passes. Un « saut » de plus de 0,1 est jugé gênant par Google ; une image principale doit arriver en 2,5 s.

| Page | Note | Image du haut | Saut | Poids de la première visite |
| :-- | --: | --: | --: | --: |
| Familles | 96, puis 98 | 2,72 s, puis 2,46 | 0, puis 0 | 303 Ko, puis 257 |
| Familles en arabe | 89, puis 94 | 3,09 s, puis 2,96 | 0,132, puis 0,001 | 396 Ko, puis 358 |

L'image du haut de Familles en arabe reste au-dessus de 2,5 s : la page arabe porte plus de polices, dont celle des titres (81 Ko), que sa licence interdit de réduire.

**Les écrans animés n'ont pas ralenti le site.** Même mesure, le site d'avant eux (#1111), puis celui d'aujourd'hui :

| Page | Note | Se montre | Poids de la première visite |
| :-- | --: | --: | --: |
| Accueil | 90, puis 96 | 1,07 s, puis 1,09 | 255 Ko, puis 263 |
| Accueil arabe | 90, puis 93 | 1,20 s, puis 1,25 | 359 Ko, puis 370 |
| Cours | 94, puis 100 | 1,06 s, puis 1,10 | 198 Ko, puis 223 |
| Tarifs | 96, puis 100 | 1,02 s, puis 1,06 | 139 Ko, puis 141 |
| Aide | 100, puis 99 | 1,00 s, puis 1,01 | 123 Ko, puis 126 |

## Ce qui a été vérifié

- Accessibilité : 52 pages des cinq langues, au téléphone ou sur ordinateur, aucun défaut ; puis pendant que les films jouent, où le premier défaut est apparu : corrigé dans les cinq langues.
- Le grand titre de quinze pages arabes, à seize largeurs, avec la vraie police et celle qui attend : le même nombre de lignes, sauf « Vérifier un document » sur un grand écran. Celui de onze pages, au téléphone,
  avec la police d'Android.
- Tous les films jouent et s'arrêtent comme avant ; neuf pages, cinq langues, cinq largeurs : rien ne déborde.
- Trois essais refusent l'ancienne version, un par défaut.
