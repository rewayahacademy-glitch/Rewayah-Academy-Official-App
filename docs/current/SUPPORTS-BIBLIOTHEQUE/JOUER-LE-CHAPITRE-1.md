# Les jeux du chapitre 1 d'« Apprendre à lire », et les voix

Directeur, 31/12/2026 : « une vraie stratégie de jeu ; on ne va pas rendre tout le livre un jeu, juste l'apprentissage du début ; carte blanche » ; « aucun jeu n'embarque la voix des deux personnages, tout est muet ».

**Ce qui n'est pas prouvé** : personne n'y a joué sur un vrai iPhone, un vrai iPad ni un vrai Android ; les phrases ont été relues par l'agent le 02/01/2027, pas par un enseignant ; **personne n'a écouté les voix une par une** : un second programme a relu ce qu'elles disent, pas comment elles le disent.

## La règle, en trois lignes

- La leçon apprend **à distinguer des lettres** (tout l'alphabet, celles qui se ressemblent) : on remet **les points**.
- Elle apprend **un nom** (leçon 1) : on **écoute** une vraie voix, et on touche la lettre.
- Elle apprend **un signe** (fatha, kasra, damma, allongements, soukoun, tanwin, chadda) : on **trouve le signe**, sans voix de lettre.
- Elle apprend **à lire des mots ou des phrases** : on les remet **dans l'ordre**.

Avant elles, la leçon ب ت ث avec Bilal et Khadija ouvre le chapitre (`JOUER-LES-LETTRES.md`). Depuis le 02/01/2027 au soir, ces jeux sont les niveaux d'un seul jeu, de la première lettre à la chadda : **`LE-JEU-DES-LETTRES.md`**, qui prévaut sur cette page. Le détail d'une lettre : `LES-28-LETTRES.md`.

## Écoute et touche

Trois manches de trois lettres : trois qu'on ne confond pas, trois qui se ressemblent à l'œil, trois dont les sons sont proches. La lettre se dit, on la touche ; « Réécouter » la redit. **Les vraies voix libres n'existent que pour les noms des lettres** (Rima Bitar) : on n'écoute donc que des lettres nues. Aucune syllabe n'est fabriquée.

Pas de son, ou le son coupé ? Le nom s'écrit, le jeu continue.

## Dans l'ordre

Six mots de la leçon, les plus courts d'abord. Le mot est là, pâle ; on touche ses lettres de droite à gauche, il s'allume. À la dernière manche, on le lit, il s'en va, on le refait de mémoire. Les phrases se refont toujours de mémoire, avec deux mots d'une autre phrase au milieu. À la leçon 3, ce sont les formes d'une lettre : au début, au milieu, à la fin.

Tout ce qui se joue est écrit sur les pages de la leçon : un essai l'y cherche. Aucun verset, aucune invocation. Le yâ final n'y est pas : la police du Coran l'écrit sans ses points.

## Pareil dans les trois jeux

Même décor, mêmes personnages, même début (« C'est parti »), même fin : le phare pour un enfant, une fenêtre par manche réussie sans aide ; sinon « À renforcer ». Une erreur : la lettre fait non, une phrase dit quoi regarder. Deux : on la montre. Une question manquée revient une fois. Ni chronomètre, ni points, ni classement. On sort, on revient : la partie reprend là où l'on en était, tant que l'application est ouverte (« Les points », qui dure une minute, recommence).

## Les voix de Bilal et de Khadija

- **Où** : la leçon des lettres, les ablutions, la prière, et les trois jeux. En français, et depuis le 02/01/2027 en anglais, en espagnol et en portugais, dans la langue de l'application : chacun ne télécharge que les siennes. **En arabe, ils n'ont pas de voix** : tout se lit. Une consigne mal dite par une machine apprendrait une faute ; il faut une vraie personne.
- **Ce sont celles que le directeur a gardées** le 22/12/2026 (« les voix sont bien, sont bonnes ») : Kyutai TTS 1.6B, par Kyutai (licence CC-BY 4.0, auteur cité dans l'application, « À propos de cette édition » du Coran, là où elle cite ses sources, dans le code de chaque page et ici), sur deux enregistrements libres (CC0). Les phrases qui avaient changé depuis ont été redites. **Anglais, espagnol, portugais** : Kyutai Pocket TTS, par Kyutai (CC-BY 4.0), sur des enregistrements libres (CC0) ; `voix/langues.py`. L'accent portugais est peut-être celui du Brésil : personne ne l'a vérifié à l'oreille.
- **Interdit à une voix fabriquée** : le Coran, sa traduction, une invocation, le nom d'Allah, une parole de la prière. Ces phrases se lisent en silence, et le récitateur parle. Le programme les refuse (`voix/dites.py`), et `test/core/pages_vivantes/voix_dites_test.dart` et `langues_des_pages_test.dart` les cherchent une seconde fois, autrement.
- **Toutes les phrases dites, et celles qui se taisent** : `PHRASES-DITES.md`.
- **Le micro passe toujours devant** : sur iPhone et iPad, un jeu s'entend même en mode silencieux, mais Safari refuse alors le micro. L'application rend le son avant toute demande de micro, et ni un jeu ni une leçon ne le reprend tant que la salle est ouverte (`lib/core/son_du_jeu/session_son.dart`). Toute nouvelle demande de micro passe par là.
- **Jamais deux voix ensemble** ; « Couper le son » coupe tout, en haut à droite, et le reste d'un jeu à l'autre.
- **Rien ne se télécharge avant de servir** : un fichier par âge pour une leçon ; une phrase à la fois dans les jeux. Le poids : 13,5 Mo en tout pour les neuf fichiers des leçons et les 172 petits sons des jeux en français, et environ 2 Mo par autre langue pour les jeux ; une leçon d’enfant, 0,9 à 2,4 Mo, une seule fois ; une phrase de jeu, une douzaine de Ko.

## Les fichiers

`lib/core/livres_classe/partie_lettres.dart` (ce qu'on demande, ce qui est juste), `lib/features/livres_classe/jeu_lettres.dart` (l'écran), `voix_du_jeu.dart`, `lib/core/son_du_jeu/` (le son). La règle de choix : `jeuDeLaLecon` dans `lettres_du_jeu.dart`. Refaire une voix : l'en-tête de `outils/supports-vivants/voix/dites.py`.
