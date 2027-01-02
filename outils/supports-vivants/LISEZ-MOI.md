# Les supports vivants : comment en faire un

Sayyid Bilal et Sayyida Khadija accompagnent, et c'est **l'élève qui fait** : il pose les points, passe l'eau sur les bras, guide le corps dans la prière, lit
le Coran du doigt. Quatre supports aujourd'hui : `lettres`, `ablutions`, `priere`, `coran`. Trois tons : enfant, adolescent, adulte.

Un support a **deux visages et les mêmes étapes** : la **planche**, que l'enseignant montre en classe (sans un son), et la **leçon**, que l'élève ouvre chez lui
à l'endroit exact où la classe s'est arrêtée.

- La stratégie : `docs/current/SUPPORTS-BIBLIOTHEQUE/DU-COURS-A-LA-MAISON.md`.
- Où on en est, ce que le directeur a choisi : `LECONS-VIVANTES-ETAT.md`. Ses paroles : `ORDRE-SUPPORTS-VIVANTS-2026-12-22.md`.
- Les interactions, en mots et en mesures (avant, pendant, après ; les voix ; une parole à apprendre ; le Coran en texte) : `INTERACTIONS-SUPPORTS.md`.
- Les sources religieuses, les études, le droit de se servir des voix : `REFERENCES-LECONS-VIVANTES.md` (même dossier).

## Ce qu'il y a ici

| Dossier | Rôle |
| :--- | :--- |
| `moteur/support.ts` | **Le socle de tous les supports** : les étapes, ce qu'on demande à l'élève, les objectifs (les portes), la parole à dire, la main qui montre, la fin, ce qui repart vers l'enseignant. Un support n'écrit que ses scènes. |
| `moteur/troupe.tsx`, `Presentateur.tsx`, `visages.ts` | Les deux personnages et **la régie** : jamais deux voix à la fois ; la voix en cours va jusqu'à sa virgule, puis l'autre répond. `silence()` : attendre que personne ne parle. `recueillir()` : visages calmes pendant une récitation. |
| `moteur/invocation.ts`, `paroles.ts` | **Une parole à apprendre** : écouter, répéter, par cœur. Le texte des neuf paroles, vérifié contre le document validé. |
| `moteur/voix.ts`, `sons.ts`, `recitation.ts` | Le son. `sons.ts` : les sons du lecteur, prêts en mémoire. `recitation.ts` : le cheikh lit, chaque mot s'allume quand il le dit, les enfants répètent. |
| `moteur/main.ts`, `scene.ts`, `gestes.ts` | La main qui montre ; le décor et les corps qui bougent ; les gestes communs. |
| `moteur/planche.ts`, `direct.ts`, `demo.tsx` | La planche de l'enseignant ; ce que la classe partage en direct ; la démonstration à deux rôles. |
| `moteur/studio.tsx`, `trouvees.tsx` | Le studio où le lecteur enregistre ; les vraies voix trouvées, à écouter. |
| `moteur/classe.ts` | **Les pages pour la classe**, à feuilleter aux trois tailles : sept livres, sans jeu et sans son. Ils sont composés dans `outils/supports-classe/`. |
| `moteur/illustre.ts` | Une page illustrée : un geste, un dessin, une parole. Un dessin de 1000 sur 1700, le même partout. |
| `moteur/structure.ts` | L'ouverture d'un livre illustré, l'annonce d'une partie, sa révision, la pratique complète. Les phrases sont dans `outils/supports-classe/structure-<livre>.json`. |
| `supports/classe/` | Les dessins de ces pages : `gestes.ts` (les ablutions), `figures.ts` (les postures de la prière, sans visage, en quatre versions), `moments.ts` (les dix-neuf moments des invocations). |
| `supports/<support>/` | `lecon.ts` (l'élève), `planche.ts` (l'enseignant), et ses dessins. La liste : `supports/index.ts`. |
| `supports/coran/mushaf.ts` | **Le Coran aux grands mots, seulement le texte.** Il sert aussi à la Fatiha de la prière. |
| `supports/lettres/carnet.ts` | **Ce qui se remplit pendant une leçon de lettres** : le phare (enfant), le mot du Coran (adolescent), le tableau (adulte). Le scénario : `docs/current/SUPPORTS-BIBLIOTHEQUE/SCENARIO-LETTRES.md`. |
| `lecons/<leçon>/repliques.py` | Ce qu'ils disent, scène par scène et ton par ton. Il écrit `repliques.json`. `lecons/commun` : ce qui sert partout. |
| `lecons/<leçon>/mesures.json`, `lecteur-mesures.json` | Des nombres seulement : débuts, mots, lèvres. |
| `lecons/lecteur.json` | **Les vraies voix** : d'où vient chaque son, où il commence, à qui le créditer. |
| `voix/` | La fabrication des voix, le calage du Coran (`caler_coran.py`), l'assemblage. |
| `page/` | La page que le directeur ouvre. `donnees.mjs` vérifie le Coran (38 sourates, 571 versets) et chaque mot arabe des paroles. |
| `essais/` | L'élève-robot, les deux appareils, le studio. |
| `moteur/ouverte.ts` | **Une leçon ouverte** : le cadrage, la barre des étapes, le son. La page privée et l'application s'en servent toutes les deux. |
| `application/` | **Les pages que l'application sert** : un seul fichier par page, sans aucune voix dedans (`web/supports/`). Le Coran (`coran.ts`), les leçons jouées (`lecon.ts`, un petit fichier par leçon dans `lecons/`). |

