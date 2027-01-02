# Le jeu des lettres : un jeu à part, avec ses niveaux

Directeur, 02/01/2027, 18 h 01 : « le jeu, il est à part […] sa propre entrée sur le catalogue, comme avec tous les autres jeux aussi […] avec la miniature qui est adaptée » ; « tu finis une leçon […] on te propose de passer automatiquement ou bien de reprendre » ; « l'écran n'affiche pas lam jim » ; « d'abord les lettres qui n'ont pas d'accent […] ensuite […] fatha […] dhamma, kasra, sukun, shadda et le tanwin » ; « l'intéressé peut choisir la partie jouée […] bloquer les parties suivantes » ; « je veux un vrai jeu ».

**Ce qui n'est pas prouvé** : personne n'y a joué sur un vrai téléphone, ni avec un enfant. **Ce qui manque** : la voix d'un vrai lecteur du Coran (plus bas).

## Où on y entre

- **Bibliothèque, étagère « Jeux »** : le jeu des lettres, la leçon des lettres, le jeu des ablutions, le jeu de la prière. Chacun a sa miniature, une vraie scène du jeu, sans un mot. Un jeu se montre à qui a le livre dont il vient. La direction les a au-dessus de son catalogue.
- **« Jouer », dans le livre** : un raccourci. Il ouvre les niveaux, sur le premier de la leçon ouverte ; il ne prétend pas jouer la page.
- Écouter le Coran n'est pas un jeu : cela reste dans son livre.

## L'ordre (102 niveaux)

| Monde | On y apprend |
|---|---|
| Les lettres | Chaque lettre seule, son nom, son tracé, ses formes ; puis celles qui se ressemblent. Aucun petit signe à l'écran |
| La fatha, la kasra, la damma | Trouver le signe, puis écrire des mots, puis des phrases |
| Les allongements | L'alif, le ya, le waw |
| Le soukoun, le tanwin, la chadda | Le signe, puis ses mots |

Deux écarts avec l'ordre dicté, **pour que le jeu n'emploie jamais un signe pas encore appris** : la kasra vient avant la damma, et le tanwin avant la chadda, comme dans le livre « Apprendre à lire », dont les mots de chaque leçon ne contiennent que des signes déjà vus. L'ordre se change dans un seul tableau (`_lecons`, `lib/core/livres_classe/niveaux_du_jeu.dart`), à condition de refaire les mots des leçons.

## Ce qui s'ouvre, ce qui suit

- L'élève : un niveau s'ouvre quand le précédent est fini. L'enseignant, le parent et la direction : tout est ouvert.
- Un niveau fini sans faute passe seul au suivant, après quelques secondes ; toucher l'écran arrête le passage. « Rejouer » est à côté. S'il reste quelque chose à revoir, rien ne part seul.
- Fermer un niveau ramène aux niveaux, jamais à la première page.
- La progression reste sur l'appareil, par élève.

## Ce qui se dit est ce qui s'affiche

La voix ne connaît que le nom des lettres. Elle ne parle donc que devant une lettre nue. Une lettre qui porte un signe ne se fait pas entendre tant qu'aucun lecteur ne l'a enregistrée avec ce signe : Khadija demande le signe, l'élève le trouve. Un contrôle le vérifie à chaque niveau (`test/core/livres_classe/niveaux_du_jeu_test.dart`).

## La voix des lettres

La voix actuelle (Rima Bitar, archive.org, domaine public) dit les noms des lettres ; ce n'est pas une lectrice du Coran. Aucun enregistrement de tajwid cherché (archive.org, Hugging Face, YouTube) ne réunit un lecteur reconnu, toutes les lettres et un droit d'usage écrit. Une vidéo YouTube ne se copie pas sans l'accord de son auteur.

La liste à faire lire par un lecteur ou une lectrice avec ijâza est prête : 388 sons en 14 listes, une demi-heure (fichier « lettres-a-enregistrer.pdf », remis au directeur). Une fois les fichiers reçus : les découper, les ranger avec les voix du jeu, et rendre le jeu d'écoute aux niveaux des voyelles.
