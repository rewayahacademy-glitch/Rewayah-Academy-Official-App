# Point de fin de séance : spécification (lot PFS)

> Ordre du directeur, 03/12/2026 : « Après une séance, il faut que le système affiche la page qui a
> été faite avec une liste de versets […] en lui demandant avec un grand titre de choisir le dernier
> verset appris. […] quand il clique, le système enregistre […] calcule automatiquement la page […] et
> un lot logique de révision […] côté enseignant et côté élève. […] en un clic, après la classe, le
> prof a fini ses obligations. […] il faut étudier le bon timing […] faire attention aussi sur le calcul
> du paiement de l'enseignant pour éviter les litiges. […] un tableau très facile à comprendre pour
> l'enseignant. »
>
> Précision du directeur, 03/12/2026 au soir (relayée par le pilote) : « juste un aperçu des
> versets. Les premiers mots, 2 ou 3 mots de chaque verset, en plus du numéro du verset. […] En
> cliquant, ça confirme. » Il demande aussi un moteur de révision « dynamique, qui change et qui s'adapte
> à chaque séance », sur le motif d'az-Zarnūjī (étude : `ETUDE-REVISION.md`).
>
> Statut : **spécifié, non codé.** Les points ouverts sont arbitrés par l'agent le 03/12/2026 (§8,
> consigne n° 34 : plus aucune question au directeur). Ce sont des décisions réversibles. L'état de départ est dans `ETAT-ACTUEL.md` ; l'étude et le moteur sont dans
> `ETUDE-REVISION.md` ; les maquettes sont dans `maquettes/`.

## 0. D'abord : ce qui contredit une règle écrite

1. **Le seul toucher obligatoire change.** `programme-rewayah` (§ « point de fin de séance », 13/11)
   rend obligatoire un toucher pour l'élève tiré au sort (« Acquis » ou « À renforcer »). L'ordre du
   03/12 veut un seul clic, sur le verset. La demande la plus récente du directeur prévaut
   (`CLAUDE.md`, invariants). Cette spec rend donc le verset obligatoire, et tout le reste facultatif.
   Arbitrage A2 (§8). La compétence est à corriger.
2. **La paie se découple du point.** Le point ne doit plus libérer la paie ni la modifier (arbitrage A1, §8). Cela
   touche la règle « paie en attente si le cahier manque » (DECISION-TARIFS, 18/10 et 19/10 ; coupure
   C3 du 12/11). Arbitré le 03/12 : découplés (A1).
2 bis. **La paie a changé le 03/12 au soir, et le code ne le sait pas encore.** Le directeur a tranché
   P1 et P2 (relayé par le pilote) : on garde le guide, soit 45 % du prix pour un élève enfant et 47 %
   pour un adulte. Un élève absent à une séance est payé à moitié. Ce n'est pas le cas d'un élève qui
   abandonne le mois entier sans payer. Le pilote l'écrit dans `DECISION-TARIFS-2026-10-18.md` et
   `CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md` : **ce sont les seules sources des montants**, et
   cette spec n'en donne aucun. En production, le code paie encore 47 % pour tous et 0 pour un absent
   (`private.pai_eleves_presents`, `20261102900000_presence_minutes.sql:184-197` ;
   `20261019130000_fac_e_03_paie_47_pour_cent.sql`). Il faut un lot de paie à part (§7, PFS-3 bis).
3. **Les étapes du livre de lecture n'ont pas de versets.** Les étapes 1 à 3 des bases (lettres,
   voyelles, fin du livre) se font sur le livre Rewayah, dont les pages ne sont pas encore numérotées
   (`20261110600000_cahier_c2_programme_donnees.sql`). Le choix d'un verset vaut pour les classes qui
   lisent dans le Mushaf : fin de l'étape 3, étape 4 (les 17 sourates) et tout ce qui suit les bases.
   Pour les autres : arbitrage A5 (§8).

## 1. Le parcours en un clic (enseignant)

### 1.1 Ce qui s'affiche

L'écran est une page. Sur ordinateur, il garde sa colonne de lecture (720 au plus), centrée, et ne
s'étire pas sur toute la largeur (règle du 21/11). Il n'a qu'une barre de défilement, celle de la page
(DECISION-DEFILEMENT).

1. **En tête, une ligne** : la classe, la date, et « Séance tenue · 58 min · 4 élèves présents ». Ce
   sont des faits mesurés par le serveur, en lecture seule.
2. **Le grand titre** (`headline`) : « Quel est le dernier verset appris ? »
3. **Une phrase d'aide** : « Touchez le verset où la classe s'est arrêtée. »
4. **Les versets de la page faite, en aperçu** (directeur, 03/12 au soir : « c'est pas toute la page du
   Coran, c'est juste un aperçu »). Ils sont regroupés par page, avec en tête de groupe « Page 599 du
   Mushaf » :
   - **tous les versets de la page**, avec l'en-tête de chaque sourate (son nom arabe, son nom en
     lettres latines, son numéro). La basmala n'est pas une ligne et **ne se choisit pas** ;
   - une ligne par verset. Au bord de début, le **numéro** dans un cercle. Puis les **trois premiers mots**
     en UthmanicHafs (`AppFontFamily.arabeMushaf`), en grand, suivis de « … » quand le verset est plus
     long. Une ligne de 64 points au moins, toute la ligne touchable. Le texte n'est jamais modifié : on
     coupe à un espace, jamais dans un mot ;
   - les premiers mots se prennent **après la basmala** pour le verset 1 des sourates 2 à 114, parce que
     le corpus Tanzil met la basmala dans ce verset (relevé : 99:1 commence par « بِسْمِ ٱللَّهِ »).
     Pour Al-Fatiha 1:1, la basmala est le verset ;
   - les versets déjà vus avant cette séance sont grisés, sous la mention « Déjà vus ». Ils restent
     touchables : si la classe a reculé, on peut s'y arrêter. Les versets pas encore étudiés de la page
     (une autre sourate de la même page) gardent l'encre normale, sous leur en-tête ;
   - **seul le dernier verset est demandé.** Le début de la leçon est le verset qui suit l'arrêt
     précédent, dans l'ordre du programme. Un lien discret sous la liste, « La séance n'a pas commencé
     ici ? Changer le début », couvre les cas rares (arbitrage : `ETUDE-REVISION.md` §1).
