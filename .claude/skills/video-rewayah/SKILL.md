---
name: video-rewayah
description: Le gabarit de montage des vidéos courtes de Rewayah Academy (TikTok, Reels Facebook, 1080 x 1920, 30 i/s) - le duo Praxis (seule voix, acteur animé par une piste d'actions) et le directeur (présence silencieuse), le fichier de scénario, les décors animés, les sous-titres anglais et arabe, le dernier écran avec le générique des sources, la fiche de tournage remise au directeur, les commandes de rendu, les règles de son, les zones sûres et les contrôles avant livraison. À lire AVANT d'écrire un scénario de vidéo courte, de préparer un tournage du directeur, de monter, de rendre ou de corriger une vidéo des séries « Hier », « Une minute de cours », « Praxis demande », « Parent, 30 secondes », « Les chiffres », « Réponse au commentaire », « Dans la classe ». Évite un montage refait à la main, un Praxis figé ou redessiné, un décor immobile, une langue traduite au lieu d'être écrite, un son qui fait penser à de la musique, un texte caché par l'interface de la plateforme, un fait sans source au générique.
---

# Vidéos courtes Rewayah : le gabarit

Version 4 du 30/11/2026 : le directeur en **plans longs calmes, changés net, sans aucun fondu** (§0, §5 ter, §12) ; la version 3 (états multiples et fondus enchaînés guidés par le flux optique) est **retirée** par le directeur le jour même. Une vidéo = **un fichier `scenario.json`**. On n'écrit pas de code de montage
pour une nouvelle vidéo : on remplit le scénario, on lance trois commandes, on regarde la planche.
On ne touche au code de `gabarit/` que pour ajouter un visuel ou un figurant (§7) ou sur demande du directeur.

Lire aussi, avant : `praxis-rewayah` (en entier), `marque-rewayah`, `mots-rewayah`.

## 0. Ce qui est décidé, ce qui est proposé

**Décidé par le directeur (29/11/2026).** Le fil est « la transmission ». Un vrai cours, court, sourcé,
calme, chaleureux ; jamais polémique, jamais tape-à-l'œil. Praxis est la seule voix (en français) ; le
directeur ne parle jamais, il réagit. Aucune musique. Voix « coral » (modèle gpt-audio-1.5 depuis le 30/11/2026, §10 ter). Sur le pilote, « très réussi » :
l'arche violet profond, le directeur en noir et blanc, la bande du bas, le bandeau de série, la mention
IA, les sons, les titres et expressions en arabe glissés de temps en temps. Et cinq règles nouvelles :

| Règle | Ses mots |
| :--- | :--- |
| **Praxis ne reste jamais figé.** Il fait travailler ses mains, sa bouche, ses yeux ; il tourne, s'incline, se déplace, montre du doigt ce dont il parle. Mignon et drôle, jamais bête ni irrespectueux. | « Praxis est figé, il n'y a que sa bouche qui remue […] Sinon les gens zappent » |
| **Le décor bouge toujours**, dans toutes les vidéos : animaux, passants, voitures, foules, eau, feuilles. | « l'arrière-plan doit être animé […] c'est une vraie production que je veux » |
| **Sous-titres en anglais ET en arabe**, l'anglais d'abord, hors des zones des plateformes. | « ajoute des sous-titres en arabe en plus de l'anglais, en faisant attention à la priorité » |
| **Chaque langue s'écrit de zéro, jamais traduite** : français parlé, anglais, arabe surtout. Aucune relecture du directeur n'est prévue : le texte est livré juste. | « pas de relecture, et on ne traduit pas ; on écrit chaque langue de zéro pour que ça sonne natif » |
| **Aucune vidéo sans générique des sources** sur le dernier écran, « comme sur les films » : nom complet de l'académie, logo, réseaux, sources par type. Chaque fait, verset ou hadith cité y figure. | « comme sur les films » |

**Règle du directeur sur son intégration, première version (29/11/2026, après les quatre vidéos du lot 1 : « l'intégration avec ma vidéo n'est pas réussie, c'est trop brusque : tu me fais apparaître et disparaître brusquement. Il faudrait laisser ma vidéo toujours en vue […] même si c'est un plan fixe, juste avec mes yeux qui clignent. L'important, c'est d'avoir une personne réelle, connue, pour donner du poids à la vidéo »).** Retenu : **le directeur est à l'écran du début à la fin de chaque vidéo, jamais d'apparition ni de disparition brusque.** Dans un plan « visuel », « praxis » ou « fin » il devient un médaillon en arche ; les changements de taille et de place sont des mouvements doux de 0,7 s (le directeur ne les a pas critiqués : on les garde).

**Règle du directeur, deuxième version (29/11/2026, en voyant la présence continue par états et fondus ; elle REMPLACE tout ce qui précède sur les raccords) : « Les transitions fondues sont très bizarres. Cherche juste un plan long qui ne fait pas de gestes. Tu prends une seule vidéo, tu la laisses tourner. Ce qu'on veut, c'est que je sois là. Il faut laisser tourner. Après 10 à 20 secondes, tu changes, tu donnes un autre plan. Pas couper brusquement, et pas des fondus qui font comme si j'étais un vampire ou un sorcier. »** Donc : **le directeur est présent en continu sous forme de PLANS LONGS CALMES** (écoute neutre, yeux qui clignent, aucun geste), **chaque plan tenu 10 à 20 s**, puis **un changement de plan net** vers un autre plan long calme, **placé de préférence sur un changement de plan de la vidéo** (ou sur un mouvement du médaillon) pour qu'il passe naturellement. **Aucun fondu sur son image, aucune double exposition, aucun segment de moins de 8 s environ, jamais d'image figée, jamais de boucle visible** : si un plan doit durer plus que sa source, on change de plan au lieu de boucler. Il n'y a plus d'« état » à choisir (§5 ter).

**Validé par le directeur le 29/11/2026** : les actions de Praxis `fier`, `bras_ouverts`, `pirouette` et `pointer` (§5 bis), avec les mains qui accompagnent la parole. **Encore une proposition, pas vue par le directeur** : le dessin de chaque figurant ; l'avancée lente de la caméra ; la ligne du sol remontée à y 1344 pour loger deux lignes de sous-titres ; la mise en page du dernier écran.

## 1. Le choix technique

Une page HTML/CSS qui sait dessiner n'importe quelle image de la vidéo, photographiée image par image
par Chromium sans écran (Playwright), puis encodée par ffmpeg. Pourquoi : aucune licence à payer ni à
surveiller (Playwright : Apache 2.0 ; Chromium : BSD ; ffmpeg : outil en ligne de commande), les polices
et le logo du dépôt servent tels quels, un petit modèle sait lire du CSS, et tout tourne en ligne de
commande dans un conteneur Linux. Remotion a été écarté : il ajoute React et un empaqueteur, et sa
licence devient payante pour une entreprise au-delà d'un petit effectif (condition citée de mémoire,
non relue le 29/11/2026 : la relire avant d'y revenir). Le rendu est reproductible : aucune animation
CSS, aucun minuteur, tout mouvement est calculé depuis le numéro d'image.

## 2. Le dossier d'une vidéo (hors du dépôt, jamais commité)

```
<projet>/
  scenario.json                    le seul fichier qu'on écrit
  voix/<id>.brut.wav, <id>.wav     écrits par voix.cjs
  elements/performance/<clé>/      la performance de Praxis, une image par image de la vidéo (écrite par rendu.cjs via flutter_rendu)
  elements/directeur_alpha/%04d.png  les plans longs du directeur, une image par image de la vidéo (composer_directeur.py)
  elements/sons/                   écrits par sons.sh (une fois) ; sources_cc0/ = enregistrements retéléchargés
  sortie/                          <nom>.mp4, <nom>_fr.srt, <nom>_en.srt, <nom>_ar.srt, planche_<nom>.jpg, bande_<nom>_<t>.jpg,
                                   chronologie.txt, performance.json
```

Aucun PNG, aucune vidéo, aucun SDK dans le dépôt. Le dépôt ne garde que cette compétence.

## 3. Les étapes, dans l'ordre

`G` = `.claude/skills/video-rewayah/gabarit`. Il faut Node 22, ffmpeg, python3, Playwright avec Chromium
(`npm root -g` doit contenir `playwright`), et le SDK Flutter dans le `PATH` (`flutter --version`) : Praxis
est rendu par Flutter à chaque vidéo. `export PRAXIS_TRAVAIL=/tmp/rendu_praxis` (dossier de travail hors du dépôt).

1. **Écrire le script** (§4) et le faire valider. Vérifier chaque fait dans une source qu'on a lue ; la
   noter dans la carte « Source ».
2. **Fiche de tournage** au directeur (§9), s'il manque des images de lui. Le script commande : la fiche
   lui dit quoi jouer, seconde par seconde. Sans nouvelle prise, on monte sans lui (décors `praxis` et `visuel`).
3. **Le directeur** (§5 ter). Une fois pour toutes, la **bibliothèque de plans longs** (détourage en cache) :
   `python3 -I $G/bibliotheque_directeur.py construire --prises <dossiers des prises> --sortie $BIBLIOTHEQUE_DIRECTEUR` (quelques minutes pour les neuf plans retenus, une demi-heure si tout est à détourer ; instantané ensuite).
   Pour une vidéo, rien d'autre : `rendu.cjs` appelle `composer_directeur.py`, qui choisit les plans et pose les coupes. Le scénario ne dit que la taille (`directeur_taille`, défaut selon le décor).
   Après une **vraie nouvelle prise d'écoute neutre** : lister ses passages calmes (`bibliotheque_directeur.py candidats --sortie $BIBLIOTHEQUE_DIRECTEUR`), les **regarder** (planche à 2 i/s : aucune main, aucun regard vers le bas), les inscrire dans `gabarit/bibliotheque_segments.json` (section `plans`), relancer `construire`.
4. **Praxis** : rien à lancer à la main. `rendu.cjs` écrit `sortie/performance.json` (la piste d'actions, §5 bis)
   et appelle `flutter_rendu/rendre_praxis.sh --performance` ; les images sont gardées tant que la piste ne change pas.
5. **Sons** (une fois) : `bash $G/sons.sh <projet>`.
6. **Voix** : `node $G/voix.cjs --projet <projet> --mots`. Lire la ligne « entendu par whisper » de chaque
   réplique : si un mot est écorché, ajouter `"prononce"` à la réplique et relancer avec `--refaire <id>`.
7. **Caler** : `NODE_PATH=$(npm root -g) node $G/rendu.cjs --projet <projet> --nom <nom> --sans-video`
   écrit `sortie/chronologie.txt` : l'heure de chaque plan, de chaque réplique et de chaque mot
   (`04+5.52` veut dire 5,52 s après le début de la réplique 04). On s'en sert pour remplir les `quand`.
   Elle liste aussi les **cibles** de chaque plan (ce que Praxis peut montrer) après un premier aperçu.
8. **Aperçus** : même commande avec `--apercu 1,4.3,12` : des images fixes en quelques secondes (Praxis compris). Les regarder.
9. **Rendu** : même commande avec `--bandes 0.2,7.5,19` (environ 3 min 30 pour 30 s : 1 min 30 de Praxis, 2 min de montage).
   Chaque bande montre 20 images successives (10 i/s sur 2 s) : c'est le seul moyen pour un agent de **juger le mouvement**.
10. **Contrôles** du §11, sur la planche, les bandes et la chronologie. Corriger, relancer.

## 4. Écrire le script

- **Accroche avant 2 s** : la première réplique est une question ou une surprise, de 4 mots au plus
  (« Petite question… »). Le gabarit la fait partir à 0,3 s et alerte si elle part après 1 s.
- **Durée** : viser 20 à 30 s. Au-delà de 35 s, accord du directeur. 60 s est un plafond absolu, rare.
- **Une idée, un fait, une source.** 5 à 7 répliques courtes. Environ 2,6 mots par seconde avec cette voix.
- **Lisible sans le son** : chaque idée est aussi écrite à l'écran (titre, étiquette, carte) ; les
  sous-titres anglais ne suffisent pas.
- **Exactitude** : une date, un nom, un chiffre affichés ont été lus dans une source. On écrit « au
  IXᵉ siècle » si l'on ne sait pas l'année. Jamais « vérifié » pour ce qu'on n'a pas regardé.
- **Ton** : `mots-rewayah` ; ni reproche, ni peur, ni comparaison avec d'autres écoles ou d'autres
  religions ; aucun avis religieux rendu par Praxis (il est une IA, il le dit, il renvoie à un enseignant).
- **Le directeur ne parle jamais.** On ne lui écrit aucune réplique, aucun mot sur les lèvres.
- **Praxis** dit « je suis une IA » si le sujet le demande ; il ne se fait jamais passer pour le directeur.
- **Chaque langue s'écrit de zéro, jamais traduite** (directeur, 29/11/2026). On part du sens et du minutage de
  la réplique, puis on écrit trois textes comme trois auteurs natifs : le français **parlé** de Praxis (oral, court ;
  une réplique qui sonne écrite ou traduite se réécrit, et sa voix se régénère), l'anglais (`en`, idiomatique :
  « Ever wonder where… », pas « Do you know from where… »), l'arabe (`ar`, arabe standard naturel et élégant,
  tournures arabes : « كلمةً على كل لسان », pas un calque de « un mot du monde entier » ; voir `praxis-rewayah` §7 et
  `affiches-rewayah` règle 13). Aucune relecture n'est prévue : ce qui est écrit part tel quel. Un agent qui n'est
  pas sûr d'une tournure arabe choisit la plus simple et la plus sûre, et le dit dans son compte rendu.
- **Les références vont au générique** (§6 bis), pas dans le corps de la vidéo : pas de carte « Source » pleine de
  détails ; tout au plus une carte courte qui rappelle le fait.

## 5. Le fichier de scénario

```json
{
  "serie": "Hier",
  "titre": "D'où vient le mot « algorithme » ?",
  "numero": "Épisode 1",
  "sources": [
    { "type": "Encyclopédie", "titre": "« al-Khwārizmī »", "auteur": "Encyclopædia Britannica", "reference": "consulté le 29/11/2026", "url": "britannica.com/biography/al-Khwarizmi" }
  ],
  "repliques": [
    { "id": "01", "texte": "Petite question…", "en": "Quick question…", "ar": "سؤالٌ سريع…" }
  ],
  "plans": [
    { "decor": "duo", "repliques": ["01"], "praxis": { "entree": true, "actions": [ { "quand": "01+0.05", "action": "geste", "geste": "salut", "duree": 1.2 } ] } },
    { "decor": "fin" }
  ]
}
```

Exemple complet et rendu : `exemples/pilote-hier-al-khwarizmi.json`.

**Racine.**

| Clé | Rôle |
| :--- | :--- |
| `serie` | Nom de la série, tel qu'affiché dans la bande (« Hier », « Praxis demande »...). |
| `titre` | Titre de travail (chronologie, nom du fichier). Non affiché. |
| `numero` | Petit texte à côté de la bande (« Épisode 3 »). Facultatif. |
| `sources` | **Obligatoire.** La liste qui alimente le générique du dernier écran (§6 bis) : `type`, `titre`, puis `auteur` ou `recueil`, `reference` (précise : numéro du hadith, sourate et verset, page, date de consultation), `url` facultative, `ar: true` si le titre est en arabe. |
| `directeur_continu` | `true` : le directeur est présent en continu (plans longs calmes, §5 ter). Elle s'active aussi dès qu'un plan déclare `directeur_taille`. À mettre dans tout scénario. |
| `mention_ia` | Texte de la mention permanente. Défaut : « Praxis · voix générée par IA ». On ne la retire pas. |
| `voix` | Facultatif : `{ "voix", "modele", "consigne", "silence_max" }`. Défaut (30/11/2026) : coral, **gpt-audio-1.5** par chat completions (§10 ter), la consigne de voix off validée, silences internes gardés jusqu'à 1,2 s ; `"modele": "gpt-4o-mini-tts"` rend l'ancienne voix (0,40 s). `essais` (3) : régénérations si la transcription diffère. |
| `son` | Facultatif, tout a une valeur par défaut : `{ "voix_lufs": -14, "ambiance": "ambiance", "ambiance_lufs": -36, "effets_db": 12, "duck_db": -10, "duck_attaque_ms": 80, "duck_relache_ms": 400, "duck_garde_ms": 250, "duck_seuil_db": -45, "effets_duck_db": (= duck_db), "effets_sous_voix_db": 12, "crete_dbtp": -1 }`. `"ambiance": ""` la retire. Un **plan** peut avoir sa propre ambiance : `"ambiance": "ambiance_bagdad"` (fondu enchaîné de 1,2 s d'une ambiance à l'autre ; `""` = silence sur ce plan). Voir §10. |

**Une réplique.** `id` (deux chiffres, c'est aussi le nom du fichier de voix) ; `texte` (français,
affiché dans le SRT) ; `en` (anglais, mot à mot à l'écran ; `|` force une coupure de ligne : `"From a Muslim scholar | in
ninth-century Baghdad:"`) ; `ar` (arabe : un texte court, ou une liste de segments d'une ligne chacun, chaque segment
pouvant porter son `quand` : `[ "بعد ثلاثة قرون،", { "texte": "نقلت أوروبا كتبه إلى لغتها.", "quand": "04+1.9" } ]`) ; facultatifs : `prononce` (graphie donnée à la voix quand le texte
se lit mal), `silence_max` (silence interne le plus long, en secondes), `avant` (silence avant, défaut
0,1 s ; 0,3 s pour la toute première), `pause` (silence après, défaut 0,50 s ; 0,4 après « … », 0,7 après une question, 0,8 avant la dernière phrase : l'écart entre deux répliques va de 0,5 à 0,9 s selon le sens). Racine : `"rythme": { "avant": 0.1, "pause": 0.5 }` change les défauts (l'ancien réglage était 0,10 + 0,25 s).

**Un plan.** Les plans se suivent ; la durée d'un plan est celle de ses répliques.

| Clé | Rôle |
| :--- | :--- |
| `decor` | `duo` (Praxis à gauche, directeur à droite), `praxis` (Praxis seul, grand), `visuel` (un visuel, Praxis petit en bas à gauche), `fin` (carte de fin). **`visuel` sans clé `visuel`** (seulement un titre, une carte, un décor de `fond`) laisse tout le milieu de l'image vide : choisir alors `praxis` (grand, avec la carte en `haut` ou `haut: 470` et des `feuillets`, `feuilles`, `symboles` autour), ou garnir le `fond` de figurants de grande taille (`foule` `h` 190, `passant` `h` 210, `ondes` `r` 340). Vu sur les aperçus du lot 1. |
| `repliques` | Les `id` dites pendant ce plan, dans l'ordre. Une réplique n'appartient qu'à un plan. |
| `duree_min` | Durée minimale en secondes (plan sans réplique, ou pour laisser respirer). |
| `coupe_a` | Coupe le plan au milieu d'une réplique : `"05+3.2"`. Le plan suivant commence là pendant que la voix continue. |
| `praxis` | `false` pour l'ôter ; sinon `{ "x": 250, "largeur": 500, "depart_x": 60, "entree": true, "actions": [ … ] }` : sa place, d'où il arrive, et sa **piste d'actions** (§5 bis). |
| `fond` | Les figurants du fond du plan (§7 bis). Absent : des poussières de lumière et deux nuages. `[]` est interdit hors d'un visuel déjà animé. |
| `camera` | `{ "zoom": [1, 1.04], "dx": [0, -20] }` : avancée lente et glissement, du début à la fin du plan. Absent : une avancée de 2,5 %. `false` la retire. Jamais sur le dernier écran. |
| `directeur_taille` | `grand` (l'arche du duo, défaut du `duo`), `medaillon` (petite arche en haut à droite, défaut de `visuel` et `praxis`), `medaillon_bas` (sur le sol, à droite : défaut de `fin`). Le changement de taille et de place dure 0,7 s. **C'est le seul champ du directeur** : ses plans longs sont choisis seuls (§5 ter). |
| `titre` | `{ "fin": "D'où vient le mot", "fort": "« algorithme » ?", "quand": "02+0.3", "petit": false, "souligne": true, "largeur": 880, "haut": 330 }` : une ligne fine, une ligne forte. |
| `visuel` | `{ "type": "...", ... }`, voir §7. Seulement avec `decor: "visuel"` (ou `praxis`). |
| `cartes` | Liste de cartes, voir §6. |
| `sons` | `[ { "quand": 1.2, "son": "souffle" } ]`. Rarement utile : les cartes et l'entrée de Praxis ont déjà leur son. |
| `fin_video` | Pour `decor: "fin"` (le dernier écran, §6 bis) : `{ "appel": "Une phrase courte.", "sur": "Une série de Rewayah Academy", "site": "rewayahacademy.com/fr", "mention": "..." }`. |

**`quand`.** Partout où une clé s'appelle `quand` ou commence par `quand_` : un **nombre** = secondes
depuis le début du plan ; un **texte `"04+5.5"`** = 5,5 s après le début de la réplique 04 (lire
`chronologie.txt`). Toujours préférer la seconde forme : elle suit la voix si on régénère une réplique.

**Le directeur.** Voir §5 ter (plans longs calmes, la règle). Les anciens champs `directeur_etat`, `directeur_etats` (six états) et `directeur` (fenêtre de prise `{de, a}`) sont **supprimés** : le gabarit les ignore et écrit une alerte.

## 5 ter. Le directeur toujours en vue : plans longs calmes, coupes nettes (règle du 29/11/2026)

**Principe.** Pas d'état, pas de fondu, pas de raccord calculé. On a une **bibliothèque de plans longs calmes** tirés de ses prises : un passage continu, face caméra, yeux ouverts qui clignent, bouche fermée, sans main dans le cadre, sans regard vers le bas ni vers l'iPad, sans geste (`gabarit/bibliotheque_segments.json`, section `plans`). Pour une vidéo, `composer_directeur.py` pose ces plans **l'un après l'autre, du début à la fin**, chacun joué **à vitesse normale, sans mélange avec aucun autre**, et ne change de plan que par **une coupe nette**.

**Les règles du composeur** (chacune vient du directeur) :
- **Aucun fondu, aucune double exposition, aucune déformation** : chaque image de la vidéo vient d'un seul plan, jamais de deux. Le flux optique et le morphing du 29/11 au matin sont supprimés.
- **Un plan se tient 10 à 20 s** ; le composeur prend toujours le plan disponible le plus long, et cherche la coupe la plus tardive qui tombe sur un **début de plan de la vidéo** (coût 0), sinon sur le **milieu d'une pause de la voix** (jamais au milieu d'un mot), sinon à la fin de la source (alerte). Aucun plan sous 3 s.
- **Une coupe se lit comme un changement de plan voulu, pas comme une saute d'image** : deux plans de suite n'ont jamais le même cadrage ; le suivant est **retourné** ou **rapproché de 10 %** (autour de la coiffe). Une même source ne sert de nouveau qu'une fois toutes les autres employées, sous un autre cadrage (retourné, rapproché, les deux).
- **Jamais d'image figée, jamais de boucle, jamais d'aller-retour, jamais de ralenti** : si un plan doit durer plus que sa source, on change de plan.
- **Tailles et places** (`directeur_taille`, `gabarit.js`) : une seule arche pour toute la vidéo, sous les plans (Praxis passe devant) : `grand` = l'arche du duo ; `medaillon` = 170 px de large, en haut à droite (x 850, y 145, donc jusqu'à y 400 : hors de la barre de la plateforme et de la colonne d'icônes, à droite du bandeau et de la mention), coins du bas arrondis ; `medaillon_bas` = 130 px, posé sur le sol à droite (dernier écran, sous le générique des sources, qu'il ne doit pas toucher). **Le passage de l'une à l'autre dure 0,7 s** (accélération puis ralentissement, `translate` + `scale`), il commence 0,1 s avant la coupe du plan ; le ruban lavande de l'arche s'efface quand elle rapetisse. Un titre large (plus de 760 px) à y 330 à 400 touche le médaillon : descendre le titre (`"haut": 410`). Praxis peut toujours le montrer ou le regarder (`"cible": "directeur"`).

