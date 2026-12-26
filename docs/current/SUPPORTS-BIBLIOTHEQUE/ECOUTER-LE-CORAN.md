# « Écouter » : le Coran avec la voix d'un cheikh

État : **en ligne** depuis le 26/12/2026, 12 h 42 (#1204). C'est la page que le directeur a gardée le 22/12/2026 (« Du cours à la maison ») : il touche « Écouter », le cheikh al-Minshâwî lit, chaque mot s'allume quand il le dit.

**Ce qui n'est pas prouvé** : personne ne l'a essayée sur un vrai iPhone ni un vrai Android ; aucun enseignant n'a écouté les 38 sourates d'un bout à l'autre ; les mots de la page sont en français seulement.

Directeur, 26/12/2026 : « dans les maquettes j'avais validé des versions du Coran avec voix ». Pilote, le même jour : « reprendre la page qui marche déjà, telle quelle, servie comme fichiers de l'application […] sans la réécrire ».

## Où elle est

Dans « Juz 'Amma en grands mots », la barre du bas porte **« Écouter »**, à la place où « Apprendre à lire » porte « Jouer » (en haut, sur un téléphone couché). Un toucher ouvre la page à la sourate qu'on lisait ; la flèche du haut ramène au livre, à la même page. Qui peut ouvrir le livre peut l'écouter. **En séance, rien ne change** : l'enseignant y partage les pages du livre, sans un son.

## Ce qu'on y fait

| Geste | Ce qui se passe |
|---|---|
| Écouter | Le cheikh lit le verset ; chaque mot s'allume quand il le dit |
| Toucher un mot, ou le numéro d'un verset | Le cheikh dit ce mot, ou lit ce verset |
| Répéter | Une, trois ou cinq fois, ou sans fin |
| Cacher | Les mots disparaissent, l'élève récite. Un mot lui échappe ? Il le touche |
| Lire à ma façon | La grandeur des mots, le fond, qui lit (le cheikh seul ; le cheikh puis l'élève ; avec les enfants), et si l'on s'arrête après le verset |
| Aller à | Les 38 sourates : Al-Fatiha, puis d'An-Naba' à An-Nâs ; et chaque verset de la sourate ouverte |

Aucun personnage, aucune musique, aucun point gagné. Le texte vient des pages du Coran de l'application, jamais retapé, avec sa police. Sans réseau, le texte reste et la page dit que le son n'arrive pas ; elle ne fait jamais semblant de lire.

**Un appel, une alarme, un assistant vocal ferment le son ?** La lecture s'arrête au mot où elle en est, la page dit « Le son ne s'est pas ouvert », et un toucher la reprend. Aucun mot ne s'allume sans la voix, ni dans la suite des versets, ni quand on touche un mot. Ce que la page dit passe dans la barre du haut, à la place du titre : aucun mot n'est caché.

## La voix : d'où elle vient, et le droit de s'en servir

- **Le cheikh Muhammad Siddîq al-Minshâwî, avec des enfants qui répètent** : mp3quran.net, « Rewayat Hafs A'n Assem - Educateur ». Le directeur l'a choisie le 22/12/2026.
- **Le droit** : la page « confidentialité » du site (https://www.mp3quran.net/ar/privacy, lue le 22/12/2026) dit que tous les droits sont ouverts à tous, et que tout visiteur ou développeur peut se servir de ses fichiers et de ses liens. Ce n'est pas l'avis d'un juriste. Personne ne leur a encore écrit.
- **On ne découpe pas et on ne copie pas** : les fichiers restent entiers, chez eux. La page demande le passage du verset, et le joue. Rien n'est dans ce dépôt, qui est public.
- **Une seule adresse** : la ligne `<meta name="recitation" …>`, en tête de `web/supports/coran.html`. Si le site tombe, on pose les 38 fichiers ailleurs (108 Mo), sans les modifier, et on change cette ligne. Un essai refuse qu'une seconde adresse apparaisse dans la page.
- **Un fichier qui change est refusé.** Chaque lecture a son poids, écrit dans la page. S'il n'est plus le même, les mots ne tomberaient plus juste : la page dit que le son n'arrive pas.

Ce que cela coûte : la page pèse 66 Ko sur le réseau. Al-Ikhlâs, écoutée en entier : 432 Ko. Un verset ne se redemande pas quand on le réécoute.

## Comment c'est fait

`web/supports/coran.html` est **un seul fichier, écrit par un programme**. On ne le corrige pas à la main : on corrige sa source, sur la branche `claude/supports-vivants` (`outils/supports-vivants/`), puis `node application/construire.mjs <copie de l'application>`.

L'application le montre dans un cadre (`lib/core/pages_vivantes/`), sur le site comme dans l'application Android. La page lui dit deux mots, « je suis prête » et « retour » ; l'application ne lui donne ni nom, ni compte, ni jeton, ni rien de la base. Sur l'appareil, elle garde les réglages choisis et le dernier verset : ni prénom, ni identifiant.

Elle ne dit rien pendant vingt secondes ? L'écran le dit : « Cette page n'est pas arrivée », et « Réessayer ». Le retour est là dès la première image.

Les ablutions (`JOUER-LES-ABLUTIONS.md`) et la prière (`JOUER-LA-PRIERE.md`) entrent par le même chemin, puis les autres leçons : un fichier dans `web/supports/`, et une ligne dans `LivreClasse.pageVivante`.

## Ce qui a été essayé

- Les instants de chaque mot, relus un par un sur les fichiers entiers (1 262 phrases) ; ce que le navigateur en rend, comparé à l'original sur 122 passages : cinq millièmes de seconde d'écart au plus.
- L'application construite comme en ligne, avec de vrais touchers : sept écrans, du petit téléphone à l'ordinateur, clair et sombre, élève, parent, enseignant, direction ; la flèche et le retour du navigateur ; une page lente, une page qui n'arrive pas. Une fois avec le vrai mp3quran.net.
- Le son qui se ferme en pleine lecture, de trois façons (suspendu, fermé pour de bon, muet alors que l'appareil le dit ouvert), pendant un verset, pendant la place de l'élève, et sur un mot touché : zéro mot allumé en silence, la page le dit, la voix repart au toucher. Sans la correction du 26/12, le même essai est rouge : sept mots s'allumaient sans voix (`application/son-ferme.js`, branche `claude/supports-vivants`).
- Quatorze tailles d'écran, debout et couché, avec la hauteur que l'application et le navigateur laissent vraiment (jusqu'à 260 points) : 2 705 pages composées, chaque mot entier. Un seul défaut, corrigé : sur le plus petit téléphone avec la barre du navigateur, « Page suivante » sortait de l'écran.
- Chaque mot allumé reste visible un cinquième de seconde au moins ; un seul en avait besoin (83:19, « مَا »).
- Le son dès le premier toucher, vérifié sur ce qui sort vraiment, pas sur ce qui s'affiche. Un iPhone n'ouvre le son qu'à la fin du toucher : la page l'attend, et s'il ne s'ouvre pas, elle demande de toucher encore.

Les images : `docs/current/captures/E2E/ECOUTER-LE-CORAN/`.