5. **Quelles pages on montre** :
   - de la page du dernier arrêt jusqu'à la dernière page présentée dans la salle
     (`classe_position_reprise`), plus une page après ;
   - « Voir la page d'avant » et « Voir la page suivante » (`LienFleche`) en bas de liste, si l'arrêt
     est ailleurs, et « Choisir une autre sourate » quand l'arrêt est loin (§1.5 : une page, la liste
     complète, une recherche tolérante, jamais de grille) ;
   - pas d'arrêt connu (première séance) : la page présentée, sinon la page de début de l'étape ;
   - aucune page présentée pendant la séance : la page du dernier arrêt et la suivante.
6. **Un lien discret** sous la liste : « Rien de nouveau aujourd'hui, seulement de la révision ». Il
   enregistre un arrêt identique au précédent.

### 1.2 Le clic

- **Toucher un verset, c'est enregistrer.** Il n'y a pas de bouton « Valider ». Le verset touché prend
  l'état choisi, sur toute sa ligne, par trois signaux : fond lavande, coche, et la mention « Dernier
  verset appris ». Une animation d'attente vit dans la ligne pendant l'appel au serveur. Le geste est
  classé « sensible » (DECISION-FLUIDITE : la présence et le cahier y sont rangés), donc rien n'est
  affiché comme fait avant la réponse.
- Le serveur répond avec la page, le lot de révision et l'heure jusqu'à laquelle on peut annuler.
- **En cas d'échec**, la ligne revient à son état d'avant, avec une phrase vraie (« Le serveur a refusé :
  cette séance n'est pas la vôtre », ou « Pas de réseau : rien n'est enregistré ») et « Réessayer » sur
  la même clé d'idempotence (K-59).

### 1.3 La confirmation (même page, sans changer d'écran)

- Un bloc de réussite : « C'est enregistré. La classe s'est arrêtée à Al-ʿĀdiyāt, verset 9 · page 599
  du Mushaf. »
- « Révision donnée aux élèves », en trois lignes (§2) : Nouvelle leçon, Un peu ancien, Très ancien.
  Chaque ligne indique ses sourates, ses versets, sa page et le nombre de lectures par jour. En tête :
  « La prochaine séance reprend à Al-ʿĀdiyāt, verset 10 ».
- Si la leçon est longue (`ETUDE-REVISION.md` §3.3), une phrase calme s'ajoute : « Leçon longue : la
  révision de demain sera chargée. » C'est un signal, jamais un refus.
