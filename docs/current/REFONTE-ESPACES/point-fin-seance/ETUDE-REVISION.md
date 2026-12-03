# Étude courte : un ou deux versets, la révision cliquable, le moteur d'az-Zarnūjī

> Demande du directeur du 03/12/2026 au soir (relayée par le pilote). « C'est pour ce système qu'on a créé
> l'application. » Le critère qu'il donne : l'élève, enfant comme adulte, Interface guidée comprise, et
> un seul geste pour l'enseignant.
> Statut : **arbitré par l'agent de conception le 03/12/2026 (consigne n° 34 : plus aucune question au directeur), décision réversible par réglage ou par décision datée du directeur.** Rien n'est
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
  suivent cet ordre.

## 2. Arbitrage 2 : la révision s'ouvre-t-elle dans le Mushaf, avec les versets marqués ?

**Oui, et les numéros restent toujours écrits.** Chaque part de la révision affiche sa référence en
clair (« Al-ʿĀdiyāt, versets 6 à 9 · page 599 »). Elle a aussi « Lire dans le Mushaf », qui ouvre le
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

### 3.1 La source, relue le 03/12/2026

Az-Zarnūjī, *Taʿlīm al-mutaʿallim ṭarīq at-taʿallum*, chapitre de l'effort, de l'assiduité et de la
résolution (فصل في الجد والمواظبة والهمة). Texte retrouvé à l'identique dans cinq éditions en ligne :
fatihsyuhud.org (`/2013/04/jidd-muwadzabah-himmah.html`), teachyourselfwell.blogspot.com, islamhouse.com
(citation), kutub.nur.nu, ucariilmu.wordpress.com. Il n'y a pas d'édition critique imprimée.

1. **La taille de la leçon :** « ينبغي أن يكون قدر السبق للمبتدئ قدر ما يمكن ضبطه بالإعادة مرتين
   بالرفق ويزيد كل يوم كلمة ». Pour un débutant, la leçon doit avoir la taille de ce qu'il peut fixer en
   la répétant deux fois, avec douceur, et on ajoute un mot chaque jour.
2. **La répétition :** « وينبغي لطالب العلم أن يكرر سبق الأمس خمس مرات وسبق اليوم الذي قبل الأمس أربع
   مرات والسبق الذي قبله ثلاثا والذي قبله اثنين والذي قبله واحدا فهذا أدعى إلى الحفظ ». La leçon d'hier
   cinq fois, celle d'avant-hier quatre, puis trois, deux, une : « c'est ce qui aide le plus à retenir ».

### 3.2 Est-ce pertinent ?

**Oui, pour le « nouveau » et le « un peu ancien » ; non, à lui seul, pour le « très ancien ».**

- Le motif 5-4-3-2-1 fait revenir chaque leçon cinq jours de suite, de moins en moins souvent. C'est
  une répétition espacée. La synthèse de Cepeda et coll. (2006 : 317 expériences, *Psychological
  Bulletin*, lue en résumé) va dans le même sens : espacer les révisions fixe mieux que les masser.
- Il est **calculable sans IA** (décision du 12/11) : une file de cinq leçons qui avance d'un cran à
  chaque leçon nouvelle.
- Il **s'arrête après cinq leçons**. Az-Zarnūjī ne dit rien, dans ce passage, de ce qui est su depuis des
  semaines. Pour le « très ancien », on ajoute un tour complet de tout ce qui est acquis. C'est la
  pratique répandue « nouveau, récent, ancien », que la charte nomme sans source écrite
  (`CHARTE-ACADEMIE.md:398`).
- La règle de la **taille de la leçon** (« ce qui se fixe en deux répétitions ») devient un **signal**
  pour l'enseignant, jamais une interdiction : l'enseignant décide de sa méthode (`programme-rewayah`
  §2).

### 3.3 Les règles du moteur (calculables, toutes au serveur)

**Les unités :**
- La **leçon** d'une séance est la plage de versets entre le verset qui suit l'arrêt précédent et le
  nouvel arrêt. Elle est écrite par le point de fin de séance, un seul toucher.
- La file de la classe : `L0` est la leçon de la dernière séance, `L1` celle d'avant, puis `L2`, `L3`,
  `L4`. Le plan appartient à la classe (`programme-rewayah` §3).
- **Le rythme est la séance, pas le jour.** L'académie fait deux à trois séances par semaine. Le motif
  avance d'un cran **à chaque séance tenue avec une leçon nouvelle**. Entre deux séances, l'élève refait
  chaque jour le même plan. Une séance sans leçon nouvelle (« seulement de la révision ») ne décale pas
  la file.

