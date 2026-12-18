# Étude courte : un ou deux versets, la révision cliquable, le moteur d'az-Zarnūjī

> Demande du directeur du 03/12/2026 au soir (relayée par le pilote). « C'est pour ce système qu'on a créé
> l'application. » Le critère qu'il donne : l'élève, enfant comme adulte, Interface guidée comprise, et
> un seul geste pour l'enseignant.
> Statut : **revu le 03/12/2026 après la revue adversariale (21 défauts, `SPEC.md` §10) ; arbitré par l'agent de conception et par le pilote le 03/12/2026 (consigne n° 34 : plus aucune question au directeur), décision réversible par réglage ou par décision datée du directeur.** Rien n'est
> codé. Les valeurs chiffrées sont des réglages de la direction.

## 0. D'abord : ce qui est faux, inconnu ou non prouvé

1. **La vidéo n'est pas dans `main`.** Elle s'appelle « Il oublie sa sourate : la règle d'az-Zarnûjî »
   (série « Nos héros », lot 2, n° 01). Sa note et son scénario sont sur la branche
   `origin/claude/sweet-hopper-pb4g0h` seulement (commit `62658bcaea`,
   `docs/current/CONTENU-VIDEO/production/lot2/01-zarnuji-cinq-quatre-trois-deux-un/`). Le fichier vidéo
   rendu n'est versionné nulle part. Sa note dit : « Non validé par le directeur, voix non écoutée ».
2. **La charte pédagogique de `main` dit encore que le passage d'az-Zarnūjī n'a « pas été relu dans le
   texte »** (`pedagogie/CHARTE-ACADEMIE.md:19, 398` ; `pedagogie/ARBITRAGES.md:271`). C'est dépassé :
   le texte a été lu le 29/11 pour la vidéo, et relu ici le 03/12 (§3.1). Il faut corriger la charte
   (décision datée, hors de cette zone).
3. **Aucun moteur de révision n'existe dans le code.** L'« emploi du temps de révision » est nommé dans
   `programme-rewayah` §3 et dans `pedagogie/MOTEUR-DE-SUIVI.md`, mais aucune table ni fonction ne le
   calcule (recherche faite dans `lib/` et `supabase/migrations/` le 03/12). La table
   `learning_assignment` est vide en production.
4. **La règle d'az-Zarnūjī est pensée pour une leçon par jour.** L'académie a deux à trois séances par
   semaine. L'adaptation ci-dessous est la mienne. La vidéo faisait déjà la même (« je l'applique au
   dernier passage appris d'un enfant qui a trois cours par semaine », note du 29/11).
5. **Les preuves modernes portent sur des adultes et des listes**, pas sur le Coran ni sur des enfants
   (Cepeda et coll. 2006, lu en résumé dans la note de la vidéo). Elles « vont dans le même sens », rien
   de plus.
6. **Deux sources de pages ne sont pas d'accord** (relevé du 03/12, après la revue). Le texte Tanzil
   (`web/livres/tanzil-*.json`, et `public.verset`, qui a les mêmes pages) et le Mushaf de Médine en
   15 lignes du lecteur (`web/livres/madina15-*.json`, texte KFGQPC) placent **56 versets sur 6 236** sur
   des pages différentes. Exemple : Al-ʿĀdiyāt 6-9 est page 599 chez Tanzil, page 600 dans le Mushaf
   que l'élève ouvre. Arbitrage A16 (`SPEC.md` §8) : la page dite aux élèves est celle du Mushaf ouvert
   (`madina15`) ; `public.verset.page_numero` est à vérifier et à aligner au lot PFS-1. Les exemples de
   cette étude suivent `madina15`.
7. **Revue du 03/12** : 21 défauts confirmés, dont six dans cette étude (plafond, ordre du programme,
   chapitre d'az-Zarnūjī, matière secondaire, recul, acquis de l'élève). Ils sont corrigés ci-dessous ;
   la table de suivi est dans `SPEC.md` §10.

## 1. Arbitrage 1 : le dernier verset seul, ou le début et la fin ?

**On demande le dernier verset seul. Le début est déduit par le serveur.**

