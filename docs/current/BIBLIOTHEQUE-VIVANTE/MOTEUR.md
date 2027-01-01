# Le moteur : « tout doit se souvenir, tout doit savoir, tout doit communiquer »

Écrit le 24/12/2026 par la session des supports, avant tout code (règle 2 de `CLAUDE.md` : la chaîne d'abord). Lu sur `main` (`da282297f`), compté en base le même jour. Construit au 24/12, 23 h : le tableau des anciennes places (partie 6), le mode visible (#1128) et « Reprendre » (partie 3), tous en brouillon. Les sept points de la partie 5 sont décidés.

## 1. L'essentiel

- **Aucun des douze points n'est complet en ligne.** Les tables existent presque toutes ; il manque les gestes qui écrivent et les écrans qui montrent.
- **En base, le 24/12** : aucun travail donné, aucune place retenue dans un livre, ni pour une personne ni pour une classe ; quatre classes ont une page du Coran, deux séances ont leur point de fin. Rien à reprendre, donc : on peut poser la bonne forme tout de suite.
- **Pourquoi « rien ne change » sur « La prière »** : le choix marche, mais les pages sont presque les mêmes. De « 6 à 13 ans » à « 14 à 17 ans », 7 pages sur 27 sont identiques, dont la première ; les phrases françaises gardent toujours la même taille. En plus, au téléphone, changer d'âge ramène à la page où l'on avait ouvert le livre.

## 2. Les douze points

| | Le point | En ligne | Ce qui manque |
|---|---|---|---|
| 1 | La carte « Reprendre » | À moitié : dessinée, jamais visible | Personne n'écrit la place lue. La carte ne dit ni la ligne, ni « il y a 2 jours », et n'ouvre pas à l'endroit |
| 2 | Où en est ma classe | À moitié : le Coran seul, une phrase sans bouton | Les livres, « Y aller », les séances à rattraper |
| 3 | Le travail à préparer | À moitié : trois écrans le lisent, aucun ne le donne | Le geste de l'enseignant ; l'état de chaque élève ; « Ouvrir » à la ligne |
| 4 | La séance manquée | Non | Le serveur l'envoie déjà, l'écran la cache. Ce que la classe a vu ce jour-là n'est gardé nulle part pour un livre |
| 5 | Ce que dit chaque couverture | Non | Page x sur y, « Nouveau », « À préparer », « La classe est ici » |
| 6 | Dans le lecteur | À moitié | La place et l'affichage restent sur l'appareil. Ni signet, ni « revenir où j'étais ». Chez un parent, les enfants se mélangent |
| 7 | Hors connexion | À moitié : un livre déjà ouvert se rouvre | La liste ne s'affiche pas sans réseau ; une place non envoyée est perdue |
| 8 | Les gestes de l'enseignant | « Donner » : non ; « S'arrête ici » : à moitié, seule la salle note | Les deux boutons |
| 9 | Ouvrir un livre pour une classe | À moitié : en salle seulement | Avant le cours, à la place de la classe ; qui est en retard |
| 10 | La Bibliothèque de l'enseignant, par classes | Non | L'ordre et l'état de chaque classe |
| 11 | Recherche, états, lecteur d'écran, tablette | À moitié | Chercher dans un livre ; chercher chez l'élève |
| 12 | Les règles dures | À moitié | Une seule source : partie 4 |
| A | L'affichage choisi, visible en haut | À moitié ; écrit dans #1128 | Les 14 à 17 ans arrivent encore en « 6 à 13 ans » (morceau b) |

## 3. La chaîne, geste par geste

### « Reprendre » (premier lot, morceau b), écrite le 24/12/2026 avant le code, mise au vrai du code le même soir

**Accordé par le pilote** (24/12, 19 h 56 : « les trois choix sont accordés ») : la carte, la rangée du parent, le Coran ouvert à la dernière page. **Deux conditions** : « page 1 » et « Aller à » restent à un geste, et en séance rien ne change ; la place d'un enfant avancée par son parent se dit sur l'objet, « pour que l'enseignant ne la prenne pas pour une lecture de l'élève seul ».

**En une phrase : la place s'écrit quand on lit une page, jamais quand on regarde une liste.** « Le lecteur » veut dire : la personne dont on garde la place, soi-même ou l'enfant avec qui un parent lit.

| La question | La réponse |
|---|---|
| **Qui écrit la place ?** | La personne qui lit, pour elle-même. Un parent, pour l'enfant qu'il a choisi. Personne d'autre : ni l'enseignant, ni la direction, ni la salle, ni une notification |
| **Quand ?** | Quand la personne a tourné ou choisi une page, au doigt, à la flèche ou par « Aller à », et qu'elle s'y arrête : une seconde dans un livre, trois dans le Coran, ou quand elle quitte dessus. **Ouvrir n'écrit rien** (pilote, 25/12, 5 h 29). (Jusque-là, au téléphone, tourner une page du Coran au doigt ne gardait rien : trouvé en écrivant les essais.) Une page posée par l'application ou par la classe n'est pas une page lue. Un document qui s'ouvre ailleurs (un PDF) : on retient seulement qu'il a été ouvert |
| **Ce qui n'écrit rien** | Ouvrir un livre ou le Coran, y revenir, changer la taille des lettres (elle seule se garde), ouvrir la Bibliothèque, passer d'un rayon à l'autre, lire la carte « Reprendre », ouvrir « Aller à », regarder la page d'un document, suivre l'enseignant en salle. Un essai le prouve : la même demande passe dans une base ouverte en lecture seule |
| **Où ?** | Sur l'appareil tout de suite ; sur le compte cinq secondes après la dernière page tournée, ou en quittant le livre. **Avant chaque envoi, l'appareil demande au compte ce qu'il garde, sans rien envoyer.** Sans réseau, la place attend sur l'appareil et part à la prochaine occasion |
| **Deux appareils ?** | La lecture la plus récente l'emporte, **mais une page lue ailleurs ne s'efface pas sans avoir été montrée**, que le réseau ait manqué ou non. Rien n'est tourné ici : on va à cette page. Une page est déjà tournée ici : elle reste sur cet appareil, l'autre se propose (« Revenir page 34 »), et rien ne part tant qu'on n'a pas tourné une page en le sachant. Une horloge en avance est ramenée à l'heure du serveur |
| **La réponse arrive tard ?** | Rien n'est tourné : on va à la page, et celle qu'on voyait est à un geste. Une page est déjà tournée : on y reste, et une bande propose « Revenir page 9 ». Personne ne regardait (un autre onglet, une autre application) : cela se montre au retour. La page tournée est sur l'appareil tout de suite ; **rien ne part au compte avant qu'il ait répondu** |
| **Un appareil neuf ?** | Le livre attend la réponse du compte, deux secondes au plus, puis il s'ouvre au début. La première page n'efface jamais une place qu'on n'a pas pu lire |
| **Le compte change, ou ne connaît pas encore l'enfant ?** | La lecture reste à la personne de l'ouverture : un autre compte ne reçoit rien. Tant que le compte n'a pas nommé l'enfant choisi, rien ne s'écrit, ni pour lui ni pour son parent |
| **Le livre a changé de pages ?** | On garde la leçon et la ligne (ou le verset), jamais la page seule : on retrouve l'endroit. Un livre dessiné n'a ni leçon ni ligne : une petite table, écrite avec ses nouvelles pages, dit pour chaque ancienne page la nouvelle, sur la carte, dans le livre et pour une Classe. Tant que la nouvelle page n'est pas connue, aucun numéro n'est montré |
| **Le livre n'est plus ouvert à la personne ?** | Il quitte sa Bibliothèque, la carte aussi. La place reste, et revient avec lui |
| **Le serveur refuse, ou ne répond pas ?** | On ne dit rien et on ne coupe pas la lecture : la place est sur l'appareil |

**Ce que chacun voit**

| Qui | Ce qu'il voit |
|---|---|
| **Celui qui lit** (élève, adulte, enseignant) | En haut de sa Bibliothèque, une seule carte, « Reprendre » : le dernier document lu, l'endroit en mots (« Leçon 3, lignes 4 à 7 », « Al-Mulk, versets 1 à 12 »), la page (« page 12 sur 139 ») et depuis quand (« aujourd'hui », « hier », « il y a 3 jours », puis la date). Un appui ouvre à cette page. Sous chaque livre commencé, « page 12 sur 139 ». Jamais rien commencé : ni carte, ni numéro |
| **Le parent** | Au-dessus de la carte, une rangée « Qui lit ? » : « Moi · Aïcha · Bilal », la même que sur son accueil. S'il a choisi un enfant là-bas, il est déjà choisi ici ; sinon, c'est « Moi » : la place d'un enfant n'avance jamais sans que son parent l'ait choisi. La carte, les pages et l'affichage du livre sont ceux de l'enfant. Le livre et le Coran le disent en haut, sous le titre : « Avec Aïcha ». Ce qu'ils lisent ensemble avance la place d'Aïcha ; « Moi » a la sienne. Sans enfant, pas de rangée |
| **L'enfant**, sur son compte | Il reprend là où ils se sont arrêtés ensemble. La carte le dit : « Lu avec un parent » |
| **L'enseignant**, de ses élèves | Comme aujourd'hui, la dernière place de chacun dans le Coran, dans la liste de sa classe, sur la fiche de l'élève et au point de fin de séance. **Quand un parent lisait avec lui, la phrase le dit** : « Page 24 atteinte, lue avec un parent », tant que l'élève n'a pas lu seul depuis. Si l'application ne sait pas qui a lu, elle ne montre pas la page. Les livres viennent au second lot |
| **La direction** | Un livre se rouvre à sa page. Sa liste de gestion ne change pas. Elle ne voit la place de personne de plus qu'aujourd'hui |

