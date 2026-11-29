---
name: video-rewayah
description: Le gabarit de montage des vidéos courtes de Rewayah Academy (TikTok, Reels Facebook, 1080 x 1920, 30 i/s) - le duo Praxis (seule voix) et le directeur (présence silencieuse), le fichier de scénario, la fiche de tournage remise au directeur, les commandes de rendu, les règles de son, les zones sûres et les contrôles avant livraison. À lire AVANT d'écrire un scénario de vidéo courte, de préparer un tournage du directeur, de monter, de rendre ou de corriger une vidéo des séries « Hier », « Une minute de cours », « Praxis demande », « Parent, 30 secondes », « Les chiffres », « Réponse au commentaire », « Dans la classe ». Évite un montage refait à la main, un son qui fait penser à de la musique, un texte caché par l'interface de la plateforme, un fait non sourcé, un Praxis redessiné.
---

# Vidéos courtes Rewayah : le gabarit

Version du 29/11/2026. Une vidéo = **un fichier `scenario.json`**. On n'écrit pas de code de montage
pour une nouvelle vidéo : on remplit le scénario, on lance trois commandes, on regarde la planche.
On ne touche au code de `gabarit/` que pour ajouter un visuel (§7) ou sur demande du directeur.

Lire aussi, avant : `praxis-rewayah` (en entier), `marque-rewayah`, `mots-rewayah`.

## 0. Ce qui est décidé, ce qui est proposé

**Décidé par le directeur (29/11/2026).** Le fil est « la transmission ». Un vrai cours, court, sourcé,
calme, chaleureux ; jamais polémique, jamais tape-à-l'œil. Praxis est la seule voix (en français) ; le
directeur ne parle jamais, il réagit. Sous-titres en anglais. Aucune musique. Voix « coral ».

**Proposé par ce gabarit, à valider par le directeur sur le pilote** (tant qu'il n'a pas répondu, ce sont
des propositions, à présenter comme telles) : le directeur en noir et blanc dans une arche violet
profond ; la bande violet profond sous la ligne du sol qui porte les sous-titres ; la bande lavande
inclinée pour le nom de la série ; la mention « Praxis · voix générée par IA » en haut de chaque image ;
Praxis qui sourit au repos ; la carte de fin ; les trois sons de bruit filtré ; les sous-titres mot à mot
répartis sur la durée de la phrase.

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
  elements/praxis/<clip>/          écrits par rendre_praxis.sh (une fois, réutilisables d'une vidéo à l'autre)
  elements/directeur_alpha/%04d.png  la prise du directeur détourée (detourer_directeur.py)
  elements/sons/                   écrits par sons.sh (une fois)
  sortie/                          <nom>.mp4, <nom>_fr.srt, <nom>_en.srt, planche_<nom>.jpg, chronologie.txt
