# « Jouer » : les ablutions avec Bilal et Khadija

État : **en ligne** depuis le 26/12/2026, 12 h 42 (#1204). C'est la leçon de la page « Du cours à la maison » (directeur, 22/12/2026 : « j'aime bien l'idée. Il faut juste pousser à fond […] j'aime aussi l'interaction entre les deux frères »).

**Ce qui n'est pas prouvé** : personne ne l'a essayée sur un vrai iPhone ni un vrai Android ; aucun enseignant ne l'a jouée d'un bout à l'autre ; les phrases sont en français seulement ; Bilal et Khadija parlent depuis le 31/12/2026 (`JOUER-LE-CHAPITRE-1.md`).

Directeur, 26/12/2026 : « pour le jeu, il y en a combien au juste ? je pensais qu'il y en avait beaucoup ». Pilote, le même jour : « b) les ablutions […] reprendre la page qui marche déjà, telle quelle ».

## Où elle est

Dans « Les ablutions », la barre du bas porte **« Jouer »**, sur chaque page (en haut, sur un téléphone couché). Un toucher ouvre la leçon **au geste qu'on lisait** : sur « Les bras », on commence par les bras. Sur l'annonce d'une partie ou sa révision, au premier geste de cette partie. La flèche du haut ramène au livre, à la même page. Qui peut ouvrir le livre peut jouer. En séance, l'enseignant partage les pages du livre ; cette leçon jouée ne se montre pas encore à la classe (les jeux de lettres, oui, depuis le 02/01/2027 : « Montrer le jeu »).

## Ce qu'on y fait

Neuf étapes, dans l'ordre du livre : l'intention, les mains, la bouche et le nez, le visage, les bras, la tête et les oreilles, les pieds, la parole de la fin, puis tout remettre dans l'ordre. Chaque geste se fait du doigt : on ouvre l'eau, on frotte, on compte les fois, on cherche l'endroit resté sec.

| Âge | Ce que l'élève fait |
|---|---|
| 6 à 13 ans | Il lave Bilal, et l'aide à ne rien oublier |
| 14 à 17 ans | Bilal dit ne jamais se tromper ; il cherche ses erreurs |
| Adultes | Geste après geste, avec ce que chaque geste demande |

**Pas encore de version pour les filles et les femmes** : dans le livre, les dessins changent ; ici, c'est toujours Bilal qu'on lave.

« Les paroles » s'ouvrent aussi toutes seules, dès la première image : écouter, répéter avec le lecteur, réciter de mémoire. Aucun point gagné, aucun classement, aucune musique. Une erreur se reprend, sans reproche.

**Rien de religieux qui ne soit pas dans le texte relu** (`docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md`, partie 1 ; règle du pilote, 26/12/2026). La phrase d'avant (« Avant, on enlève… ») est celle du livre, au mot près : un essai le vérifie. Retiré pour cela : « On ne gaspille pas l'eau », « Toujours la droite en premier », « Quatre gestes sont dans un seul verset du Coran », « Pas quatre », « cinq fois par jour ». Corrigé avec ses mots : « jusqu'au bas des cheveux » (la leçon disait « jusqu'à la nuque » ; sur le dessin, l'eau s'arrête là et le cou reste sec), « chevilles comprises », et la main droite pour aspirer l'eau par le nez, la gauche pour la rejeter.

**Un point attend le directeur** : la leçon fait trois fois la bouche, puis trois fois le nez. Le texte dit « trois fois », sans dire si l'on finit la bouche avant le nez ou si l'on fait les deux à chaque fois. Sa page : https://claude.ai/artifact/D6zmk7n278EFjL2cFXF1RJ.

## Ce qui s'entend

