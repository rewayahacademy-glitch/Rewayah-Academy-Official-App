# Deuxième série de vidéos (22/12/2026) : règles de fabrication

À lire en entier avant de toucher à un fichier de ce dossier. Demande du directeur, 22/12/2026 : « plus de fluidité, plus de
professionnalisme et aussi le son », des sujets « profonds » mais simples, un dialogue entre les deux présentateurs.

## Où sont les choses

| Quoi | Où |
| :--- | :--- |
| Textes (voix, sous-titres français, sous-titres anglais), source unique | `textes/<video>.json` |
| Mesures des voix (mots, lèvres, force) | `mesures/<video>.json`, écrit par `outils/video/serie-voix/caler2.py` |
| Types communs | `types.ts` |
| Moteur : temps, sous-titres, cadres, caméra, fin | `moteur2.tsx` |
| Les deux présentateurs | `../../composants/Presentateur.tsx` |
| Illustrations d'une vidéo | `scenes/<video>.tsx` |
| Bruitages | `public/audio/bruits/*.wav` (jamais versionné), fabriqués par `outils/video/serie-voix/bruitages.py` |

## Ce qui ne change pas (décidé par le directeur, ne pas rediscuter)

- Fond violet plein `#8652E6`, sol `#4E2983` à partir de y = 1400, aplats sans dégradé, couleurs de la marque seulement
  (`C` et `THEME` : violet, lilas `#DCCAFD`, violet profond, encre `#110E20`, blanc). Ni vert, ni or, ni autre couleur.
- Présentateurs dans l'arche du logo : `#6538E4` pour Sayyid Bilal, `#C9AEFF` pour Sayyida Khadija. Tous deux africains ;
  elle est voilée (khimar violet profond, tenue lilas) ; lui a calotte blanche, barbe courte, lunettes fines, qamis blanc.
  On améliore le dessin et le mouvement, on ne change pas les personnes.
- Fin officielle : Bab arrive en deux sauts, la porte s'éclaire, lumière blanche, logo vertical, « بوّابتك نحو القرآن »,
  « Découvrez les classes », l'adresse, la ligne des réseaux. Le logo n'est jamais animé ni redessiné.
- **Jamais de musique, jamais de cloche, de carillon ni de son chanté.** Bruitages seulement.
- La voix ne prononce jamais l'arabe. Arabe : `P.coran` (UthmanicHafs) pour le Coran seulement, `P.arabe` (Uthman Taha Naskh)
  pour le reste, toujours vocalisé, recopié des sources, jamais retapé.
- Mention « Personnages dessinés · voix de synthèse » ; « Écran de démonstration · prénoms fictifs » si un appareil est montré.
- Aucun prix, aucun « garanti », « certifié », « gratuit », aucune durée promise, aucun pays nommé. « L'académie ».

## Ce qu'on ne dessine jamais

- **Le Prophète ﷺ, les anges, les compagnons : aucune figure, aucune silhouette, aucune arche, aucun point qui les
  représente.** Seulement leur nom écrit, un livre, une lumière, des nuits.
- Le Coran (livre) est toujours posé sur un pupitre ou tenu, jamais par terre ; Bab n'est jamais dessus ni devant.
- Croissant, lanterne, mosquée au coucher du soleil, lettres arabes qui flottent, motifs plaqués.
- Un homme et une femme ne se touchent jamais : chacun reste dans son arche.
- Pas de clin d'œil après une parole religieuse ou un sujet grave.

## Zones de l'image (1080 × 1920)

| Zone | Hauteur | Contenu |
| :--- | :--- | :--- |
| Haut | 0 à 270 | logo (40, 40) et mention seulement |
| Image | 280 à 1000 | illustration ou grand texte |
| Sous-titres | 1010 à 1240 | français (gros), anglais dessous (petit) |
| Présentateurs | à partir de 1250 | leurs arches ; en gros plan ils montent, et le texte passe en haut |