**La bibliothèque** (hors du dépôt : `$BIBLIOTHEQUE_DIRECTEUR`, par défaut `/tmp/bibliotheque_directeur`). Ses sources sont les prises du directeur (les quatre prises du lot 1) ; ce qu'on y a retenu est dans `gabarit/bibliotheque_segments.json` (une ligne par plan : prise, de, a, qualité, note). Reconstruction : `bibliotheque_directeur.py construire` (analyse MediaPipe à 15 i/s des prises, détourage RobustVideoMatting une seule fois par image, en cache par indice absolu ; écrit `index.json` et une planche `controle/plans.jpg`). Chaque plan est **recadré** (le sommet de la coiffe ramené au même point, la taille suit l'écart des yeux entre 0,93 et 1,07) et **ramené à la même luminosité** (gain de 0,8 à 1,45).

**LA MATIÈRE MANQUE (relevé du 29/11/2026).** La règle demande des plans de **10 à 20 s** ; le plus long passage calme et propre des quatre prises fait **5,0 s** (neuf passages de 3,3 à 5,0 s, 37 s en tout). Dans le reste des prises il regarde l'iPad, la tête baissée, ou fait un geste de la main (le plus long passage « calme » mesuré, 9 s, est un geste de la main du début à la fin). Pour une vidéo de 80 s il faut **4 à 8 plans de 10 à 20 s ; on en a 0**. Le composeur prend donc les plans les plus longs, coupe sur les débuts de plan de la vidéo quand il le peut, et **réutilise** chaque passage jusqu'à trois fois (retourné, rapproché) ; il écrit « ALERTE directeur » dans `chronologie.txt` avec le nombre de plans de moins de 8 s, le plus long plan disponible et ce qu'il manque. **Ne pas masquer cette alerte, ne pas rallonger ni boucler pour la faire taire.** Remède : **une vidéo d'écoute neutre de 2 à 3 minutes** du directeur (face caméra, sans geste, sans regarder l'iPad, yeux sur la caméra, téléphone posé), à ajouter à la bibliothèque ; elle fournit 8 à 12 plans de 10 à 20 s, réutilisables par toute la série sous des combinaisons différentes.

**Écrire le scénario** : rien pour le directeur, sinon `"directeur_continu": true` à la racine et, au besoin, `directeur_taille` sur un plan. Ne pas écrire de plan de moins de 3 s qui forcerait une coupe sans raison. Mettre la phrase importante (la valeur, `histoires-rewayah` §2 bis) dans un plan `duo` : il y est grand.

**Ce qu'un agent ne peut pas juger.** Il regarde des bandes à 10 i/s et des planches : il voit une coupe, un saut de position, un changement brusque de taille, un cadrage qui ne change pas d'un plan à l'autre ; il **ne voit pas le mouvement réel** (un clignement qui se répète, le sentiment de « déjà vu » d'un passage réutilisé) et **n'écoute pas**. Le directeur regarde avant publication.