- **Les trois paroles en arabe sont dites par un vrai lecteur**, Hamad ad-Durayhim, qui lit Hisn al-Muslim : https://archive.org/details/mp3-smart-muzakir, publié dans le domaine public (fiche lue le 22/12/2026). La page prend ses fichiers chez eux, entiers, sans les copier ni les découper ; chaque mot s'allume quand il le dit. **Jamais une voix de synthèse pour l'arabe.**
- **Une seule adresse** : la ligne `<meta name="paroles" …>`, en tête de `web/supports/ablutions.html`. Si le site tombe, on pose les trois fichiers ailleurs (un demi-mégaoctet), sans les modifier, et on change cette ligne.
- **Pas de réseau, ou un fichier qui a changé ?** La carte dit « Le son n'arrive pas », garde son bouton, et **ne compte rien** : ni « Écouter », ni « Répéter », ni « Vérifier ». Le réseau revient : un seul toucher suffit, la page va chercher la voix et la dit.
- **Un appel, une alarme ferment le son ?** La parole s'arrête au mot où elle en est, la carte dit « Le son ne s'est pas ouvert » et quel bouton toucher. Aucun mot ne s'allume sans la voix du lecteur.
- **L'eau, les touchers** : de petits bruits faits par nous, dans la page. Le haut-parleur, en haut, coupe tout.
- **Les voix de Bilal et Khadija** : en français depuis le 31/12/2026, en anglais, espagnol et portugais depuis le 02/01/2027, aucune en arabe (`JOUER-LE-CHAPITRE-1.md`) ; la phrase où ils annoncent la première parole se lit en silence, une voix fabriquée ne la dit pas.

« Lâ ilâha illa-llâh » reste toujours sur une seule ligne : la négation ne se sépare pas de ce qui la suit.

Ce que cela coûte : la page pèse 117 Ko sur le réseau ; les trois paroles, un demi-mégaoctet.

## Comment c'est fait

`web/supports/ablutions.html` est **un seul fichier, écrit par un programme**, comme celui du Coran (`ECOUTER-LE-CORAN.md`). On ne le corrige pas à la main : on corrige sa source, sur la branche `claude/supports-vivants` (`outils/supports-vivants/`), puis `node application/construire.mjs <copie de l'application> ablutions`.

L'application lui dit l'âge choisi et le geste qu'on lisait ; ni nom, ni compte, ni jeton. La page ne garde rien et n'envoie rien : la progression n'est pas encore enregistrée.

## Ce qui a été essayé

- Un robot joue la leçon entière aux trois âges, avec de vrais touchers, sur cinq écrans ; puis, à vitesse normale, à l'intérieur de l'application construite comme en ligne : six minutes et demie pour un enfant, aucune erreur, et « Terminer » ramène au livre.
- L'application construite comme en ligne : sept écrans, du petit téléphone à l'ordinateur, clair et sombre, élève, parent, enseignant, direction ; la page tournée jusqu'à « Les bras », la flèche et le retour du navigateur, une page lente. Les trois paroles, une fois, avec le vrai archive.org : chacune s'entend en entier, mot après mot.
- **Chaque texte à sa place**, à treize tailles d'écran, debout et couché, avec la largeur et la hauteur que l'application laisse vraiment : aucune phrase ne sort de sa bulle, aucun bouton ne couvre un texte, l'écran de fin compris. Trouvé et corrigé ainsi le 26/12 : sur un petit téléphone, et sur tout téléphone couché, les boutons de la fin couvraient « À refaire demain, trois minutes » (`application/bulles.js`, `essais/debords.js`).
- L'écran de fin **au pire cas**, tous les gestes et toutes les paroles à renforcer : la version mise en ligne avec #1204 passait encore sous les boutons (relecteur, 26/12). Avec #1205, la liste se raccourcit d'elle-même (« et 3 autres »), et recommence quand on tourne le téléphone.
- Le son qui se ferme pendant une parole, pendant la place de l'élève, et sur un mot touché : zéro mot allumé en silence, et la voix repart au toucher (le même essai que pour le Coran, `application/son-ferme.js`).
- Sans réseau, sur « Écouter », « Répéter » et « Par cœur » : rien ne se compte, aucun mot ne s'allume ; puis le réseau revient, un seul toucher, la voix part. Sur la page d'avant, le même essai est rouge six fois sur six.
- Les phrases de Bilal et de Khadija et chaque consigne, relues une à une contre le texte validé, aux trois âges.
- Les mots de chaque parole, recalés sur les fichiers entiers : deux centièmes de seconde d'écart au plus avec le premier calage.

Les images : `docs/current/captures/E2E/JOUER-LES-ABLUTIONS/`.