- « Annuler ce choix » (`LienFleche`, jusqu'à 24 h après, réglage). La liste revient et on retouche un
  autre verset.
- « Ce que cette séance vous rapporte » (§5), en lien vers le tableau de la séance.
- « Retour à ma journée », seul bouton plein (K-56).
- **Facultatif, replié** : « Un élève à renforcer ? ». Il ouvre les présents, avec « À renforcer » d'un
  toucher (le mot de `mots-rewayah`). C'est le seul reste du point du 13/11. Il n'est jamais demandé.

### 1.4 Tous les états

| État | Ce qui s'affiche |
| :--- | :--- |
| Chargement | `Skeleton` à la forme de la liste (en-tête, 6 lignes) |
| Contenu | §1.1 |
| Déjà fait | La confirmation (§1.3), avec « Annuler ce choix » si le délai n'est pas passé, sinon « Corrigé par la direction seulement » |
| Pas de séance tenue | « Cette séance n'a pas de point à faire : vous êtes resté moins de 15 minutes, ou aucun élève n'était là. » Puis « Retour à ma journée » |
| Erreur | « Le point n'a pas pu être lu. » La cause en mots simples, puis « Réessayer » |
| Hors ligne | « Sans réseau, le point attend. Il vous sera proposé au retour du réseau. » Rien n'est mis en file : il faut la réponse du serveur pour la page et la révision |
| Classe au livre de lecture | Pas de point tant que le livre n'est pas numéroté (A5) |

### 1.5 Choisir une autre sourate (rare)

Le chemin normal ne cherche rien : la page faite est déjà affichée (§1.1). Quand l'arrêt est loin de
cette page, le lien « Choisir une autre sourate » (§1.1, point 5) ouvre **une page**, jamais une feuille
du bas (maquette, écrans `#sourates` et `#recherche`).

- **Liste complète, sans coupure** : les 114 sourates, dans l'ordre du Mushaf, défilent avec la page.
  Pas de « Encore 108 sourates ». La sourate en cours reste **à sa place**, surlignée ; rien ne remonte
  en tête quand on touche une ligne.
- **Une ligne** : le numéro, le nom en lettres latines, le nombre de versets, le nom arabe.
- **Le champ de recherche** filtre la même liste, dans le même ordre, sans rien retirer d'autre. Il
  tolère les façons d'écrire :
  - le numéro (« 25 ») ;
  - l'arabe, sans voyelles ni article, alifs confondus, ة = ه, ى = ي (« فرقان », « الفرقان ») ;
  - les lettres latines : sans accents ni apostrophes ni traits d'union, sans article (al, an, ar, as,
    at, az, ad, adh, ash, el, l'), lettres doublées réduites, « ou » et « o » = « u », « ch » = « sh »,
    « q » = « k », « e » = « a », « e » final muet et « h » final retirés. Ainsi « Fo », « Fou »,
    « Fourqane » trouvent Al-Furqān ; « Yassine » trouve Yā-Sīn ; « Youssouf », « Younous », « Houd »,
    « Al-Mâ'ida », « Kadr », « Al-Fatihah » trouvent la leur (essayé sur les 114 noms du sommaire
    Tanzil, `web/livres/tanzil-sommaire-*.json`) ;
  - **non couvert** : les titres traduits (« L'Aube », « La Vache ») : le dépôt n'a pas de liste
    validée de ces titres, et l'agent n'en invente pas. À ajouter quand la direction la fournit.
  - Aucun résultat : « Aucune sourate ne porte ce nom. Essayez son numéro, de 1 à 114. » et la liste
    complète reste dessous.
- **Toucher une sourate** ouvre ses versets **en aperçu, page par page** (numéro et trois premiers mots,
  comme §1.1), à partir de la page où se trouve son verset 1. **Jamais une grille de numéros.** Al-Baqara
  (286 versets) s'y lit en pages successives avec « Voir la page suivante » ; aucune page ne dépasse
  une quinzaine de lignes.
- Toucher un verset enregistre, comme §1.2. Le retour ramène au point, à la même position.

### 1.6 Réponse aux constats de la vidéo du 03/12 (`ETAT-ACTUEL.md` §7)

| Temps | Constat | Réponse de cette spécification |
| :--- | :--- | :--- |
| 00:00 / 00:01 | « une fois par semaine » à l'accueil, « après chaque séance » dans le cahier | Une seule règle : un point **après chaque séance tenue** (§4). Le texte `cahierObligatoire` change avec le lot PFS-1 ; plus aucun « une fois par semaine » |
| 00:01 | « 120 min de cours », « Présents 0 » : point demandé sans élève | Pas de séance tenue sans un élève présent et 15 min de l'enseignant : l'état « Pas de séance tenue » (§1.4) remplace le point. La durée affichée est la durée **tenue** mesurée, jamais la durée prévue |
| 00:01 à 00:04 | Page 457 connue, puis champ vide après « Corriger » | La page présentée devient la liste de ses versets (§1.1, point 5) : on part de ce que le serveur sait, on ne vide jamais |
| 00:06 / 00:16 | Liste coupée à 6, « Encore 108 sourates » | §1.5 : les 114, sans coupure, et le plus souvent aucune liste de sourates à parcourir |
| 00:12 / 00:13 | « Fo », « Fou » : rien | §1.5 : recherche tolérante (français, arabe, numéro) ; « fou » trouve Al-Furqān et Fuṣṣilat |
| 00:14 / 00:15 | La feuille du bas saute avec le clavier | Une page, pas une feuille du bas ; le champ est en haut de la page et la liste défile avec elle (DECISION-DEFILEMENT) |
| 00:16 / 00:17 | La sourate choisie saute en tête | §1.5 : chaque ligne garde sa place, l'état choisi est un fond et un cercle plein |
| 00:18 / 00:19 | Grille de 155 cases | Aucune grille : des versets en aperçu, page par page (§1.1, §1.5) |
| 00:25 à 00:27 | « Valider » refusé, champ vide | Pas de bouton « Valider » : toucher un verset enregistre (§1.2). Sans élève, pas de point du tout. « Rien de nouveau aujourd'hui » couvre la séance sans leçon nouvelle |
| 00:28 | Rien d'enregistré, cahier toujours à remplir | Le point ne bloque ni la journée ni la paie (arbitrages A1 et A10 : un oubli donne un rappel puis un arrêt estimé, jamais une retenue) |

## 2. La révision : le moteur (règles dans `ETUDE-REVISION.md` §3)

La compétence `programme-rewayah` donne le temps de révision par semaine et l'« emploi du temps de
révision tiré du travail écrit par le point de fin de séance ». Elle ne dit pas quoi réviser. Le moteur
arbitré dans l'étude suit le motif d'az-Zarnūjī (*Taʿlīm al-mutaʿallim*, texte relu le 03/12 : la leçon
d'hier cinq fois, celle d'avant-hier quatre, puis trois, deux, une). Il avance d'un cran **à chaque
séance**, puisque l'académie ne fait pas une leçon par jour. Il est complété par un tour du très ancien,
et plafonné selon l'âge par les minutes de `REGLAGES.md`.

| Tranche (mot vu par l'élève) | Contenu | Lectures par jour |
| :--- | :--- | :--- |
| Nouvelle leçon | La leçon de la dernière séance (`L0`) | 5 |
| Un peu ancien | Les quatre leçons d'avant (`L1` à `L4`) | 4, 3, 2, 1 |
| Très ancien | Une portion du tour de tout ce qui est acquis, du plus ancien au plus récent | 1 |

- **Plafond** : si le plan du jour dépasse les minutes de l'âge, on raccourcit d'abord le très ancien,
  puis `L4`, puis `L3`. On ne touche jamais à la nouvelle leçon.
- **Découpage** : jamais au milieu d'un verset ; des sourates entières dans le juz 30 ; ailleurs, une
  fin de page quand l'écart est de 3 versets au plus.
- **Le plan figé** : le serveur garde le plan de la classe tel qu'il a été donné, à l'enregistrement du
  point. Le plan **de l'élève** (rattrapage d'un absent, « À renforcer » qui retient une leçon à
  5 lectures) se calcule à la lecture.
- **Mots** : « Nouvelle leçon », « Un peu ancien » et « Très ancien » sont les mots du directeur
  (03/12). Ils sont à inscrire dans `mots-rewayah`. « Programme de révision personnalisé » y est interdit.
- Toutes les valeurs (motif, jours, secondes par mot, plafond) sont des réglages de la direction
  (arbitrage A3).

## 3. Ce que voit chacun

### 3.1 L'enseignant (et le remplaçant)

- **Fiche de la classe**, carte « Où en est la classe » : le dernier arrêt (sourate, verset, page), la
  date, le lot donné, et « Ouvrir la page 599 dans le Mushaf ». La carte remplace la ligne « On reprend
  page N » (CAHIER-C1), qui ne disait que la page. Elle est à la même place : rien ne bouge sans ordre
  (DECISION-ANTI-GENERIQUE §3).
- **Historique des séances** (le mot de `mots-rewayah`) : une ligne par séance avec la date, l'arrêt,
  la page et le nombre de versets nouveaux. C'est la liste de la page, sans cadre fixe.
- **Entrée dans la salle** : la page de l'arrêt s'ouvre d'elle-même. Le remplaçant la voit aussi (garde
  `cahier_c1_peut_lire_classe`, réutilisée).