**Les trois tranches, que l'élève voit avec ces mots :**

| Tranche | Contenu | Combien de fois, chaque jour (motif) |
| :--- | :--- | :--- |
| **Nouvelle leçon** | `L0` | 5 |
| **Un peu ancien** | `L1`, `L2`, `L3`, `L4` | 4, 3, 2, 1 |
| **Très ancien** | Un tour de tout ce qui est acquis avant `L4`, en commençant par le plus ancien, une portion par jour. Arrivé au bout, on recommence | 1 |

**Le plafond, selon l'âge**, tiré du temps de révision par semaine de `REGLAGES.md` (1 h de 6 à 9 ans ;
1 h 30 de 10 à 13 ans ; 2 h de 14 à 17 ans et pour les adultes) :
- **Minutes par jour** = temps de la semaine ÷ 6 jours, soit 10, 15 et 20 min (réglage
  `revision.jours_par_semaine` = 6 : un jour de repos, arbitré).
- **Durée d'une lecture** = nombre de mots de la plage × secondes par mot. Le nombre de mots se compte
  dans `public.verset.texte`, sans la basmala. Les secondes par mot sont un réglage : 1,5 s de 6 à 9 ans,
  1,2 s de 10 à 13 ans, 1 s ensuite (arbitré, réglable).
- **Si le plan du jour dépasse le plafond**, on retire **d'abord** le très ancien jusqu'à une seule
  sourate courte, puis `L4`, puis `L3`. On ne retire **jamais** `L0`, ni la part de 5 lectures. Le motif
  garde sa forme : on raccourcit la queue, pas la tête.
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
  séance suivante. Elle reste à 5 lectures une séance de plus.
- **Pause, ou absence longue** : le plan de reprise de 2 semaines déjà arbitré (`REGLAGES.md:63`). Il
  reprend `L0` à `L4` de la classe, puis le tour.
- **Leçon trop longue** : quand `L0` dépasse ce qu'une lecture de 2 min permet (proxy de « ce qui se fixe
  en deux répétitions », arbitré et réglable), l'enseignant voit dans le point « Leçon longue : la révision de
  demain sera chargée ». C'est un signal, jamais un refus.

**Ce que l'élève voit**, recalculé à chaque séance :
- la dernière leçon ;
- où la classe s'est arrêtée ;
- où elle reprend la prochaine fois (le verset suivant, dans l'ordre du programme) ;
- puis les trois tranches, avec pour chacune la référence, « Lire dans le Mushaf » et le nombre de
  lectures.

**De 6 à 9 ans** : ni date ni échéance (« jusqu'à la prochaine séance », sans jour). Le compteur de
lectures est un rang de petits ronds à toucher. Il reste sur l'appareil, n'est ni noté, ni classé, ni
mis en série (`CHARTE-ACADEMIE.md:25` : jamais de série punitive).

### 3.4 Exemple, classe de 10-13 ans, 3 séances par semaine, juz 30 (ordre des bases)

Arrêt du jour : Al-ʿĀdiyāt 9. Leçons précédentes : Al-ʿĀdiyāt 1-5 ; Al-Qāriʿa 6-11 ; Al-Qāriʿa 1-5 ;
At-Takāthur (en entier).

| Tranche | Plage | Lectures par jour |
| :--- | :--- | :--- |
| Nouvelle leçon | Al-ʿĀdiyāt 6-9 | 5 |
| Un peu ancien | Al-ʿĀdiyāt 1-5 ; Al-Qāriʿa 6-11 ; Al-Qāriʿa 1-5 ; At-Takāthur | 4 ; 3 ; 2 ; 1 |
| Très ancien | Al-Masad, An-Naṣr, Al-Kāfirūn (portion du tour) | 1 |

Le total est estimé par le serveur et comparé aux 15 min par jour. Une ligne le dit : « Environ
14 minutes par jour. »

### 3.5 Lectures et écritures (complète `SPEC.md` §6)

- À l'enregistrement du point, le serveur écrit la leçon (début, fin, page) et **fige** le plan de la
  classe : `L0` à `L4`, la portion du tour, les lectures, l'estimation. Une règle qui change ensuite ne
  réécrit pas un plan déjà donné.
- Le plan **par élève** se calcule à la lecture (`ou_en_est_ma_classe`) : celui de la classe, plus les
  rattrapages et les « À renforcer » de l'élève.
- Les réglages neufs : `revision.motif` = `[5,4,3,2,1]`, `revision.jours_par_semaine`,
  `revision.secondes_par_mot` (par tranche d'âge), `revision.lecon_longue_secondes`. Les minutes par
  semaine restent dans le réglage existant de `REGLAGES.md`.
