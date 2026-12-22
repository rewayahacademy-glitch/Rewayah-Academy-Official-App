# Stratégie des 11 vidéos (22/12/2026)

**Réponse du directeur, 22/12/2026, après les deux versions de la vidéo 6 : « J'aime bien les 2 styles surtout le dialogue, il
faut juste que ça soit plus chaleureux entre les deux, avec une voix moins monotone, et plus naturelle c'est tout. »** Appliqué
le jour même : le dialogue devient la règle (vidéos 1, 2, 3, 4, 5, 6, 8, 9, 11 ; une seule voix pour 7 et 10), ils se disent
« tu », les voix jouent toute la conversation d'un seul souffle. Les textes de toutes les vidéos sont réécrits dans ce ton.
En attente de lui : le choix des voix (vidéo 6, version A ou B), les premières phrases, les paroles religieuses.

Réponse à la demande du directeur du 22/12 (`PASSATION-2026-12-22.md` §1). **Rien n'est publié. Rien n'est refait avant
son accord, sauf deux exemples pour qu'il juge** : la vidéo 6 en deux versions (un présentateur, deux présentateurs) et la
vidéo 11, la nouvelle « Comment s'inscrire ».

- Page montrée au directeur (textes entiers, sources, ordre de publication) : https://claude.ai/artifact/Vimhks78oU8bAtEiAPQuoH
- Textes de production, source unique (français, forme parlée, anglais) : `outils/video/studio/src/pubs/serie2/textes/vNN.json`.
  Les dossiers `V01.md` à `V10.md` et `voix/vNN.txt` décrivent la première version ; en cas d'écart, les `.json` prévalent.
- Fabrication : `outils/video/studio/src/pubs/serie2/LISEZ-MOI.md`.

## 0. Ce qui est faux, bloqué ou non prouvé

- **Le directeur aime le dialogue** (22/12) ; il n'a pas encore validé les accroches, les textes ni les nouvelles voix.
- **Je n'entends pas les voix.** Elles sont contrôlées par transcription automatique et par mesures. Seule l'oreille du
  directeur prouve qu'une phrase est bien dite.
- **Le site public et l'application se contredisent**, et cela touche les vidéos 9 et 11 :
  - le site écrit « Rien n'est facturé avant l'ouverture de la classe » ; l'application (lot VT-PAIEMENT, installé en
    production, lu le 22/12) propose « Payer le premier mois » dès la demande envoyée, rendu en entier si aucune classe ne
    commence. C'est la décision du directeur du 01/12 (`GESTION-CLASSES/VT-STOCK.md`). Les vidéos suivent l'application ;
  - le site écrit « Une classe ouvre dès trois inscrits » ; le réglage `groupe.minimum_lancement` vaut 4 en production (lu
    le 22/12). Aucune vidéo ne donne ce nombre.
  - **À faire avant de publier 9 et 11** : corriger ces deux phrases du site (autre lot, `site-public/`, cinq langues).
- **Deux points religieux attendent l'avis du directeur** : les voyelles que j'ai ajoutées à la phrase d'al-Boukhari
  (vidéo 1), et l'application du hadith Muslim 1893 à la Fatiha apprise à son enfant (vidéo 7).

## 1. Le jugement sur les 11 vidéos du 21/12 (mesuré)

| Défaut | Où | Mesure |
| :--- | :--- | :--- |
| La première phrase écrite est cachée par l'arche | 1, 2, 3, 6, 8, 11 | vidéo 2 : rien d'écrit pendant 2 s |
| Le présentateur se présente juste après l'accroche | dix vidéos sur onze | environ 4 s, au moment où l'on perd les gens |
| La même scène (une classe sur un écran) | huit vidéos | un conseil devient une publicité |
| Trois ou quatre idées par vidéo | 2, 3, 8, 9 | rien à retenir, donc rien à enregistrer |
| Écrans presque vides pendant un hadith | 7 (17 s), 6 (11 s), 1 (8 s), 3 (7 s) | un texte fixe, sans action |
| Geste déplacé | 7 | clin d'œil juste après un hadith sur la mort |
| Phrases entendues de travers par la transcription | 1 « on n'ose lire », 6 « adieu », 3, 5, 7, 11 | reformulées |
| Bruitages inaudibles | toutes | −24,6 dBFS joués à 0,45, sous une voix à −16 LUFS |

## 2. La construction commune

