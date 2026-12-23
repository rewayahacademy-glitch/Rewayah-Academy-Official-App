# La mini-série animée : le studio

Cahier : `docs/current/marque/mini-serie/ORDRE-MINI-SERIE-2026-12-22.md`. Tout est dessiné en code : aucune image toute faite, aucun personnage emprunté.

**Ce dossier est public. L'histoire ne l'est pas** : textes des épisodes, mise en scène et fin vivent dans `prive/` (jamais envoyé sur GitHub), rangé dans le dépôt
Hugging Face privé `rewayah/voix-rewayah`, sous `serie-2026-12/mini-serie/` (`ecriture/`, `studio-prive/`, `voix/`, `episodes/`). Commencer par `ecriture/DECISIONS.md`.

## Les briques

| Fichier | Ce qu'il fait |
| :--- | :--- |
| `maths.ts` | courbes, membres, et le ressort qui donne la vie au mouvement (`suivre`) |
| `tete.ts` | la tête qui tourne vraiment, les yeux, les sourcils, la bouche, le voile, les larmes |
| `mains.ts` | les mains, doigt par doigt |
| `gens.ts` | les cinq personnages en corps entier : `personnage(nom, etat, id)` ; `pose(nom, { … })` pour écrire une pose |
| `humeurs.ts` | la bibliothèque des visages (le rire qu'on avale, le regard noir…) |
| `minou.ts` | le chat de la maison, dans la marque : un corps souple qui passe d'une pose à l'autre (`entrePoses`, `marche`), de dos, pendu, en boule, dans des bras |
| `bique.ts` | la chèvre, dans la marque : une tête de face dont la mâchoire tourne (`mache`), en deux couches pour glisser ce qu'elle mange entre les dents ; debout avec son collier ; endormie |
| `vivres.ts` | ce qui se mange : riz, marmite, pain, yaourt, dattes, une assiette couverte qu'on soulève, un frigo qui s'ouvre ; `reste` vide un plat peu à peu |
| `robot.ts` | un robot aspirateur, dans la marque : deux fentes de lumière lui font un regard, son bouton est une arche (`boutonRobot` dit où appuyer, `boutonPres` le montre de tout près) |
| `salon.ts` | un salon la nuit, dans la marque : la fenêtre et son rideau qui respire, un canapé où l'on dort, un coussin, une pince à linge, un téléphone, des lunettes pliées |
| `objets.ts` | la pantoufle, la boîte, la lettre, la valise, le frigo vu de dedans, et le chat |
| `decors.ts` | la cuisine, le couloir, la table, la lampe. Après un changement : `node outils/decors.mjs` |
| `marque.ts` | **l'image retenue (23/12/2026)** : les seules couleurs de l'application, des couleurs unies, l'arche et le fil violet, un seul blanc par image ; `habille` change les habits, jamais la peau ; `enMarque` repeint tout objet étranger ; `membre` dessine un bras en très gros (manche, revers, poignet, main) ; `lisere`, `ombrePlate`, `ombrePortee` : la lumière et les ombres, plates ; `troisPoints` : le fil, signe de la série ; la pantoufle. **Derrière un visage, `ombre`, `nuit` ou `encre` ; jamais `accent` ni `violet`** (même clarté que la peau) ; `paume` montre le creux de la main, pour une main qui demande |
| `lumiere.ts` | la lumière du soir, de la nuit, du jour, posée d'un coup sur le décor et les gens |
| `jeu.ts` | `acteur(nom, cles, duree, parole, debut)` : des poses datées, le reste vient tout seul (élan, rebond, tissu en retard, marche, rire, sanglot). `dort`, `sansLunettes` ; `rondes` : les lunettes rondes de maman sur un autre nez, quand quelqu'un l'imite. Une main droite levée s'écrit 270, pas −90 : sinon elle tourne par le bas |
| `plan.tsx` | un plan de cinéma : caméra, décor, lumière, premier plan flou |
| `moteur.tsx`, `outils/moteur.mjs` | notre moteur d'images, sans Remotion (droits : `MOTEUR.md`) |
| `compatible.tsx`, `outils/courte.mjs` | les vidéos courtes avec ce même moteur, sans changer leurs fichiers (`MOTEUR.md`) |
| `mise.ts` | de quoi monter une scène vite : places, table, valise, gros plans d'objets, « z » du ronflement |
| `episode.ts` | la fiche d'un épisode (plans, répliques, bruits) : l'image et le son lisent la même. `comme` : dans la scène, qui bouge les lèvres sur la voix du narrateur |
| `sousTitres.tsx` | français et anglais, titre de la série, signature |
| `duo.tsx` | **le format retenu par le directeur** : deux narrateurs en grand, la scène dans une fenêtre au-dessus (`Fenetre`), une bulle par personne où le mot entendu s'allume (`Bulles`), une caméra qui va de l'un à l'autre (`cameraDuo`) |
| `cachette.ts` | le décor des narrateurs : par terre, sous une table, la nuit, une lampe de poche entre eux. `bois(u, v)` place un point sur le dessous de la table, `genoux` assied quelqu'un en tailleur ; `tableDehors` et `lueurDehors` montrent la même table vue de la cuisine, la nappe allumée et leurs deux ombres ; `nappeDevant` est la même toile qui se lève : c'est la porte d'entrée de chaque épisode |
| `carnet.ts` | le passé : du papier de patron, un trait de crayon qui tremble et se trace tout seul. Dès qu'on voit ce papier, on sait qu'on est en arrière |
| `portraits.tsx` | chacun en quatre secondes, avec le geste qui dit qui il est |

## Faire un épisode

1. Écrire `prive/epNN.json` (plans, répliques, durées devinées) et `prive/epNN.tsx` (la mise en scène). Regarder : `node src/serie-animee/outils/planche.mjs epNN planche.png "0,1.5,3" 270 12`.
2. Les voix, **sans aucun rendu en même temps**. Khadija et Bilal : `serie-voix/dialogue.py`. Les autres : `serie-voix/voix_decrite.py`, toutes les répliques d'une personne d'un seul souffle.
   Puis `outils/decouper.py` (une voix par réplique), `outils/caler.py` (chaque mot, les lèvres). Caler les durées des plans sur les vraies voix.
   **Écouter à la machine** : `outils/oreille.py prise.wav …` dit les mots, la durée et la hauteur de chaque prise (deux voix qui échangent une réplique se voient à la hauteur). Il ne juge ni le ton ni l'émotion : c'est une oreille humaine qui le fait.
   **Écouter son par son, avant de choisir une prise** : `outils/oreille_sons.py "La phrase." prise1.wav prise2.wav …`. `oreille.py` corrige de lui-même une faute de prononciation et ne la signale pas ; celui-ci écrit les sons entendus par **deux machines** et classe les prises. **Un défaut n'en est un que si les deux l'entendent** : une seule se trompe, et fait refaire des voix justes. À faire pour toutes les phrases, et d'abord pour l'adresse et pour les mots qui s'écrivent pareil et se lisent de deux façons (rient, content, fils, est) : pour ceux-là, écrire à la voix ce qu'elle doit dire (« rit »), et garder la bonne orthographe à l'écran. Un mot mal dit à chaque prise se corrige de la même façon, en écrivant le son : « plu zun » pour « plus un », « disse » pour « dix ». Le film fini se relit avec `serie-voix/prononciation.py` (branche des vidéos courtes), qui se tait sur le français parlé normal.
   **Regarder la hauteur mot à mot** : `outils/contour.py prise.wav …`. Il arrive que la machine donne la moitié d'une réplique à l'autre voix ; les mots restent justes, seule la hauteur le montre. Une réplique trop étirée : `outils/resserre.py 0.2 voix.wav` raccourcit les silences de l'intérieur, sans toucher à la voix. Un mot rare avalé : le demander après une phrase qui l'annonce, puis couper.
   **La voix d'une machine** : `outils/voix_machine.py "Le texte." sortie.wav`. Elle est calculée par eSpeak NG (logiciel libre, GPL 3), elle n'imite personne ; à installer une fois : `apt-get install espeak-ng`.
3. Les bruits : `outils/bruits_vrais.py` (enregistrements du domaine public), posés dans la fiche ; `outils/melange.py` fait tout le son.
   **Avant tout calcul complet, un brouillon** : `node src/serie-animee/outils/brouillon.mjs <épisode> <début> <durée> brouillon.mp4 [son.wav]`. Dix secondes d'animation en dix secondes de calcul, avec une planche d'images à côté.
   **Avant de montrer une image fixe, la faire lire sans un mot** par quelqu'un qui ne sait rien ; à défaut, `outils/oeil_machine.py "question" image.png` (un petit modèle ouvert, sur la machine, rien ne sort). Ce qu'il ne comprend pas mérite un autre dessin ; ce qu'il comprend ne remplace pas un humain.
4. Rendre : `outils/rendre.sh <épisode> <voix coupées> <dossier> tout`, puis un seul plan à la fois (`… plan1,plan2`) ou le son seul (`… son`). Contrôler : `outils/sauts.py film fiche` (les à-coups au milieu d'un plan), `outils/oreille.py` sur le son du film (chaque mot s'entend dans le mélange), puis regarder tout le film, quatre images par seconde. **Deux narrateurs, une femme et un homme : mesurer l'écart entre leurs bras et leurs mains sur chaque image**, l'œil ne le voit pas. Un agent qui n'a rien lu regarde. Ranger dans le dépôt privé.

## Règles qui comptent

Une seule lumière pour toute l'image. Les yeux partent avant la tête, la tête avant le corps. Une pose se tient. On ne coupe personne au bord de l'image. Le Coran est en haut, dans son étui, personne ne
joue à côté. Aucun sous-titre par-dessus l'objet qu'on doit voir. On montre où l'on est avant de se serrer sur les visages (sans la vue de dehors, un inconnu a cru
qu'ils étaient assis derrière la table). Les mains d'une femme ne passent pas devant un homme, même son frère ; leurs manches non plus : un vide se voit toujours entre eux. Quelqu'un d'assis montre ses genoux et ses pieds, sinon on le croit debout. Aucun mot qui a deux sens avec un objet de la
scène : c'est toujours le mauvais que le spectateur entend. Un dessin du passé au trait seul « fait tutoriel » : lui donner ses couleurs et son décor. Les larmes coulent une ou deux fois par soir, jamais sur un rire. Ce qu'on entend d'important se voit aussi : beaucoup regardent sans le son.