```

Aucun PNG, aucune vidéo, aucun SDK dans le dépôt. Le dépôt ne garde que cette compétence.

## 3. Les étapes, dans l'ordre

`G` = `.claude/skills/video-rewayah/gabarit`. Il faut Node 22, ffmpeg, Playwright avec Chromium
(`npm root -g` doit contenir `playwright`), et, pour Praxis, le SDK Flutter dans le `PATH`.

1. **Écrire le script** (§4) et le faire valider. Vérifier chaque fait dans une source qu'on a lue ; la
   noter dans la carte « Source ».
2. **Fiche de tournage** au directeur (§9), s'il manque des images de lui. Le script commande : la fiche
   lui dit quoi jouer, seconde par seconde. Sans nouvelle prise, on monte sans lui (décors `praxis` et `visuel`).
3. **Détourer la prise** : `python3 $G/detourer_directeur.py prise.mp4 <projet>` puis **regarder**
   `elements/controle_detourage.jpg` et noter, seconde par seconde, ce qu'il fait (c'est ce relevé qui
   remplit `directeur.de` et `directeur.a`). Vérifier de quel côté de l'écran il regarde.
4. **Praxis** (une fois par machine) : `.claude/skills/video-rewayah/flutter_rendu/rendre_praxis.sh /tmp/rendu_praxis <projet>/elements/praxis`
   (moins d'une minute). Un seul clip : ajouter `bouche,sourire` en troisième argument.
5. **Sons** (une fois) : `bash $G/sons.sh <projet>`.
6. **Voix** : `node $G/voix.cjs --projet <projet> --mots`. Lire la ligne « entendu par whisper » de chaque
   réplique : si un mot est écorché, ajouter `"prononce"` à la réplique et relancer avec `--refaire <id>`.
7. **Caler** : `NODE_PATH=$(npm root -g) node $G/rendu.cjs --projet <projet> --nom <nom> --sans-video`
   écrit `sortie/chronologie.txt` : l'heure de chaque plan, de chaque réplique et de chaque mot
   (`04+5.52` veut dire 5,52 s après le début de la réplique 04). On s'en sert pour remplir les `quand`.
8. **Aperçus** : même commande avec `--apercu 1,4.3,12` : des images fixes en quelques secondes. Les regarder.
9. **Rendu** : même commande sans option (environ 1 min 30 pour 30 s de vidéo).
10. **Contrôles** du §11, sur la planche et sur la chronologie. Corriger, relancer.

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
- Sous-titres : chaque réplique porte sa traduction anglaise (`en`), naturelle, pas mot à mot.

## 5. Le fichier de scénario

```json
{
  "serie": "Hier",
  "titre": "D'où vient le mot « algorithme » ?",
  "numero": "Épisode 1",
  "repliques": [
    { "id": "01", "texte": "Petite question…", "en": "Quick question…" }
  ],
  "plans": [
    { "decor": "duo", "repliques": ["01"] }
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
| `mention_ia` | Texte de la mention permanente. Défaut : « Praxis · voix générée par IA ». On ne la retire pas. |
| `voix` | Facultatif : `{ "voix", "modele", "consigne", "silence_max" }`. Défaut : coral, gpt-4o-mini-tts, la consigne validée, 0,40 s. |
| `son` | Facultatif : `{ "voix_lufs": -14, "ambiance": "ambiance", "ambiance_lufs": -46, "effets_db": -27 }`. `"ambiance": ""` la retire. |

**Une réplique.** `id` (deux chiffres, c'est aussi le nom du fichier de voix) ; `texte` (français,
affiché dans le SRT) ; `en` (anglais) ; facultatifs : `prononce` (graphie donnée à la voix quand le texte
se lit mal), `silence_max` (silence interne le plus long, en secondes), `avant` (silence avant, défaut
0,1 s ; 0,3 s pour la toute première), `pause` (silence après, défaut 0,25 s).

**Un plan.** Les plans se suivent ; la durée d'un plan est celle de ses répliques.

| Clé | Rôle |
| :--- | :--- |
| `decor` | `duo` (Praxis à gauche, directeur à droite), `praxis` (Praxis seul, grand), `visuel` (un visuel, Praxis petit en bas à gauche), `fin` (carte de fin). |
| `repliques` | Les `id` dites pendant ce plan, dans l'ordre. Une réplique n'appartient qu'à un plan. |
| `duree_min` | Durée minimale en secondes (plan sans réplique, ou pour laisser respirer). |
| `coupe_a` | Coupe le plan au milieu d'une réplique : `"05+3.2"`. Le plan suivant commence là pendant que la voix continue. |
| `praxis` | `false` pour l'ôter ; sinon `{ "entree": true, "sortie": true, "x": 250, "largeur": 500, "expressions": [ { "quand": "02+1.0", "expression": "etonne" } ] }`. |
| `directeur` | `{ "de": 0, "a": 5.6, "vitesse": 1, "miroir": false, "cadre": { "echelle": 0.62, "dx": 0, "dy": 0 } }` : les secondes de la prise à jouer. |
| `titre` | `{ "fin": "D'où vient le mot", "fort": "« algorithme » ?", "quand": "02+0.3", "petit": false, "souligne": true, "largeur": 880, "haut": 330 }` : une ligne fine, une ligne forte. |
| `visuel` | `{ "type": "...", ... }`, voir §7. Seulement avec `decor: "visuel"` (ou `praxis`). |
| `cartes` | Liste de cartes, voir §6. |
| `sons` | `[ { "quand": 1.2, "son": "souffle" } ]`. Rarement utile : les cartes et l'entrée de Praxis ont déjà leur son. |
| `fin_video` | Pour `decor: "fin"` : `{ "appel": "Une phrase courte.", "sur": "Une série de Rewayah Academy", "mention": "..." }`. |

**`quand`.** Partout où une clé s'appelle `quand` ou commence par `quand_` : un **nombre** = secondes
depuis le début du plan ; un **texte `"04+5.5"`** = 5,5 s après le début de la réplique 04 (lire
`chronologie.txt`). Toujours préférer la seconde forme : elle suit la voix si on régénère une réplique.

**Praxis.** Au repos et quand il parle, il garde la même pose souriante : sa bouche suit le volume de
la voix (neuf ouvertures), il cligne, il respire. Une `expression` joue un clip puis tient la pose jusqu'à
ce qu'il reparle (ou `"jusqua": 1.5` secondes). Clips rendus : `sourire`, `joie`, `etonne`, `reflexion`,
`gene`, `regard_droite`, `regard_gauche`, `clignement`, `neutre_respire` ; `"neutre"` rend la pose de repos.
Une autre expression de `praxis-rewayah` (§4 de sa fiche) s'ajoute dans `flutter_rendu/test/rendu_praxis_test.dart`
par une ligne `await expression('desole', Expr.desole);` puis un nouveau rendu : on ne dessine rien.
`entree: true` sur le premier plan (il apparaît avec un souffle), `sortie: true` si l'on veut qu'il parte.

**Le directeur.** Il est à droite, Praxis à gauche : il doit regarder vers la **gauche de l'écran** quand
il regarde Praxis ; sinon `"miroir": true`. Le gabarit alerte si le plan dure plus que les images données
(image figée) et si `vitesse` sort de 0,8 à 1,1. On n'utilise pas deux fois le même passage dans une
vidéo, on ne boucle pas, on ne fige pas : s'il manque des images, on passe à un décor `visuel`.

## 6. Les cartes

```json
{ "type": "fait", "sur": "Source", "texte": "Son traité de calcul, traduit en latin au *XIIᵉ siècle*.", "source": "…", "quand": "04+2.2", "position": "bas" }
{ "type": "citation", "ar": "…", "texte": "La traduction", "source": "Référence exacte", "position": "milieu" }
```

`*mot*` met en gras. `position` : `haut`, `milieu`, `bas` (défaut ; à droite de Praxis dans un décor
`visuel`). `gauche`, `haut`, `largeur` en pixels pour un cas particulier. Une carte arrive avec le son
`papier` (`"son": false` pour le retirer). Une carte « fait » porte toujours sa source, en clair et
courte. La carte « citation » sert à une parole rapportée avec sa référence ; **un verset du Coran ou un
hadith ne s'y met qu'avec le texte et la référence fournis par le directeur**, jamais de mémoire, jamais
traduit par l'agent, et jamais avec le logo dans la carte.

## 7. Les visuels (dessinés en code, en aplats, dans la palette)

| `type` | Réglages | Usage |
| :--- | :--- | :--- |
| `ville` | `etiquette`, `sous_etiquette`, `nom`, `nom_ar`, `quand_etiquette`, `quand_sous`, `quand_nom` | Une ville ancienne en silhouette (dômes, tours, palmiers) : un lieu et une époque, puis un nom. |
| `chaine_mots` | `etapes: [ { "mot", "ar": true, "note", "quand", "fort": true } ]`, `feuille` (page de manuscrit, défaut oui), `pas` | Un mot qui voyage d'une langue ou d'une époque à l'autre. Trois étapes au plus. |
| `telephone` | `lignes: ["27 + 15 = 42", …]`, `mot`, `sous_mot`, `quand_mot` | Un téléphone qui calcule, puis montre un mot. Vérifier chaque calcul. |
| `chiffre` | `valeur`, `unite`, `legende`, `decimales`, `quand` | Un grand chiffre qui monte (série « Les chiffres »). Le chiffre a une source, dans une carte. |

Ajouter un visuel : une fonction dans `gabarit/page/visuels.js` (même forme que les autres : elle reçoit
la zone de 1080 x 1104, les réglages, le plan, les outils, et rend la fonction de mise à jour), une
ligne dans ce tableau. Règles : aplats de la palette seulement (violet `#8652E6`, violet profond
`#4E2983`, lavande `#DCCAFD`, lavande pâle `#F7F5FE`, encre `#110E20`, blanc ; ombres plates `#6538E4`,
`#3A1F63`, `#C9AEFF`) ; aucune photo de tiers, aucune image générée, aucun visage dessiné, aucune
représentation d'un prophète ou d'un compagnon, aucun texte de manuscrit inventé ; rien qui dépasse sous
la ligne du sol ; tout mouvement vient de `T` (jamais de `setTimeout`, d'animation CSS ni de hasard).

## 8. Zones sûres, tailles, mouvement

- Image de 1080 x 1920. **Rien de lisible au-dessus de y 130** (barre de la plateforme), **ni sous y 1536**
  (légende, boutons : les 20 % du bas), **ni à droite de x 930 sous y 900** (colonne d'icônes).
- Le sol est à y 1404. Les sous-titres vivent entre y 1424 et y 1524, sur la bande violet profond,
  centrés entre x 70 et x 920. Le gabarit signale une ligne de sous-titre trop large.
- Texte : 44 px au moins pour ce qui porte le sens, 24 px pour une source ou une mention. Titres en DM
  Sans (600 italique pour la ligne fine, 800 pour la ligne forte), texte en Plus Jakarta Sans, arabe en
  Uthman Taha Naskh (jamais en gras). Pas de tiret long, pas d'emoji.
- Mouvement : tout arrive en 0,3 à 0,5 s en décélérant, puis ne bouge plus. Entre deux plans, un fondu
  de 0,12 s puis 0,2 s. Aucun zoom brusque, aucun tremblement, aucun flash, aucun texte qui clignote.
- Le logo vient de `assets/brand/logo/blanc/` ; il n'est ni redessiné, ni recoloré, ni animé (il
  apparaît avec son plan, c'est tout).
- Générique : le symbole, la bande de la série et le numéro se posent pendant la première seconde,
  **par-dessus** l'accroche ; il n'y a jamais d'écran-titre avant elle.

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

## 10. Le son (non négociable)

- **Aucune musique, aucun instrument, aucune note, aucun rythme, aucun battement, aucun tapotement,
  aucun « ding », aucun « whoosh » marqué.** Rien qui fasse penser à de la musique.
- Trois sons seulement, tous du bruit filtré, fondus à l'entrée et à la sortie (`sons.sh`) :
  `ambiance` (fond de pièce, en continu, très bas), `souffle` (entrée de Praxis), `papier` (arrivée d'une
  carte). Pas de son importé d'une banque, pas de son synthétisé avec une hauteur.
- Niveaux : mixage à **-14 LUFS** intégrés (la voix), crêtes sous -1,5 dB, ambiance vers **-46 LUFS**,
  effets à -27 dB. Jamais de coupure sèche : l'ambiance entre en 1,2 s et sort en 1,5 s.
- Un nashid sans instrument n'est admis que sur ordre du directeur, avec le fichier qu'il fournit.
- **Un agent n'entend pas le son.** Il mesure (LUFS, crêtes, « entendu par whisper ») et il écrit dans
  son compte rendu : « je n'ai pas écouté ». Le directeur écoute avant publication.

## 11. Contrôles avant de dire que c'est prêt

Sur `sortie/chronologie.txt` :
1. « Alertes : aucune » (sinon les traiter une à une : image figée, fichier manquant, sous-titre trop large, durée).
2. Première réplique avant 1 s ; durée totale de 20 à 35 s.
3. Volume intégré entre -14,5 et -13,5 LUFS.

Sur `voix/mots.json` : le texte « entendu » de chaque réplique dit bien les noms propres et les dates.

Sur `sortie/planche_<nom>.jpg` (la **regarder**), et sur des aperçus aux instants douteux :
4. Praxis : yeux intacts (deux ovales d'encre, une pupille blanche), toque au-dessus des yeux, couleurs
   lavande, blanc, violet, encre ; halo continu.
5. Le directeur : tête entière sous l'arche, pas de liseré clair gênant, il regarde vers Praxis quand
   il tourne la tête, bouche fermée, aucune image figée.
6. Rien de lisible hors des zones sûres ; aucun texte coupé, aucun texte qui en touche un autre.
7. Chaque fait affiché est exact et sourcé ; l'arabe est correct (le faire relire si l'on ne sait pas).
8. La mention « voix générée par IA » est présente ; la carte de fin porte la série et le logo officiel.
9. Fichier : H.264, 1080 x 1920, 30 i/s, AAC 48 kHz (`ffprobe`).

Le compte rendu dit en premier ce qui n'a pas été vérifié (l'écoute, toujours) et ce qui est une
proposition. « Prêt » veut dire « prêt à être regardé et écouté par le directeur », pas « publié ».

## 12. Ce qu'on ne fait jamais

- De la musique, un son rythmé ou un choc sonore.
- Faire parler le directeur, lui prêter une phrase, doubler sa bouche, générer son visage ou sa voix.
- Redessiner ou retoucher Praxis, lui changer les yeux, lui mettre une couleur hors palette ; le faire
  dessiner par un générateur d'images.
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
| `gabarit/rendu.cjs` | Chronologie, sous-titres, mixage, bouche de Praxis, rendu image par image, encodage, planche. |
| `gabarit/voix.cjs` | Voix de Praxis (une réplique = un fichier), silences resserrés, mots horodatés. |
| `gabarit/sons.sh` | Les trois sons, en bruit filtré. |
| `gabarit/detourer_directeur.py` | Détourage de la prise du directeur (RobustVideoMatting). |
| `gabarit/page/gabarit.css` | Palette, polices, tailles, zones. |
| `gabarit/page/gabarit.js` | Les composants : générique, Praxis, directeur en arche, titre, cartes, sous-titres, fin. |
| `gabarit/page/visuels.js` | Les visuels : `ville`, `chaine_mots`, `telephone`, `chiffre`. |
| `flutter_rendu/rendre_praxis.sh`, `flutter_rendu/test/rendu_praxis_test.dart` | Rendu des clips de Praxis depuis le dessin de référence de `praxis-rewayah` (qui n'est pas recopié ici). |
| `exemples/pilote-hier-al-khwarizmi.json` | Le scénario du pilote (série « Hier »). |
| `exemples/fiche-tournage-praxis-demande-chatgpt.md` | Une fiche de tournage remplie, et le découpage prévu. |