`3 s` la phrase qui touche · `7 s` ce que la personne croit · `15 s` ce qu'elle ne savait pas, avec la source à l'écran ·
`10 s` ce qu'elle peut faire dès ce soir · `6 s` une seule demande, puis l'invitation.

- **Une seule idée.** Si une phrase ne sert pas cette idée, elle sort.
- **Une seule demande** par vidéo : envoyer, enregistrer, commenter ou s'inscrire. L'invitation à s'inscrire tient en une
  phrase, dite pendant la fin officielle.
- **Le présentateur ne se présente plus à voix haute.** Son nom et celui de l'académie sont écrits dès la première seconde
  (le logo, l'étiquette). La règle du 19/12 (« vu et dit avant la 5e seconde ») était celle des publicités ; « d'abord
  donner, ensuite inviter » (21/12) est plus récente. Le nom est donc vu tout de suite, et dit à la fin.
- **À deux presque partout** (directeur, 22/12) ; une seule voix pour un rappel grave (7) et une scène racontée (10). À deux :
  l'un dit ce que la personne pense tout bas, l'autre répond avec le sourire ; ils se disent « tu », comme un frère et une
  sœur, et « vous » à la personne qui regarde ; aucun n'est ridicule ; la parole de l'un s'écrit dans une bulle à la couleur de
  son arche. Règles du ton : `LISEZ-MOI.md` du studio, « Dialogue ».
- **Anglais écrit de zéro**, plus petit, sous le français.

## 3. Les onze vidéos

| N° | Titre de travail | Famille | L'idée unique | Première phrase | Qui | Demande |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 4 | Laissez-le jouer | valeur | le jeu n'est pas l'ennemi du Coran (al-Ghazâlî) | Votre enfant est fatigué d'apprendre le Coran ? Laissez-le jouer. | dialogue, Khadija mène | envoyer |
| 7 | Sept versets | valeur | la Fatiha apprise à son enfant se redit plus de 6 000 fois par an | Un jour, vos œuvres s'arrêteront. Sauf trois. | Khadija seule | envoyer |
| 8 | Un seul signe | valeur | une seule voyelle à la fin de أَنْعَمْتَ change toute la phrase | Dans la Fatiha, un seul petit signe peut changer toute la phrase. | dialogue, Bilal montre, Khadija découvre | enregistrer |
| 1 | Trop vieux ? | valeur | les compagnons ont appris adultes | Trop vieux pour apprendre le Coran ? | dialogue, Khadija demande, Bilal répond | envoyer |
| 6 | Qui vous écoute ? | valeur | on n'entend pas ses propres erreurs | Quand vous récitez le Coran, qui vous écoute ? | **dialogue, faite** (voix A ou B au choix du directeur) | envoyer |
| 2 | Cœur ou chien ? | valeur | une seule lettre, ق, dans chaque Fatiha | En arabe, une seule lettre sépare le mot cœur du mot chien. | dialogue, Bilal montre, Khadija n'y croit pas | enregistrer |
| 3 | Cinq minutes | valeur | on arrête parce qu'on commence trop grand | Demain, je commence. Une heure de Coran par jour ! | dialogue, Bilal rêve, Khadija ramène | commenter |
| 5 | La question à poser | valeur | « de qui l'avez-vous appris ? » | Avant de choisir un enseignant de Coran, posez-lui une question. | dialogue, Khadija mène | enregistrer |
| 9 | Pas toujours | promotion | le présentiel d'abord, quand il existe | Faut-il apprendre le Coran en ligne ? « Pas toujours. » | dialogue franc | s'inscrire |
| 10 | Ce soir, au dîner | promotion | toute la maison apprend, chacun sa classe | Imaginez. Ce soir, au dîner, votre enfant vous corrige. | Khadija raconte | s'inscrire en famille |
| 11 | Après le bouton | promotion | ce qui se passe vraiment après « S'inscrire » | Apprendre le Coran en ligne, d'accord. Mais comment ça se passe, en vrai ? | **dialogue et téléphone, faite** | s'inscrire |

**Potentiel de partage (estimation de l'agent, aucune mesure avant publication)** : fort pour 4, 7, 8, 1, 6 et 9 (surprise,
émotion, ou question qu'on se pose à soi-même) ; moyen pour 2 (il manque une vraie voix pour les deux lettres), 3, 5 et 10 ;
faible pour 11, et c'est normal : elle sert à inscrire, pas à être partagée.

**Publication** : une vidéo tous les deux jours à partir de son accord : 7, 8, 9, 4, 1, 10, 3, 6, 5, 2. La 11 reste épinglée
dès le premier jour.

## 4. Les images prévues, plan par plan (à fabriquer après l'accord ; 6 et 11 sont faites)

Règle absolue : le Prophète ﷺ, les anges et les compagnons ne sont **jamais** représentés, même par une arche, un point ou
une lumière. On montre le temps, le texte, l'objet, la personne d'aujourd'hui.

- **7 Sept versets** : gros plan calme, aucun sourire appuyé ; trois portes s'allument (un puits, un livre ouvert, deux mains
  d'enfant levées) ; hadith Muslim 1631 ; un parent et un enfant de dos, sept traits de lumière ; les cinq prières et leurs
  dix-sept unités qui s'allument ; compteur 17 puis 6 205 ; hadith Muslim 1893 ; les sept traits passent de la grande arche
  à la petite ; « Ce soir, le premier ».
- **8 Un seul signe** : le mot أَنْعَمْتَ en grand (police du Coran) ; la dernière lettre s'agrandit seule ; le trait du
  dessus s'allume : « Toi ». Le signe contraire se montre **sur la lettre seule**, jamais sur le verset : « moi ». Citation
  d'Ibn al-Jazarî avec sa page.
- **2 Cœur ou chien ?** : un cœur, une empreinte de patte ; قَلْب et كَلْب ; la première lettre s'allume ; la bouche de
  profil (`TeteProfil`), la langue au fond puis un peu devant ; retour au mot de la Fatiha qui porte la lettre.
- **1 Trop vieux ?** : les âges qui défilent et s'arrêtent à 38 ; la phrase d'al-Boukhari ; une ligne qui tremble, bute, puis
  avance ; hadith Muslim 798 ; deux récompenses, deux lumières ; un seul doigt sous une seule ligne.
- **4 Laissez-le jouer** : un ballon roule dans l'image ; un livre ancien s'ouvre à la phrase d'al-Ghazâlî ; une plante qui se
  penche, puis se redresse ; la soirée en deux blocs, un petit (Coran), un grand (jeu).
- **3 Cinq minutes** : une tour d'une heure qui vacille et tombe ; de petites pierres, une par jour ; compteur trente heures ;
  les cinq prières, une pierre accrochée à l'une d'elles ; un jour vide, puis la suite qui reprend.
- **5 La question à poser** : la question seule à l'écran ; une chaîne d'arches qui sort de l'image (personne n'est nommé) ;
  les quatre noms du hadith, écrits ; un signe « prenez votre temps » ; le mot رواية et son sens.
- **9 Pas toujours** : une maison et un enseignant tout près, un chemin ; puis aucun enseignant autour ; l'ordinateur, la même
  personne trois jours de suite ; l'argent qui revient, sans montant ni symbole de monnaie.
- **10 Ce soir, au dîner** : la table vue du dessus et les mains ; la lettre qui vient de la gorge ; trois portes, trois
  classes, une seule maison.
- **11 Après le bouton** : le téléphone, avec les vrais mots de l'application, étape par étape : « Pour qui ? », la demande
  lue par une personne, « Choisissez vos trois jours », l'heure, « Premier mois » (rendu en entier si aucune classe ne
  commence), « Classe confirmée », « Enseignant affecté ».

## 5. Le vrai chemin d'une inscription (lu dans l'application le 22/12), pour la vidéo 11

1. La personne dit qui va apprendre, la langue des explications, le niveau ; elle envoie. L'écran dit : « Votre demande est
   en cours. La direction lit votre demande. »
2. La direction accepte (décision du 27/10 : personne n'entre sans décision de la direction).
3. La famille choisit trois jours et une heure, ajoute la photo, envoie : « Demande reçue ».
4. « Premier mois · à payer » : il garde la demande ; rendu en entier si aucune classe ne commence ou si la famille retire.
5. La direction forme la classe et choisit l'enseignant ; la famille est prévenue à chaque étape.

## 6. Ce qu'on attend du directeur

1. Lire les onze premières phrases et dire lesquelles ne lui plaisent pas.
2. Relire les paroles religieuses (en bas de la page), surtout les deux points du §0.
3. Choisir les voix de la vidéo 6 : A (nouvelles voix) ou B (timbres du 21/12). Fait : « surtout le dialogue » (22/12).
4. Facultatif : un message vocal de dix secondes (« qalb », « kalb », la fin du verset 7), de lui ou d'un enseignant qui
   accepte d'être publié ; aucune voix de synthèse ne prononce bien ces lettres.