### 3.2 L'élève (10 ans et plus), l'adulte, le tuteur

- **Accueil**, une carte « Où en est ta classe », avec ces lignes :
  - « La classe s'est arrêtée ici : Al-ʿĀdiyāt, verset 9 · page 599 » ;
  - les premiers mots du verset, en police du Coran ;
  - « La prochaine séance reprend à Al-ʿĀdiyāt, verset 10 » ;
  - « Ta révision jusqu'à la prochaine séance », avec les trois tranches (Nouvelle leçon, Un peu ancien,
    Très ancien) et, pour chacune, la référence écrite, le nombre de lectures par jour et « Lire dans le
    Mushaf ». Ce lien ouvre le lecteur à la page, avec les versets de la tranche marqués (arbitrage :
    `ETUDE-REVISION.md` §2) ;
  - en bas : « Environ 14 minutes par jour » (estimation du serveur).
- **Apprendre > Mon livret** : l'historique, chaque séance avec son arrêt et son lot.
- **Absent à la séance** : la même carte, avec en tête la mention « Tu étais absent : commence par la
  nouvelle leçon » et « Rattraper ce cours ». L'élève rattrape seul (décision du 12/11).
- **Le tuteur** voit la même chose pour chacun de ses enfants, au nom de l'enfant (« Où en est la
  classe de Yasmine »).

### 3.3 L'enfant de 6 à 9 ans (Interface guidée)

- **Ni date, ni échéance, ni notification** (protection des mineurs, `REPRISE` §7). L'enfant voit
  « Ta révision » et les sourates à relire, sans « jusqu'au mardi ».
- **Une tranche à la fois**, avec un gros bouton « Lire » qui ouvre le Mushaf marqué. Sous le bouton,
  autant de petits ronds que de lectures (5, 4…), que l'enfant touche après chaque lecture. Le compteur
  reste sur l'appareil : ni note, ni classement, ni série.
- Le serveur du lot 6 refusait le compte d'un enfant de 6 à 9 ans. La proposition est de lui montrer sa
  révision sans date, ce qui est arbitré en A9.

### 3.4 La direction

Elle voit tout. Elle corrige un arrêt après le délai, et chaque correction est journalisée.

## 4. Le timing

### 4.1 Les repères, tous lus au serveur (une seule fonction, `private.point_seance_moment`)

| Repère | Source existante | Valeur |
| :--- | :--- | :--- |
| Minutes de l'enseignant effectif dans la fenêtre payable | `private.pai_minutes_enseignant`, `private.pai_fenetre`, `c29_enseignant_effectif_session` | mesurées |
| Au moins un élève connecté en même temps que lui | `private.presence_temps_reel` | mesuré |
| Fin prévue | `sessions`, fenêtre de `20261124900000` | 60 min enfant, 90 min adulte |
| Durée minimale pour qu'une séance soit « tenue » | **neuf** : `point_seance.minutes_min` | **15 min** (arbitrage A4) |
| Marge avant la fin | **neuf** : `point_seance.marge_fin_minutes` | **10 min** (arbitrage A4) |
| Sortie volontaire ou coupure | `session_events.left` avec `source = user_action` (`quitter_salle`), sinon webhook | mesuré |

**Une séance est « tenue »** quand l'enseignant a été connecté au moins 15 min dans la fenêtre **et**
qu'au moins un élève a été là en même temps que lui. Une séance non tenue ne demande **jamais** de
point.

### 4.2 Ce que fait l'application, cas par cas

