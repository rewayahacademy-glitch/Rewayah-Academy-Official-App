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
> Statut : **spécifié, non codé ; revu le 03/12/2026 après la revue adversariale (21 défauts, §10).** Les points ouverts sont arbitrés par l'agent le 03/12/2026 (§8,
> consigne n° 34 : plus aucune question au directeur). Ce sont des décisions réversibles. L'état de départ est dans `ETAT-ACTUEL.md` ; l'étude et le moteur sont dans
> `ETUDE-REVISION.md` ; les maquettes sont dans `maquettes/`.

## 0. D'abord : ce qui contredit une règle écrite

1. **Le seul toucher obligatoire change.** `programme-rewayah` (§ « point de fin de séance », 13/11)
   rend obligatoire un toucher pour l'élève tiré au sort (« Acquis » ou « À renforcer »). L'ordre du
   03/12 veut un seul clic, sur le verset. La demande la plus récente du directeur prévaut
   (`CLAUDE.md`, invariants). Cette spec rend donc le verset obligatoire, et tout le reste facultatif.
   Arbitrage A2 (§8). La compétence est à corriger.
2. **La paie suit DECISION-TARIFS, seule source de l'argent.** Cette spec ne reformule aucune règle de
   paie : elle renvoie à `DECISION-TARIFS-2026-10-18.md`, décision du 03/12/2026, points 1 à 9 (branche
   `claude/jolly-turing-urmofs`, mise à jour par le pilote). Pour ce lot, cela veut dire : une séance
   **sans point** est mise en attente, et versée dès que le point est fait (point 6). La retenue passe
   donc de la semaine (`private.cahier_semaine_couvert`, coupure C3 du 12/11) à la séance (PFS-3).
   Une version précédente de cette spec retirait toute retenue : c'était contraire à la source unique,
   et c'est retiré (revue du 03/12, défaut 9).
2 bis. **Le code ne suit pas encore la paie du 03/12.** En production, il paie 47 % pour tous et 0 pour
   un absent (`private.pai_eleves_presents`, `20261102900000_presence_minutes.sql:184-197` ;
   `20261019130000_fac_e_03_paie_47_pour_cent.sql`), et il compte présent un élève connecté une minute.
   Il faut un lot de paie à part (§7, PFS-3 bis).
3. **Les étapes du livre de lecture n'ont pas de versets.** Les étapes 1 à 3 des bases (lettres,
   voyelles, fin du livre) se font sur le livre Rewayah, dont les pages ne sont pas encore numérotées
   (`20261110600000_cahier_c2_programme_donnees.sql`). Le choix d'un verset vaut pour les classes qui
   lisent ou mémorisent dans le Mushaf. Pour les autres : arbitrage A5 (§8). Une classe qui **lit** n'a
   pas la même révision qu'une classe qui **mémorise** (A3, `ETUDE-REVISION.md` §3.3).
4. **Le cahier ne disparaît pas tant que ses écrivains n'ont pas d'autre source.** Trois déclencheurs
   `AFTER INSERT` sur `lesson_reports` font un travail que rien d'autre ne fait :
   `lesson_reports_sourates_validees` (seul écrivain de `public.sourates_validees`, les 17 sourates des
   bases), `lesson_reports_c3_observations` (`cahier_observations`) et `seance_terminee_avis_cahier`
   (l'avis « séance terminée » aux familles). Le point écrit donc une ligne de `lesson_reports` (A17).
5. **Deux sources de pages ne sont pas d'accord** : 56 versets changent de page entre le texte Tanzil
   (`public.verset`) et le Mushaf du lecteur (`madina15`). La page dite aux élèves est celle du Mushaf
   ouvert (A16).

## 1. Le parcours en un clic (enseignant)

### 1.1 Ce qui s'affiche

L'écran est une page. Sur ordinateur, il garde sa colonne de lecture (720 au plus), centrée, et ne
s'étire pas sur toute la largeur (règle du 21/11). Il n'a qu'une barre de défilement, celle de la page
(DECISION-DEFILEMENT). La navigation reste celle de l'application, sans changement : Aujourd'hui ·
Classes · Messages · Compte (`nav_shell.dart`, NAV-REFONTE du 09/11).

1. **En tête, une ligne** : la classe, la date, et « Séance tenue · 58 min · 4 élèves présents ». Ce
   sont des faits mesurés par le serveur, en lecture seule.
2. **Le grand titre** (`headline`) : « Quel est le dernier verset appris ? »
3. **Une phrase d'aide** : « Touchez-le : c'est enregistré tout de suite, et vous pourrez annuler. »
4. **Les versets, en aperçu** (directeur, 03/12 au soir : « c'est pas toute la page du Coran, c'est
   juste un aperçu »). Ils sont regroupés par page, avec en tête de groupe « Page 600 du Mushaf » :
   - **tous les versets de la page**, avec l'en-tête de chaque sourate (son nom arabe, son nom en
     lettres latines, son numéro). La basmala n'est pas une ligne et **ne se choisit pas** ;
   - une ligne par verset. Au bord de début, le **numéro** dans un cercle. Puis les **trois premiers mots**
     en UthmanicHafs (`AppFontFamily.arabeMushaf`), en grand, suivis de « … » quand le verset est plus
     long. Une ligne de 64 points au moins, toute la ligne touchable. Le texte n'est jamais modifié : on
     coupe à un espace, jamais dans un mot ;
   - **le texte vient du Mushaf de Médine en 15 lignes** (`madina15`, texte KFGQPC), celui que la police
     UthmanicHafs dessine et que le lecteur affiche. Contrôlé le 03/12 : tous ses caractères ont un
     glyphe dans la police, et il n'a aucun U+06DF. Le texte Tanzil, lui, porte U+06DF, que la police
     rend en rond pointillé (capture de la revue, page 599). On ne mélange jamais un texte et une police
     qui ne vont pas ensemble ;
   - **la basmala** : dans `madina15`, elle est une ligne à part (`B;`), jamais dans le verset 1, sauf
     Al-Fātiḥa 1:1 où elle est le verset. Si un texte la porte dans le verset 1 (Tanzil, `public.verset`),
     on la retire **après normalisation** (lettres sans voyelles, sans chadda, alifs confondus), jamais
     par comparaison de chaîne brute : 95:1 et 97:1 l'écrivent « بِّسْمِ », avec une chadda. **9:1 n'a pas
     de basmala** : on n'y retire rien ;
   - les versets déjà vus avant cette séance sont grisés, sous la mention « Déjà vus ». Ils restent
     touchables : si la classe a reculé, on peut s'y arrêter (règle du recul, §1.2). Les versets pas
     encore étudiés de la page gardent l'encre normale, sous leur en-tête ;
   - **seul le dernier verset est demandé.** Le début de la leçon est le verset qui suit l'arrêt
     précédent, **dans l'ordre du programme**. Un lien discret sous la liste, « La séance n'a pas
     commencé ici ? Changer le début », couvre les cas rares (arbitrage : `ETUDE-REVISION.md` §1).
