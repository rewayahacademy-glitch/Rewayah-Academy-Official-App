# Deuxième série de vidéos (22/12/2026) : règles de fabrication

À lire en entier avant de toucher à un fichier de ce dossier. Demande du directeur, 22/12/2026 : « plus de fluidité, plus de
professionnalisme et aussi le son », des sujets « profonds » mais simples, un dialogue entre les deux présentateurs.

**Depuis le 22/12/2026, une vidéo se décrit dans un seul fichier de texte** (`textes/vNN.json`) et la fabrique fait le reste :
lire d'abord la compétence `.claude/skills/videos-rewayah`. Ce qui suit donne les règles de dessin et de jeu, toujours valables,
et la chaîne détaillée, étape par étape, quand il faut ouvrir le capot. Les vidéos 6 (`V06D.tsx`) et 11 (`V11.tsx`) ont leur propre
mise en scène, écrite à la main ; toutes les autres passent par `Auto.tsx` et `images.tsx`.

## Où sont les choses

| Quoi | Où |
| :--- | :--- |
| Textes (voix, sous-titres français, sous-titres anglais), source unique | `textes/<video>.json` |
| Mesures des voix (mots, lèvres, force) | `mesures/<video>.json`, écrit par `outils/video/serie-voix/caler2.py` |
| Types communs | `types.ts` |
| Moteur : temps, sous-titres, cadres, caméra, fin | `moteur2.tsx` |
| Mise en scène automatique, images prêtes, banque des paroles religieuses | `Auto.tsx`, `images.tsx`, `sources.json` |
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
  « Découvrez les classes » (ou « Inscriptions 2027 ouvertes, troisième promotion d'élèves »), l'adresse, le numéro WhatsApp
  officiel +44 20 4620 6465 (directeur, 22/12/2026), la ligne des réseaux. Le logo n'est jamais animé ni redessiné.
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

Voix et ton approuvés le 22/12/2026 sur la vidéo 6 A et la vidéo 11 ; « les effets sonores liés aux transitions sont trop forts » : ils
sont baissés une fois pour toutes dans `moteur2.tsx` (`niveau`).

Réponse du directeur, 22/12/2026, après les deux versions de la vidéo 6 : « J'aime bien les 2 styles surtout le dialogue, il
faut juste que ça soit plus chaleureux entre les deux, avec une voix moins monotone, et plus naturelle c'est tout. »

- **Le dialogue est la règle** ; une seule voix pour les vidéos 7 et 10 (un rappel sur la mort, une scène racontée).
- **Ils se disent « tu »**, comme un frère et une sœur (décision de l'agent, annoncée au directeur) ; « mon frère », « ma sœur »
  ou le prénom, une fois ou deux par vidéo, jamais plus. **À la personne qui regarde, toujours « vous ».**
- Chacun apporte quelque chose à l'autre ; aucun n'est l'ignorant de service. Ils se répondent, s'étonnent, finissent parfois
  la phrase de l'autre. Un trait d'humour, jamais de moquerie. Pudeur : chacun reste dans son arche, ils ne se touchent pas.
- **Aucune chaleur appuyée sur une parole religieuse** : visages calmes, ni rire ni clin d'œil.
- Visages du dialogue : `tendre`, `invite`, `amuse`, `touche`, `rire` (brefs) ; `elan` penche le buste vers l'autre (0 à 1) ;
  le geste `coeur` dit « moi » ou « je suis d'accord ». En duo, le geste `salut` de Sayyida sort de l'arche : ne pas l'employer.
- Celui qui écoute réagit sur les derniers mots de l'autre, une demi-seconde avant de répondre.
- La dernière réplique se dit à deux, face à la personne ; la fin officielle ne commence qu'avec l'adresse (`finApres`).
- Sans illustration, la phrase est une bulle de la couleur de celui qui parle : son coupé, on comprend qui parle.

## Fabriquer une vidéo, dans l'ordre

Tout se lance depuis `outils/video/serie-voix/`, avec `/opt/outils-video/.venv/bin/python` (P ci-dessous), sauf `dialogue.py`,
qui a son propre environnement (`bash installer-dialogue.sh` dans une session neuve). Le dossier des voix est hors du dépôt
(il est public) ; la sauvegarde va dans le dépôt Hugging Face **privé**.

1. Le texte : `textes/vNN.json` (français, `dit` si la voix lit autre chose, anglais écrit de zéro).
2. **Les voix, d'un seul souffle** : `/opt/outils-video/.venv-dialogue/bin/python dialogue.py ../studio/src/pubs/serie2/textes/vNN.json <prises> 4 21`.
   La machine dit toute la conversation : les deux voix se répondent, le ton vient tout seul. Quatre prises en six minutes ;
   deux ou trois séries avec d'autres graines donnent le choix. **Jamais en même temps qu'un rendu.**
3. Découper et mesurer : `P decouper.py <texte> <prises> <repliques> p01` (une prise à la fois, quatre en parallèle avec
   `FILS=1`), puis `… tableau`. Garder pour chaque réplique : mots justes à 1, pas d'INTRUS (la mauvaise voix au milieu d'une
   réplique), mélodie au-dessus de 2,5. Préférer une même prise pour des répliques qui se suivent. Le choix : `choix.json`.
4. Le son de studio : `P studio_voix.py <texte> <repliques> choix.json <voix>` (garde les écarts naturels, une petite pièce
   commune aux deux voix).
5. Les mesures : `P caler2.py vNN <voix>` (chaque mot, chaque forme de bouche), puis relire « à écouter ».
6. Les images : `VNN.tsx` (la mise en scène, phrase par phrase) et `scenes/vNN.tsx` ; tous les instants viennent d'un mot
   (`m.quand(id, mot)`), jamais d'une seconde écrite à la main. Des images fixes, depuis `studio/` : `node src/serie-animee/outils/courte.mjs S-vNN out.png "0.5,3,10" 270`.
7. Les bruitages : prop `sons` ; `<Bruit nom a />` prend tout seul le volume mesuré (`bruits.json`), plus bas sous une voix.
   Le souffle des changements de cadre, le « pop » des bulles, le fond et la fin sont déjà posés.
8. Le film et le son final : `bash usine.sh rendre vNN` (vérifie le code, filme avec notre moteur gratuit, règle le volume à -14 LUFS, pic -1,5 dBTP,
   écrit les sous-titres à part).
9. Contrôler : `P controle.py ../studio/out/vNN-fini.mp4 ../studio/src/pubs/serie2/textes/vNN.json planche.png` : la machine
   réécoute la vidéo finie ; regarder la planche.
10. Ranger : `bash sauver.sh <dossier> <chemin sous serie-2026-12/>`.

**Une autre paire de voix sur la même parole** (la même image, les mêmes lèvres) : `timbre.py` redonne à chaque réplique le
timbre d'un modèle, `meme_coupe.py` la coupe au même endroit ; refaire ensuite le film (une minute). À savoir :
ce changement de timbre aplatit la mélodie, surtout celle de Sayyida Khadija (son modèle du 21/12 est lui-même presque plat).

L'ancienne méthode (`voix_lot.py`, une phrase à la fois) reste pour les vidéos à une seule voix tant que rien ne la remplace ;
c'est elle que le directeur a trouvée monotone. Modèle de parole : Kyutai TTS 1.6B (CC-BY 4.0, à citer si l'outil est
présenté) ; voix de jeu CC0. Une voix de personne réelle ne se clone jamais sans son accord écrit.

## Vérifier

`cd outils/video/studio && npx tsc --noEmit -p .` ; image fixe :
`node src/serie-animee/outils/courte.mjs <Composition> /chemin/image.png "3.2" 540` (l'instant en secondes).
**Un seul rendu à la fois** (la machine a quatre cœurs et peu de mémoire). Regarder les images avant de dire que c'est fini.