| Critère | Dernier verset seul | Début et fin |
| :--- | :--- | :--- |
| Gestes de l'enseignant | 1 | 2 (une seconde décision, une seconde chance d'erreur) |
| Mémoire demandée | Reconnaître le dernier verset qu'il vient de faire lire (il est encore « chaud ») | Se rappeler aussi où la séance a commencé, il y a une heure |
| Ce que le serveur sait déjà | Le début de la séance est le verset qui suit l'arrêt précédent, enregistré au point d'avant | Rien de plus |
| Cas où le début diffère | Rares : première séance de la classe, retour en arrière, saut décidé par l'enseignant | Couverts d'office |

- **Sources.** La loi de Hick (Hick 1952) : le temps de décision croît avec le nombre de choix, et deux
  questions coûtent deux décisions. Le principe de Nielsen « reconnaître plutôt que se rappeler »
  (Nielsen 1994, *10 Usability Heuristics*) : on montre le texte du verset au lieu de demander son
  numéro. La charte de l'académie : « l'enseignant confirme, il ne remplit pas de formulaire »
  (`CHARTE-ACADEMIE.md:21`).
- **Les cas rares** ont une sortie discrète sous la liste : « La séance n'a pas commencé ici ? Changer
  le début » (`LienFleche`). On touche le verset de début, puis celui de fin. Ce n'est jamais demandé
  d'office.
- **Première séance d'une classe** : le début est la première partie de l'étape de la classe (lot 1,
  `eleve_etape_en_cours`), sinon le premier verset de la page présentée.
- **Tout est dans l'ordre du programme, pas dans l'ordre du Mushaf.** Les sourates des bases vont
  d'Al-Masad (111) à Az-Zalzalah (99), donc « en descendant » dans le Mushaf, et les versets montent à
  l'intérieur de chaque sourate (`programme-rewayah` §2). « Verset suivant », « déjà vu » et « reprise »
  suivent cet ordre. La page montrée, la page suivante et l'arrêt estimé aussi : après Al-ʿĀdiyāt 11
  (page 600), la suite est Az-Zalzalah 1 (page 599), pas la page 601. L'ordre est une donnée du serveur
  (§3.3), jamais devinée.