5. **Quelles pages on montre, dans l'ordre du programme, pas dans celui du Mushaf.** Le programme des
   bases descend (111 → 99) et une page du juz 30 porte plusieurs sourates : la page « suivante » du
   Mushaf tombe sur du déjà appris.
   - D'abord la page du verset qui suit l'arrêt précédent (ici 100:6, page 600) ;
   - puis les pages où se trouvent les versets suivants du programme, dans l'ordre du programme, tant
     qu'ils ont été présentés dans la salle pendant la séance, plus **la page du verset qui suit**
     (ici 99:1, page 599). La page 601 (sourates 103 à 105, déjà apprises) n'est jamais proposée comme
     suite ;
   - les pages présentées viennent du **journal des pages** de la séance (`classe_pages_journal`, une
     ligne par page présentée, avec la séance et l'heure, §6), jamais de `classe_position_reprise`, qui
     n'a qu'une ligne par classe, écrasée à chaque page et réécrite par la séance suivante ;
   - « Voir la suite du programme » (`LienFleche`) en bas de liste ajoute la page suivante **dans
     l'ordre du programme**, et « Choisir une autre sourate » ouvre la liste complète (§1.5 : une page, la
     liste complète, une recherche tolérante, jamais de grille) ;
   - pas d'arrêt connu (première séance) : la première page de l'étape de la classe, lue au serveur ;
   - aucune page présentée pendant la séance : la page du verset qui suit l'arrêt, et la suivante dans
     l'ordre du programme ;
   - **parcours sans ordre écrit** (après les bases, tant que la direction n'a pas validé la séquence) :
     l'enseignant choisit la sourate par §1.5, l'arrêt est enregistré, et une phrase dit que la révision
     n'est pas calculée (`ETUDE-REVISION.md` §3.3). Rien n'est deviné.
6. **Un lien discret** sous la liste : « Rien de nouveau aujourd'hui, seulement de la révision ». Il
   enregistre un arrêt identique au précédent.

### 1.2 Le clic

- **Toucher un verset, c'est enregistrer.** Il n'y a pas de bouton « Valider ». Le verset touché prend
  l'état choisi, sur toute sa ligne, par trois signaux : fond lavande, coche, et la mention « Dernier
  verset appris ». Une animation d'attente vit dans la ligne pendant l'appel au serveur. Le geste est
  classé « sensible » (DECISION-FLUIDITE : la présence et le cahier y sont rangés), donc rien n'est
  affiché comme fait avant la réponse. La ligne ne change pas de place.
- Le serveur répond avec la page, le lot de révision et l'heure jusqu'à laquelle on peut annuler.
- **En cas d'échec**, la ligne revient à son état d'avant, avec une phrase vraie (« Le serveur a refusé :
  cette séance n'est pas la vôtre », ou « Pas de réseau : rien n'est enregistré ») et « Réessayer » sur
  la même clé d'idempotence (K-59).
- **Recul** (le verset touché est avant l'arrêt précédent, dans l'ordre du programme) : c'est permis et
  cela corrige la position. La confirmation le dit : « La classe a repris avant l'arrêt précédent :
  aucune leçon nouvelle aujourd'hui. La prochaine séance reprend à … ». La file de révision ne bouge pas,
  et l'acquis des élèves ne rétrécit pas (seule une annulation en retire). Règles :
  `ETUDE-REVISION.md` §3.3.

### 1.3 La confirmation (même page, sans changer d'écran)

- Un bloc de réussite : « C'est enregistré. La classe s'est arrêtée à Al-ʿĀdiyāt, verset 9 · page 600
  du Mushaf. »
- « Révision donnée aux élèves », selon le mode de la classe (§2) : en mode mémoriser, trois lignes
  (Nouvelle leçon, Un peu ancien, Très ancien) ; en mode lire, deux (Nouvelle leçon, Très ancien). Chaque
  ligne indique ses sourates, ses versets, sa page et le nombre de lectures par jour. En tête : « La
  prochaine séance reprend à Al-ʿĀdiyāt, verset 10 ». Le très ancien dépend de chaque élève (son acquis) :
  la ligne dit « selon ce que chaque élève a appris ».
- Si la leçon est longue, une phrase calme s'ajoute : « Leçon longue : la révision de demain sera
  chargée. » Si le plafond ne tient qu'en réduisant, elle dit la taille conseillée : « Pour que la
  révision tienne en 15 minutes par jour, la prochaine leçon devrait faire environ 4 versets. » C'est un
  signal, jamais un refus.
- **Le second geste, facultatif : la matière secondaire** (arbitrage du pilote, 03/12). Une carte
  « Une sourate de la matière secondaire apprise aujourd'hui ? » montre Al-Fātiḥa, An-Nās, Al-Falaq et
  Al-Ikhlāṣ (celles que la classe n'a pas encore), chacune sur une ligne qui se touche
  (`ChoiceCardGroup`, avec sa carte « Autre » qui ouvre §1.5). Un toucher enregistre la sourate dans
  l'acquis des élèves présents et dans `sourates_validees`, avec la même attente et la même annulation
  que le verset. Rien n'est demandé si la classe n'a pas de matière secondaire.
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
| Pas de séance tenue | « Cette séance n'a pas de point à faire : vous êtes resté moins de 15 minutes, ou aucun élève n'a été présent 10 minutes. » Puis, si la classe était entière absente, le message de paie du serveur selon le motif (§4.2), sans promesse. Puis « Retour à ma journée » |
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
| 00:28 | Rien d'enregistré, cahier toujours à remplir | Un toucher suffit (§1.2). Un oubli donne deux rappels ; la paie de cette séance seule est en attente et versée dès le point fait (DECISION-TARIFS, point 6) ; les élèves ont un arrêt estimé (A10) |

## 2. La révision : le moteur (règles dans `ETUDE-REVISION.md` §3)

La compétence `programme-rewayah` donne le temps de révision par semaine et l'« emploi du temps de
révision tiré du travail écrit par le point de fin de séance ». Elle ne dit pas quoi réviser. Le moteur
suit le motif d'az-Zarnūjī (*Taʿlīm al-mutaʿallim*, chapitre du début de la leçon, de sa taille et de son
ordre, « فصل في بداية السبق وقدره وترتيبه » : la leçon d'hier cinq fois, celle d'avant-hier quatre, puis
trois, deux, une) pour une classe qui **mémorise**. Une classe qui **lit** ne refait que la relecture de
la leçon précédente, avec un tour de l'acquis. Le moteur avance d'un cran **à chaque séance**.

| Tranche (mot vu par l'élève) | Mémoriser | Lire |
| :--- | :--- | :--- |
| Nouvelle leçon | `L0`, 5 fois par jour | `L0`, 1 fois |
| Un peu ancien | `L1` à `L4`, 4, 3, 2, 1 fois | (aucune) |
| Très ancien | Une portion du tour de **l'acquis de l'élève**, 1 fois | idem |

- **Plafond strict** (10, 15 ou 20 min par jour selon l'âge) : on retire le très ancien, puis `L4`,
  `L3`, puis on réduit les lectures de `L2`, de `L1`, puis de `L0` jusqu'à 3. Si c'est encore trop, la
  taille de la leçon proposée baisse et l'enseignant le voit (§1.3). Le plan ne dépasse jamais le plafond.
- **L'acquis est un état de l'élève** : un élève qui arrive dans une classe lancée garde le sien et ne
  révise pas le très ancien de la classe qu'il n'a pas appris. La matière secondaire y entre (§1.3).
- **Le recul** corrige la position, sans leçon nouvelle et sans rétrécir l'acquis (§1.2).
- **L'ordre du programme** est une donnée du serveur : les 17 sourates des bases existent ; après les
  bases, une séquence à créer, remplie seulement par ce que la direction valide (§6).
- **Découpage** : jamais au milieu d'un verset ; des sourates entières dans le juz 30 ; ailleurs, une
  fin de page quand l'écart est de 3 versets au plus.
- **Le plan figé** : le serveur garde la file de la classe telle qu'elle a été donnée. Le plan **de
  l'élève** (son tour, ses rattrapages, ses « À renforcer ») se calcule à la lecture.
- **Mots** : « Nouvelle leçon », « Un peu ancien » et « Très ancien » sont les mots du directeur
  (03/12). Ils sont à inscrire dans `mots-rewayah`. « Programme de révision personnalisé » y est interdit.
- Toutes les valeurs (mode, motif, jours, secondes par mot, plafond) sont des réglages de la direction
  (arbitrage A3).

## 3. Ce que voit chacun

### 3.1 L'enseignant (et le remplaçant)

- **Fiche de la classe**, carte « Où en est la classe » : le dernier arrêt (sourate, verset, page), la
  date, le lot donné, et « Ouvrir la page 600 dans le Mushaf ». La carte remplace la ligne « On reprend
  page N » (CAHIER-C1), qui ne disait que la page. Elle est à la même place : rien ne bouge sans ordre
  (DECISION-ANTI-GENERIQUE §3).
- **Historique des séances** (le mot de `mots-rewayah`) : une ligne par séance avec la date, l'arrêt,
  la page et le nombre de versets nouveaux. C'est la liste de la page, sans cadre fixe.
- **Entrée dans la salle** : la page de l'arrêt s'ouvre d'elle-même. Le remplaçant la voit aussi (garde
  `cahier_c1_peut_lire_classe`, réutilisée).

### 3.2 L'élève de 10 ans et plus, l'adulte (vouvoiement)

`mots-rewayah` : le vouvoiement pour les adultes et les tuteurs ; le tutoiement seulement pour l'enfant
en Interface guidée. L'élève de 10 ans et plus, en interface standard, est vouvoyé lui aussi (arbitrage
du pilote, 03/12). La navigation reste celle de l'application : Accueil · Ma classe · Apprendre · Mon
espace pour le mineur ; Aujourd'hui · Apprendre · Suivi · Profil pour l'adulte.

- **Accueil**, une carte « Où en est votre classe », avec ces lignes :
  - « La classe s'est arrêtée ici : Al-ʿĀdiyāt, verset 9 · page 600 » ;
  - les premiers mots du verset, en police du Coran ;
  - « La prochaine séance reprend à Al-ʿĀdiyāt, verset 10 » ;
  - « Votre révision jusqu'à la prochaine séance », avec les tranches de son mode et, pour chacune, la
    référence écrite, le nombre de lectures par jour et « Lire dans le Mushaf ». Ce lien ouvre le lecteur
    à la page, avec les versets de la tranche marqués (`ETUDE-REVISION.md` §2) ;
  - en bas : « Environ 14 minutes par jour » (estimation du serveur).
- **Apprendre > Mon livret** : l'historique, chaque séance avec son arrêt et son lot.
- **Absent à la séance** : la même carte, avec en tête « Vous étiez absent : commencez par la nouvelle
  leçon » et « Rattraper ce cours ». L'élève rattrape seul (décision du 12/11).

### 3.2 bis Le tuteur (sa propre vue)

- Navigation du tuteur, inchangée : Accueil · Foyer · Historique · Compte.
- **Accueil**, une carte par enfant, au nom de l'enfant : « Où en est la classe de Yasmine ». On y lit
  l'arrêt, la reprise avec sa date (les dates sont pour le tuteur, même pour un enfant de 6 à 9 ans), et
  « La révision de Yasmine » : les tranches en une ligne chacune, avec « Lire dans le Mushaf ».
- Une phrase d'aide pour le parent : « Vous pouvez l'accompagner : écoutez-la lire la nouvelle leçon. »
  Aucune note, aucun compteur de l'enfant (il reste sur l'appareil de l'enfant).
- Plusieurs enfants : une carte par enfant, dans l'ordre du foyer (K-55 : cartes détachées).

### 3.3 L'enfant de 6 à 9 ans (Interface guidée, tutoiement)

- **Ni date, ni échéance, ni notification** (protection des mineurs, `REPRISE` §7). L'enfant voit
  « Ta révision », sans « jusqu'au mardi ».
- **Praxis** en tête (l'image de référence, `assets/brand/praxis/`, jamais redessiné), avec une bulle
  courte : « Aujourd'hui, on relit la nouvelle leçon. » Un bouton « Écouter » lit **la consigne** à voix
  haute par la synthèse vocale du système (`CleAudio`). Il ne lit jamais le Coran : la récitation n'est
  pas confiée à une voix de synthèse.
- **Un chemin de trois étapes**, toutes visibles, chacune avec son image : 1. Nouvelle leçon, 2. Un peu
  ancien, 3. Très ancien. L'étape en cours est ouverte ; les autres sont des lignes qui se touchent pour
  y aller. L'enfant voit combien de ronds a chaque étape (5 ; puis 4, 3, 2, 1 pour les quatre parts
  d'« Un peu ancien », chacune avec le nom de sa sourate ; puis 1).
- **Un gros bouton « Lire »** pour l'étape en cours (seul bouton plein), qui ouvre le Mushaf marqué.
- **Les ronds se touchent sans obligation** : ils aident à compter, rien ne bloque si l'enfant lit sans
  les toucher. Après le dernier rond d'une étape, la suivante s'ouvre d'elle-même, avec la bulle de
  Praxis « Bravo. Maintenant : Un peu ancien ». Le compteur reste sur l'appareil : ni note, ni
  classement, ni série.
- Le serveur du lot 6 refusait le compte d'un enfant de 6 à 9 ans. La proposition est de lui montrer sa
  révision sans date, ce qui est arbitré en A9.

### 3.4 La direction

Elle voit tout. Elle corrige un arrêt après le délai, et chaque correction est journalisée.

## 4. Le timing

### 4.1 Les repères, tous lus au serveur (une seule fonction, `private.point_seance_moment`)

| Repère | Source existante | Valeur |
| :--- | :--- | :--- |
| Minutes de chaque enseignant dans la fenêtre payable | `private.pai_minutes_enseignant`, `private.pai_fenetre`, `c29_enseignant_effectif_session` | mesurées |
| Élèves présents | `private.presence_temps_reel` | présent dès **10 minutes** de connexion (DECISION-TARIFS du 03/12, point 5 ; réglage serveur) |
| Fin prévue | `sessions`, fenêtre de `20261124900000` | 60 min enfant, 90 min adulte |
| Durée minimale pour qu'une séance soit « tenue » | **neuf** : `point_seance.minutes_min` | **15 min**, le même chiffre que DECISION-TARIFS du 03/12, point 2 (arbitrage A4). Les deux réglages doivent rester égaux : un test le vérifie |
| Marge avant la fin | **neuf** : `point_seance.marge_fin_minutes` | **10 min** (arbitrage A4) |
| Sortie volontaire ou coupure | `session_events.left` avec `source = user_action` (`quitter_salle`), sinon webhook | mesuré |

**Une séance est « tenue »** quand l'enseignant a été connecté au moins 15 min dans la fenêtre **et**
qu'au moins un élève y a été **présent** (10 minutes au moins). Une connexion d'une minute ne rend pas
une séance tenue. Une séance non tenue ne demande **jamais** de point.

### 4.2 Ce que fait l'application, cas par cas

| Cas | Décision |
| :--- | :--- |
| **Sortie après 1 minute** (le cas du directeur) | Pas de point. Retour à la journée, comme une sortie normale. Si l'enseignant revient et tient la séance, le point viendra à la fin. S'il ne revient pas, la séance n'est pas tenue et rien n'est demandé. La paie suit DECISION-TARIFS |
| **Sortie volontaire après la fin prévue moins la marge**, séance tenue | La page du point s'ouvre **tout de suite**. Elle remplace l'écran de fin CLV-10 et son « Ouvrir le cahier » : le récapitulatif (durée, présents) passe en tête du point |
| **Sortie volontaire avant la fin moins la marge**, séance tenue | Pas de point tout de suite (c'est peut-être une pause, une prière ou une coupure). L'écran affiche « Vous êtes sorti avant la fin » et « Revenir dans la salle » (bouton plein), avec un lien « La séance est finie ? Faire le point maintenant ». Sans retour, le point devient « à faire » à la fin prévue (rappel ci-dessous) |
| **Salle fermée par le serveur** (FERMETURE-SALLE), séance tenue | La page du point s'ouvre tout de suite (aujourd'hui, c'est l'écran de fin puis le cahier) |
| **Coupure de réseau** (webhook `left` sans `quitter_salle`) | Rien ne s'affiche. Au retour, la salle se rouvre comme aujourd'hui. Si l'enseignant ne revient pas avant la fin prévue, le point devient « à faire » |
| **Classe entière absente** | Pas de point, puisque rien n'a été appris. La paie suit DECISION-TARIFS du 03/12, points 1, 2 et 9. L'écran ne promet rien : il affiche **le message du serveur selon le motif**. Exemples : « Aucun élève n'est venu. Vous étiez dans la salle 32 minutes : la séance est comptée. Les élèves dont le mois est payé comptent pour moitié. » ; « Aucun élève n'est venu, et aucun n'a son mois payé : rien n'est dû pour cette séance. » ; « Vous êtes resté moins de 15 minutes : rien n'est dû. » La famille reçoit « Séance manquée » le jour même |
| **Remplaçant** | Le point est demandé à l'enseignant présent **à la fin** de la séance (DECISION-TARIFS, point 8). Le titulaire voit le résultat dans sa fiche de classe. La paie se partage **au prorata des minutes** de chacun (point 8) ; le tableau de chacun montre ses minutes. Pour une classe entière absente, la preuve des 15 minutes revient à l'enseignant attendu au début (point 8) |
| **Oubli** | Un rappel dans l'application à la fin prévue plus 15 min, puis un second (DECISION-TARIFS, point 6 : deux rappels, la direction alertée au troisième jour ; pas de push la nuit). La séance reste en tête de « À faire » dans la journée, et sa carte dit « Faire le point de fin de séance » (CTA-FIN-1, nouveau libellé). **La paie de cette séance est en attente** jusqu'au point, et versée dès qu'il est fait (point 6) |
| **Échéance** | Avant la séance suivante de la classe, ou au plus 24 h après la fin, selon ce qui arrive en premier. Passé ce délai, le serveur pose un arrêt **estimé**, pour que les élèves aient leur révision : le dernier verset, **dans l'ordre du programme**, des pages présentées **pendant cette séance** (journal des pages, §6), en ne gardant que les versets qui suivent l'arrêt précédent. Une page de révision présentée (par exemple Al-Masad, page 603) ne compte pas : ses versets sont avant l'arrêt. Sans page utile, pas d'estimation, et la séance garde son arrêt précédent. L'arrêt estimé porte « estimé, non confirmé par l'enseignant ». Il ne vaut pas point : la paie reste en attente tant que l'enseignant ne l'a pas confirmé ou corrigé (A10) |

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
serveur seul calcule, et Flutter n'affiche que des montants écrits. Les règles à atteindre sont celles de
DECISION-TARIFS du 03/12 (points 1 à 9) : ce lot ne les reformule pas.

### 5.2 Où sont les risques de litige (relevés dans le code)

Les règles sont celles de `DECISION-TARIFS-2026-10-18.md` (décision du 03/12, points 1 à 9). Ce
tableau ne les reformule pas : il dit où le code s'en écarte.

| N° | Risque | Où | Ce que fait ce lot |
| :--- | :--- | :--- | :--- |
| L1 | La paie attend le cahier **de la semaine**, alors que la règle est la séance (point 6) | C3, coupure du 12/11, `private.cahier_semaine_couvert` | PFS-3 : la retenue passe de la semaine à la séance. Le tableau montre « En attente : point de fin de séance à faire », avec un lien direct vers ce point |
| L2 | Le cahier corrige la présence (`corrigee_manuel`), donc la paie, sur la seule parole de l'enseignant | `20261103200000_cahier_exception_presence.sql` | Le point ne touche **jamais** la présence. Une présence contestée passe par la contestation (§5.4), et la direction tranche |
| L3 | Un élève connecté 1 minute est `partielle`, donc payé en entier, et rend la séance « tenue » | `20261102900000_presence_minutes.sql:197` | PFS-3 bis : seuil de 10 minutes (point 5). La séance tenue exige un élève présent (§4.1) |
| L4 | Effet de seuil : 44 min tenues donnent 44 min payées, 45 min tenues en donnent 60 | `20261124900000_paie_fenetre.sql:443` | Le tableau dit la règle en une phrase, avec les minutes tenues |
| L5 | Une présence corrigée par la direction **après** l'écriture du montant | `mes_durees_payees_enseignant`, garde de cohérence | **Non vérifié** : le montant est-il récrit ? À lire dans `pai_due_seance` et la clôture avant PFS-5. Le tableau affiche « durée non affirmée » quand la garde échoue (c'est déjà le cas) |
| L6 | Le code paie 47 % pour tous et 0 pour un absent | `20261019130000`, `20261102900000:184-197` | PFS-3 bis, sur DECISION-TARIFS du 03/12 |
| L7 | Une séance attribuée à un seul enseignant effectif, même quand le remplacement commence en cours de séance | `20261102300000_paie_enseignant_effectif.sql` | PFS-3 bis : partage au prorata des minutes (point 8). Scénario SQL : 30 min chacun |
| L8 | Montants affichés alors que la règle du 22/10 dit « pourcentages seulement » | DECISION-TARIFS (22/10) | Cette règle vise les candidats et la page de transparence. Arbitré en A7 |

### 5.3 Le tableau de la séance (enseignant)

**Une lecture serveur, aucun calcul dans Flutter, aucun montant dans cette spec.** Les taux et les règles
sont ceux de DECISION-TARIFS. On atteint le tableau depuis la confirmation du point, depuis « Mes
revenus » (le lien actuel de la journée, sans nouvelle destination dans la barre) et depuis la ligne de
la séance dans l'historique. Lignes :

| Ligne | Exemple (classe d'enfants, prénoms fictifs) | Source |
| :--- | :--- | :--- |
| Présents (10 min et plus), payés en entier | 4 (Yasmine 58 min, Adam 52 min, Inès 31 min, Sami 12 min · présence partielle) | point 5 |
| Absents, mois payé : moitié | 2 (Lina absente ; Nour connectée 4 min, moins de 10 min : comptée absente) | points 1 et 5 |
| Absents, mois non payé : rien | 1 (Omar) | point 1 |
| Durée retenue | 60 min, parce que vous avez tenu 58 min et que la durée due de 45 min est atteinte | `mes_durees_payees_enseignant` |
| Par élève et par heure | Le taux de la classe, lu dans la politique en vigueur | politique commerciale |
| Calcul | (4 + ½ × 2 + 0) élèves × taux × 1 h, rendu en texte par le serveur | serveur |
| **Total de la séance** | Le montant écrit | `tresorerie_mouvements` |

L'état s'affiche dessous : « Écrit le 3 décembre à 18 h 15 · relevé mensuel le 1er janvier · versé selon
DECISION-TARIFS ». S'il n'est pas encore écrit : « Le montant sera écrit à la clôture de la séance, vers
18 h 15. » **Aucun montant provisoire n'est jamais affiché.** La ligne « Calcul » n'apparaît que si elle
redonne exactement le montant écrit (même garde que `mes_durees_payees_enseignant`). Sinon, elle dit
« Calcul repris par l'académie : demandez le détail ».

**Les séances en attente** (point 6) : dans « Mes revenus » et dans ce tableau, une séance sans point
porte la pastille « En attente : point de fin de séance à faire » et le lien direct « Faire le point de
la séance du jeudi 28 novembre », qui ouvre ce point. Une fois le point fait, la pastille disparaît et la
séance entre dans le versement suivant.

### 5.4 La contestation

- Lien « Contester ce calcul », sous le tableau, pendant **30 jours à compter du relevé mensuel** envoyé à
  l'enseignant (DECISION-TARIFS du 03/12, point 7 ; réglage `paie.contestation_jours`). Une séance du
  3 décembre, relevée le 1er janvier, se conteste jusqu'au 31 janvier.
- Une feuille avec `ChoiceCardGroup` : « Un élève présent est compté absent », « La durée retenue est
  trop courte », « Ma part de remplacement est fausse », « Autre ». Une phrase libre est obligatoire pour
  « Autre ».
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
| `point_fin_seance_enregistrer(p_session, p_sourate, p_verset, p_cle)` | idem | La page, le recul éventuel, le lot de révision, la taille de leçon conseillée, l'heure limite d'annulation. Écrit aussi la ligne de `lesson_reports` (A17). Idempotent par clé |
| `point_fin_seance_secondaire(p_session, p_sourate, p_cle)` | idem (second geste) | La sourate de matière secondaire enregistrée pour les présents. Idempotent par clé |
| `point_fin_seance_annuler(p_session)` | idem | L'arrêt retiré (une colonne `annule_le`, jamais d'effacement de ligne) |
| `ou_en_est_ma_classe(p_eleve)` | Accueil et livret de l'élève ; accueil du tuteur (un appel par enfant) | Par classe : le dernier arrêt, la page, la file de la classe, le tour de l'acquis **de cet élève**, ses rattrapages, la date de la prochaine séance (nulle pour l'enfant de 6 à 9 ans, présente pour son tuteur), les 10 dernières séances |
| `paie_seance_lire(p_session)` | Tableau de la séance | Les lignes du §5.3, montant écrit seulement, et l'état « En attente : point de fin de séance à faire » avec l'identifiant de la séance à ouvrir |
| `contester_paie_seance(p_session, p_motif, p_texte, p_cle)` | Contestation | L'état de la demande |

**Le texte des versets** ne passe pas par ces appels. L'écran le lit dans le Mushaf de Médine en 15 lignes
déjà livré (`web/livres/madina15-*.json`, texte KFGQPC, celui de la police UthmanicHafs et du lecteur),
jamais dans le corpus Tanzil (U+06DF mal rendu, basmala dans le verset 1). Le serveur valide et calcule
sur `public.verset`, dont les pages sont à aligner sur `madina15` (56 versets diffèrent, A16).

**Données neuves** (RLS activée, aucun droit direct, écriture par fonction seule) :
- **`point_seance`**, repris de la branche `claude/point-de-seance`. Sur cette branche, `session_id` est
  la **clé primaire**, et deux tables pointent dessus (`point_seance_eleves`, `point_seance_journal`) :
  une annulation suivie d'un nouveau toucher y serait impossible (erreur 23505). Cette migration n'est
  ni dans `main` ni en production (`point_seance_envoyer` absent, `ETAT-ACTUEL.md` §0) : on la **corrige
  sur la branche avant toute installation**, sans `DROP` :
  - une clé technique `id uuid primary key default gen_random_uuid()` ;
  - les tables filles pointent sur `point_id` ;
  - un index unique partiel `(session_id) where annule_le is null` : un seul point vivant par séance, et
    autant de points annulés qu'il faut, gardés pour la trace ;
  - les colonnes neuves : `debut_sourate`, `debut_verset` (déduits du point précédent sauf « Changer le
    début »), `sourate`, `verset`, `page`, `source` (« enseignant », « estime » ou « direction »),
    `recul` (booléen), `revision` (jsonb figé) et `annule_le`. Ne pas créer de seconde table du même nom ;
  - si la branche était installée entre-temps, la même chose se fait par une migration neuve ; elle
    contient alors un `DROP CONSTRAINT` de clé primaire, qui se compte et se soumet au directeur avant
    `apply_migration` (`supabase/CLAUDE.md`).
- **`classe_pages_journal`** : classe, séance, page, heure, une ligne par page présentée (écrite par
  le même chemin que `classe_position_reprise`, qui reste pour la reprise dans la salle). C'est la seule
  source des pages faites d'une séance et de l'arrêt estimé.
- **`programme_sequence`** : parcours, rang, sourate, verset, matière (principale ou secondaire). Remplie
  par migration pour les 17 sourates des bases, d'après `private.sourates_des_bases` ; pour la suite,
  seulement ce que la direction valide. Jamais déduite de l'ordre du Mushaf.
- **`acquis_eleve`** : élève, sourate, premier et dernier verset, source (point, rattrapage, validation,
  direction), séance, `annule_le` (`ETUDE-REVISION.md` §3.5).
- **Le pont vers `lesson_reports`** (A17) : `point_fin_seance_enregistrer` écrit aussi une ligne de
  `lesson_reports` (auteur, séance, `content.eleves[]` avec `student_id` et `sourates_validees`), pour
  que les trois déclencheurs existants continuent à l'identique : `lesson_reports_sourates_validees`
  (une sourate des bases est validée pour les présents quand l'arrêt atteint son dernier verset, sauf
  pour un élève « À renforcer » ; la matière secondaire touchée au §1.3 l'est aussi),
  `lesson_reports_c3_observations` et `seance_terminee_avis_cahier`. Un scénario SQL vérifie chacun des
  trois après un point, **avant** la suppression du cahier.
- `paie_contestations` : séance, auteur, motif, texte, état, réponse, horodatages.
- Les réglages `point_seance.minutes_min` (égal au réglage du point 2 de DECISION-TARIFS),
  `.marge_fin_minutes`, `.annulable_heures`, `.estimation_auto`, `revision.*` et
  `paie.contestation_jours`, dans `app_config`.

**Index** :
- `point_seance (groupe_id, envoye_le desc) where annule_le is null`, pour le dernier arrêt et
  l'historique (la colonne de la branche s'appelle `envoye_le`, pas `cree_le`) ;
- l'index unique partiel ci-dessus ;
- `classe_pages_journal (session_id, presente_le)` ;
- `programme_sequence (parcours, rang)` unique, et `(parcours, sourate, verset)` ;
- `verset (sourate_numero, numero)` et `verset (page_numero)` : à vérifier avec `pg_indexes` avant le
  lot 1, et à créer s'ils manquent.
- **Pages** : `verset.page_numero` est vérifié contre `madina15` au lot PFS-1 (56 versets diffèrent,
  A16), et corrigé par une migration de données si la direction confirme le Mushaf de référence.

**Garde** :
- écrire : l'enseignant présent à la fin de la séance (§4.2), dans sa fenêtre ;
- lire : la garde de CAHIER-C1 pour l'équipe ; pour l'élève et le tuteur, le lien de famille lu dans le
  JWT.

## 7. Lots de construction, dans l'ordre

Chaque lot est une PR (Boucle 1 : une étape, une PR, que le directeur prouve en production).

| # | Lot | Contenu | Attend |
| :--- | :--- | :--- | :--- |
| PFS-0 | Décisions | Arbitrages écrits (§8) ; corriger `programme-rewayah` et `mots-rewayah` en conséquence ; corriger le chapitre d'az-Zarnūjī dans la charte | rien |
| PFS-1 | Serveur du point | Reprendre `claude/point-de-seance` (fusionner `main` dans la branche, sans rebase) ; migration de clé de `point_seance` (§6) ; arrêt, page, recul, annulation ; `classe_pages_journal`, `programme_sequence` (bases), `private.point_seance_moment` ; vérification des pages contre `madina15`. Scénarios SQL : séance d'une minute, élève connecté 4 min, enseignant seul, remplaçant à 30 + 30 min, annulation puis nouveau toucher, recul, estimation avec une page de révision | A2, A4, A14, A16 |
| PFS-1 bis | Pont vers `lesson_reports` | Le point écrit sa ligne de `lesson_reports` ; scénarios des trois déclencheurs (sourates validées, observations, avis aux familles) | PFS-1 |
| PFS-2a | Écran du point | La page du point (maquette), atteinte par une route neuve et par la carte de séance. Le cahier reste en place | PFS-1 bis |
| PFS-2b | Sortie de la salle | `_quitter`, `_seanceFermee` et `_verifierFin` passent par `point_seance_moment` ; scénarios de coupure de réseau après la fin prévue | PFS-2a |
| PFS-2c | Retrait du cahier | L'écran de fin CLV-10, la page du cahier et `selecteur_reprise` sont **supprimés dans la même PR**, et `/enseignant/seance/:id/cahier` redirige vers le point (invariant du 29/11) ; la carte CTA-FIN-1 change de libellé ; « Cahiers à remplir » (`mes_rapports_en_attente`, `mes_cahiers_echeances`) lit les points | PFS-2b, PFS-3 |
| PFS-3 | Paie : la retenue passe de la semaine à la séance | `cahier_semaine_couvert` est remplacé à signature égale par une règle par séance : une séance sans point est en attente, versée dès le point fait (DECISION-TARIFS, point 6). Nouvelle migration, jamais de retouche d'une ancienne. Le point ne touche plus la présence | A1 |
| PFS-3 bis | Paie du 03/12 | DECISION-TARIFS du 03/12, points 1 à 9 : 45 % enfant, 47 % adulte, absent à moitié si le mois est payé, présence à 10 min, classe entière absente, prorata du remplacement, messages selon le motif ; nouvelle politique publiée et nouvelles versions de `pai_due_seance` / `pai_eleves_presents` | DECISION-TARIFS fusionnée |
| PFS-M | Moteur de révision | Les deux modes, la file figée, `acquis_eleve`, le plafond strict, le recul, la matière secondaire, les réglages `revision.*`, des scénarios (plafond à 3 pages, absent, « À renforcer », arrivée en cours, recul, séance sans nouveau) | PFS-1, A3 |
| PFS-4 | Élève, tuteur, enseignant | `ou_en_est_ma_classe` ; cartes d'accueil (élève vouvoyé, tuteur, Interface guidée), livret, fiche de classe, historique ; « Lire dans le Mushaf » avec les versets marqués | PFS-M, A9 |
| PFS-5 | Tableau de paie et contestation | `paie_seance_lire` (avec « En attente : point à faire » et son lien), `contester_paie_seance`, file de la direction ; vérifier L5 d'abord | A7, PFS-3, PFS-3 bis |
| PFS-6 | Rappels et échéance | Deux rappels, alerte de la direction au troisième jour, arrêt estimé à l'échéance | A10 |

Le lot 9 du programme (RETRAIT-CAHIER) se fond dans PFS-2c et PFS-3. Le lot 5 (plan de classe) n'est pas
requis : l'arrêt réel remplace le plan pour le moment.

## 8. Arbitrages du 03/12/2026 (décisions réversibles)

Consigne n° 34 du directeur (03/12/2026, nuit, relayée par le pilote) : plus aucune question au
directeur. L'agent arbitre chaque point ouvert en choisissant ce qui est le meilleur pour l'élève,
l'enseignant et la famille, et écrit chaque arbitrage daté et justifié. Chacun est **réversible** : une
décision datée du directeur, ou un réglage de la direction quand c'en est un, le remplace sans
migration destructive. A12 à A15 et la reprise de A1, A3, A6, A11 sont les arbitrages du pilote du
03/12, après la revue. **Aucun arbitrage ne reformule une règle de paie** : l'argent est dans
`DECISION-TARIFS-2026-10-18.md` (décision du 03/12, points 1 à 9).

| N° | Point | Arbitrage (03/12/2026) | Pourquoi | Comment revenir en arrière |
| :--- | :--- | :--- | :--- | :--- |
| A1 | Paie et point | Séance sans point mise en attente, versée dès le point fait : DECISION-TARIFS, point 6 | La règle du directeur (18/10, 19/10) est gardée et précisée par la source unique | Le point 6 de DECISION-TARIFS |
| A2 | Un seul clic | Le **dernier verset** est le seul geste obligatoire. « Un élève à renforcer ? » et la matière secondaire restent facultatifs. Le tirage obligatoire du 13/11 est retiré | C'est l'ordre du 03/12 (« en un clic, le prof a fini ses obligations »), qui prévaut sur la règle du 13/11. Le principe de Hick va dans le même sens (`ETUDE-REVISION.md` §1) | Réglage `point_seance.tirage_obligatoire` (éteint) |
| A3 | Révision | Deux modes : **mémoriser** (5-4-3-2-1 par séance, plus un tour du très ancien) et **lire** (une relecture de la leçon précédente, plus un tour de l'acquis). Plafond strict de 10, 15 ou 20 min par jour selon l'âge, sur 6 jours : réduction de L2, puis L1, puis L0 jusqu'à 3 lectures, puis baisse de la taille de leçon proposée, que l'enseignant voit (`ETUDE-REVISION.md` §3.3) | Az-Zarnūjī parle de retenir : son motif vaut pour la mémorisation. Une classe qui lit n'a pas à relire cinq fois (76 min par jour pour 3 pages). Un plafond qui ne tient pas n'est pas un plafond | Réglages `revision.*` |
| A4 | Timing | Une séance est tenue à partir de 15 min de présence de l'enseignant (le même chiffre que DECISION-TARIFS du 03/12, point 2), avec au moins un élève présent (10 min, point 5). Le point s'ouvre à partir de la fin prévue moins 10 min ; plus tôt, l'écran propose d'abord « Revenir dans la salle » (§4) | Plus de point après une minute. Une coupure ou une prière n'est pas prise pour une fin. Un seul chiffre pour le point et pour la paie | Réglages `point_seance.minutes_min` (égal à celui du point 2) et `.marge_fin_minutes` |
| A5 | Classes au livre de lecture (étapes 1 à 3) | **Pas de point** tant que le livre Rewayah n'a pas de pages numérotées. L'élève garde son étape et « Rattraper ce cours ». Dès que le livre est numéroté (`CONTENUS-ATTENDUS.md`), le même écran propose les lignes du livre au lieu des versets | Ne pas inventer une saisie sans support. Aucune corvée pour l'enseignant | Le support s'élargit dans `classe_position_reprise.support` (contrainte prévue par C1) |
| A6 | Présence partielle | Renvoi à DECISION-TARIFS du 03/12, point 5. Le tableau montre les minutes de chaque élève | La source unique tranche ; la transparence évite la surprise | Le point 5 de DECISION-TARIFS |
| A7 | Montants à l'enseignant | L'enseignant voit **le taux de sa classe** et le calcul de **sa** séance dans son tableau. Le public et les candidats ne voient que des pourcentages (règle du 22/10, inchangée) | Être transparent sur son propre argent est ce qui évite le mieux un litige | Une ligne du tableau à masquer |
| A8 | P3, P4, P5 du guide | **Hors du lot PFS.** Ils restent dans `REGLES-NOUVELLES.md`, que tient le pilote | Ils touchent le recrutement et le remplacement, pas le point de fin de séance | Sans objet |
| A9 | Enfant de 6 à 9 ans | Il **voit sa révision** dans l'Interface guidée : Praxis, des images, un chemin de trois étapes, des ronds sans obligation, la consigne lue par la synthèse vocale du système (jamais le Coran). Ni date, ni échéance, ni notification. Le tuteur voit tout, dates comprises | C'est lui qui révise. La protection des mineurs interdit les dates et les messages, pas l'accès à son travail. Un enfant qui ne lit pas encore doit pouvoir suivre | Garde de `ou_en_est_ma_classe` |
| A10 | Oubli | À l'échéance, un arrêt **estimé**, tiré du journal des pages de la séance et de l'ordre du programme (§4.2). Il est marqué « estimé », ne vaut pas point, et l'enseignant le confirme ou le corrige | Les élèves ne restent jamais sans révision à cause d'un oubli, et l'estimation se dit comme telle | Réglage `point_seance.estimation_auto` |
| A11 | Contestation | Renvoi à DECISION-TARIFS du 03/12, point 7 : 30 jours à compter du relevé mensuel | La source unique tranche | Le point 7 de DECISION-TARIFS |
| A12 | Ordre du programme | Les pages montrées, la suite et l'arrêt estimé suivent l'ordre du programme (bases : 111 → 99), lu dans `programme_sequence` ; après les bases, seulement ce que la direction a validé, sinon pas de calcul | Le pilote, 03/12. Le Mushaf ne dit pas l'ordre d'une classe | Le contenu de `programme_sequence` |
| A13 | Matière secondaire | Al-Fātiḥa, An-Nās, Al-Falaq, Al-Ikhlāṣ s'enregistrent par un second geste simple dans le point (§1.3) et entrent dans l'acquis | Le pilote, 03/12. Sans cela, la sourate de la prière n'est jamais révisée | Réglage `point_seance.matiere_secondaire` |
| A14 | Recul | Permis ; il corrige la position, la leçon est vide, la file ne bouge pas, l'acquis ne rétrécit que des versets annulés, la reprise part du nouvel arrêt | Le pilote, 03/12 | Règle du moteur |
| A15 | Acquis | L'acquis est un état de l'élève (`acquis_eleve`), pas de la classe | Le pilote, 03/12. Un nouvel élève ne révise pas ce qu'il n'a pas appris | Règle du moteur |
| A16 | Texte et pages | Le texte des aperçus et du lecteur est celui de `madina15` (KFGQPC), avec la police UthmanicHafs ; la page dite aux élèves est celle de ce Mushaf. `public.verset.page_numero` est vérifié et aligné au lot PFS-1 | Le texte Tanzil porte U+06DF, rendu en rond pointillé par la police ; 56 versets changent de page entre les deux sources | Le corpus lu par l'écran |
| A17 | Écrivains de `lesson_reports` | Le point écrit une ligne de `lesson_reports` ; les trois déclencheurs restent tels quels ; le cahier n'est retiré qu'après leurs scénarios (PFS-1 bis, PFS-2c) | Le pilote, 03/12. Rien ne doit cesser en silence (sourates validées, observations, avis aux familles) | Remplacer le pont par des écrivains sur `point_seance` dans un lot à part |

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
| Tableau de la séance | La ligne de séance dans « Mes revenus » → un tableau ligne par ligne depuis le point, avec « En attente : point de fin de séance à faire » et son lien | « un tableau très facile à comprendre pour l'enseignant » ; « faire attention […] au paiement » |
| Navigation | **Rien ne bouge.** Enseignant : Aujourd'hui · Classes · Messages · Compte. Élève mineur : Accueil · Ma classe · Apprendre · Mon espace. Élève adulte : Aujourd'hui · Apprendre · Suivi · Profil. Tuteur : Accueil · Foyer · Historique · Compte. « Mes revenus » reste le lien de la journée. Une première maquette avait changé ces barres sans ordre : corrigé | Directeur, 03/12 : « son emplacement actuel est bon ce sont les détails que j'ai cités qui grincent » |
| Texte du Coran | Corpus Tanzil (U+06DF en rond pointillé, basmala dans le verset 1) → texte KFGQPC de `madina15`, celui de la police | Aucune : correction d'un défaut de rendu, sans déplacement |

## 10. Revue adversariale du 03/12/2026 : les 21 défauts confirmés

Chaque défaut confirmé par la revue, et ce que cette version en fait. « Corrigé » : la spec, l'étude ou
la maquette disent maintenant autre chose. « Arbitré » : une décision datée du 03/12 (§8) tranche.
Aucun n'est écarté.

| N° | Défaut (gravité) | Suite | Où |
| :--- | :--- | :--- | :--- |
| 1 | Plafond qui ne tient pas ; motif de mémorisation appliqué à la lecture (pédagogie, important) | Arbitré et corrigé : deux modes, plafond strict jusqu'à L0 à 3 lectures, puis taille de leçon conseillée | A3 ; §2 ; étude §3.3 |
| 2 | Pages montrées et arrêt estimé dans l'ordre du Mushaf, alors que les bases descendent (pédagogie, important) | Arbitré et corrigé : ordre du programme, page suivante dans le programme, arrêt estimé limité aux versets qui suivent l'arrêt | A12 ; §1.1 point 5 ; §4.2 ; maquette #liste |
| 3 | Citation d'az-Zarnūjī rattachée au mauvais chapitre, règle de la taille attribuée à tort, édition imprimée niée (pédagogie, important) | Corrigé : « فصل في بداية السبق وقدره وترتيبه », rapportée de ses maîtres, édition Qabbānī signalée et à consulter | étude §3.1 ; §2 |
| 4 | Matière secondaire jamais enregistrée (pédagogie, important) | Arbitré et corrigé : second geste facultatif dans la confirmation, entrée dans l'acquis et dans `sourates_validees` | A13 ; §1.3 ; maquette #confirmation |
| 5 | Recul sans règle (pédagogie, important) | Arbitré et corrigé : position corrigée, leçon vide, file immobile, acquis intact, « Changer le début » sans double compte | A14 ; §1.2 ; étude §3.3 |
| 6 | Acquis calculé sur la classe (pédagogie, important) | Arbitré et corrigé : `acquis_eleve`, tour du très ancien par élève | A15 ; §2 ; étude §3.3, §3.5 |
| 7 | Aucune durée minimale de présence (paie, **bloquant**) | Corrigé par renvoi : présent dès 10 minutes, séance tenue avec un élève présent | DECISION-TARIFS point 5 ; A6 ; §4.1 ; §5.3 ; maquette #paie (Nour, 4 min) |
| 8 | Contestation comptée depuis la séance (paie, important) | Corrigé par renvoi : 30 jours à compter du relevé mensuel | DECISION-TARIFS point 7 ; A11 ; §5.4 ; maquette #paie |
| 9 | A1 contraire à DECISION-TARIFS (paie, important) | Corrigé : la séance sans point est en attente, versée dès le point fait ; PFS-3 passe la retenue de la semaine à la séance | DECISION-TARIFS point 6 ; A1 ; §0.2 ; §7 ; maquette #paie |
| 10 | Classe entière absente : messages contraires, promesse fausse (paie, important) | Corrigé : message du serveur selon le motif, sans promesse | DECISION-TARIFS points 2 et 9 ; §1.4 ; §4.2 |
| 11 | Remplacement en cours de séance sans partage de paie (paie, important) | Corrigé par renvoi : prorata des minutes, point par l'enseignant présent à la fin, preuve des 15 min par l'enseignant attendu ; scénario 30 + 30 min | DECISION-TARIFS point 8 ; §4.2 ; L7 ; PFS-1 |
| 12 | Suppression du cahier sans reprendre les trois déclencheurs de `lesson_reports` (faisabilité, **bloquant**) | Arbitré et corrigé : le point écrit une ligne de `lesson_reports` ; scénarios avant tout retrait | A17 ; §0.4 ; §6 ; PFS-1 bis, PFS-2c |
| 13 | `point_seance` a `session_id` en clé primaire ; index sur une colonne absente (faisabilité, important) | Corrigé : clé technique, index unique partiel, migration de la branche corrigée avant installation ; index sur `envoye_le` | §6 |
| 14 | Pages faites lues dans `classe_position_reprise`, écrasée à chaque page (faisabilité, important) | Corrigé : `classe_pages_journal`, une ligne par page présentée | §1.1 point 5 ; §4.2 ; §6 |
| 15 | Règle de la basmala fausse (9:1, « بِّسْمِ ») (faisabilité, important) | Corrigé : texte `madina15` (basmala à part) ; sinon retrait après normalisation, 9:1 à part ; la maquette lit `madina15` | §1.1 ; étude §3.3 ; maquette |
| 16 | Ordre du programme supposé connu après les bases (faisabilité, important) | Arbitré et corrigé : `programme_sequence`, remplie pour les bases, puis seulement par la direction ; sinon pas de calcul, et une phrase le dit | A12 ; §1.1 ; §6 ; étude §3.3 |
| 17 | PFS-2 trop gros, portée oubliée (faisabilité, important) | Corrigé : PFS-1 bis, PFS-2a, 2b, 2c ; la liste « Cahiers à remplir » est nommée | §7 |
| 18 | Navigation changée sans ordre (interface, important) | Corrigé : les barres actuelles, telles quelles, dans toutes les maquettes ; ligne au §9 | §1.1 ; §3.2 ; §9 ; maquette |
| 19 | U+06DF rendu en rond pointillé (interface, important) | Corrigé : texte KFGQPC de `madina15`, sans U+06DF, tous ses caractères dans la police (contrôle fontTools du 03/12) ; capture de la page 599 | A16 ; §1.1 ; maquette #mushaf599 |
| 20 | Tutoiement de l'adulte et du tuteur ; tuteur sans vue (interface, important) | Corrigé : vouvoiement en interface standard ; vue du tuteur dessinée | §3.2, §3.2 bis ; maquette #eleve, #tuteur |
| 21 | L'enfant de 6 à 9 ans se perd (interface, important) | Corrigé : Praxis, images, chemin de trois étapes visibles et touchables, ronds par part, sans obligation, consigne lue par la synthèse vocale (jamais le Coran) | A9 ; §3.3 ; maquette #guide |

**Trouvé en corrigeant** : les deux sources de pages (Tanzil et `madina15`) diffèrent sur 56 versets
(A16). Ce n'était pas dans la revue.