## Dans la langue de l'application (01/01 et 02/01/2027)

- La leçon s'écrit une fois, en français. Les autres langues ont leurs phrases dans `langues/<langue>.json` : `dites` (ce que disent Bilal et Khadija), `ecran` (tout le reste ; `{}` tient la place d'un nombre ou d'un nom). Elles s'écrivent dans la langue, elles ne se traduisent pas.
- `application/construire.mjs` s'arrête si une phrase dite manque, et écrit un petit fichier par page et par langue (`web/supports/langues/`) : la personne ne télécharge que le sien.
- `moteur/mots.ts` pose ces phrases. Une phrase d'écran qui manque reste en français et se note : `LANGUE=es node essais/robot.js …` la refuse.
- Les voix : `voix/langues.py` (anglais, espagnol, portugais). **Aucune voix fabriquée en arabe.** Une phrase française changée demande ses quatre phrases et ses trois voix.

## Les maquettes des pages intérieures (23/12/2026)

`maquettes/pages.ts` dessine cinq pages (le Coran, les lettres, tout l'alphabet, les voyelles, une invocation) en trois propositions, claires et sombres. `moteur/ligne.ts` remplit une ligne d'un bord à
l'autre : l'espace entre les mots, et l'allongement des liaisons, au dessin seulement ; ses règles sont écrites en tête du fichier. `node maquettes/photos.mjs <sortie>` fait les images ;
`maquettes/page.html` est la page où le directeur choisit. Quand il aura choisi, la proposition retenue passe dans `moteur/classe.ts`, et ce dossier s'en va.

## Refaire la page

```
npm ci
bash voix/ranger.sh reprendre sortie          # reprend voix et lecteur du dépôt Hugging Face PRIVÉ (supports-2026-12/page/)
node page/construire.mjs sortie               # sortie/ n'est jamais versionné
```

## L'essayer avant de la montrer

```
bash essais/tous.sh <adresse> <dossier>       # le robot fait ce que la main lui montre : s'il va au bout, la main montre juste
PARLE=1 node essais/robot.js <adresse> lettres enfant      # à vitesse normale : jamais deux voix à la fois (PARLE=2 : il tape sans arrêt)
node essais/rien-ne-se-cache.js <adresse>     # un doigt maladroit glisse les images : aucun point de lettre ne disparaît
node essais/apprendre.js <adresse>            # quarante et une situations d'élève : réécouter dix fois, bloquer sur un mot, aller au verset 5, perdre la connexion…
node essais/ecrans.js <adresse>               # sept écrans, 38 sourates, trois grandeurs : aucun mot coupé, aucun bouton hors de vue
node essais/classe.js <adresse>               # les sept livres de classe sur sept écrans (les pages de texte, les pages illustrées, et les pages de garde) : aucun mot coupé, le Coran entier, les mêmes lignes partout, et sur une page anglaise aucun mot français
node essais/structure.js <adresse>           # l'ouverture, les annonces, les révisions et la pratique des livres illustrés : rien de plus que ce qui est relu, et chaque numéro de page est le bon
node essais/traits.mjs                       # sans page : chaque mot du Mushaf entier et de nos paroles, aucun trait ailleurs qu'entre deux lettres
node essais/couverture.js <adresse>          # la page de garde de chaque livre : avancer, revenir, sauter, changer d'âge, et retrouver l'endroit
node essais/a-relire.js <adresse de la page à relire>   # répondre, changer d'avis, signaler un texte, rouvrir ; et la vérité si rien ne s'enregistre
node essais/brusque.js <adresse>             # sauts d'étape au milieu d'une phrase, son coupé, départ : aucune erreur
node essais/deux-appareils.js <adresse>       # l'enseignant sur un appareil, l'élève sur l'autre
node essais/studio.js <adresse> <dossier>     # enregistrer, découper une liste, entendre aussitôt
```

## Les pages que l'application sert

```
npm ci
node application/construire.mjs <copie de l'application> [coran] [ablutions] [priere] [lettres]   # écrit <copie>/web/supports/*.html ; s'arrête si un mot n'a pas son instant
node application/essai.js <copie> <lectures entières> <images>        # la page seule, jouée comme un élève : sept écrans, le vrai son, sans réseau
node application/justesse.js                                          # ce que le navigateur rend d'un passage, comparé à l'original (puis justesse.py)
node application/son-ferme.js <copie> <lectures entières> <paroles> <images>   # un appel pendant qu'un lecteur parle, ou pas de réseau : aucun mot ne s'allume sans sa voix, rien ne se compte, la page le dit, un toucher la fait repartir
node application/bulles.js <copie>                                      # chaque phrase de Bilal et de Khadija tient dans sa bulle, rien ne se couvre à l'écran de fin, même avec tout à renforcer, et une phrase en attente ne se dit pas dans l'étape suivante : trois âges, treize écrans (FIN=1 : la fin seulement)
APPLI=<dossier des paroles> node essais/robot.js http://127.0.0.1:8943/supports/ablutions.html ablutions enfant   # la leçon entière (application/serveur.js) ; la prière : CORAN=<lectures entières> en plus
DEBORDS=1 PARLE=1 DIM=587x375 APPLI=… node essais/robot.js …            # il regarde aussi ce qui déborde (essais/debords.js) ; couché, l'application laisse 80 points de moins en largeur à partir de 600
node page/priere-jouee.mjs <copie> <images> <sortie>                    # la page courte du directeur : geste par geste, les phrases lues dans la page construite ; de même page/ablutions-jouees.mjs
bash ../essai-comme-en-ligne/batir.sh …                               # l'application construite comme en ligne, puis jouer-voix.js et jouer-lecon.js
```

La page du Coran demande à mp3quran.net le passage d'un verset, dans le fichier entier (`moteur/passage.ts`) : rien n'est découpé, rien n'est copié. L'adresse est une ligne de `application/coran.html` (`recitation`).

Une leçon jouée (`application/lecon.ts`) est la même que sur la page privée, sans les voix de Bilal et Khadija : ce dépôt est public, aucune voix n'y entre. Ce qu'ils disent se lit (`troupe.seLit`), au
pas d'un lecteur de cet âge. Les paroles en arabe sont dites par le vrai lecteur, dans ses fichiers entiers, chez archive.org ; l'adresse est une ligne de `application/lecon.html` (`paroles`), et les instants
de chaque mot sont dans `lecons/paroles-entieres.json`, écrit par `voix/paroles_entieres.py`. Les petits bruits (`bruits.m4a`) sont fabriqués par un programme à nous, `outils/video/serie-voix/bruitages.py` : aucun enregistrement.

**Aucun mot ne s'allume sans la voix du lecteur.** Un appel, une alarme, un assistant vocal ferment le son, et la page reste à l'écran. Avant chaque phrase : `sonPret` ou `sonOuvert` ; pendant : `veiller` ;
si le son se ferme : `SonFerme`, on s'arrête là et la page dit « Le son ne s'est pas ouvert » (`moteur/voix.ts`). `lire`, qui avance en silence quand il n'y a pas de son, ne sert qu'aux personnages.

**Rien de religieux qui ne soit pas dans le texte relu par le directeur**, même juste (pilote, 26/12/2026) : les phrases de la leçon se relisent une à une contre `docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md`. Ce que
l'application écrit autrement que la voix enregistrée est dans `ecrit` (`application/construire.mjs`) ; ce que la leçon laisse au livre, dans `portee` ; une parole qui attend encore son lecteur, dans `aLire`.

**Ajouter une leçon** : son nom dans `LECONS` (`application/construire.mjs`) avec le chapitre du livre et l'étape où il l'ouvre, un fichier dans `application/lecons/`, ses paroles dans `voix/paroles_entieres.py` ; puis, dans
l'application, une ligne dans `LivreClasse.pageVivante`, et dans `sansJeu` les chapitres du livre que la leçon ne fait pas.
Les instants de chaque mot dans les fichiers entiers : `voix/coran/entiers.py` écrit `lecons/coran-entier.json`. Les fichiers entiers ne vont jamais dans ce dépôt.

## Faire les voix de Bilal et Khadija

```
export ATELIER=/un/dossier/hors/du/depot
bash voix/atelier.sh preparer <leçon>         # copie l'usine des vidéos, sans la modifier
bash voix/atelier.sh voix <leçon> 3           # trois prises par scène
bash voix/atelier.sh mesurer <leçon>          # choisit la meilleure prise, cale les mots et les lèvres
python voix/rassembler.py <support> sortie    # un fichier par ton, et mesures.json
bash voix/ranger.sh garder sortie             # tout ranger dans le dépôt privé
```

## Ajouter une vraie voix

1. **Le droit d'abord** : la page qui le dit, son adresse, la date de lecture, dans `REFERENCES-LECONS-VIVANTES.md`. Pas de droit écrit, pas de voix.
2. La source et l'extrait (début, fin) dans `lecons/lecteur.json`. Couper entre deux paroles, jamais dedans.
3. `python voix/lecteur.py <dossier des sources> sortie`, puis `sortie` se range dans le dépôt privé. Une voix prise dans une pièce qui résonne : `net` et `aigus` dans
   `lecteur.json`, et `NETTOYEUR=<deepfilter.onnx>` (`voix/nettoyer.py` dit où le prendre). Puis `python voix/caler_paroles.py sortie` : chaque mot s'allume quand il se dit.
4. Pour le Coran, chaque mot se cale sur la voix du cheikh, et **on contrôle avant de s'en servir** (un fichier « sourate 86 » était la sourate 85) :

   ```
   bash voix/coran/prendre.sh <travail> 112                 # la lecture, le texte, les durées connues, les sons entendus, qui parle quand
   python voix/caler_coran.py <travail> <travail>/texte.json <travail>/cale.json 112
   python voix/coran/controler.py <travail>                 # quatre contrôles qui ne se connaissent pas
   ```

   `voix/lecteur.py` attend ce dossier sous `<dossier des sources>/coran`. Un autre lecteur se cale de la même façon : il suffit de poser ses fichiers
   à la place. S'il n'y a pas d'enfants qui répètent, `caler_coran.py` est à adapter : il cherche chaque phrase deux fois.
5. Un enseignant l'écoute. Tant que ce n'est pas fait, on le dit.

## Les règles qui ne se discutent pas

1. **La voix de synthèse ne dit jamais l'arabe**, et jamais de voix clonée. Un son qui manque se dit : « elle n'est pas encore enregistrée ».
2. **Le Coran ne se retape pas** : il se lit dans `web/livres/madina15-*`, avec sa police, et seulement elle.
3. **Aucune voix, aucune vidéo dans ce dépôt** : il est public.
4. **On ne se moque jamais de l'élève.** Ce sont Bilal et Khadija qui se trompent. Ni note, ni classement ; à la fin : « acquis », ou « à renforcer ».
5. **Rien ne descend jusqu'à la cheville** chez un homme ; la prière se fait comme le livret du cheikh Ibn Baz la décrit ; aucune plaisanterie pendant une position
   ou une récitation ; aucun prophète, ange ou compagnon.
6. Pour un débutant, **une seule chose à la fois** : une parole par position, trois ou quatre lignes par page.
7. **Un seul son à la fois** : tout son du lecteur passe par `lecteurParle` (`moteur/voix.ts`), qui fait taire les personnages et les bruits, puis les laisse
   reprendre ; et la régie ne laisse jamais deux personnages parler ensemble. Un support n'a rien à écrire pour cela. Une remarque pour rire : `remarque()`,
   jamais `reagit()` (elle attend son tour, ou ne se dit pas).
   **Dans un temps qu'un geste peut couper, tout s'attend sur la même étape** (`f.attend(…)`) : sinon l'ancien temps continue en cachette dans le nouveau.
   **Un nom de style ne sert qu'à une chose** : `.ecoute` a servi deux fois, et la page du Coran rapetissait pendant la lecture. `essais/ecrans.js` surveille.
8. **Rien ne recouvre une lettre.** Les points de nos leçons sont ronds (`arabeRond`, `Lettre`) ; ceux du Coran restent ceux de sa police.
9. Les mots de Rewayah : compétence `mots-rewayah`. Pas de musique, pas de cloche.
