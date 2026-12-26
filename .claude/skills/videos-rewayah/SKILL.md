---
name: videos-rewayah
description: Produire les vidéos courtes de Rewayah Academy (TikTok, Reels, Shorts, Facebook, publicités d'inscription) dans les deux styles approuvés par le directeur le 22/12/2026 - le dialogue de Sayyid Bilal et Sayyida Khadija, et un seul présentateur - avec les voix, les images, les bruitages, les sous-titres français et anglais et la fin officielle. À lire AVANT d'écrire, de fabriquer, de refaire ou de corriger une vidéo - idée, accroche, texte, voix, dessin, son, sous-titres, écran de fin, publication. Contient la recette d'écriture, le format d'un texte, la liste des images prêtes, les commandes de la fabrique et les règles qui ne se discutent plus.
---

# Les vidéos de Rewayah Academy

Une vidéo = **un seul fichier de texte**. La fabrique fait le reste : voix, choix des prises, mise en scène, images, bruitages,
sous-titres, fin, contrôle. Le code est dans le dépôt `rewayah-academy-official-app`, dossier `outils/video/` (branche
`claude/peaceful-babbage-kw51qm` tant qu'elle n'est pas dans `main`). Lire aussi `mots-rewayah` et `marque-rewayah`.

## 1. Ce que le directeur a décidé (ne pas le redemander)

| Quand | Décision |
| :--- | :--- |
| 22/12/2026 | « J'aime bien les 2 styles surtout le dialogue » : le dialogue est la règle, une voix seule l'exception. |
| 22/12/2026 | « plus chaleureux entre les deux, avec une voix moins monotone, et plus naturelle ». |
| 22/12/2026 | Voix de la vidéo 6 A et de la vidéo 11 approuvées : ce sont **les** voix (section 5). |
| 22/12/2026 | « les effets sonores liés aux transitions sont trop forts » : baissés dans `moteur2.tsx` (`niveau`). Ne pas les remonter. |
| 22/12/2026 | « Toujours pense à donner de la valeur, et pour les pubs à s'inscrire traite les douleurs, les inquiétudes, les problèmes ». |
| 22/12/2026 | Les inscriptions 2027 sont celles de la **troisième promotion** ; WhatsApp officiel : **+44 20 4620 6465** (écran de fin). |
| 22/12/2026 (après-midi) | Les 78 premières vidéos sont **confirmées** : « Ça ne veut pas dire que tu dois changer les vidéos. » « Les voix sont bien, sont bonnes. » |
| 22/12/2026 | « Exploiter » les deux personnages **à fond** : petits scénarios, on les suit d'un épisode à l'autre, humour, « il faut oser parfois toucher des sujets ». Leur fiche et les séries : `docs/current/marque/masterplan-videos/SAISON-1-BILAL-ET-KHADIJA.md` (à lire avant d'écrire). |
| 22/12/2026 | « À exploiter » sur une vidéo = il est d'accord **et** il en veut plusieurs autres, qui font le tour du sujet. |
| 22/12/2026 | **Publier : deux par jour, matin et soir, sur ses pages TikTok et Facebook**, avec les quotas gratuits ; « l'heure doit être le soir en Guinée » (section 10). |
| 22/12/2026 | « L'académie n'est pas que pour les débutants, c'est pour tout le monde, même ceux qui cherchent des ijaza dans plusieurs rewayat. » |
| 22/12/2026 | Illustrer davantage, « comme le chien et le cœur » : petites illustrations (`i`, section 7). |
| 22/12/2026 (soir) | Sur « Elle triche ! » (83) : « Hahaha 😂 j'en veux plus. Imagine si les personnages étaient plus impliqués comme du Disney ? Qu'ils adoptaient des rigolades hyper drôles ? Je ne dis pas de changer ce qui existe ». Sur 93, 102 et 103 : « J'adore […] j'en veux plus ». Le modèle du ton, c'est eux. |
| 22/12/2026 (soir) | « Les illustrations abstraites actuelles ne sont plus aussi attractives » : dans une vidéo **nouvelle**, montrer des gens, des mains, des objets vrais plutôt que des arches noires. Une **mini-série animée** (corps entiers, décors, suspense) a sa propre session : `docs/current/marque/mini-serie/` ; ses personnages serviront ensuite ici. |
| 24/12/2026 | « Tu ne penses jamais aux thumbnails même pour les vidéos déjà publiées, et pourtant c'est important, ça doit attirer l'œil et donner envie de cliquer. » **Aucune vidéo sans sa vignette** (section 11). |
| 25/12/2026 (soir) | **L'académie n'est pas que pour les enfants** (dit à la session des réseaux, rapporté par le pilote ; il a changé lui-même le titre du grand film : « … pour enfants **et adultes** … », ne jamais remettre l'ancien). Une vidéo qui parle à tous finit par « Les inscriptions sont ouvertes, pour enfants et adultes : … », avec `#musulman`. « Inscrivez votre enfant » et `#parentsmusulmans` restent aux vidéos qui parlent à un parent de **son** enfant. Vaut pour le texte, le titre **et les mots écrits à l'écran**, dernière image comprise. |
| 26/12/2026 | « tout ce qui est vidéo est laissé à la session de réseaux sociaux » (dit au pilote). Elle programme, relit et décide avec lui ; la passation est une seule page : https://claude.ai/artifact/Su3nTkQYkSCwVJbPyHQpvi. |
| 25 et 26/12/2026 (rapporté par la session des réseaux) | Pour les **nouvelles** vidéos de promotion, plus de dialogues dessinés : d'abord une vraie stratégie, fondée sur ce qui marche déjà, réseau par réseau. Et beaucoup plus de vidéos qui font participer, surtout sur YouTube. Celles qui sont programmées restent toutes. |
| 19/12/2026 | Les références se lisent pour leur leçon, « on ne va pas tout prendre à la lettre » ; la porte est un décor, pas un personnage. |

**Une vidéo nouvelle n'est publiée qu'après son « Je garde » sur la page** (section 9). Les 78 premières l'ont.

## 2. Fabriquer, en quatre commandes

```bash
cd outils/video/serie-voix
bash installer-dialogue.sh                                  # session neuve seulement (voix, 5 min)
bash restaurer.sh                                           # bruitages et sons rangés en privé
python3 verifier.py v80                                     # relit le texte : fautes, mots interdits, repères d'images
export ATELIER=/tmp/atelier-videos LOT=14
bash usine.sh voix 2 v80 v81 …                              # deux prises de chaque, d'un seul souffle
bash usine.sh mesurer v80 v81 …                             # coupe, choisit la meilleure prise, cale chaque mot et la bouche
bash usine.sh planche planche.png v80 v81 …                 # une image par phrase : TOUJOURS regarder avant de rendre
bash usine.sh rendre v80 v81 …                              # studio/out/v80-fini.mp4 + sous-titres .srt à part
bash usine.sh entendre v80 v81 …                            # réécoute les vidéos finies et les compare au texte
bash usine.sh prononciation v80 v81 …                       # les sons mal dits, que « entendre » ne peut pas entendre
bash usine.sh page <dossier>                                # la page où le directeur regarde, choisit, télécharge (section 9)
```

- **L'image se filme avec notre moteur, gratuit** (depuis le 23/12/2026, `studio/src/serie-animee/MOTEUR.md`) : `usine.sh` s'en sert tout seul. Ne plus lancer `npx remotion` : l'ancien outil devient payant dès la quatrième personne.
- Pour beaucoup de vidéos : `bash usine.sh file taches.txt` exécute les lignes une par une ; on peut en ajouter pendant ce temps.
- Durées sur quatre cœurs : 14 textes par lot, dix à douze minutes de voix ; mesures, une demi-minute par prise ; rendu, une minute par
  vidéo. Cinquante vidéos de zéro : cinq heures environ, dont la moitié sans rien faire.
- **Une seule tâche lourde à la fois.** Une planche, un test ou un rendu pendant l'enregistrement le rend deux à trois fois plus lent.
- `mesurer` finit par une ligne par vidéo. **La mélodie** dit si la voix chante ou s'aplatit : sous 2,3, refaire une prise
  (`voix 2 vNN`, puis `mesurer`) ; la meilleure prise est choisie réplique par réplique. **`A REFAIRE`** : un mot manque, ou le modèle a
  prêté la réplique à l'autre voix (cela arrive sur une réplique très courte) ; une prise de plus suffit presque toujours, sinon
  allonger un peu la réplique.
- Refaire quelques voix seulement : `voix 3 v25:4 v46 v70` (quatre prises pour v25, trois pour les autres, dans le même lot). Une réplique
  de un ou deux mots dite par la mauvaise voix à chaque prise : l'allonger (« Montre ! » est devenu « Une autre lettre ? Vas-y, montre ! »).
- Imposer une prise (un mot qui traîne, un nombre mal dit, surtout dans la première phrase) : `$ATELIER/repliques/v46/force.json`,
  `{"l1": "p02"}`, puis `mesurer v46`.
- `rendre` refuse une vidéo à laquelle il manque une voix (`complet.py`).
- **Poids** : 7,5 Mo au plus, sinon la vidéo n'entre pas dans le Drive. Un film un peu trop lourd se refait avec `crf: 19` au lieu de 18 dans une copie de `courte.mjs` (7,8 Mo deviennent 7,0) ; jamais en recompressant le film fini.
- Ranger dans le dépôt Hugging Face **privé** : `bash sauver.sh <dossier> <chemin>`. **Le dépôt GitHub est public : jamais de
  voix, de `studio/public/audio/v*` ni de `studio/out/` dans un commit.**

## 3. Écrire : la recette

**D'abord la personne, pas l'académie.** Une vidéo part d'une seconde de la vie de celui qui regarde : l'enfant qui dit « je veux pas
y aller », dix-huit heures et personne à l'écran, les lèvres qui bougent pour faire semblant de lire.

Les trois leçons des « vieux experts » envoyés par le directeur :
1. **Peins-moi une scène.** Jamais une liste de qualités (« classes en direct, enseignant attitré… » : *je dors*). On montre le moment
   que le parent attend : la petite voix au bout du couloir, la grand-mère au téléphone.
2. **Coupe le son.** Sans le son, on comprend encore. L'image reste, les mots s'oublient : une image forte par idée.
3. **Commence au sommet.** La première phrase est le moment le plus fort, puis on revient en arrière. L'un pose la question que la
   personne se pose ; l'autre répond.

**Structure (30 à 45 secondes, 10 à 14 répliques, 85 à 115 mots)**

| Moment | Ce qu'il fait | Exemple |
| :--- | :--- | :--- |
| 1. Accroche, 9 mots environ | surprend, sans introduction | « Il se trompe en récitant. Ne dites rien. » |
| 2. L'autre réagit | dit tout haut ce que la personne pense | « Rien ? Mais il faut le corriger ! » |
| 3. Le renversement | une idée, une seule, prouvée (verset, hadith, chiffre, bon sens) | « Compte jusqu'à trois. » |
| 4. Le geste | ce qu'on fait **ce soir**, en une phrase | « Donne-lui le premier son du mot. » |
| 5. La demande | une seule : envoyer, enregistrer, écrire en commentaire, s'inscrire | « Enregistrez ces trois étapes. » |
| 6. L'adresse | « … on est là : rewayahacademy.com. » | dite par l'un, le logo arrive |

- **Vidéo de valeur** (deux sur trois) : utile même si la personne ne s'inscrit jamais. L'académie n'arrive qu'à la dernière phrase.
- **Vidéo d'inscription** (`"famille": "inscription"`) : part d'une peur vraie, lui donne raison (« Tu as raison. »), répond par **un
  fait**, reste honnête (« s'il y a un bon enseignant près de chez vous, allez d'abord le voir »). L'écran de fin annonce alors
  « Inscriptions 2027 ouvertes, troisième promotion d'élèves » (à changer dans `Fin`, `moteur2.tsx`, à la promotion suivante).
- **Le ton** : ils se disent « tu », comme un frère et une sœur ; à la personne qui regarde, toujours « vous ». Des phrases de la vraie
  vie : « Aïe. », « Attends, je note ! », « Là, tu m'intéresses. » Un trait d'humour, jamais de moquerie. Chacun apporte quelque chose.
- **Un français que tout le monde comprend** (directeur, 19/12/2026 : « aucune tournure qu'un parent qui parle mal le français ne comprendrait pas » ; et « Rien compris » sur la 116, le 23/12) : jamais une vidéo
  qui tient sur un jeu de mots ou sur les deux sens d'un mot, ni une première phrase qui demande de connaître déjà une sourate.
- **Varier** : jamais deux accroches du même genre de suite (question, chiffre, scène, phrase d'enfant, interdit, test, silence).

**Interdit, partout** : un prix ; « garanti », « certifié », « gratuit », « 100 % » ; une durée ou un résultat promis ; un pays ou un
continent ; « l'école » pour dire l'académie ; un témoignage ou un chiffre inventé ; le tiret long. `verifier.py` en arrête une partie.

**Faits permis pour l'inscription** (site public et application, relus le 22/12/2026 ; les revérifier) : trois séances par semaine, même
enseignant ; 3 à 5 enfants (1 h, avec une pause), 3 à 6 adultes (1 h 30) ; dès 6 ans, une classe par tranche d'âge (6-9, 10-13, 14-17,
18 et plus) ; compte rendu de l'enseignant après chaque séance ; visite d'observation quand la classe est ouverte à l'observation ;
enseignant absent : remplacé, sinon la séance est due ; élève absent : la classe avance, il rattrape seul ; pause d'un mois demandée sept
jours avant, non facturée ; premier mois payé avec la demande, rendu en entier si la classe n'ouvre pas ; quatorze jours pour arrêter ;
langues : poular, malinké, français, anglais, portugais et d'autres ; classes de femmes avec une enseignante.

## 4. La religion : aucune erreur permise

- Une parole du Coran, du Prophète ﷺ ou d'un savant ne vient **que** de la banque `studio/src/pubs/serie2/sources.json`, jamais retapée. Pour en
  ajouter une : `serie-voix/sources_liste.py` (depuis un article relu), ou `serie-voix/paroles_verifiees.json` (texte copié du recueil, numéro vérifié
  sur sunnah.com, adresse et date notées), puis `python3 sources.py`. Prendre la version que les gens connaissent (le directeur, sur le musc : « Je ne
  connais pas cette version »). Une parole neuve s'annonce dans `AVANT` pour qu'il la relise.
  La voix dit la traduction de l'article, mot pour mot ou raccourcie sans rien changer au sens.
- La voix ne prononce jamais l'arabe coranique. `ﷺ` s'écrit après « le Prophète » ; la voix dit « paix et salut sur lui » tout seule.
- **Plus sévère depuis le 24/12/2026** (écrit par le directeur à sa session des réseaux, lu dans ses notes) : « Le Coran, une invocation ou le nom d'Allah ne sont jamais dits par une voix de synthèse. » Donc, pour toute nouvelle vidéo, la
  traduction d'un verset se lit à l'écran et la voix se tait. **Vingt vidéos sont refaites ainsi le 25/12** : 3, 8, 12, 19, 20, 23, 24, 25, 30, 31, 32, 33, 67, 86, 92, 93, 97, 98, 100, 107. Elles attendent le « Je garde » du directeur sur la page
  « La voix se tait devant le verset » (adresse dans la passation) ; aucune n'a de date, sauf la 24, dont la version de la session des réseaux reste prévue le 3 janvier tant qu'il n'a pas gardé la nouvelle. Restent à refaire si elles reviennent un jour : 84, 88, 94, 96 (mises de côté).
  Le pilote, 25/12, 9 h 05 : « la voix se tait à cet endroit, le texte reste assez longtemps pour être lu à voix basse » ; la traduction affichée est exacte et porte sa référence ; la 67 d'abord, à lui montrer avant de toucher aux
  autres ; « le plan ne promet que ce qui peut sortir » : les 19 qui avaient une date n'en ont plus (`SILENCE`, dans `page-videos/listes.py`). On n'ôte un nom de `SILENCE` qu'une fois la vidéo corrigée et vue par lui.
  **Comment faire** : 1. `python3 traductions.py c54_17` lit la traduction publiée dans deux éditions (Muhammad Hamidullah ; Saheeh International pour l'anglais) et refuse de l'écrire si elles diffèrent ; un extrait (`--fr`, `--en`) doit
  s'y trouver mot pour mot ; puis `python3 sources.py`. 2. Dans le texte de la vidéo, la phrase devient `{"id": "l10", "qui": "b", "muet": "c54_17", "texte": <fr de la banque>, "en": <en de la banque>}`, sous une image `citation` de la même
  source, titre « Le Coran · à lire en silence ». 3. `rendre` calcule le temps de lecture (0,42 s par mot), met l'ancienne voix à l'abri, ferme les bouches, et mesure sur le film fini que le silence est vrai (`muet.py`, `controle.py`).
  4. `bash usine.sh pellicule planche.png v24 v97:l10` : chaque passage, image par image, dans le film fini ; à regarder toujours. La référence doit se lire dès que l'arche s'ouvre, même quand la voix dit un hadith.
  `verifier.py` refuse une voix qui dit le nom d'Allah, et une traduction qui n'est pas celle de la banque. **Ne jamais raccourcir une traduction sans le dire** : la 67 montrait le verset sans « En effet, ».
  Le modèle à suivre est la 67 (25/12). Une partie de phrase peut se lire sans être dite : `"tait": 3` tait les trois derniers mots (« qu'Allah l'agrée »). Couper une réplique déjà enregistrée : `muet.py --garder v08:h6 "Oh… | Et soudain, on parle de soi."`
  (l'originale est mise à l'abri). Le Coran de la banque vient du Mushaf du dépôt (`mushaf.py`) ; `sources.py` le recopie, on ne le retape jamais.
- **« Paix et salut sur lui » est permis** (le directeur, 25/12/2026) : « Oui une voix de synthèse peut le dire tant que c'est bien prononcé. » Donc, avant de rendre : `bash usine.sh formule v15 …`, qui mesure chaque
  réplique où la voix le dit (un silence de plus de 0,3 s au milieu, un son de trop, un mot mal lu). Les 27 répliques des 26 vidéos sont vérifiées ; seule la 15 avait un trou de 0,7 s (« paix… et salut sur lui »), corrigée le 25/12.
  **Un silence de trop ne demande pas une nouvelle prise** : couper le milieu du silence dans la réplique (fondu de 10 ms), l'enregistrer sous un nom libre (`lN.p90.wav`), le nommer dans `choix.json`, puis `studio_voix.py`, `caler2.py` et `rendre`. Les autres répliques ne bougent pas.
  Un petit silence entre « paix » et « et » est normal (une coupure de gorge) : une machine l'entend parfois comme un « t », ce n'en est pas un.
- **Aucune figure, aucune silhouette, aucune arche ne représente le Prophète ﷺ, un ange ou un compagnon.**
- **Une particularité du Prophète ﷺ ne sert jamais d'argument pour excuser ou rassurer quelqu'un** (« lui non plus ne savait pas lire ») : chez
  lui c'était un signe, pas un manque ; des savants l'ont réprouvé. On prend le verset, pas la comparaison (vidéo 12, réécrite le 22/12/2026).
  On peut dire ce qu'il a fait et enseigné (« il a allégé la prière »), avec un mot respectueux : « a enseigné », jamais « la recette ».
- Une parole d'Allah ne se met jamais dans une arche **qui représente quelqu'un** (un `duel`, un personnage), ni à côté d'une oreille, d'un œil ou d'une main dessinés. Le cadre `citation`, où un verset ou un hadith se lit, est un cadre : il est permis.
- Un compagnon nommé : « qu'Allah l'agrée ».
- Pendant une parole : visages `grave` ou `touche`, jamais de rire ni de clin d'œil.
- Femmes voilées ; un homme et une femme ne se touchent jamais ; aucun Coran par terre ; ni musique, ni chant, ni cloche.

## 5. Les voix

Kyutai TTS 1.6B (licence CC-BY 4.0) dit **toute la conversation d'un seul souffle** : c'est ce qui la rend vivante. Phrase par phrase,
elle redevient monotone. Voix approuvées, déjà réglées par défaut : Khadija `unmute-prod-website/developpeuse-3.wav`, Bilal
`unmute-prod-website/fabieng-enhanced-v2.wav` (enregistrements libres, CC0). Réglages : chaleur 0,6 ; CFG 2 ; pauses 0.

- Ce qui donne du ton : des répliques courtes qui se répondent, « … », « ! », « ? », un vrai échange. Une longue explication s'aplatit.
- Écrire les nombres en lettres. L'adresse et ﷺ ont leur version parlée (`dit`), faite par `outil.py` ou à la main.
- Leur origine et leurs droits sont écrits et prouvés dans `outils/video/README.md`. Une voix dont on ne peut pas prouver l'origine et le droit d'usage commercial ne s'emploie pas.
- Ne jamais changer la hauteur d'une voix. **Jamais la voix clonée du directeur** dans ces vidéos.
- **Un mot mal dit** (« pluss un bruit », « cinq pleïss », « pas di ») : écrire le son, dans une copie du texte qui ne sert qu'à enregistrer (`"dit": "Au bout du fil, plu zun bruit."`, « Cinq plasses », « Pas disse »), prendre
  trois prises, choisir avec `usine.sh prononciation --prises v71:l6`, puis `force.json`. Ensuite `mesurer` et `rendre`, sans le `dit`. Le 23/12/2026 : neuf prises justes sur neuf. Dans `force.json`, écrire aussi la prise
  actuelle de toutes les autres phrases : rien d'autre ne doit bouger dans une vidéo déjà gardée.

## 6. Le fichier d'une vidéo

`outils/video/studio/src/pubs/serie2/textes/v80.json`. Modèle : `v65.json` (dialogue), `v70.json` (une voix), `v46.json` (téléphone).

```json
{ "video": "V80", "titre": "Ne dites rien", "famille": "valeur", "demande": "enregistrer",
  "images": [
    { "type": "liste", "de": "l3", "a": "l4", "titre": "Avant de corriger",
      "items": [ { "t": "Trois secondes", "s": "de silence", "q": "l3:trois" }, { "t": "Un son", "q": "l4:son" } ] } ],
  "lignes": [
    { "id": "l1", "qui": "b", "texte": "Il se trompe en récitant. Ne dites rien.", "en": "He makes a mistake. Don't say anything.", "s": "tendre" },
    { "id": "l2", "qui": "k", "texte": "Rien ? Mais il faut le corriger !", "en": "Nothing? But he needs correcting!", "s": "surpris" } ] }
```

- `qui` : `b` Sayyid Bilal, `k` Sayyida Khadija. `en` : l'anglais écrit de zéro, naturel, pas mot à mot. `apres` : un silence (secondes). `muet` : la voix se tait, la traduction de la banque se lit (section 4).
- `s`, `e` : visage de celui qui parle, de celui qui écoute : `"surpris trois:rire"` (au début, puis sur le mot « trois »). Visages :
  `tendre` (défaut), `sourire`, `invite` (il pose la question), `surpris`, `amuse`, `rire`, `touche`, `gene`, `reflexion`, `grave`,
  `enthousiaste`, `interroge`. Pas `complice` en gros plan (un œil fermé trop longtemps).
- `g`, `ge` : mains : `coeur`, `ouvertes`, `presente`, `index`, `menton`, `haussement`. `v: true` : il parle à la personne qui regarde.
- `c` : cadre forcé (`gros`, `duo`, `moyen`, `bas`). Sans lui : gros plan au début, à deux ensuite, petits sous une image.
- **Un repère est toujours un mot dit** : `"l3:trois"` (l'instant où l3 dit « trois »), `"l3:trois:1"` (la deuxième fois), `"l3:fin"`.

## 7. Les images prêtes (`images.tsx`)

| `type` | Ce qu'on voit | Réglages |
| :--- | :--- | :--- |
| `citation` | arche de nuit, la parole en arabe mot à mot, la source | `source`, `titre`, `q`, `qFin` |
| `liste` | 2 à 4 cartes qui arrivent | `titre`, `items[{t, s, q, oui, non}]` |
| `duel` | deux arches face à face, l'une gagne | `g`, `d` `{t, s, q, ar, qt}`, `gagne{c, q}` |
| `nombre` | un chiffre géant qui change | `etapes[{v, l, q}]`, `titre`, `brut` (année) |
| `part` | une heure en 60 petites arches, ce qui est à lui reste allumé | `total`, `etapes[{v, l, q}]` |
| `mot` | le texte joue : `geant`, `bandeau`, `barre`, `souligne` | `lignes[{t, q, jeu, qJeu}]` |
| `lettre` | une lettre, un signe, un mot arabe en très grand | `etapes[{ar, l, n, q}]` |
| `tete` | la tête de profil, le point où naît la lettre | `etapes[{ar, lieu, l, q}]` |
| `semaine`, `mois` | les jours cochés ; un point par jour (ou un élève caché : `trou`) | `jours`, `n`, `q`, `qFin` |
| `chemin` | des portes en escalier | `etapes[{t, q}]` |
| `classe`, `ecranClasse` | la petite classe, chacun son tour (un timide : `timide`, `qTimide`) | `n`, `q[]`, `titre` ; `femme: true` pour une classe de femmes (« L'enseignante », deux bracelets) |
| `scene` | les figurines officielles (`public/silhouette/`) | `pieces[{f, x, k, q, jeu}]`, `titre` |
| `telephone` | une notification, **avec les mots exacts de l'application** | `notes[{t, s, q}]` |
| `chaine`, `silence`, `route`, `nage`, `pierres` | la transmission, trois secondes sans parole, la voiture, le nageur, la tour qui tombe | voir `v66`, `v65`, `v53`, `v29` |

**Les petites illustrations** (`icones.ts`, 57 : cœur, chien, soleil, épée, aigle, figue, argile, lit, bus, casserole, horloge…) se mettent avec `"i": "sun"` dans un côté
de `duel` (au-dessus du mot arabe), une carte de `liste`, ou une pièce de `scene` (`{"i": "bed", "x": 540, "k": 1.2, "c": "lilas"}`). **Le nom d'une série** : `"serie": "La
page de maman · 2"` en haut du fichier.

`chaine` : `q` (la lumière part), `qFin` (elle arrive), `qVous` (la dernière place s'allume) ; aucune arche n'y représente le Prophète ﷺ. `nombre` : le dernier chiffre
met une demi-seconde à monter, placer son repère au moins une seconde avant la fin de la phrase.

Jamais deux images du même type de suite. Quatre ou cinq phrases en image par vidéo suffisent : entre elles, on regarde les visages.
Une nouvelle image s'ajoute dans `images.tsx` : aplats, arches, couleurs de `jetons.ts`, un mouvement par mot, un son court.

## 8. Contrôler avant de montrer

0. Relire tous les textes d'une traite, français et anglais côte à côte, **avant** d'enregistrer : c'est là qu'on voit une parole mal placée,
une tournure lourde, un anglais mot à mot. 1. `verifier.py` sans « NON ». 2. `mesurer` sans « A REFAIRE » qui reste. 3. La planche : texte coupé, arche vide, image absente au bon mot.
L'image doit montrer quelque chose dès la première seconde de sa phrase : sinon, avancer le premier repère ou ajouter un mot barré.
4. Après le rendu : force −14 LUFS, pic sous −1,5 dB, aucune image figée hors de la fin. 5. `entendre` : une phrase absente de la vidéo finie
se voit ici. 5 bis. `prononciation` : `entendre` devine les mots et laisse passer « pluss un bruit » ou « ils rien » ; celui-ci compare les sons un par un, avec
**deux machines : une faute n'en est une que si les deux l'entendent** (23/12/2026 : la première, seule, disait l'adresse du site mal dite dans douze vidéos ; c'était faux). Un mot signalé s'écoute. 6. Une vidéo au moins vue en entier, image par image ; de toutes, la première image (c'est elle qui arrête le pouce, et c'est elle que Facebook montre en couverture, quel que soit l'instant demandé).

Une machine n'entend pas comme une personne : le dire au directeur, et lui demander d'écouter ce qui compte.

## 9. Livrer au directeur

**Une seule page, toujours à la même adresse** : « Vos vidéos », https://claude.ai/artifact/Vimhks78oU8bAtEiAPQuoH. Trois vues : **le plan** (la date de chaque
vidéo, jusqu'à la dernière), **les vidéos** (il regarde, touche « Je garde » ou « À revoir », écrit une remarque, relit les paroles religieuses ; texte, mots-dièse
et titre à copier, fichier dans Drive ou à télécharger) et **répondre** (« quelqu'un vous écrit : Il est timide » → la vidéo à lui envoyer).

- **Ajouter une vidéo** : son nom dans `VAL` ou `INS` **et** dans `NEUVES`, `MATINS` ou `SOIRS` (`page-videos/listes.py`), son sujet dans
  `publication/bibliotheque.json`, son titre dans `titres_youtube.json`, la question à laquelle elle répond dans `questions.json` ; ce qui doit attendre s'écrit dans
  `AVANT`. Puis `calendrier.py --plan`, `usine.sh page <dossier>`, `node page-videos/essai.cjs <dossier>` (six secondes, zéro faux), et mettre la page à jour avec `publish_files` (serveur
  claude-artifacts ; la marche exacte est en tête de `page-videos/faire.py`).
- **Ce qu'il doit voir d'abord** : des paquets de cinq (`PAQUETS`, `listes.py`), les plus fortes en tête, avec un avis franc d'une ligne sous chacune (`FRANC` : ce qu'elle a de bon et son défaut). Le paquet
  suivant vient quand le premier a toutes ses réponses. Lui présenter peu : il n'a pas le temps d'en voir trente. Retirer d'avance celle qu'on ne publierait pas soi-même.
- **Mettre une vidéo de côté** : `RETENUES` et sa raison en une phrase simple (`RAISONS`), et la remplacer à sa place dans `MATINS` ou `SOIRS` par une vidéo gardée. Une date affichée est une date vraie : une vidéo mise de côté n'en a pas.
- **Drive** (directeur, 22/12/2026 : « je peux pas tout télécharger sur mon téléphone […] les organiser […] avec tout le nécessaire ») : dossier « Rewayah · Vidéos
  courtes » du compte de l'académie, onze sujets, un document « Textes à copier » par sujet, un tableau général. L'outil `create_file` prend une référence
  `sha256:<empreinte>:<chemin>` ; **7,5 Mo au plus par fichier**. `publication/drive.py` refait les textes et le tableau ; **quand le plan change, `drive.py --dates`** rend les dates à écrire dans le tableau en ligne (le seul endroit du Drive qui en porte) ; les numéros des fichiers
  vont dans `drive.json`, **privé** (dépôt Hugging Face privé, à côté des vidéos), jamais dans ce dépôt public. Envois en nombre : un petit modèle, huit à la fois ; puis vérifier soi-même les tailles.
- **Après chaque publication** : `python3 publication/voir.py v75=<adresse> …` dit si la vidéo est vraiment en ligne, ses réactions et l'instant de sa couverture. L'adresse TikTok est
  celle de `publicUrl`, quand Metricool dit `PUBLISHED` ; avant (`AWAITING_CONFIRMATION`), le numéro affiché est provisoire et faux, et sa page répond « indisponible » alors que la vidéo est en ligne (la 75 le 23/12, le grand film le 25/12 : trois heures de fausse alerte, dite au pilote et au directeur). `voir.py` refuse maintenant ce numéro ;
  `python3 publication/voir.py --compte` dit combien de vidéos un visiteur voit sur le compte : une de plus après la sortie, elle est en ligne. **Ne jamais vérifier TikTok avec un outil fait à la main.** Puis écrire les adresses dans la collection `publie` de la page (un document par vidéo : `tiktok`, `facebook`, `youtube`). La page les montre
  aussitôt, avec « Copier le lien pour WhatsApp ».
- **Lire ses choix** : outil `db_list` (serveur claude-artifacts), collection `avis` (un document par vidéo : `choix` vaut `garder` ou `revoir`, `note`). C'est la
  première chose à faire en ouvrant une session sur les vidéos : ce qui est « à revoir » passe avant toute nouvelle vidéo.
- « Je garde » sur une vidéo = elle peut entrer au calendrier (section 10).
- Lui écrire en phrases simples, jamais un nom de fichier ni un mot technique ; ce qui est faux ou non prouvé en premier. Puis tenir à
  jour `docs/current/marque/masterplan-videos/` (`POUR-LE-DIRECTEUR.md`, `PASSATION-2026-12-22.md`).

## 10. Publier (accord du directeur, 22/12/2026)

- **Quand** : 9 h et 18 h 30, heure de la Guinée (10 h et 19 h 30 en France). Le matin une vidéo utile ; le soir, quand les familles sont là, une vidéo utile un soir
  sur deux, et une vidéo d'inscription l'autre soir. L'ordre exact : `MATINS` et `SOIRS`.
- **Les outils gratuits suffisent pour toutes les vidéos, par vagues** : dix d'avance par réseau, à recharger tous les quatre jours. Au 23/12/2026, cent vidéos vont jusqu'au
  10 février sur TikTok et Facebook, jusqu'au 31 mars sur YouTube.
- **Le texte** : l'accroche écrite à la main, puis la fin mise par `publication/legendes.py` (la phrase que les gens cherchent, cinq mots-dièse au plus).
  Des mots français : un mot anglais ou un nom de ville amène un public qui ne nous comprend pas.
- **Où** : **Buffer** porte TikTok, Facebook et YouTube (« My organization », trois réseaux, 10 publications en attente par réseau, qu'on recharge autant
  qu'on veut). **YouTube : une vidéo par vingt-quatre heures au plus** sur l'offre gratuite (relu le 24/12/2026 : au-delà, l'envoi échoue) : une par jour,
  jamais moins de 24 heures et quelques minutes après la précédente (pilote, 24/12) ; `calendrier.py` le compte tout seul. Une vidéo qui sort à une autre heure sur Facebook : `facebook` dans `calendrier.json`. **Metricool** (blogId
  7521895) reste en réserve : 20 publications par mois, une par réseau, remises à zéro le 1er ; Instagram y est relié, mais le directeur ne l'a pas demandé.
- **Ce qui a le droit de partir** : une vidéo gardée par le directeur. Pour les nouvelles et les refaites, lire la collection `avis` de la page, puis écrire leur nom
  dans `page-videos/gardees.json`. Celles du paiement (`SITE`) attendent que le site en ligne dise la vérité : l'outil va le vérifier.
- **Programmer dans Buffer** : `python3 publication/calendrier.py --suite 8 4` dit les prochains créneaux ; `preparer.py --chercher` rapporte les fichiers ; `upload_asset` pour chaque vidéo ; `publication/envoyer_buffer.py` envoie les
  fichiers ; `preparer.py --buffer v74 …` donne les textes, le titre YouTube (`titres_youtube.json`, une question ou une phrase qu'on cherche) et l'image de
  couverture ; `create_post` pour chaque réseau (`mode` customScheduled, `schedulingType` automatic) ; `envoyer_buffer.py --noter` écrit le calendrier.
- **Programmer dans Metricool** : `python3 publication/preparer.py v69 2026-12-23T09:00` rend l'objet à donner à `createScheduledPost`. L'adresse de la vidéo dure
  une heure ; Metricool garde aussitôt sa copie. Ensuite `calendrier.py ajoute …`.
- **Toujours** : voix de synthèse déclarée (`isAigc`, `isAiGenerated`), « contenu promotionnel » déclaré pour une vidéo d'inscription, jamais une vidéo de `ATTEND`.
- **Ses chiffres** sont sur sa page privée (§12), jamais dans ce dépôt, qui est public.

## 11. La vignette (directeur, 24/12/2026)

L'image qu'on voit avant de lancer la vidéo. Elle se dessine **en même temps que la vidéo**, pas après : une ligne dans `outils/video/vignettes/vignettes.tsx`, puis
`node faire.mjs <dossier> v80` (une image de 1080 sur 1920). La règle, les mesures et la liste des réseaux : `outils/video/vignettes/LISEZ-MOI.md`. En bref :

- un visage énorme, une expression poussée ; trois à cinq mots que la vidéo dit vraiment, le mot qui compte dans un cadre penché ; un seul objet ; le logo en haut à gauche ;
- jamais la réponse : la vignette pose la question. Aucun visage réel, aucune page du Coran lisible, aucun chiffre inventé ;
- la regarder à 110 points de large, rognée de y = 240 à y = 1680 : si l'expression ou le mot ne se lit plus, recommencer ;
- **après publication**, l'image se change à la main sur YouTube (n'importe quand) et sur Facebook (ordinateur seulement) ; sur TikTok, ce n'est pas sûr. **Avant**, Metricool accepte notre
  image pour Facebook (`videoThumbnailUrl`), et **Facebook la montre telle quelle** : prouvé le 24/12 à 18 h 30 avec la 40 ; Buffer ne prend qu'un moment du film. Rien ne change en ligne sans le directeur.

**Style gardé par le directeur le 24/12/2026** : « Je garde » sous les trois premières à 5 h 29 (UTC), puis sous les vingt-neuf autres à 5 h 51 (« Vignettes ok »). Aucune de ces trente-deux images ne bouge plus ; les suivantes leur ressemblent.

- **Sa page** : « Vos vignettes, avant et après », https://claude.ai/artifact/RYxDQBZevKDYGCMHRuRiF8 (source `outils/video/vignettes/page.html`). Collections : `avis` (`vNN` : `choix`, `note`), `faits` (`facebook-NN`, `youtube-NN` : ce
  qu'il a changé lui-même), `publie`. **Après chaque sortie, écrire dans `publie/vNN`** : `facebook` et `youtube` (les adresses `https://facebook.com/reel/…` et `https://www.youtube.com/shorts/…`), et, pour une vidéo partie avec son image,
  `image` : `oui` si `voir.py` et l'œil montrent notre image sur Facebook, `non` sinon (elle rejoint alors toute seule la liste à changer à la main). Une vignette n'est posée nulle part avant son « Je garde ». Une image gardée ne se redessine pas.
- **Les images** : dépôt Hugging Face privé, `serie-2026-12/vignettes/vNN.png` (`sauver.sh <dossier> vignettes`).
- **Poser une vignette sur Facebook avant le départ** (Metricool seulement ; accord du pilote, 24/12) : 1. `getScheduledPosts`, garder l'objet entier ; 2. l'adresse de l'image, bonne une heure :
  `curl -s -o /dev/null -w "%{redirect_url}" https://huggingface.co/datasets/rewayah/voix-rewayah/resolve/main/serie-2026-12/vignettes/v40.png` ; 3. `updateScheduledPost` avec **tout** l'objet
  d'origine et, en plus, `videoThumbnailUrl` ; garder `videoCoverMilliseconds`, qui sert à TikTok ; 4. relire la publication : même texte, même heure, même fichier, mêmes réseaux. L'image peut aussi arriver
  sur TikTok si le compte y est « professionnel » ; sinon Metricool l'ignore, sans le dire.
- **Ne jamais attendre la dernière heure** : changer une publication programmée peut demander une approbation dans l'application du directeur, et la nuit personne ne la donne. Le 24/12, la 2 est sortie sans son image pour cette raison :
  demande à 6 h 02, session arrêtée jusqu'à 9 h 12. Le faire la veille, quand il est là, et prévenir avant que la demande arrive.
- **Sans image donnée, Facebook choisit lui-même** : la première image du film pour la 36, la 69 et la 75, un moment du milieu pour la 2.
- **Un film déjà programmé ne se touche pas** (pilote, 24/12), sauf l'essai de la 74 ci-dessous. **Pour un film qu'on monte ou qu'on programme ensuite** : la vignette en toute première image, le temps d'un clin d'œil :
  `bash outils/video/vignettes/ouvrir.sh <film.mp4> <vignette.png> <sortie.mp4>` (deux images remplacées ; même durée, même son au bit près ; il se contrôle lui-même). TikTok peut la prendre aussi
  (`videoCoverMilliseconds` à 0). Ces films vont dans le dépôt privé, `serie-2026-12/films-avec-vignette/`.
- **L'essai de la 74** (dimanche 27/12, 9 h ; Buffer, Facebook seulement) : montrera si Facebook prend bien cette première image avec Buffer. Film remplacé le 24/12 à 9 h 21
  (`upload_asset`, puis `edit_post` avec les seuls `assets`), relu. Les neuf autres (18, 43, 26, 55, 15, 46, 28, 42, 14) attendent ce résultat.
- **Facebook seul, par Metricool** : `python3 publication/preparer.py --facebook v14 2027-01-01T09:00` rend l'objet complet, avec la vignette (adresses bonnes une heure). Metricool ne **publie** que vingt fois par mois sur
  l'offre gratuite, un réseau comptant pour une fois. Après avoir créé et relu la publication, retirer celle de Buffer pour le même réseau : jamais deux fois la même vidéo.

## 12. Étudier ses réseaux, sortir un grand film (directeur, 24/12/2026)

« Étudier mes réseaux pour savoir quand et comment la publier. » La méthode, sans ses chiffres : **ce dépôt est public, ses chiffres n'y entrent jamais.**

- **Sa page** : « Sortir le film des parents », https://claude.ai/artifact/6L22oiGqr77m6HYKzTE8BT (privée) : le plan jour par jour, les textes de chaque réseau à copier, les messages privés à envoyer, les réponses de la première heure. Sa réponse, film par film :
  collection `avis`, documents `bien`, `argent`, `malade`, `lien`, `film` (`choix`, `note`). Le calendrier et ce qui bouge : `publication/sortie-film-parents.json`. Page, essais et relevés : dépôt Hugging Face privé, `serie-2026-12/etude-reseaux/`.
- **Ce que ses comptes apprennent** : ses publications voyagent quand ses proches reconnaissent quelqu'un (les récitations du Ramadan) ; ni l'heure, ni le jour, ni la durée ne l'expliquent. YouTube montre les vidéos dessinées à des inconnus ; Facebook
  les montre très peu, et on ne sait pas pourquoi. On le programme quand même (demande du directeur, 24/12 : ne plus lui confier ce qu'un outil sait faire). Il ne lui reste qu'une chose : l'envoyer en privé à ceux qui partagent.
- **L'heure** : 18 h en Guinée, 19 h à Paris, 13 h à Montréal, 21 h à La Mecque. Regarder l'heure du Maghrib à Conakry avant de choisir une heure du soir (vers 18 h 45 au début de janvier). Les « meilleures heures » de Metricool sont générales : elles
  dépassent de loin le nombre de ses abonnés, ne jamais les présenter comme les siennes. Essai en cours : les six vidéos Facebook du soir, du 27/12 au 3/1, sortent à 15 h 30 (la session des réseaux, accord du pilote, 24/12) ; les comparer aux soirs d'avant.
- **Durées officielles, lues le 24/12/2026** (à relire avant une sortie) : court YouTube, 3 minutes ; Facebook, aucun maximum à la main ; par un outil, 90 secondes pour un réel, 240 minutes pour une vidéo ; Instagram, 20 minutes, mais plus proposé aux inconnus au-delà de 3 ; TikTok, 60 minutes pour
  un fichier ; statut WhatsApp, 90 secondes. Un film de plus de trois minutes sort donc couché sur YouTube (Buffer l'accepte : `regularVideo`, quinze minutes au plus, sans image ;
  réussi le 25/12), et sur Facebook par Metricool en « vidéo » (`facebookData.type` : `POST`, avec notre image ; réussi le 25/12 pour 3 min 30, sept minutes de transfert). Sur TikTok, le même film est passé, mais **TikTok ne le montre qu'en Arabie saoudite** (ligne suivante). Buffer gratuit : dix publications en attente par réseau, et un court YouTube toutes les 24 heures au plus, à la minute près.
- **TikTok peut accepter une vidéo et la bloquer dans presque tous les pays** (le grand film, 25/12/2026 : visible à Riyad, « pas disponible dans ton pays » en France, en Belgique, en Guinée, au Sénégal, au Royaume-Uni, aux États-Unis ; ni l'outil ni TikTok Studio
  ne le disent). Très probable : son règlement réserve au pays de publication les contenus commerciaux qui touchent aux services financiers et aux **cartes de crédit**, et le film dit et écrit « Stripe, Visa, Mastercard, Apple Pay, Google Pay ». Donc, **pour TikTok : aucune
  marque de carte ni de paiement, ni dite ni écrite** ; ne jamais retirer la mention « contenu promotionnel » pour passer ; et après chaque sortie, regarder depuis la France et la Guinée (la marche à suivre est en haut de `voir.py`).
- **Jamais « Partagez » ni « Identifiez quelqu'un » sous une vidéo** : Facebook montre moins ces publications. Une question à la place ; la demande de partage se fait en privé, précise : une famille, une seule.
- **Un film venu d'ailleurs** (la fabrique) : `publication/film.py` rend ce que chaque outil demande. Avant de programmer : la fabrique confirme par écrit que c'est le montage gardé ; regarder une image par seconde ; écouter
  (`ecoute.py`) ; force −14 LUFS, pic sous −1,5 dB ; choisir l'instant de la couverture TikTok, celui où une phrase forte est écrite en entier, les yeux ouverts. Après : relire chaque publication, comparer l'empreinte de chaque copie.
- **Un film refait alors qu'il est déjà programmé** (24/12/2026) : attendre la confirmation écrite du pilote, jamais la seule parole d'une autre session. Buffer : `edit_post` avec les seuls `assets`. Metricool : `updateScheduledPost` avec tout l'objet et la
  nouvelle adresse (le numéro de la publication change). Recaler l'instant de la couverture TikTok, relire chaque durée, comparer l'empreinte des copies. Puis le fichier à télécharger sur sa page, sous un **nouveau nom**, avec une seule phrase courte pour lui
  (« Si vous l'aviez déjà pris, reprenez-le ») ; et les rappels qui citent les anciens numéros.
- **Prouver que rien d'autre n'a changé** : `publication/comparer_films.py <ancien> <nouveau> <vue.png>` compare durée, son et image, dit les secondes qui changent et photographie le passage (une minute pour trois minutes et demie). Le 25/12 au matin, une carte du
  grand film était devenue fausse dans la nuit (l'application avait changé) : relire les écrans montrés dans un film chaque fois que l'application change, jusqu'au jour de la sortie.
- **L'outil peut demander l'accord du directeur à l'écran** avant de modifier une publication (Metricool, 25/12/2026) : on ne contourne pas. Préparer tous les changements, les comparer à ce que porte l'outil, poser une seule question claire, prévenir le pilote, puis relancer.
- **Poser un film sur Facebook à la main** : Meta Business Suite, sur ordinateur (aide officielle, lue le 24/12/2026) : « Créer un reel », « Publier sur », « Ajouter une vidéo », puis « Miniature » pour importer l'image, le texte sous « Détails du reel »,
  « Suivant », « Programmer ». Aucune limite de durée annoncée, l'image et l'heure se choisissent : le directeur peut donc le préparer la veille. Au téléphone, l'aide ne parle pas de l'image.
- **Deux sessions dans les mêmes outils** (24/12/2026) : la session des réseaux du directeur tient son navigateur et touche aussi Buffer et Metricool ; nos messages ne l'atteignent pas (`list_events` permet de la lire). Le 24 au soir, elle préparait le grand film pour
  vendredi et nous pour samedi : il serait sorti deux fois. Relire les outils par date avant chaque geste ; quand deux dates se contredisent, citer au pilote les mots du directeur, et ne rien toucher avant sa réponse.
- **Annoncer une sortie seulement quand un visiteur la voit** : ouvrir la page sans compte (Facebook, chaîne YouTube), compter les vidéos du compte pour TikTok (`voir.py --compte`). « Published » dans l'outil ne suffit pas ; une page « indisponible » ne prouve pas non plus une absence : essayer d'abord le contrôle sur une vidéo que l'on sait en ligne (25/12/2026).
- **YouTube, tant que la chaîne n'est pas vérifiée** (vu par le directeur, 25/12/2026) : les adresses des descriptions ne se touchent pas. Première ligne du texte d'une vidéo **longue** (`film.py` l'ajoute seul) : « Pour vous inscrire, vous ou votre enfant :
  touchez notre logo juste au-dessus, puis le lien sous notre nom. » (« Pour inscrire votre enfant » si le film ne parle que d'un enfant.) Jamais dans un court : la phrase n'y est pas vraie. La langue par défaut de la chaîne est le français : préciser la langue d'une vidéo en anglais ou en arabe.
- **À qui parle le film ?** Le champ `public` de `sortie-film-parents.json` (`tous` ou `enfant`) le dit ; `film.py` refuse « Inscrivez votre enfant » quand il parle à tous. Avant de changer un texte, regarder aussi la fin du film : la même phrase
  y était écrite au-dessus de l'adresse (25/12/2026), et un texte corrigé tout seul aurait contredit l'image.
- **Un long film garde huit à dix secondes vides à la fin** : sans elles, l'écran de fin de YouTube (« S'abonner ») cache l'adresse du site (session des réseaux, 25/12/2026).
- **Refaire le relevé** : Buffer `list_posts` pour Facebook (textes, heures, affichages, partages), Metricool pour TikTok, les abonnés et leurs pays, le flux public de YouTube pour ses vues. Regarder les images une par une : c'est ainsi qu'on voit ce que
  deux publications ont vraiment en commun, pas dans leurs textes. Dire à chaque fois sur combien de publications un chiffre repose, et ne jamais promettre « viral ».