Rien d'important sous y = 1500 ni à droite de x = 960 sous y = 1000 (boutons des réseaux). **Aucun texte n'est jamais
recouvert par une arche, un personnage, un appareil ou une baguette.**

## Mouvement

- Tout bouge avec une raison : on attire l'œil sur le mot qui est dit. Une chose à la fois.
- Entrées : ressort peu rebondi (`ressort`), 0,35 à 0,5 s. Sorties : plus courtes (0,2 s). Jamais de simple fondu quand un
  déplacement ou une forme peut raconter le passage.
- Anticipation (2 à 3 images dans l'autre sens) avant un grand geste ; un léger dépassement après.
- Un changement d'image toutes les 2 à 4 secondes, calé sur un mot.
- Rien ne reste parfaitement immobile plus d'une seconde (respiration, dérive lente de la caméra), mais rien ne tremble.
- Transition de la série : l'arche. Une arche monte ou s'ouvre et découvre le plan suivant.

## Dialogue

- Ils se disent « vous ». Celui qui parle est un peu plus grand et net ; l'autre écoute vraiment (il regarde, hoche la
  tête, réagit une demi-seconde avant de répondre).
- Sans illustration, la phrase est une bulle de la couleur de celui qui parle, la pointe tournée vers lui : son coupé, on
  comprend qui parle.

## Fabriquer une vidéo, dans l'ordre

Tout se lance depuis `outils/video/serie-voix/`, avec `/opt/outils-video/.venv/bin/python`. Le dossier des voix est hors du
dépôt (il est public) ; la sauvegarde va dans le dépôt Hugging Face **privé**.

1. Le texte : `textes/vNN.json` (français, `dit` si la voix lit autre chose, anglais écrit de zéro, `ecart` facultatif).
2. Les voix : `FILS=2 python voix_lot.py ../studio/src/pubs/serie2/textes/vNN.json <dossier>/vNN 4` : quatre prises par
   phrase, la meilleure est gardée ; refaire une phrase : effacer son `.wav` et relancer avec son nom. **Deux à la fois au
   plus, et aucun rendu pendant ce temps** (chacune prend 5 Go).
3. Les mesures : `python caler2.py vNN <dossier>/vNN` coupe les silences, copie le son dans `public/audio/vNN/` et écrit
   `mesures/vNN.json` (chaque mot, chaque forme de bouche).
4. Relire : `python ecoute.py ../studio/public/audio/vNN/*.wav` ; une phrase mal entendue se reformule.
5. Les images : `VNN.tsx` (la mise en scène, phrase par phrase) et `scenes/vNN.tsx` ; tous les instants viennent d'un mot
   (`m.quand(id, mot)`), jamais d'une seconde écrite à la main. Planche : `node planche.mjs VNN out.png 0.5 270 8`.
6. Les bruitages : prop `sons` ; `<Bruit nom a />` prend tout seul le volume mesuré (`bruits.json`), plus bas sous une voix.
   Les sons très courts (bulle, tic, appui, pose…) sont encore baissés de 5 dB : à leur premier volume, leur pic valait
   celui de la voix. Le souffle des
   changements de cadre, le « pop » des bulles, le fond et la fin sont déjà posés.
7. Le rendu : `npx remotion bundle src/index.ts --out-dir /tmp/b --log=error` puis
   `npx remotion render /tmp/b VNN out/vNN.mp4 --concurrency=3`.
8. Le son final : `python finir.py ../studio/out/vNN.mp4 <sortie>.mp4` (-14 LUFS, pic -1,5 dBTP, l'image n'est pas
   réencodée). Les sous-titres à part : `python srt.py vNN`.
9. Ranger : `bash sauver.sh <dossier> <chemin sous serie-2026-12/>`.

## Vérifier

`cd outils/video/studio && npx tsc --noEmit -p .` ; image fixe :
`npx remotion still src/index.ts <Composition> /chemin/image.png --frame=N --scale=0.5 --log=error`.
**Un seul rendu à la fois** (la machine a quatre cœurs et peu de mémoire). Regarder les images avant de dire que c'est fini.