## 5 bis. Praxis : la piste d'actions

Praxis n'est plus une image posée : c'est un **acteur**. Sa performance entière (marche à pieds posés, demi-tour,
saut, gestes, regard, bouche calée sur la voix, clignements, respiration, toque et pompon à ressort, halo, ombre)
est rendue en une passe par `flutter_rendu`, qui **pilote la simulation de référence** de `praxis-rewayah` (classe
`Corps`) : rien n'est redessiné ni re-simulé ailleurs. Le scénario lui donne des actions datées ; la page ne fait
que poser l'image de l'instant.

```json
"praxis": { "x": 250, "depart_x": 60, "actions": [
  { "quand": "03+0.9", "action": "regarder", "cible": "ville", "duree": 1.3 },
  { "quand": "03+2.5", "action": "pointer", "cible": "etiquette", "duree": 1.3 },
  { "quand": "03+5.1", "action": "geste", "geste": "coeur", "duree": 1.2 },
  { "quand": "03+5.1", "action": "expression", "expression": "paisible", "duree": 0.9 }
] }
```

`x` est le point du sol entre ses pieds, `largeur` sa taille (défauts : `duo` 250 et 500, `visuel` 196 et 340,
`praxis` 540 et 760, `fin` 540 et 210). `depart_x` : il arrive en marchant depuis ce point (il est déjà en mouvement
à la première image du plan) ; `"entree": true` : il entre par le bord gauche. La vidéo ne commence jamais sur une image vide.