| Cas | Décision |
| :--- | :--- |
| **Sortie après 1 minute** (le cas du directeur) | Pas de point. Retour à la journée, comme une sortie normale. Si l'enseignant revient et tient la séance, le point viendra à la fin. S'il ne revient pas, la séance n'est pas tenue et rien n'est demandé. La paie suit sa règle, qui ne change pas (§5) |
| **Sortie volontaire après la fin prévue moins la marge**, séance tenue | La page du point s'ouvre **tout de suite**. Elle remplace l'écran de fin CLV-10 et son « Ouvrir le cahier » : le récapitulatif (durée, présents) passe en tête du point |
| **Sortie volontaire avant la fin moins la marge**, séance tenue | Pas de point tout de suite (c'est peut-être une pause, une prière ou une coupure). L'écran affiche « Vous êtes sorti avant la fin » et « Revenir dans la salle » (bouton plein), avec un lien « La séance est finie ? Faire le point maintenant ». Sans retour, le point devient « à faire » à la fin prévue (rappel ci-dessous) |
| **Salle fermée par le serveur** (FERMETURE-SALLE), séance tenue | La page du point s'ouvre tout de suite (aujourd'hui, c'est l'écran de fin puis le cahier) |
| **Coupure de réseau** (webhook `left` sans `quitter_salle`) | Rien ne s'affiche. Au retour, la salle se rouvre comme aujourd'hui. Si l'enseignant ne revient pas avant la fin prévue, le point devient « à faire » |
| **Enseignant seul, aucun élève** (classe entière absente) | Pas de point, puisque rien n'a été appris. La paie suit sa propre règle (pilote, 03/12) : la séance est due si le journal de la salle prouve au moins 15 min de présence de l'enseignant, et chaque absent compte la moitié si son mois est payé, zéro sinon. L'écran le dit : « Aucun élève n'est venu. Votre présence de 32 min est enregistrée : la séance compte dans votre paie. » |
| **Remplaçant** | Le point est demandé à l'enseignant **effectif** (C-29), et à lui seul. Le titulaire voit le résultat dans sa fiche de classe. Si le remplacement commence en cours de séance, c'est celui qui est effectif à la fin qui fait le point |
| **Oubli** | Un rappel dans l'application à la fin prévue plus 15 min, une seule fois (pas de push la nuit). La séance reste en tête de « À faire » dans la journée, et sa carte dit « Faire le point de fin de séance » (CTA-FIN-1, nouveau libellé) |
| **Échéance** | Avant la séance suivante de la classe, ou au plus 24 h après la fin, selon ce qui arrive en premier. Passé ce délai, le serveur pose un arrêt **estimé** : la fin de la dernière page présentée. Il porte la mention « estimé, non confirmé par l'enseignant », pour que les élèves aient leur révision. L'enseignant peut le confirmer ou le corriger pendant encore 24 h. Arbitrage A10. |

### 4.3 Pourquoi ces valeurs

- **15 min** : une sortie pour un réglage de caméra ou une erreur d'entrée prend moins de 5 min ;
  une séance où l'on a vraiment lu ensemble en prend au moins 15. C'est aussi moins que la durée due
  (45 ou 70 min), pour qu'une séance courte mais réelle garde son point.
- **10 min de marge** : un enseignant qui finit un peu avant l'heure ne doit pas tomber dans le cas
  « sortie avant la fin ». Une marge plus longue ferait passer une sortie en pleine séance pour une fin.
- Le timing ne dépend **jamais** de l'horloge de l'appareil. Le serveur répond « maintenant »,
  « plus tard » ou « non », avec la raison.

## 5. La paie

### 5.1 Ce qui est mesuré aujourd'hui

Voir `ETAT-ACTUEL.md` §4 : le montant est écrit une fois, à la clôture. Il vaut taux × élèves payés ×
heures retenues, à partir des minutes LiveKit. Le remplaçant est payé à la place du titulaire. Le
serveur seul calcule, et Flutter n'affiche que des montants écrits.

### 5.2 Où sont les risques de litige (relevés dans le code)

| N° | Risque | Où | Proposition |
| :--- | :--- | :--- | :--- |
| L1 | La paie d'une séance attend le cahier (`attente = 'cahier'`). L'enseignant voit son argent bloqué pour une raison administrative | C3, coupure du 12/11 | **Découpler** : le montant et son versement ne dépendent que de la présence mesurée. Un point oublié donne un rappel, puis un indicateur pour la direction, jamais une retenue. Arbitré en A1 |
| L2 | Le cahier corrige la présence (`corrigee_manuel`), donc la paie, sur la seule parole de l'enseignant | `20261103200000_cahier_exception_presence.sql` | Le point ne touche **jamais** la présence. Une présence contestée passe par la contestation (§5.4), et la direction tranche |
| L3 | Un élève connecté 1 minute est `partielle`, donc compté payé pour toute la durée retenue | `20261102900000_presence_minutes.sql:197` | Arbitré en A6 (inchangé). Le tableau montre les minutes de chaque élève, pour que personne ne soit surpris |
| L4 | Effet de seuil : 44 min tenues donnent 44 min payées, 45 min tenues en donnent 60 | `20261124900000_paie_fenetre.sql:443` | Le tableau dit la règle en une phrase, avec les minutes tenues |
| L5 | Une présence corrigée par la direction **après** l'écriture du montant | `mes_durees_payees_enseignant`, garde de cohérence | **Non vérifié** : le montant est-il récrit ? À lire dans `pai_due_seance` et la clôture avant le lot 4. Le tableau affiche « durée non affirmée » quand la garde échoue (c'est déjà le cas) |
| L6 | Le code ne suit pas encore la décision du 03/12 au soir : 45 % pour un enfant, absent payé à moitié. Il paie 47 % pour tous et 0 pour un absent | `20261019130000`, `20261102900000:184-197` | Un lot de paie à part (PFS-3 bis), sur les sources que le pilote met à jour (`DECISION-TARIFS`, `REGLES-NOUVELLES`). P3 à P5 : hors du lot (A8). Ce qui reste à définir : qui est « absent payé à moitié » (inscrit à la séance et mois payé ?) et qui est l'élève qui « abandonne le mois entier sans payer » |
| L7 | Montants affichés alors que la règle du 22/10 dit « pourcentages seulement » | DECISION-TARIFS (22/10) | Cette règle vise les candidats et la page de transparence. L'écran des revenus montre déjà des montants à l'enseignant. Arbitré en A7 |

### 5.3 Le tableau de la séance (enseignant)

**Une lecture serveur, aucun calcul dans Flutter, aucun montant dans cette spec.** Les taux sont ceux
de la politique en vigueur. Les sources sont `DECISION-TARIFS-2026-10-18.md` et
`REGLES-NOUVELLES.md`, que le pilote met à jour après la décision du 03/12 au soir. On atteint le tableau
depuis la confirmation du point, depuis « Revenus » et depuis la ligne de la séance dans l'historique.
Il a 5 lignes, puis le total :