- **Le recul** (arrêt avant l'arrêt précédent) est permis et corrige la position : règles au §3.3.

## 2. Arbitrage 2 : la révision s'ouvre-t-elle dans le Mushaf, avec les versets marqués ?

**Oui, et les numéros restent toujours écrits.** Chaque part de la révision affiche sa référence en
clair (« Al-ʿĀdiyāt, versets 6 à 9 · page 600 »). Elle a aussi « Lire dans le Mushaf », qui ouvre le
lecteur à la bonne page, avec les versets de la part **marqués** : un fond pâle derrière la plage, et
le premier et le dernier verset désignés. Le texte n'est jamais modifié, et aucun logo n'apparaît dans
la page du Coran (DECISION-ANTI-GENERIQUE §2).

**Pourquoi :**
- Pour un enfant de 6 à 9 ans, « 100:6-9 » ne dit rien. Il ne sait pas trouver une page dans un Mushaf
  de 604 pages. Marquer la plage, c'est passer du rappel à la reconnaissance (Nielsen 1994), et c'est
  là que l'élève perd le plus de temps.
- Pour un adulte, les numéros suffisent souvent. Il garde la ligne écrite, et le lien ne coûte rien.
- Les numéros servent aussi hors de l'application : sur le Mushaf papier de la maison, dans la feuille
  imprimable de l'emploi du temps (`programme-rewayah` §3) et dans le message du tuteur.
- **L'Interface guidée** a un gros bouton « Lire » par part et une part à la fois, avec en dessous le
  nombre de lectures à faire en petits ronds (§3.3).

**Ce qui existe et se réutilise :**
- le lecteur du Mushaf (`features/tc_mushaf`, `lib/core/tc_coran/moteur_mushaf.dart`) ;
- la position par page (`PortCorpusCoran.pageDeAyah`) ;
- le corpus local (`web/livres/tanzil-*.json`, `madina15-*.json`).

**Ce qui manque :** le marquage d'une plage de versets dans le lecteur. Le corpus n'a pas les lignes
(`VersetCorpus.ligne` est `null` partout), mais la mise en page Madina 15 (`layout_madina_15.dart`) les
a. Le marquage se fera au verset, sur cette mise en page. Si elle est indisponible, il se fera par la
liste des versets de la part. C'est à vérifier au lot PFS-4.

## 3. Le moteur de révision : le motif d'az-Zarnūjī

### 3.1 La source, relue le 03/12/2026 et corrigée après la revue

Az-Zarnūjī, *Taʿlīm al-mutaʿallim ṭarīq at-taʿallum*, **chapitre du début de la leçon, de sa taille et
de son ordre (فصل في بداية السبق وقدره وترتيبه)**. Une première version de cette étude le rattachait au
chapitre de l'effort (فصل في الجد والمواظبة والهمة) : c'était faux. La page fatihsyuhud.org citée alors
réunit plusieurs chapitres, ce qui a causé l'erreur. Le texte des deux passages est le même dans les
éditions en ligne consultées (fatihsyuhud.org, teachyourselfwell.blogspot.com, islamhouse.com,
kutub.nur.nu, ucariilmu.wordpress.com). Une édition imprimée existe, celle de Marwān Qabbānī
(al-Maktab al-Islāmī, 1981) : la revue la signale ; elle n'a pas été consultée ici. Il faut en vérifier la
page avant de citer le passage dans la charte ou dans la vidéo.

1. **La taille de la leçon**, qu'az-Zarnūjī rapporte de ses maîtres (« قال مشايخنا ») et ne dit pas en
   son nom : « ينبغي أن يكون قدر السبق للمبتدئ قدر ما يمكن ضبطه بالإعادة مرتين بالرفق ويزيد كل يوم
   كلمة ». Pour un débutant, la leçon doit avoir la taille de ce qu'il peut fixer en la répétant deux
   fois, avec douceur, et on ajoute un mot chaque jour.
2. **La répétition :** « وينبغي لطالب العلم أن يكرر سبق الأمس خمس مرات وسبق اليوم الذي قبل الأمس أربع
   مرات والسبق الذي قبله ثلاثا والذي قبله اثنين والذي قبله واحدا فهذا أدعى إلى الحفظ ». La leçon d'hier
   cinq fois, celle d'avant-hier quatre, puis trois, deux, une : « c'est ce qui aide le plus à retenir ».

### 3.2 Est-ce pertinent ?

**Oui, pour une classe qui mémorise, sur le « nouveau » et le « un peu ancien » ; non, à lui seul, pour
le « très ancien » ; et non pour une classe qui lit.**

- Le motif 5-4-3-2-1 fait revenir chaque leçon cinq fois de suite, de moins en moins souvent. C'est
  une répétition espacée. La synthèse de Cepeda et coll. (2006 : 317 expériences, *Psychological
  Bulletin*, lue en résumé) va dans le même sens : espacer les révisions fixe mieux que les masser.
- Le texte parle de retenir (« أدعى إلى الحفظ ») : il vise la **mémorisation**. Une classe qui **lit**
  (fin de l'étape 3 dans le Mushaf, « Lire tout le Coran ») n'a pas à relire cinq fois par jour des pages
  qu'elle ne doit pas apprendre par cœur : c'est le défaut relevé par la revue (trois pages par séance
  donnent environ 76 minutes par jour). D'où deux modes (§3.3).
- Il est **calculable sans IA** (décision du 12/11) : une file de cinq leçons qui avance d'un cran à
  chaque leçon nouvelle.
- Il **s'arrête après cinq leçons**. Pour le « très ancien », on ajoute un tour complet de tout ce qui est
  acquis. C'est la pratique répandue « nouveau, récent, ancien », que la charte nomme sans source écrite
  (`CHARTE-ACADEMIE.md:398`).
- La règle de la **taille de la leçon** (« ce qui se fixe en deux répétitions ») devient un **signal**
  pour l'enseignant, et la taille proposée baisse quand le plafond ne tient pas (§3.3). Ce n'est jamais
  une interdiction : l'enseignant décide de sa méthode (`programme-rewayah` §2).

### 3.3 Les règles du moteur (calculables, toutes au serveur)

**L'ordre du programme, une donnée du serveur (jamais devinée).**
- Pour les bases, il existe : `private.sourates_des_bases` (les 17 sourates). La matière principale va
  d'Al-Masad (111) à Az-Zalzalah (99), en descendant dans le Mushaf. Les versets montent à l'intérieur de
  chaque sourate. Al-Fātiḥa, An-Nās, Al-Falaq et Al-Ikhlāṣ sont en matière secondaire
  (`programme-rewayah` §2).
- Après les bases, le programme est « proposé, pas en service » (`programme-rewayah`). Le moteur lira
  une **séquence ordonnée de versets par parcours** (`programme_sequence` : parcours, rang, sourate,
  verset, matière), à créer au lot PFS-1 et remplie **seulement** pour ce que la direction a validé. Pour
  un parcours sans séquence, le point enregistre l'arrêt, mais le serveur ne calcule ni « reprise » ni
  révision. Il le dit en une phrase : « La suite du programme n'est pas encore écrite pour cette classe :
  la révision n'est pas calculée. » Il ne devine jamais.

**Deux modes, un réglage de la classe** (`revision.mode`, déduit du parcours et modifiable par la
direction) :

| Mode | Pour qui | Ce que l'élève refait chaque jour |
| :--- | :--- | :--- |
| **Mémoriser** | Étape 4 (les 17 sourates), et tout parcours de mémorisation | Le motif 5-4-3-2-1 sur les cinq dernières leçons, plus un tour du très ancien |
| **Lire** | Fin de l'étape 3 dans le Mushaf, « Lire tout le Coran », tout parcours de lecture | **Une** relecture de la leçon précédente (`L0`), plus un tour de l'acquis. Aucune répétition multiple |

**Les unités :**
- La **leçon** d'une séance est la plage de versets, dans l'ordre du programme, entre le verset qui suit
  l'arrêt précédent et le nouvel arrêt. Elle est écrite par le point de fin de séance, un seul toucher.
- La file : `L0` est la leçon de la dernière séance, `L1` celle d'avant, puis `L2`, `L3`, `L4`.
- **Le rythme est la séance, pas le jour.** La file avance d'un cran **à chaque séance tenue avec une
  leçon nouvelle**. Entre deux séances, l'élève refait chaque jour le même plan. Une séance sans leçon
  nouvelle (« seulement de la révision ») ne décale pas la file.

**L'acquis est un état de l'élève, pas de la classe** (arbitrage du pilote, 03/12).
- L'acquis d'un élève est l'union de : ses sourates validées (`public.sourates_validees`, déjà en base) ;
  les leçons des séances où il était présent (10 minutes au moins, DECISION-TARIFS du 03/12, point 5) ;
  les leçons qu'il a rattrapées ; ce que la direction a déclaré à son arrivée (dossier, plan de reprise).
- La file `L0` à `L4` vient de la classe : c'est ce qui a été travaillé ensemble. Le **tour du très
  ancien** vient de l'acquis **de l'élève**. Un élève qui arrive dans une classe déjà lancée ne relit pas
  le très ancien de la classe qu'il n'a pas appris ; ses propres sourates sues y entrent.
- Une leçon de la classe faite pendant son absence entre dans son plan en tête, avec « Rattraper ce
  cours ». Elle n'entre dans son acquis qu'une fois rattrapée (ou validée par l'enseignant).

**La matière secondaire.** Al-Fātiḥa, An-Nās, Al-Falaq et Al-Ikhlāṣ s'enregistrent par un **second geste
simple** dans le point (`SPEC.md` §1.3) : « Une sourate de la matière secondaire apprise aujourd'hui ? »,
puis un toucher sur la sourate. Elle entre dans l'acquis des élèves présents, et dans
`sourates_validees`. Elle n'entre pas dans la file `L0` à `L4` : elle va au tour du très ancien.

**Le recul et le début changé** (arbitrage du pilote, 03/12).
- **Arrêt avant l'arrêt précédent** (la classe a reculé) : c'est permis, et cela corrige la position. La
  leçon de la séance est **vide** (aucune leçon nouvelle), et la file ne bouge pas. L'acquis ne rétrécit
  pas : on n'oublie pas des versets parce qu'on les relit. La prochaine séance reprend au verset qui suit
  le **nouvel** arrêt. Les versets entre le nouvel arrêt et l'ancien redeviennent « à venir » dans la
  liste de l'enseignant. Ils ne sortent pas de l'acquis.
- **Seule une annulation retire de l'acquis**, et seulement les versets de la leçon annulée.
- **« Changer le début » placé avant l'arrêt précédent** : les versets déjà dans la file (`L1` à `L4`)
  ne sont pas comptés deux fois. La leçon ne garde que les versets nouveaux, et les autres restent à leur
  place dans la file. Aucun verset ne reçoit deux parts de lectures le même jour.
- **Un plan déjà donné** n'est jamais réécrit. Le plan suivant part de l'état corrigé.

**Les trois tranches, que l'élève voit avec ces mots :**

| Tranche | Mode mémoriser | Mode lire |
| :--- | :--- | :--- |
| **Nouvelle leçon** | `L0`, 5 fois par jour | `L0`, 1 fois |
| **Un peu ancien** | `L1`, `L2`, `L3`, `L4` : 4, 3, 2, 1 fois | (aucune) |
| **Très ancien** | Une portion du tour de l'acquis de l'élève, du plus ancien au plus récent, 1 fois. Arrivé au bout, on recommence | idem |

**Le plafond, selon l'âge, et il tient toujours.** Le temps de révision par semaine vient de
`REGLAGES.md` (1 h de 6 à 9 ans ; 1 h 30 de 10 à 13 ans ; 2 h de 14 à 17 ans et pour les adultes).
- **Minutes par jour** = temps de la semaine ÷ 6 jours, soit 10, 15 et 20 min (réglage
  `revision.jours_par_semaine` = 6 : un jour de repos).
- **Durée d'une lecture** = nombre de mots de la plage × secondes par mot. Les mots se comptent dans le
  texte du verset **sans la basmala** (verset 1 des sourates 2 à 8 et 10 à 114 quand le texte la porte ;
  comparaison après normalisation, jamais par chaîne brute, `SPEC.md` §1.1). Les secondes par mot sont
  un réglage : 1,5 s de 6 à 9 ans, 1,2 s de 10 à 13 ans, 1 s ensuite.
- **Si le plan dépasse le plafond**, on retire dans cet ordre, et on s'arrête dès que le plan tient :
  1. le très ancien, jusqu'à une seule sourate courte ;
  2. `L4`, puis `L3` ;
  3. les lectures de `L2` (de 3 à 1), puis de `L1` (de 4 à 1) ;
  4. les lectures de `L0`, de 5 jusqu'à **3 au moins** (mode mémoriser) ;
  5. si le plan dépasse encore : **la taille de la leçon proposée baisse**. Le serveur calcule la plus
     grande leçon qui tiendrait avec `L0` à 3 lectures, et l'enseignant le voit dans le point : « Pour que
     la révision tienne en 15 minutes par jour, la prochaine leçon devrait faire environ 4 versets. » Le
     plan donné aux élèves tient alors en coupant `L0` en deux moitiés, une par jour, en alternance. Il ne
     dépasse jamais le plafond.
- **S'il reste du temps**, il va au très ancien : la portion du tour grandit jusqu'au plafond.

**Le découpage logique :**
- jamais au milieu d'un verset ;
- dans le juz 30, une portion du très ancien est faite de sourates entières ;
- ailleurs, elle se cale sur une fin de page quand l'écart est de 3 versets au plus ;
- `L0` à `L4` restent exactes : ce sont les leçons telles qu'elles ont été faites.

**L'adaptation à chaque élève**, sans geste de plus pour l'enseignant :
- **Absent** : la leçon manquée entre dans son plan en tête, avec « Rattraper ce cours » (règle déjà
  arbitrée : 3 écoutes et 5 répétitions, `REGLAGES.md:81`). La file de la classe ne l'attend pas.
- **« À renforcer »** (le toucher facultatif) : pour cet élève, la leçon renforcée **ne glisse pas** à la
  séance suivante. Elle reste à 5 lectures une séance de plus, dans le plafond.
- **Pause, ou absence longue** : le plan de reprise de 2 semaines déjà arbitré (`REGLAGES.md:63`), sur
  **son** acquis.
- **Arrivée dans une classe lancée** : son acquis déclaré, puis la file de la classe à partir de sa
  première séance. Rien de ce que la classe a fait avant lui n'entre dans son très ancien.
- **Leçon trop longue** : quand `L0` dépasse ce qu'une lecture de 2 min permet (proxy de « ce qui se fixe
  en deux répétitions », réglable), l'enseignant voit dans le point « Leçon longue : la révision de demain
  sera chargée ». En mode lire, ce signal ne s'affiche pas : la lecture n'est pas une leçon à fixer.

**Ce que l'élève voit**, recalculé à chaque séance :
- la dernière leçon ;
- où la classe s'est arrêtée ;
- où elle reprend la prochaine fois (le verset suivant, dans l'ordre du programme) ;
- puis les tranches, avec pour chacune la référence, « Lire dans le Mushaf » et le nombre de lectures.

**De 6 à 9 ans** : ni date ni échéance (« jusqu'à la prochaine séance », sans jour). Le compteur de
lectures est un rang de petits ronds à toucher, **sans obligation** de les toucher. Il reste sur
l'appareil, n'est ni noté, ni classé, ni mis en série (`CHARTE-ACADEMIE.md:25` : jamais de série
punitive). La consigne se lit à voix haute par la synthèse vocale du système (la consigne seulement,
jamais le Coran).

### 3.4 Exemple, classe de 10-13 ans qui mémorise, 3 séances par semaine, juz 30 (ordre des bases)

Arrêt du jour : Al-ʿĀdiyāt 9. Leçons précédentes : Al-ʿĀdiyāt 1-5 ; Al-Qāriʿa 6-11 ; Al-Qāriʿa 1-5 ;
At-Takāthur (en entier). Élève présent depuis Al-Masad, qui a aussi Al-Fātiḥa en matière secondaire.
Pages du Mushaf de Médine en 15 lignes (`madina15`, §0.6).

| Tranche | Plage | Lectures par jour |
| :--- | :--- | :--- |
| Nouvelle leçon | Al-ʿĀdiyāt 6-9 · page 600 | 5 |
| Un peu ancien | Al-ʿĀdiyāt 1-5 (p. 599) ; Al-Qāriʿa 6-11 ; Al-Qāriʿa 1-5 ; At-Takāthur (p. 600) | 4 ; 3 ; 2 ; 1 |
| Très ancien | Al-Fātiḥa (p. 1) ; Al-Masad, An-Naṣr (p. 603) : portion du tour de **son** acquis | 1 |

Le total est estimé par le serveur et comparé aux 15 min par jour. Une ligne le dit : « Environ
14 minutes par jour. »

### 3.5 Lectures et écritures (complète `SPEC.md` §6)

- À l'enregistrement du point, le serveur écrit la leçon (début, fin, page) et **fige** le plan de la
  classe (file `L0` à `L4`, mode, lectures). Une règle qui change ensuite ne réécrit pas un plan déjà
  donné.
- Le plan **par élève** se calcule à la lecture (`ou_en_est_ma_classe`) : la file de la classe, ses
  rattrapages, ses « À renforcer », et le tour **de son acquis**. L'acquis est tenu par élève
  (`acquis_eleve` : élève, sourate, premier et dernier verset, source, séance, annulé le), écrit par le
  point, le rattrapage, la validation des sourates et la direction.
- Les réglages neufs : `revision.mode` (par classe), `revision.motif` = `[5,4,3,2,1]`,
  `revision.lectures_min_l0` = 3, `revision.jours_par_semaine`, `revision.secondes_par_mot` (par
  tranche d'âge), `revision.lecon_longue_secondes`. Les minutes par semaine restent dans le réglage
  existant de `REGLAGES.md`.