**L'affichage suit le compte.** L'âge, la fille ou le garçon, « Lecture et sens » : ceux du lecteur (de l'enfant quand on lit avec lui). La grille ou la liste : ceux de la personne connectée. **Au premier livre ouvert, l'âge et « garçon » ou « fille » viennent du profil** (idée N, pilote, 19 h 49 : « jamais redemander ce que le profil sait ») ; on ne les demande que s'ils y manquent, et ce que la personne choisit elle-même passe avant. Les 14 à 17 ans arrivent enfin en « 14 à 17 ans ». En salle, rien ne change : l'affichage de la classe reste celui que l'enseignant a choisi.

**Le Coran s'ouvre à la dernière page lue, comme un livre.** Avant, il s'ouvrait à la page 1, avec une languette « Revenir page 34 » pendant quelques secondes. La même languette dit maintenant « Revenir page 1 » ; elle s'efface seule, et le signet de l'en-tête la rappelle d'un appui. Après « Aller à », elle propose la page quittée. Ouvert à une sourate, depuis la carte du chemin, il y reste, et elle propose la dernière page lue. Dans une séance, rien ne change : le Coran ne bouge pas de lui-même.

**« Revenir où j'étais ».** Après « Aller à », la même feuille porte en première ligne l'endroit d'avant. Rien ne flotte sur la page, sauf la bande « Revenir page 9 » quand une page a été lue ailleurs, ou quand le livre vient d'y aller de lui-même : la même que dans le Coran, six secondes, puis cette ligne la garde.

**En base** (deux migrations, ajouts seulement, moins de 15 Ko chacune ; relues par un autre agent le 25/12/2026, pas installées : elles s'installent aussitôt après la fusion) :

1. `20261226400000_reprendre_terrain.sql` : deux petites tables fermées (l'affichage de chacun ; « lu avec un parent »), et ce que l'enseignant a le droit d'en lire. « Lu avec un parent » ne vaut que pour la place exacte que le parent a écrite : dès que l'élève lit seul, la phrase tombe d'elle-même.
2. `20261226400100_reprendre_ma_lecture.sql` : une seule fonction, qui reçoit les places de l'appareil et rend celles du compte (une liste vide ne fait que lire) ; elle n'accepte que soi-même, ou un élève mineur de son foyer pour un tuteur.

Les places vont dans les tables qui existent : `library_reading_position`, et `student_reading_position` pour le Coran d'un élève. **Un compte supprimé** : son profil devient anonyme, comme aujourd'hui ; il ne reste que « page 12 d'un livre », sans nom. La copie de ses données, que chacun peut demander, reçoit aussi ces places. Preuve : la base rejouée du début (861 migrations), 64 contrôles verts, et tous ceux des autres lots ; 36 fautes posées exprès dans la base et 24 dans l'application, toutes vues.

**Changer l'affichage** (écrit, #1128). Un petit dessin en haut, toujours là : l'enfant, l'adolescent ou l'adulte (la fille ou la femme aussi). Un appui ouvre le choix, sans voile sur la page : elle change dessous, à la même ligne. Gardé avec le compte (morceau b) ; en salle, par classe. Et **les pages elles-mêmes changent** d'un âge à l'autre dans les livres dessinés, dès la première.

### Une ligne à la fois, « Réciter », et le livre déjà là (premier lot, morceau c), écrite le 25/12/2026

**En une phrase : on regarde mieux la page, et personne d'autre n'en sait rien.**

| La question | La réponse |
|---|---|
| **Où ?** | Dans le lecteur d'un livre, pour celui qui lit. Pas en salle : la classe regarde la même page ensemble, elle ne répond pas au doigt. Pas encore dans le Moushaf |
| **Suivre une ligne** | Un appui sur la ligne : elle reste claire, le reste s'efface un peu. Un appui sur la suivante : la lumière y glisse. Un appui sur la même, ou ailleurs : tout revient. Une page d'une ou deux lignes, une page de dessins : rien à suivre, rien ne se passe |
| **Réciter** | Un bouton à côté du numéro de page, seulement quand la page porte des versets ou des paroles. Les mots se cachent, un trait garde la place de chacun. Un appui montre le verset, ou la parole ; un second le cache. En haut, à la place de l'endroit : « Un appui montre le verset ». « Montrer » rend tout |
| **Ce qui reste écrit** | Le numéro des versets, la basmala qui ouvre une sourate, le titre, les dessins, les phrases en français, le sens. Un verset se montre entier, sur toutes ses lignes : jamais une négation sans sa suite |
| **Tourner la page, changer de taille** | La page qui arrive est claire ; toute couverte si l'on récite |
| **Clavier, lecteur d'écran** | Les flèches haut et bas passent à la ligne ou au verset d'après. Ce qui est caché ne se lit pas à voix haute : « Verset 12, caché » |
| **Qui l'apprend ?** | Personne. Ni note, ni compte, ni série : rien sur l'appareil, rien sur le compte, rien pour l'enseignant ni le parent. La place lue se garde comme avant |
| **Le livre déjà là** | Avant un cours, l'appareil reçoit la partie où la personne en est dans chaque livre qu'elle a ouvert, dans sa taille, et celle d'après ; puis le Coran, comme avant. Tous les livres ensemble : moins d'un mégaoctet, donc aucun plafond à régler. Jamais pendant l'appel, ni sans réseau, ni en économie de données. Chez un parent aussi, pour ses enfants : on rejoint souvent le cours de là |
| **Un livre jamais ouvert** | Il ne se charge pas |

**Montrer une page en classe.** Rien à faire : la salle note déjà la page. S'ajoute ce que la classe a vu ce jour-là (la première et la dernière ligne, livre par livre). *La famille le lit* sur la couverture, dans le sommaire et dans « Ma classe », avec « Y aller ».

**« La classe s'arrête ici ».** Le bouton de l'enseignant corrige ce que la salle a noté, dans le livre ou au point de fin de séance. La phrase vit sur l'objet : « La classe s'arrête ici : leçon 3, ligne 7. Noté par l'enseignant, lundi. » On peut annuler.

**« Donner à préparer ».** Depuis le livre : les lignes affichées sont déjà choisies, pour toute la classe ou un élève, pour la prochaine séance. *La famille* : une notification (cloche et téléphone, pas de courriel) qui ouvre à la ligne ; la même carte sur l'accueil, dans la Bibliothèque et sur la couverture. *L'élève* touche « C'est fait » ; avant 10 ans, son parent. *L'enseignant* lit « 2 sur 4 l'ont préparé » avant la séance. *Après la séance*, le travail se range. *Nouvel enseignant* : le travail reste à la classe. *L'élève quitte la classe* : il ne le voit plus.

**La séance manquée.** Personne ne fait rien : la présence le dit. Après le point de fin de séance, une notification à la famille : « Lundi, la classe a vu : Apprendre à lire, leçon 3, lignes 4 à 7. » *Un appui* ouvre à la première ligne. À la fin : « J'ai rattrapé ce cours » (l'élève dès 10 ans, sinon son parent). *Un rappel*, un seul, la veille du cours suivant. *L'enseignant* lit « a rattrapé » ou « n'a pas rattrapé ». La tâche se ferme alors, ou au deuxième cours suivi (arbitrage n° 63). *Parti avant la fin* : à partir de ce qu'il a manqué. *6 à 9 ans* : aucune date montrée à l'enfant.

**La direction** lit tout cela sur la page de la classe et sur le dossier de l'élève. Elle ne saisit rien.

## 4. Une seule source par chose

| La chose | Sa source | Ce qu'on arrête |
|---|---|---|
| La place d'une personne | `library_reading_position`, pour tous les livres ; le Coran garde `student_reading_position` | La place gardée seulement sur l'appareil |
| La place de la classe | `classe_position_support`, livre par livre ; le Coran garde `classe_position_reprise` | `session_shared_content.group_resume_position`, que rien n'a jamais écrite |
| Ce que la classe a vu un jour | Une petite table neuve, une ligne par séance et par livre | La page 1 à 604 du seul point de fin de séance |
| Le travail à préparer | `learning_assignment`, et une petite table neuve pour l'état de chaque élève | Le texte libre « travail maison » de l'ancien cahier |

L'endroit s'écrit partout de la même façon : la partie, la leçon (ou la sourate), la première et la dernière ligne (ou les versets). La page s'en déduit : elle change avec la taille des mots.

## 5. Décidé par le pilote (24/12/2026, 14 h 40) : oui à tout

1. **L'endroit, c'est la leçon et la ligne** (ou le verset), jamais la page. Le 24/12, Juz 'Amma est passé de 142 à 139 pages dans la journée, et « Apprendre à lire » de 275 à 193.
2. **Une place par classe et par livre**, pas une seule par classe : sinon un livre efface la page du Coran. On montre d'abord le dernier livre ouvert. La charte est corrigée dans le même lot, en une phrase datée.
3. **Deux états, bien distincts** : « C'est fait » (l'élève, ou son parent quand il est petit) et « Vu par l'enseignant ». Le premier ne vaut jamais le second. La phrase sur l'objet dit qui et quand. L'âge où l'élève répond seul n'est pas écrit en dur : chercher d'abord le réglage qui existe (l'interface guidée, le compte de l'enfant), sinon proposer le réglage avant de coder.
4. **Le remplaçant** note la place et donne à préparer, pour sa séance du jour seulement ; son nom est écrit sur l'objet.
5. **Chez un parent, la place est celle de l'enfant**, la même que sur le compte de l'enfant. Une rangée « Moi · Aïcha · Bilal » seulement quand il y a le choix.
6. **Une migration dès le premier lot**, en ajouts seulement : aucun effacement, garde à l'entrée, tables et fonctions fermées, comme « Écrire à la classe ». Donner les empreintes d'avant et d'après, et dire ce qui arrive quand un compte est supprimé. Le pilote la fait relire et l'installe. Numéros : `20261226400000` et suivants (les précédents sont pris).
7. **Les pages des livres dessinés** (la prière, les ablutions, les invocations) sont refaites pour que chaque âge se voie dès la première page. Aucun mot ne change, aucun texte relu n'est touché.

« Rien de transmis n'est inventé ; aucune promesse de guérison ; pas de sur-fabrication : chaque geste doit se comprendre sans mode d'emploi. »

## 6. Les lots

**Premier lot : chacun retrouve sa place.** En trois morceaux, dans cet ordre (pilote, 24/12, 18 h 39) : **a.** on voit le mode, et il change vraiment, rien en base (point A ; écrit, #1128) ; **b.** « Reprendre » (points 1, 5, 6 et 7, une migration), avec l'idée M ; **c.** les idées A, B et H. Fichiers : `lib/features/livres_classe/` (le lecteur, ses feuilles, sa mémoire), `lib/core/apprendre/` et `lib/features/tc_catalogue/` (la carte, les couvertures), l'adresse du Coran avec sa page, une migration d'ajouts, et les pages des livres dessinés. Rien sur la classe, rien qui engage quelqu'un. À y ajouter, trouvé depuis :
- **La place lue dans le Coran n'est pas retenue pour le parent, l'enseignant ni la direction** : l'écriture va dans une table réservée aux élèves, et le refus est silencieux. La migration le règle ; d'ici là, l'écran ne promet rien.
- **Le choix grille ou liste** suit le compte, plus l'appareil.
- **Au téléphone, changer d'âge** ramène à la page où l'on avait ouvert le livre : on reste à la même leçon, à la même ligne.
- **Le livre du prochain cours** (idée H) : seulement ses pages, jamais un téléphone rempli. Écrit le 25/12 : moins d'un mégaoctet pour tous les livres, il n'y a pas de plafond à régler.

**Déjà fait, avant ce lot** (24/12, dans la PR #1101) : une place gardée dans l'ancien « Apprendre à lire » se rouvre à la leçon qui enseigne la même chose (`placesDuPlanDAvant`), pour l'élève et pour la classe. Plus tard, l'ancienne place aurait été remplacée dès la première page tournée.

**Second lot : la classe et la maison.** Points 2, 3, 4, 8, 9 ; les idées D et F. L'idée C vient juste après le premier lot, l'idée G après le second. Une migration : deux petites tables, les fonctions qui écrivent et qui lisent, leurs droits. Écrans : « Ma classe », le suivi du parent, l'accueil de chacun, le point de fin de séance, la salle, la notification.

**Ensuite.** Point 10, la recherche dans un livre, le chemin leçon par leçon (ce que chaque séance du programme ouvre : à refaire avec le programme, `../SUPPORTS-BIBLIOTHEQUE/PLAN-APPRENDRE-A-LIRE-2026-12-24.md`), l'idée E.

## 7. Trois idées de plus, acceptées le 24/12 à 14 h 40

F : une marque sur une ligne, vue par l'enseignant avant le cours ; ni fil, ni réponse écrite ; l'élève peut l'enlever. G : ni note, ni série de jours. Les suivantes sont en bas de `LISTE-DE-CONTROLE.md`.

| | L'idée | Ce qu'on y gagne | Le geste | Coût |
|---|---|---|---|---|
| F | **« Je veux demander »** : l'élève marque une ligne ; l'enseignant la voit avant le cours | Celui qui n'ose pas lever la main est quand même aidé | Un appui long sur la ligne | petit, second lot |
| G | **Trois lignes à relire** : chaque jour, trois lignes déjà vues, de plus en plus anciennes | On n'oublie plus. Deux minutes, sans note ni compte | Un bouton | moyen, après le second lot |
| H | **Le livre du prochain cours, déjà là** : gardé sur l'appareil sans rien demander | On révise dans le bus, sans réseau | Aucun | petit, premier lot |