| Ligne | Exemple (classe d'enfants, prénoms fictifs) | Source |
| :--- | :--- | :--- |
| Élèves présents, payés en entier | 4 (Yasmine 58 min, Adam 52 min, Inès 31 min, Sami 12 min) | `mes_revenus_enseignant.seances[].eleves` |
| Élèves absents, payés à moitié | 1 (Lina) | règle du 03/12 au soir, à coder |
| Durée retenue | 60 min, parce que vous avez tenu 58 min et que la durée due de 45 min est atteinte : toute la séance est payée | `mes_durees_payees_enseignant` |
| Par élève et par heure | Le taux de la classe d'enfants, lu dans la politique (part de 45 % du prix pour un enfant, 47 % pour un adulte) | politique commerciale en vigueur |
| Calcul | (4 + ½ × 1) élèves × taux × 1 h, rendu en texte par le serveur | serveur |
| **Total de la séance** | Le montant écrit | `tresorerie_mouvements` |

L'état s'affiche dessous : « Écrit le 03/12 à 18 h 15 · versé du 1er au 10 janvier ». S'il n'est pas
encore écrit : « Le montant sera écrit à la clôture de la séance, vers 18 h 15. » **Aucun montant
provisoire n'est jamais affiché.** La ligne « Calcul » n'apparaît que si elle redonne exactement le
montant écrit (même garde que `mes_durees_payees_enseignant`). Sinon, elle dit « Calcul repris par
l'académie : demandez le détail ».

Le point de fin de séance n'apparaît **pas** dans ce tableau : il ne compte pas dans la paie.

### 5.4 La contestation

- Lien « Contester ce calcul », sous le tableau, pendant 30 jours (réglage, arbitrage A11).
- Une feuille avec `ChoiceCardGroup` : « Un élève présent est compté absent », « La durée retenue est
  trop courte », « Autre ». Une phrase libre est obligatoire pour « Autre ».
- Le serveur enregistre la demande (séance, motif, texte, auteur, heure), la journalise et la met dans
  la file de la direction. La direction répond : si elle corrige, une **nouvelle écriture** est faite
  (l'argent est une suite d'écritures, jamais une modification) ; sinon, elle explique. L'enseignant
  voit l'état « Envoyée », « Corrigée » ou « Expliquée ».
- C'est une action sensible : elle attend la réponse du serveur, avec une animation.

## 6. Lectures et écritures serveur

**Une lecture groupée par écran. Aucun calcul de page, de révision ou d'argent dans Flutter.**

| Fonction (proposée) | Écran | Rend |
| :--- | :--- | :--- |
| `point_fin_seance_lire(p_session)` | Point de fin de séance | Le moment (« maintenant », « plus tard », « non », avec la raison) ; la séance (classe, horaires, durée tenue, présents) ; l'arrêt précédent ; les **références** des versets à montrer, regroupées par page (sourate, verset, page, déjà vu) ; le point existant (arrêt, lot, annulable jusqu'à) |
| `point_fin_seance_enregistrer(p_session, p_sourate, p_verset, p_cle)` | idem | La page, le lot de révision, l'heure limite d'annulation. Idempotent par clé |
| `point_fin_seance_annuler(p_session)` | idem | L'arrêt retiré (une colonne `annule_le`, jamais d'effacement de ligne) |
| `ou_en_est_ma_classe(p_eleve)` | Accueil et livret de l'élève et du tuteur | Par classe : le dernier arrêt, la page, le lot, la date de la prochaine séance (nulle de 6 à 9 ans), les 10 dernières séances |
| `paie_seance_lire(p_session)` | Tableau de la séance | Les lignes du §5.3, montant écrit seulement |
| `contester_paie_seance(p_session, p_motif, p_texte, p_cle)` | Contestation | L'état de la demande |

**Le texte des versets** ne passe pas par ces appels. L'écran le lit dans le corpus déjà chargé par la
salle (`CorpusDepuisServiceCoran`, `web/livres/tanzil-*.json`), qui est la seule voie vers le texte. Le
serveur valide et calcule sur `public.verset`, qui a les mêmes pages (contrôlé le 03/12).

**Données neuves** (RLS activée, aucun droit direct, écriture par fonction seule) :
- **Reprendre `point_seance`** de la branche `claude/point-de-seance`, une ligne par séance. Lui
  ajouter le début de la leçon (`debut_sourate`, `debut_verset`, déduits du point précédent sauf
  « Changer le début »), `sourate`, `verset`, `page`, `source` (« enseignant », « estime » ou « direction »),
  `revision` (jsonb figé) et `annule_le`. Ne pas créer de seconde table du même nom.