| `action` | Réglages | Ce qu'il fait |
| :--- | :--- | :--- |
| `aller` | `x` (ou `cible`), `vitesse` (largeurs par seconde, 0,9) | Vraie marche : un pied posé ne glisse pas, il se tourne de trois quarts vers où il va, arrive environ 0,8 s après la fin du trajet. |
| `tourner` | `vers`: `gauche`, `droite`, `dos`, `face` ; `angle` (0 à 1), `duree` | Vraie rotation, tenue ; revient de face après `duree`. |
| `pirouette` | `sens` | **NOUVEAU.** Un tour complet sur lui-même (environ 1 s). Une par vidéo au plus. |
| `incliner` | `angle` (radians, + vers la droite ; 0,06 à 0,14), `avant` (0 à 1,5 : il baisse la tête), `duree` | Il penche le corps, par exemple vers le directeur ou vers ce qu'il lit. |
| `sauter` | `force` (150 petit rebond, 320 saut de joie) | Saut avec écrasement à la retombée. |
| `sursaut` | | Petit saut de surprise, la toque se soulève. |
| `geste` | `geste`, `duree` | Un geste de la bibliothèque de référence (liste ci-dessous). |
| `pointer` | `cible` (ou `x`, `y` ; **jamais `camera`**, réservée à `regarder`), `main` (`auto`, `gauche`, `droite`), `duree` (1,6), `regard: false` | **NOUVEAU.** Il tend la main et le doigt vers la cible, et la regarde. Construit avec les mains et le doigt de référence. |
| `regarder` | `cible` (ou `x`, `y`), ou `"cible": "camera"`, `duree` | Ses pupilles et sa tête suivent la cible. |
| `expression` | `expression`, `duree`, ou `"tenir": true` | `neutre`, `sourire` (son repos), `joie`, `etonne`, `reflexion`, `desole`, `attente`, `paisible`, `gene`, `concentre`, `baille`. |
| `fier` | `duree` | **NOUVEAU.** Mains sur les hanches, il se grandit, yeux fermés de contentement. Pour un petit gag, jamais sur un sujet grave. |
| `bras_ouverts` | `duree` | **NOUVEAU.** Les deux mains s'écartent, un peu levées (« le monde entier », « voici »). |
| `mains` | `gauche: [x, y, z]`, `droite: [x, y, z]`, `duree` | Pose libre des mains (unités du dessin, autour du centre du corps). À éviter : préférer un geste. |
| `taille` | `largeur`, `duree` | Il s'approche ou s'éloigne en piétinant. |
| `pietine` | `n` | Il passe d'un pied sur l'autre. |

**Gestes de référence** (`"geste"`) : `salut`, `joie`, `montre` (regarde sa montre), `etire`, `balaie`, `range`,
`souffle`, `presque`, `suivre`, `cherche`, `pied` (mains sur les hanches, il tape du pied), `pause`, `reflexion`,
`porte`, `cle`, `desole`, `hoche` (oui), `non`, `surPlace`, `allume`, `pointe` (vers le bas), `gene`, `un` (un doigt
levé), `envoie`, `coeur` (main sur le cœur), `applaudit` (image seulement : aucun son de claquement), `baille`,
`genoux`, `chapeau` (il soulève sa toque), `compte` (il compte du doigt), `respire`. Planche :
`praxis-rewayah/reference/planches/toque-angles-et-gestes.png`.

**Cibles.** `"cible"` nomme un élément du plan ; le gabarit en mesure la place. Toujours : `titre`, `directeur`,
`carte` (`carte2`, …), `camera`. Selon le visuel : `ville` donne `etiquette`, `sous_etiquette`, `nom`, `astre`,
`ville`, `fleuve` ; `chaine_mots` donne `etape1`, `etape2`, …, `feuille` ; `telephone` donne `telephone`, `mot` ;
`chiffre` donne `chiffre`, `legende` ; le dernier écran donne `serie`, `logo`, `reseaux`, `sources`.
`chronologie.txt` liste les cibles de chaque plan avec leurs coordonnées.

**Ce que le gabarit ajoute tout seul.** La bouche suit le volume de la voix ; quand il parle sans geste, une main
se lève et accompagne la phrase (**NOUVEAU**), en changeant de main à chaque phrase ; il cligne, respire, déplace son
poids. Et **la vie au repos** : dès que la piste laisse son corps sans action plus de 1,5 s, le gabarit y glisse de
petites actions (regard de côté et inclinaison, piétinement, petit rebond, hochement, regard vers le directeur).
Elles sont marquées « vie » dans `chronologie.txt`. `"vie": false` les retire et déclenche une alerte.