- `paie_contestations` : séance, auteur, motif, texte, état, réponse, horodatages.
- Les réglages `point_seance.minutes_min`, `.marge_fin_minutes`, `.revision_recente_seances`,
  `.revision_ancienne_versets` (par tranche d'âge), `.annulable_heures` et
  `paie.contestation_jours`, dans `app_config`.

**Index** :
- `point_seance (groupe_id, cree_le desc) where annule_le is null`, pour le dernier arrêt et
  l'historique ;
- index unique `(session_id) where annule_le is null` ;
- `verset (sourate_numero, numero)` et `verset (page_numero)` : à vérifier avec `pg_indexes` avant le
  lot 1, et à créer s'ils manquent.

**Garde** :
- écrire : l'enseignant effectif de la séance (`c29_enseignant_effectif_session`), dans sa fenêtre ;
- lire : la garde de CAHIER-C1 pour l'équipe ; pour l'élève et le tuteur, le lien de famille lu dans le
  JWT.

## 7. Lots de construction, dans l'ordre

Chaque lot est une PR. Aucun ne démarre avant les réponses aux questions qui le concernent.

| # | Lot | Contenu | Attend |
| :--- | :--- | :--- | :--- |
| PFS-0 | Décisions | Arbitrages A1 à A11 écrits (§8) ; corriger `programme-rewayah` et `mots-rewayah` en conséquence | rien |
| PFS-1 | Serveur du point | Reprendre `claude/point-de-seance` (fusionner `main` dans la branche, sans rebase), puis ajouter l'arrêt, la page, le lot de révision et l'annulation, plus `private.point_seance_moment`. Les notes d'élèves deviennent facultatives. Scénarios SQL (une séance d'une minute, un enseignant seul, un remplaçant, une annulation, une estimation) | A2, A3, A4 |
| PFS-2 | Écran de l'enseignant et déclencheur | La page du point (maquette). La sortie de la salle passe par `point_seance_moment`. L'écran de fin CLV-10 et la page du cahier sont **supprimés dans la même PR**, et `/enseignant/seance/:id/cahier` redirige vers le point (invariant du 29/11). Le libellé de la carte de séance change | PFS-1, PFS-3 (le cahier qui libère la paie ne disparaît pas avant) |
| PFS-3 | Paie découplée | `cahier_semaine_couvert` ne retient plus la paie (nouvelle migration, jamais de retouche d'une ancienne). Le point ne touche plus la présence | A1 |
| PFS-3 bis | Paie du 03/12 au soir | 45 % pour un enfant, 47 % pour un adulte, absent payé à moitié : nouvelle politique publiée et `pai_due_seance` / `pai_eleves_presents` mis à jour par une nouvelle migration, sur les sources du pilote | les sources écrites par le pilote, et la définition de l'absent et de l'abandon (règles du pilote du 03/12, §8) |
| PFS-M | Moteur de révision | Le plan figé de la classe à l'enregistrement du point (`L0` à `L4`, tour du très ancien, lectures, estimation), le plan de l'élève à la lecture, les réglages `revision.*`, des scénarios (plafond, absent, « À renforcer », séance sans nouveau) | PFS-1, A3 |
| PFS-4 | Élève, famille, enseignant | `ou_en_est_ma_classe` ; carte d'accueil, livret, fiche de classe, historique ; « Lire dans le Mushaf » avec les versets marqués (lecteur existant, marquage d'une plage à ajouter) ; Interface guidée avec une tranche à la fois | PFS-M, A9 |
| PFS-5 | Tableau de paie et contestation | `paie_seance_lire`, `contester_paie_seance`, file de la direction ; vérifier L5 d'abord | A6, A7, A11, PFS-3 bis |
| PFS-6 | Rappel et échéance | Rappel unique, arrêt estimé à l'échéance, état « À faire » | A10 |

Le lot 9 du programme (RETRAIT-CAHIER) se fond dans PFS-2 et PFS-3. Le lot 5 (plan de classe) n'est pas
requis : l'arrêt réel remplace le plan pour le moment.

## 8. Arbitrages du 03/12/2026 (décisions réversibles)

Consigne n° 34 du directeur (03/12/2026, nuit, relayée par le pilote) : plus aucune question au
directeur. L'agent arbitre chaque point ouvert en choisissant ce qui est le meilleur pour l'élève,
l'enseignant et la famille, et écrit chaque arbitrage daté et justifié. Chacun est **réversible** : une
décision datée du directeur, ou un réglage de la direction quand c'en est un, le remplace sans
migration destructive. Ces arbitrages sont ceux de l'agent de conception, pas du directeur.

| N° | Point | Arbitrage (03/12/2026) | Pourquoi | Comment revenir en arrière |
| :--- | :--- | :--- | :--- | :--- |
| A1 | Paie et point | **Découplés.** La paie ne dépend que de la présence mesurée. Un point oublié donne un rappel, puis un signal dans la file de la direction, jamais une retenue d'argent. La coupure C3 cesse de retenir la paie (PFS-3) | C'est la solution la moins litigieuse (consigne du pilote). L'enseignant n'est jamais privé d'un argent reçu pour une raison administrative, et le point reste un geste pédagogique, pas un guichet de paie | Une fonction de règle (`private.cahier_semaine_couvert`) se remplace à signature égale |
| A2 | Un seul clic | Le **dernier verset** est le seul geste obligatoire. « Un élève à renforcer ? » reste facultatif et replié. Le tirage obligatoire du 13/11 est retiré | C'est l'ordre du 03/12 (« en un clic, le prof a fini ses obligations »), qui prévaut sur la règle du 13/11. Le principe de Hick va dans le même sens (`ETUDE-REVISION.md` §1) | Réglage `point_seance.tirage_obligatoire` (éteint) |
| A3 | Révision | Le moteur 5-4-3-2-1 par séance, plus un tour du très ancien, plafonné à 10, 15 ou 20 min par jour selon l'âge, sur 6 jours (`ETUDE-REVISION.md` §3) | C'est le texte relu d'az-Zarnūjī, demandé par le directeur, et la répétition espacée va dans le même sens. Le temps vient des réglages déjà arbitrés | Réglages `revision.*` |
| A4 | Timing | Une séance est tenue à partir de 15 min de présence de l'enseignant, avec au moins un élève. Le point s'ouvre à partir de la fin prévue moins 10 min ; plus tôt, l'écran propose d'abord « Revenir dans la salle » (§4) | Plus de point après une minute. Une coupure ou une prière n'est pas prise pour une fin | Réglages `point_seance.minutes_min` et `.marge_fin_minutes` |
| A5 | Classes au livre de lecture (étapes 1 à 3) | **Pas de point** tant que le livre Rewayah n'a pas de pages numérotées. L'élève garde son étape et « Rattraper ce cours ». Dès que le livre est numéroté (`CONTENUS-ATTENDUS.md`), le même écran propose les lignes du livre au lieu des versets | Ne pas inventer une saisie sans support. Aucune corvée pour l'enseignant. Le jour où le livre est numéroté, le même geste vaut pour lui | Le support s'élargit dans `classe_position_reprise.support` (contrainte prévue par C1) |
| A6 | Présence partielle | **Inchangée** : un élève connecté moins de 50 % de la séance reste payé en entier. Le tableau montre ses minutes et le mot « présence partielle » | L'argent de la famille est reçu, et l'enseignant a fait cours. Baisser cette règle créerait un litige avec les enseignants pour un gain faible. La transparence suffit à éviter la surprise | Réglage `presence.seuil_present_pourcentage` et règle de `pai_eleves_presents` |
| A7 | Montants à l'enseignant | L'enseignant voit **le taux de sa classe** et le calcul de **sa** séance dans son tableau. Le public et les candidats ne voient que des pourcentages (règle du 22/10, inchangée) | Être transparent sur son propre argent est ce qui évite le mieux un litige. La règle du 22/10 vise les candidats et les pages publiques | Une ligne du tableau à masquer |
| A8 | P3, P4, P5 du guide | **Hors du lot PFS.** Ils restent dans `REGLES-NOUVELLES.md`, que tient le pilote | Ils touchent le recrutement et le remplacement, pas le point de fin de séance | Sans objet |
| A9 | Enfant de 6 à 9 ans | Il **voit sa révision** dans l'Interface guidée : une tranche à la fois, un gros bouton « Lire », un compteur sur l'appareil. Ni date, ni échéance, ni notification. Le tuteur voit tout, dates comprises | C'est lui qui révise. La protection des mineurs interdit les dates et les messages, pas l'accès à son travail | Garde de `ou_en_est_ma_classe` |
| A10 | Oubli | À l'échéance (avant la séance suivante, ou au plus 24 h après la fin), le serveur pose un arrêt **estimé** : la fin de la dernière page présentée. Il est marqué « estimé, non confirmé par l'enseignant », et l'enseignant peut le corriger encore 24 h | Les élèves ne restent jamais sans révision à cause d'un oubli, et l'estimation se dit comme telle | Réglage `point_seance.estimation_auto` |
| A11 | Contestation | On peut contester pendant **30 jours** après la séance. La direction répond par une nouvelle écriture ou une explication | Un mois couvre le versement du mois suivant (du 1er au 10), donc l'enseignant voit son relevé avant la fin du délai | Réglage `paie.contestation_jours` |

**Paie, règles du pilote du 03/12/2026** (`DECISION-TARIFS-2026-10-18.md` §03/12, sur la branche
`claude/jolly-turing-urmofs`), reprises telles quelles par ce lot :
1. Un absent compte pour la moitié **seulement si son mois est payé**. Si le mois n'est pas payé, il
   compte pour zéro.
2. Une classe entière absente n'est due que si le serveur prouve que l'enseignant a été là au moins
   15 minutes, d'après le journal de la salle. Le point n'est pas demandé (rien n'a été appris), mais la
   paie suit cette règle, à part.
3. Les parties sont informées. Chaque élève du tableau porte son motif : « présent », « absent, mois
   payé : moitié » ou « absent, mois non payé : rien ». La famille reçoit, le jour même, la notification
   « Séance manquée ».

## 9. Ce qui bouge par rapport à l'application actuelle (DECISION-ANTI-GENERIQUE §3)

| Élément | Avant → après | Phrase du directeur qui le demande |
| :--- | :--- | :--- |
| Écran après la séance | Écran de fin CLV-10 puis cahier en plusieurs sections → une page : liste des versets, un toucher | « il faut que le système affiche la page qui a été faite avec une liste de versets » |
| Position de reprise | Recherche de la sourate et numéro tapé → toucher sur un verset en aperçu (numéro et 2 ou 3 premiers mots) | « quand il aura juste à cliquer » ; « Les premiers mots, 2 ou 3 mots de chaque verset, en plus du numéro » (03/12 au soir) |
| Choix d'une autre sourate | Feuille du bas coupée à 6 sourates, recherche stricte, sourate choisie remontée en tête, grille de numéros → une page, les 114 sourates, recherche tolérante, rien ne bouge, versets en aperçu | Vidéo du 03/12 (relayée par le pilote) : le cahier « ne mène nulle part d'utile » |
| Texte de l'accueil | « se remplit une fois par semaine » → « après chaque séance tenue » | même vidéo : deux règles contraires à l'écran |
| Révision de l'élève | Devoir en texte libre → trois tranches calculées, cliquables vers le Mushaf marqué | « l'élève doit savoir […] qu'est-ce qu'il doit réviser comme nouvelle leçon, comme un peu ancien, comme très ancien » (03/12 au soir) |
| Notes par élève (niveau, faiblesses, devoir) | Obligatoires dans le cahier → retirées ; « À renforcer » facultatif | « en un clic, après la classe, le prof a fini ses obligations » ; « son style […] tellement difficile » |
| Moment de l'ouverture | À toute sortie → séance tenue et fin prévue moins la marge | « il faut étudier le bon timing » |
| « Où en est la classe » chez l'élève | Absent → carte d'accueil et livret | « cela doit s'afficher côté enseignant et côté élève » |
| Tableau de la séance | La ligne de séance dans Revenus → un tableau en 4 lignes depuis le point | « un tableau très facile à comprendre pour l'enseignant » ; « faire attention […] au paiement » |