**Jouer juste** (c'est le travail de celui qui écrit le scénario) :
- Une action toutes les 1 à 2 s, calée sur un mot (`"04+4.3"`). Il **montre** ce dont il parle (titre, étiquette,
  carte, téléphone), il **regarde** ce qui apparaît, il **réagit** au directeur (regard, inclinaison, toque soulevée).
- Anticipation et retombée : un `sursaut` avant un `pointer`, un `sauter` avec une `joie`. Jamais deux gestes de
  mains en même temps (le dernier l'emporte).
- Un gag léger par vidéo au plus (`fier` quand son mot s'affiche, `compte` devant les calculs). Sur un verset, un
  hadith, un nom de prophète ou de savant : `coeur`, `paisible`, `incliner` ; aucun gag, aucun saut.
- Ne pas le faire passer devant un texte : sa place et celle des cartes se lisent sur l'aperçu.

**Règles du dessin, inchangées** (`praxis-rewayah`) : yeux intouchables, toque jamais dans le visage, lavande,
blanc, violet, encre, halo continu. `rendre_praxis.sh` copie le code de référence et n'y ajoute que quatre prises de
pilotage (inclinaison tenue, hochement tenu, mains placées, doigt orienté) ; si le code de référence change, le
script s'arrête au lieu de rendre un Praxis faux. Ajouter une action : un `case` dans
`flutter_rendu/test/performance_praxis_test.dart`, une ligne dans ce tableau, la mention NOUVEAU, et la montrer au directeur avant de l'employer.

## 6. Les cartes

```json
{ "type": "fait", "sur": "En Europe", "texte": "Son traité de calcul, traduit en latin au *XIIᵉ siècle*.", "quand": "04+2.2", "position": "bas" }
{ "type": "citation", "ar": "…", "texte": "Le sens en français", "source": "Sourate et verset, ou recueil et numéro", "position": "milieu" }
```

`*mot*` met en gras. `position` : `haut`, `milieu`, `bas` (défaut ; à droite de Praxis dans un décor
`visuel`). `gauche`, `haut`, `largeur` en pixels pour un cas particulier. Une carte arrive avec le son
`papier` (`"son": false` pour le retirer). Une carte « fait » rappelle un fait en une phrase ; **sa référence
détaillée va au générique** (§6 bis), la carte n'en garde au plus qu'un rappel court (`source`). La carte
« citation » sert à une parole rapportée ; **un verset du Coran ou un hadith ne s'y met qu'avec le texte et la
référence fournis par le directeur**, jamais de mémoire, jamais écrit par l'agent, jamais avec le logo dans la
carte ; sa référence courte reste sur la carte et figure aussi au générique.

## 6 bis. Le dernier écran : « comme sur les films »

Toute vidéo finit par un plan `{ "decor": "fin" }`. Il montre, de haut en bas : la série et sa phrase ; le
**logo officiel vertical** (le nom complet : أكاديمية الرواية et Rewayah Academy, jamais redessiné ni animé) ; les
**réseaux**, tels que les affiches validées les donnent (`affiches-rewayah`, mêmes icônes, même ordre, de gauche à
droite dans toutes les langues) : Facebook et Instagram `@rewayahacademy`, TikTok `@rewayah.academy`, X
`@rewayahA48452`, puis le site (`rewayahacademy.com/fr`) ; le **générique des sources** ; Praxis ; la mention IA.
Ces comptes sont écrits dans `gabarit.js` (`RESEAUX`) : on ne les change que sur ordre du directeur.

Le générique lit la liste `sources` du scénario. Deux colonnes, comme au cinéma : le type à gauche, les œuvres à
droite (titre, puis auteur ou recueil et référence précise, puis adresse). Les types sont classés : Coran, Hadith,
Ouvrage, Livre, Étude, Article, Encyclopédie, Site, puis les autres. **Il reste fixe s'il tient** (270 px de haut,
environ deux à trois sources) ; **sinon il défile vers le haut**, après 1,2 s d'arrêt, à 75 px par seconde environ,
et le plan s'allonge tout seul (4 s au moins). Le gabarit alerte si le défilement dépasse 95 px/s.

- **Aucune vidéo sans générique des sources ; chaque fait, verset ou hadith cité y figure** (alerte sinon).
- Hadith : recueil et numéro. Verset : sourate et numéro. Livre : auteur, titre, édition ou page. Site : nom, article,
  date de consultation. Une source s'écrit **seulement si on l'a ouverte et lue** ; sinon on retire le fait.
- La durée du générique s'ajoute à la vidéo : le garder court (4 à 5 s) ; plus seulement si les sources défilent.

## 7. Les visuels (dessinés en code, en aplats, dans la palette, toujours animés)

| `type` | Réglages | Usage |
| :--- | :--- | :--- |
| `ville` | `etiquette`, `sous_etiquette`, `nom`, `nom_ar`, `quand_etiquette`, `quand_sous`, `quand_nom`, `figurants` (remplace ceux de la rive), `vie: false` | Une ville ancienne au bord d'un fleuve, vivante : palmiers qui se balancent, oiseaux, nuages, fumées, barques et reflets, marché, passants, chameau, lanternes, parallaxe. Un lieu et une époque, puis un nom. |
| `chaine_mots` | `etapes: [ { "mot", "ar": true, "note", "quand", "fort": true } ]`, `feuille` (page de manuscrit qui flotte, défaut oui), `pas` | Un mot qui voyage d'une langue ou d'une époque à l'autre. Trois étapes au plus. |
| `telephone` | `lignes: ["27 + 15 = 42", …]`, `mot`, `sous_mot`, `quand_mot` | Un téléphone qui flotte et calcule, puis montre un mot. Vérifier chaque calcul. Lui donner un `fond` avec `ondes` et `symboles`. |
| `deux_branches` | `maitre: { mot, ar, note, quand }`, `eleves: [ { mot, ar, note, quand, fort }, { … } ]` (deux exactement) | **NOUVEAU (30/11/2026).** Un maître en haut, deux branches qui se tracent, un élève au bout de chacune : un seul fil pour deux noms (Hafs et Shu'ba). Cibles : `maitre`, `eleve1`, `eleve2`. Proposition, pas encore vue par le directeur. |
| `chiffre` | `valeur`, `unite`, `legende`, `decimales`, `quand`, `quand_legende`, `suspense` | Un grand chiffre qui monte (série « Les chiffres »). Sa source va au générique. Le plan n'est jamais vide avant le chiffre : la légende arrive dès le début du plan (`quand_legende`) et un « ? » pâle tient la place du chiffre (`suspense: false` le retire) ; `quand` = l'instant où la voix dit le chiffre. Un mot composé de la légende ne se coupe pas en fin de ligne. |

Ajouter un visuel : une fonction dans `gabarit/page/visuels.js` (elle reçoit la zone de 1080 de large, de y 300
au sol, les réglages, le plan, les outils, et rend la fonction de mise à jour), une ligne dans ce tableau. Il
déclare ses cibles (`o.cible('nom', element)`) et il **bouge** (il compose des figurants, ou anime ses formes).
Règles : aplats de la palette seulement (violet `#8652E6`, violet profond `#4E2983`, lavande `#DCCAFD`, lavande
pâle `#F7F5FE`, encre `#110E20`, blanc ; ombres plates `#6538E4`, `#3A1F63`, `#C9AEFF`) ; aucune photo de tiers,
aucune image générée, aucun visage dessiné, aucune représentation d'un prophète ou d'un compagnon, aucun texte de
manuscrit inventé ; rien qui dépasse sous la ligne du sol ; tout mouvement vient de `T` (jamais de `setTimeout`,
d'animation CSS ni de hasard).

## 7 bis. Les décors animés : la bibliothèque de figurants

**Règle pour toutes les vidéos : l'arrière-plan bouge, discrètement mais en continu.** Les figurants sont dans
`gabarit/page/decors.js`, dessinés en code, sans visage. On les pose dans le `fond` d'un plan (calque plein cadre,
derrière tout, coordonnées de l'image) ou dans les `figurants` d'un visuel (`ville` : coordonnées de la zone, le
sol de la zone est à y 1044).

```json
"fond": [ { "type": "lueurs" }, { "type": "oiseaux", "x": 500, "y": 250, "n": 3, "sens": -1 }, { "type": "symboles", "zone": [60, 640, 500, 1000] } ]
```

Réglages communs : `x`, `y` (y = le sol du figurant), `couleur` et `accent` (noms de la palette : `violet`,
`profond`, `lavande`, `pale`, `encre`, `blanc`, `ombre`, `ombre_profond`, `ombre_lavande`), `phase`. Ceux qui se
déplacent : `sens` (1 vers la droite, -1 vers la gauche), `vitesse` (pixels par seconde), `de`, `a` (bornes entre
lesquelles ils passent et repassent). `x` est la place **au début du plan**.

| `type` | Réglages propres | Ce qui bouge |
| :--- | :--- | :--- |
| `lueurs` | `n`, `zone: [x0, y0, x1, y1]` | Poussières de lumière qui montent : le fond par défaut. |
| `nuages` | `n`, `y`, `etendue`, `vitesse`, `opacite` | Nuages plats qui dérivent. |
| `oiseaux` | `n`, `y`, `vitesse`, `taille` | Un vol qui traverse en battant des ailes. |
| `etoiles` | `n`, `zone` | Scintillement lent (plans de nuit). |
| `palmier` | `h` | Tronc et palmes qui se balancent. |
| `passant` | `h`, `porte`: `panier`, `jarre`, `baton` | Silhouette en robe qui marche, jambes et bras en cadence. |
| `foule` | `n`, `l`, `h` | Des bustes qui bougent chacun à son rythme (une classe, une assemblée, de dos). |
| `marchand` | `echelle` | Étal : auvent qui frémit, marchand qui fait signe. |
| `chameau` | `h`, `charge` | Marche, pattes alternées, cou et queue qui balancent. |
| `barque` | `l`, `voile` | Glisse sur l'eau, tangue, voile qui se gonfle. |
| `eau` | `y` (haut de l'eau), `h`, `l`, `n`, `opacite` | Bande d'eau, reflets qui bougent. |
| `lanterne` | `y` (point d'attache), `l` | Se balance, lueur qui respire. |
| `fumee` | `h`, `n`, `vent` | Volutes qui montent et se défont. |
| `voiture` | `l` | Passe, roues qui tournent (décors d'aujourd'hui). |
| `feuilles` | `n`, `zone` | Feuilles qui tombent en tournant. |
| `symboles` | `signes: ["+", "×"]`, `n`, `zone`, `taille`, `opacite` | Signes qui flottent (calcul, lettres, ponctuation). |
| `ondes` | `r`, `n` | Cercles qui partent d'un point (téléphone, appel, notification). |
| `feuillets` | `n`, `zone`, `echelle` | Pages de manuscrit qui flottent (des lignes, aucun texte). |

Ne rien suspendre ni poser sous y 300 à gauche (la mention IA est à y 265) : une lanterne à x 140, y 190 la recouvre. Choisir les figurants du **lieu** du plan : une ville ancienne (`ville`), une rue d'aujourd'hui (`voiture`,
`passant`, `feuilles`), un écran (`ondes`, `symboles`), une salle (`foule`, `lanterne`). Trois à six figurants
suffisent ; ils restent derrière le sujet et ne passent pas sous un texte. Ajouter un figurant : une fonction dans
`decors.js` (un groupe SVG, ses réglages, elle rend `(T) => …`), une ligne dans ce tableau.

## 8. Zones sûres, sous-titres, tailles, mouvement

- Image de 1080 x 1920. **Rien de lisible au-dessus de y 130** (barre de la plateforme), **ni sous y 1536**
  (légende, boutons : les 20 % du bas), **ni à droite de x 930 sous y 900** (colonne d'icônes, environ 140 px).
- Le sol est à **y 1344**. La bande violet profond en dessous porte **deux lignes de sous-titres**, centrées
  entre x 70 et x 920 :
  1. **l'anglais, piste principale** (décision du directeur) : y 1356 à 1426, 54 px, gras, surligné mot à mot ;
  2. **l'arabe, seconde ligne** : y 1430 à 1530, 62 px en Uthman Taha Naskh (jamais en gras), lavande, **phrase
     entière**, de droite à gauche, un segment par ligne.
  Le français est la voix : il n'est pas sous-titré à l'écran (fichier `_fr.srt`). La « place en bas » visible
  sous y 1536 n'est pas utilisable : la plateforme la recouvre.
- Une ligne arabe de plus de 850 px (environ 34 caractères, moins s'il y a des mots longs) sort de la zone sûre : **couper en segments de 15 à 30 caractères, chacun avec son `quand`** (une ligne plus longue se voit déjà coupée au bord de l'image). L'alerte « sous-titre arabe trop large » se traite toujours. Donner un `quand` à chaque segment après le premier.
- Le gabarit signale une ligne trop large (anglais ou arabe : la couper avec `|` ou en segments), répartit les
  mots sur les passages parlés, et ne laisse aucune ligne finir sur un petit mot orphelin (« a », « the », « of »).
  Trois fichiers sortent : `_fr.srt`, `_en.srt`, `_ar.srt`.
- Texte : 44 px au moins pour ce qui porte le sens, 24 px pour une source ou une mention. Titres en DM
  Sans (600 italique pour la ligne fine, 800 pour la ligne forte), texte en Plus Jakarta Sans, arabe en
  Uthman Taha Naskh (jamais en gras). Pas de tiret long, pas d'emoji.
- Mouvement : un texte arrive en 0,3 à 0,5 s en décélérant, puis ne bouge plus. **Praxis et le décor, eux, ne
  s'arrêtent jamais** (§5 bis, §7 bis). La caméra avance lentement (2,5 % par plan), autour d'un point du sol.
  Entre deux plans de la vidéo, un fondu de 0,12 s puis 0,2 s (jamais sur l'image du directeur, qui change de plan par une coupe nette : §5 ter). Aucun zoom brusque, aucun tremblement, aucun flash, aucun
  texte qui clignote.
- Le logo vient de `assets/brand/logo/blanc/` ; il n'est ni redessiné, ni recoloré, ni animé (il
  apparaît avec son plan, c'est tout).
- Générique de série : le symbole, la bande de la série et le numéro se posent pendant la première seconde,
  **par-dessus** l'accroche ; il n'y a jamais d'écran-titre avant elle, ni d'image vide (Praxis est déjà en marche).

## 9. La fiche de tournage (ce qu'on remet au directeur)

Le script commande : le directeur s'adapte au script, pas l'inverse. La fiche tient sur une page et
suit toujours ce plan. Modèle rempli : `exemples/fiche-tournage-praxis-demande-chatgpt.md`.

1. **En-tête** : série, sujet, durée de la vidéo, durée de la prise demandée, date souhaitée.
2. **Le script complet**, pour qu'il sache à quoi il réagit (il ne dit rien).
3. **Réglages, toujours les mêmes** : téléphone **vertical**, posé (pas tenu à la main), caméra à la
   hauteur des yeux ; **menton relevé**, on voit les épaules, de l'air au-dessus de la coiffe ; fond uni
   et clair, lumière de face, pas de fenêtre dans le dos ; même tenue que d'habitude ; aucun son à
   soigner (le son de la prise est jeté) ; **une seule prise continue, sans couper**, de **15 s au
   moins** ; rester 2 s immobile au début et à la fin ; **bouche fermée du début à la fin**.
4. **Où est Praxis** : « Praxis sera à votre gauche à l'écran. Quand la fiche dit "regardez Praxis",
   tournez la tête du même côté que dans la vidéo du 29/11. » (Si le côté est inversé, le montage
   retourne l'image.)
5. **Le tableau, seconde par seconde** : une ligne par geste, de 2 à 4 s chacune, avec « de … à … s »,
   le geste en mots simples (regard, sourcils, tête, sourire), et la phrase de Praxis à laquelle il
   répond. Rien qui demande un talent d'acteur : pas de larmes, pas de rire, pas de mime, pas d'objet.
   Compter à voix basse dans sa tête ou suivre un chronomètre posé à côté du téléphone.
6. **Ce qu'on fera des images** : quels gestes vont dans quel plan, pour qu'il sache lesquels comptent.
7. **Envoi** : le fichier d'origine (pas une capture, pas un envoi qui compresse), et deux prises si possible.

Prévoir dans le tableau **2 s de plus que le script** pour chaque geste : on coupe, on n'étire jamais.

**Ce qu'on lui demande désormais (30/11/2026, règle du directeur : plans longs calmes).** Il n'y a plus de fiche seconde par seconde ni de gestes à jouer pour la présence continue : on demande **une seule vidéo d'écoute neutre de 2 à 3 minutes**, téléphone vertical posé à hauteur des yeux, menton relevé, épaules visibles, fond clair uni, lumière de face, même tenue, **yeux sur l'objectif**, bouche fermée, **aucun geste, aucun regard vers l'iPad ou vers le bas, aucune main dans le cadre**, simplement écouter en clignant des yeux ; une interruption (se gratter, boire) se signale par 3 s d'immobilité avant et après. Envoi : le fichier d'origine, pas une capture. Chaque tranche de 10 à 20 s propre devient un plan de la bibliothèque (§5 ter). Les deux sections qui suivent valent pour tout autre tournage.
**Leçons du premier vrai tournage (directeur, 29/11/2026, lot 1)** : « pour les scènes j'étais obligé de regarder l'iPad entre chaque scène pour savoir quoi faire, je ne pouvais pas tout mémoriser ; les gestes de la main ne sont pas très réussis car la caméra était très rapprochée ». Constat sur les quatre prises (75 à 126 s pour 31 à 41 s demandées) : on y trouve des morceaux joués de 1 à 5 s, séparés par de longs moments tête baissée sur l'iPad ; les mains sont hors cadre ou maladroites. Donc :
- **La fiche se découpe en courts morceaux de 5 à 10 s**, chacun avec un **repère** (un numéro et le premier mot de la phrase de Praxis, ou un mot-clé : « 3 · Regard Praxis »). Le directeur tourne **morceau par morceau**, en regardant l'iPad **entre deux**, jamais pendant. Une fiche d'une seule prise continue de 30 à 40 s dont il faut tout mémoriser ne marche pas : ne plus en écrire.
- **Au montage, on coupe les regards vers l'iPad** (tête baissée, yeux fermés ou vers le bas) : on garde les morceaux joués, on ne fige jamais, on ne boucle pas, on ne montre jamais un regard sur l'écran. Une fenêtre qu'aucun morceau ne remplit se raccourcit (`coupe_a`) ou passe à un décor `praxis`.
- **Cadrage serré : on demande des gestes du visage, du regard et de la tête** (sourcils, sourire fermé, hochement, regard de côté, tête penchée) **plutôt que des mains**. Des mains seulement si le cadre est plus large (buste entier). Dans l'arche, le bas du cadre est coupé : les mains n'y passent pas.
- **Côté de Praxis** : « à votre gauche à l'écran » a été compris « à ma gauche » (côté droit de l'image). Écrire dans la fiche : « Praxis est à **gauche de l'image de la vidéo finale**, donc tournez-vous vers **votre droite** », ou décider d'avance du miroir (`"miroir": true`) et le dire. Au montage, vérifier le côté sur la prise (les regards « vers Praxis » de la prise, tête tournée vers le bord droit de l'image, demandent `"miroir": true`).
- **Repères pour le montage** : demander 2 s d'arrêt face caméra avant chaque morceau (le directeur lève les yeux de l'iPad, se redresse), pour repérer les débuts sans ambiguïté ; l'AirPod laisse voir le côté (prise miroir : il passe à gauche, sans importance).

## 10. Le son (non négociable)

- **Aucune musique, aucun instrument, aucune note, aucun rythme, aucun battement, aucun tapotement,
  aucun « ding », aucun « whoosh » marqué.** Rien qui fasse penser à de la musique.
- Trois sons seulement, tous du bruit filtré, fondus à l'entrée et à la sortie (`sons.sh`) :
  `ambiance` (fond de pièce, en continu, très bas), `souffle` (entrée de Praxis), `papier` (arrivée d'une
  carte). Pas de son synthétisé avec une hauteur. Les ambiances de lieu du §10 bis sont les seules exceptions
  à « pas de son importé d'une banque » : de vrais enregistrements CC0, retéléchargés par `sons.sh`.
- **Règle : le son ne déborde jamais sur la voix** (directeur, 29/11/2026 : « tu doses bien pour que les sons ne débordent pas sur la voix »). Le mixage est fait ainsi, et se règle dans `son` :
  - **Voix** : -14 LUFS intégrés (`voix_lufs`) ; crêtes vraies <= -1 dBTP (`crete_dbtp`, le limiteur est resserré tant qu'il le faut). Limiteur **allégé** le 30/11/2026 (voix « trop robotique ») : attaque 5 ms, relâche 250 ms (`limiteur_attaque_ms`, `limiteur_relache_ms` ; avant 3 ms et 60 ms) pour ne pas écraser la dynamique de la voix.
  - **Ducking** : dès que Praxis parle, l'ambiance et les effets baissent de **-10 dB** (`duck_db`, `effets_duck_db`). Attaque **80 ms**
    (`duck_attaque_ms`, la baisse commence juste avant la voix), relâche **400 ms** (`duck_relache_ms`) ; un silence de moins de 250 ms
    entre deux mots ne fait pas remonter le son (`duck_garde_ms`) : retour doux entre les répliques, jamais de pompage. Voix détectée
    au-dessus de -45 dBFS (`duck_seuil_db`).
  - **Ambiance** à -36 LUFS quand elle est seule (`ambiance_lufs`), donc vers 20 dB sous la voix entre les répliques et près de 30 dB sous elle pendant la parole.
    Une ambiance par plan possible (`"ambiance"` sur le plan, §5).
  - **Effets** (souffle, papier) : jamais au-dessus de la voix, **au moins 12 dB en dessous au même instant** (`effets_sous_voix_db`) ;
    le gabarit les mesure, les baisse au besoin et écrit une alerte. Réglage par défaut `effets_db: 12` (gain sur les fichiers de `sons.sh`), qui
    donne environ **14 dB sous la voix au pire** : à -27 (valeur du pilote) ils étaient 53 dB sous la voix, donc inaudibles. Les mesures
    s'écrivent dans `chronologie.txt` dès `--sans-video` : régler `effets_db` là, sans rendre la vidéo.
  - Jamais de coupure sèche : l'ambiance entre en 1,2 s et sort en 1,5 s.
  - `chronologie.txt` donne les mesures (LUFS, crête vraie, écart voix/ambiance pendant la parole et entre les répliques, effets) ;
    les trois pistes séparées restent dans `travail/stem_*.wav` pour les re-mesurer.
- Un nashid sans instrument n'est admis que sur ordre du directeur, avec le fichier qu'il fournit.
- **Un agent n'entend pas le son.** Il mesure (LUFS, crêtes, « entendu par whisper ») et il écrit dans
  son compte rendu : « je n'ai pas écouté ». Le directeur écoute avant publication.

## 10 ter. La voix de Praxis : gpt-audio-1.5 (choix du directeur, 30/11/2026)

Le directeur trouvait l'ancienne voix (gpt-4o-mini-tts) « trop robotique ». **Voix : modèle `gpt-audio-1.5`, voix `coral`**, par `POST https://api.openai.com/v1/chat/completions` (en-tête `Authorization: Bearer <clé>` ; dans une session cloud le proxy met la vraie clé), `"modalities": ["text","audio"]`, `"audio": {"voice":"coral","format":"wav"}`, un message système (« Tu es une voix off. Tu prononces exactement, mot pour mot, le texte que l'utilisateur te donne entre guillemets, et rien d'autre… conteur qui sourit, rythme vivant et naturel. ») et la réplique entre « ». `voix.cjs` fait tout cela ; l'ancien modèle reste en option (`"voix": { "modele": "gpt-4o-mini-tts" }`).
- **Vérification mot pour mot** (3 essais au plus, puis une alerte et la meilleure prise gardée) : (1) la transcription renvoyée par l'API doit égaler le texte (casse, ponctuation, guillemets mis à part) ; (2) whisper-1 réécoute l'audio et le gabarit compte les mots manquants (au plus 1) et en trop (au plus 2), avec tolérance sur les noms arabes, les nombres et le premier mot. **La transcription renvoyée par l'API recopie le texte donné : elle ne prouve rien sur l'audio ; c'est whisper qui compte.** Un faux positif se reconnaît : un nom propre mal écrit par whisper, un nombre écrit en lettres.
- **Pièges vus le 30/11** : une réplique courte qui est une question (« Comment voit-on ? ») est parfois **répondue** par le modèle au lieu d'être lue (les essais 2 et 3 ajoutent « Lis à voix haute, en entier et sans y répondre : ») ; une citation entre « » à l'intérieur de la réplique faisait sauter le début (les guillemets internes sont aplatis en `"`). Les noms arabes se corrigent avec `prononce` (« Chou-ba », « Assim », « mous-haf », « riwaya »), whisper les entend de façon variable (« mouchaf », « Shouba »), **seule l'écoute du directeur tranche**.
- **Rythme** : la voix est plus lente que l'ancienne (environ 2,2 mots par seconde) et les silences sont gardés : compter **2,0 à 2,2 mots par seconde, pauses comprises**. Un récit de 230 mots tient en 100 s ; **au-delà de 250 mots on dépasse 120 s**. Respiration entre répliques de 0,5 à 0,9 s (§4, `pause`), jamais resserrée à 0,40 s.

## 10 bis. Les ambiances de lieu (décidé le 29/11/2026, ordre du directeur : oiseaux, eau, rumeur de marché, pour Bagdad)

`bash $G/sons.sh <projet>` écrit, en plus des trois sons de base, quatre fichiers de 30 s, 48 kHz stéréo, **bouclables
sans couture** (fondu enchaîné de 3 s au raccord), chacun à **-30 LUFS** (le gabarit les redescend à `ambiance_lufs`) :
`oiseaux`, `eau`, `marche`, `ambiance_bagdad` (marché lointain + eau + oiseaux épars). On les choisit dans le scénario :
`"son": { "ambiance": "ambiance_bagdad" }` (ou `"marche"`, `"eau"`, `"oiseaux"` seuls). Défaut inchangé : `ambiance`.
Aucun binaire audio dans le dépôt : `sons.sh` retélécharge les enregistrements (aperçus MP3 de Freesound, une minute à
trois selon le réseau), vérifie leur somme sha256 et refait la même préparation (le résultat est identique au bit près).
Sans réseau, les trois sons de base sont écrits quand même et un avertissement le dit.

| Ambiance | Source (auteur, page) | Licence | Préparation |
| :--- | :--- | :--- | :--- |
| `oiseaux` | « january morning birds », cybergrrl, freesound.org/people/cybergrrl/sounds/334526/ | CC0 | bande 3,2 à 9,5 kHz seulement : chants épars de petits oiseaux, pas de motif qui se répète |
| `eau` | rivière du Haut Atlas, felix.blume, freesound.org/people/felix.blume/sounds/156014/ ; fontaine de cour, nickmaysoundmusic, freesound.org/people/nickmaysoundmusic/sounds/460559/ | CC0 | rivière + fontaine (-9 dB), 80 Hz à 7 kHz |
| `marche` | « ramallah_Market », nicotep, freesound.org/people/nicotep/sounds/559874/ | CC0 | deux moments de la prise sommés, 140 Hz à 2,4 kHz : foule lointaine, voix indistinctes ; raies fixes encochées |
| `ambiance_bagdad` | mélange des trois ci-dessus | CC0 | marché 0 dB, eau -5 dB, oiseaux -6 dB |

**Licences et générique.** Les quatre sources sont CC0 : aucune attribution n'est exigée. Par courtoisie, **toute vidéo qui emploie
une ambiance de lieu porte au générique** : `{ "type": "Sons", "titre": "Freesound (CC0)", "auteur": "cybergrrl, felix.blume, nickmaysoundmusic, nicotep", "reference": "ambiances de lieu, domaine public" }`. **Règle pour la suite : toute
nouvelle source sonore est CC0 ou domaine public ; si un jour une source exige une attribution (CC BY), on l'ajoute à
`sources` du scénario (type « Sons », auteur, titre, licence, URL) pour qu'elle figure au générique ; on refuse tout fichier
non commercial.** Vérifier la licence sur la page de chaque fichier, jamais sur la foi d'un titre. Le détail de ce qui est
gardé de chaque fichier est dans `gabarit/sons.sh` (commentaires). Un agent n'entend pas ces sons : il les a mesurés et regardés
au spectrogramme (raies fixes résiduelles très faibles, aucun rythme détecté, crêtes sous -6 dBFS) ; **le directeur les écoute avant toute publication**,
surtout la foule (impossible de garantir qu'aucun mot ne s'y comprend) et les oiseaux (denses par moments).

## 11. Contrôles avant de dire que c'est prêt

Sur `sortie/chronologie.txt` :
1. « Alertes : aucune » (sinon les traiter une à une : image figée, fichier manquant, sous-titre trop large, durée, source absente).
   La piste de Praxis : aucun plan sans action, les « vie » comblent les trous.
2. Première réplique avant 1 s ; durée totale de 20 à 35 s, générique compris.
3. Volume intégré entre -14,5 et -13,5 LUFS.

Sur `voix/mots.json` : le texte « entendu » de chaque réplique dit bien les noms propres et les dates.

**Plans vides** : sur un aperçu pris au début de chaque plan `visuel`, le milieu de l'image porte quelque chose (visuel, grand Praxis, figurants de grande taille). Un titre ou une carte qui n'arrive qu'à la fin de la réplique laisse un plan vide pendant 2 s : avancer son `quand` ou changer de décor.

Sur les **bandes** (`--bandes`, les **regarder**) : une marche (les pieds se posent, il ne glisse pas), un geste qui
pointe (le doigt va vers la cible), un décor (les figurants ont changé de place d'une image à l'autre). Un plan où
dix images de suite sont identiques est un plan figé : y ajouter une action ou un figurant.

Sur les **coupes du directeur** (plans longs) : « Directeur (plans longs, coupes nettes, aucun fondu) » de `chronologie.txt` donne chaque plan, sa source, son cadrage, sa coupe ; **lire les alertes « ALERTE directeur »** (plans de moins de 8 s, passages réutilisés : dire ce qu'il manque dans le compte rendu, ne pas les masquer). Sur une bande à 10 i/s autour de quelques coupes : **aucune image mélangée** (jamais deux têtes à la fois), le cadrage change d'un plan à l'autre, la taille change en douceur (0,7 s) ; **le directeur est à l'écran dans chaque plan, y compris le dernier**.

Sur `sortie/planche_<nom>.jpg` (la **regarder**), et sur des aperçus aux instants douteux :
4. Praxis : yeux intacts (deux ovales d'encre, une pupille blanche), toque au-dessus des yeux, couleurs
   lavande, blanc, violet, encre ; halo continu.
5. Le directeur : tête entière sous l'arche, pas de liseré clair gênant, il regarde vers Praxis quand
   il tourne la tête, bouche fermée, aucune image figée.
6. Rien de lisible hors des zones sûres ; aucun texte coupé, aucun texte qui en touche un autre.
7. Chaque fait affiché est exact et figure au générique avec une source qu'on a lue ; l'anglais et l'arabe sont
   écrits de zéro, justes et idiomatiques (aucune relecture n'est prévue : en cas de doute, la tournure la plus simple).
8. La mention « voix générée par IA » est présente ; le dernier écran porte la série, le logo officiel, les
   réseaux des affiches et le générique des sources, lisible (fixe, ou défilement lent).
9. Fichier : H.264, 1080 x 1920, 30 i/s, AAC 48 kHz (`ffprobe`).

Le compte rendu dit en premier ce qui n'a pas été vérifié (l'écoute, toujours ; le mouvement réel, que les bandes
ne font qu'échantillonner) et ce qui reste une proposition (figurants, caméra, mise en page du dernier écran). « Prêt » veut dire « prêt à être regardé et écouté par le directeur », pas « publié ».

## 12. Ce qu'on ne fait jamais

- De la musique, un son rythmé ou un choc sonore.
- Le faire apparaître ou disparaître brusquement, le couper par un plan sans lui, figer son image plus d'une demi-seconde, le boucler visiblement (directeur, 29/11/2026). **Aucun fondu enchaîné, aucune double exposition, aucun morphing, aucune image qui se mélange sur son image** (directeur, 29/11/2026 : « pas des fondus qui font comme si j'étais un vampire ou un sorcier ») ; **aucun plan de lui de moins de 8 s sans alerte**, aucun aller-retour ni ralenti pour rallonger une source ; aucun état à lui commander (`directeur_etat`) : le scénario ne règle que sa taille.
- Faire parler le directeur, lui prêter une phrase, doubler sa bouche, générer son visage ou sa voix.
- Redessiner ou retoucher Praxis, lui changer les yeux, lui mettre une couleur hors palette ; le faire
  dessiner par un générateur d'images ; réécrire sa marche ou ses gestes ailleurs que dans la simulation de référence.
- Laisser Praxis figé, ou un décor immobile ; un gag sur un verset, un hadith ou un savant.
- Traduire une langue depuis une autre ; livrer un arabe ou un anglais « à faire relire ».
- Une vidéo sans générique des sources ; une référence qu'on n'a pas ouverte ; un compte de réseau inventé.
- Redessiner, recolorer, déformer ou animer le logo.
- Une image générée, une photo de tiers, une photo d'enfant, un témoignage ou un chiffre inventés.
- Un avis religieux, une polémique, une comparaison avec une autre école ; « certifié », « garanti »,
  « gratuit », « le meilleur ».
- Un fait affiché sans l'avoir lu dans une source ; « vérifié » pour ce qu'on n'a pas regardé.
- Un texte sous y 1536 ou dans la colonne de droite ; un écran-titre avant l'accroche.
- Publier, programmer ou envoyer une vidéo : c'est le directeur qui publie.
- Commiter un PNG, une vidéo, une voix ou un SDK ; écrire le dossier d'une vidéo dans le dépôt.

## 13. Les fichiers de cette compétence

| Fichier | Contenu |
| :--- | :--- |
| `gabarit/rendu.cjs` | Chronologie, sous-titres (anglais, arabe, français), mixage, piste de Praxis et vie au repos, appel de Flutter, rendu image par image, encodage, planche, bandes. |
| `gabarit/voix.cjs` | Voix de Praxis (une réplique = un fichier), gpt-audio-1.5 avec double vérification du texte dit, silences naturels gardés, mots horodatés. |
| `gabarit/sons.sh` | Les trois sons de base (bruit filtré) et les quatre ambiances de lieu CC0 (§10 bis), retéléchargées. |
| `gabarit/bibliotheque_analyse.py` | Analyse MediaPipe des prises (pose de la tête, regard, paupières, sourire, bouche), 15 i/s. |
| `gabarit/bibliotheque_segments.json` | Les plans longs calmes retenus dans les prises (section `plans`, à compléter avec toute nouvelle prise d'écoute neutre). |
| `gabarit/bibliotheque_directeur.py` | `construire` : détourage en cache des plans retenus, `index.json`, planche `controle/plans.jpg` ; `candidats` : liste les passages calmes de l'analyse (à regarder avant de les retenir). |
| `gabarit/composer_directeur.py` | Assemble la séquence du directeur d'une vidéo : plans longs choisis seuls, coupes nettes posées sur les débuts de plan de la vidéo ou les pauses de la voix, cadrages alternés (retourné, rapproché), recadrage, luminosité, alertes sur la matière manquante. Aucun fondu. |
| `gabarit/detourer_directeur.py` | Détourage d'une prise du directeur (RobustVideoMatting) : l'installation de RVM y est décrite. |
| `gabarit/page/gabarit.css` | Palette, polices, tailles, zones. |
| `gabarit/page/gabarit.js` | Les composants : générique de série, Praxis (image de la performance), fond, caméra, directeur en arche (ancien mode) et arche continue (grand, médaillon, médaillon bas), titre, cartes, sous-titres, dernier écran (réseaux, générique des sources), cibles. |
| `gabarit/page/decors.js` | La bibliothèque de figurants et de décors animés. |
| `gabarit/page/visuels.js` | Les visuels : `ville`, `chaine_mots`, `telephone`, `chiffre`. |
| `flutter_rendu/rendre_praxis.sh` | Copie le dessin de référence de `praxis-rewayah` (jamais recopié ici), y ajoute les prises de pilotage, lance le rendu. |
| `flutter_rendu/test/performance_praxis_test.dart` | Le pilote de la performance : lit `performance.json`, commande la simulation de référence, écrit une image par image. |
| `flutter_rendu/test/rendu_praxis_test.dart` | Anciens clips fixes (expressions seules) : utile pour une image fixe, plus pour une vidéo. |
| `exemples/pilote-hier-al-khwarizmi.json` | Le scénario du pilote v2 (série « Hier ») : piste d'actions, fond animé, trois langues, sources. |
| `exemples/fiche-tournage-praxis-demande-chatgpt.md` | Une fiche de tournage remplie, et le découpage prévu. |
