# D3, salle : spécification

**Vérité d'abord.** Ceci est une proposition dessinée : rien n'est codé, rien n'est validé par le directeur, rien n'est
prouvé sur un vrai téléphone. Les maquettes sont du HTML : elles montrent l'intention, pas le rendu exact de Flutter. Praxis
y est dessiné en aplats d'après la fiche de la compétence `praxis-rewayah` ; le Praxis de l'application reste celui de
`lib/core/vivant/`. La page du Coran des maquettes est un gabarit vide (lot D4).

Sources : PDF du directeur du 01/12 (p. 2 à 6, 35), ordres du 03/12 (avant-salle, drapeaux, « performance et base de données
d'abord »), `CAHIER-SALLE.md`, `salle/MESSAGES-DE-LA-SALLE.md`, `DECISION-VIDEO-SOBRE-2026-11-30.md`,
`DECISION-MOUVEMENT-2026-11-11.md`, `DECISION-FLUIDITE-2026-11-07.md`, `CONTRAT_PORT_PAUSE_SEANCE.md`.

**Directive du directeur (PDF p. 35) : « des corrections ciblées plutôt qu'une grande refonte ».** Ce lot ne crée aucune
barre nouvelle. Il étend ce qui existe : `DynamiqueChrono` et `PiloteDynamique` (file d'alertes, « +1 », pause Oui / Non),
`SuiviReseau` (seuils), `masquageSalle` (3 s), le relais de pause par la visio, `EtagereSupports`, `PraxisVivant`.

Maquettes : `maquettes/index.html`. Captures : `captures/` (60 images : téléphone 412, ordinateur 1280 et 1440, clair et
sombre, enseignant et élève).

---

## 1. La barre dynamique

Une seule barre d'état dans la salle. Elle a quatre tailles ; elle n'en montre qu'une à la fois.

| Taille | Quand | Ce qu'elle montre | Téléphone | Ordinateur |
| :-- | :-- | :-- | :-- | :-- |
| **Réduite** | Pendant la lecture (les commandes sont effacées) | L'anneau du temps, mes barres de réseau, et le témoin « micro ouvert » si mon micro l'est | Une pastille de 96 points au plus, à 72 % d'opacité | N'existe pas (rien ne s'efface) |
| **Repliée** | Au repos | Anneau, « Reste 1:26:22 », œil du contrôle, mes barres de réseau | À gauche de la rangée du haut, 210 points au plus | Tête de la colonne |
| **Dépliée sur la largeur** | Un événement arrive | Le temps (sans le mot « Reste »), un trait, l'icône et la phrase de l'événement, parfois deux boutons | **Toute la largeur de l'écran** ; l'île des personnes s'efface le temps de l'événement | La phrase s'ajoute sous le temps, dans la tête de la colonne |
| **Agrandie vers le bas** | Un toucher sur la barre | Le détail, ligne par ligne (§1.3) | Elle recouvre le haut de la page le temps du geste | Elle pousse la liste des personnes |

Règles :

- Un toucher sur la barre l'agrandit ; un second toucher, un toucher ailleurs ou 5 s sans geste la replient
  (`AppMouvement.dynamiqueChronoDepliee`, inchangé).
- Elle se déplie sur la largeur **d'elle-même** ; elle ne s'agrandit vers le bas **que sur un toucher**. Rien ne recouvre la
  page sans un geste de la personne.
- La rangée du haut reste réservée (56 points) : c'est le « vide au-dessus du mushaf » du PDF, désormais occupé par la barre,
  ses dépliements et l'île. **La page ne change ni de taille ni de place** quand la barre change de taille.
- Mouvement : la largeur suit le ressort sans rebond de la salle (`AppMouvement.ressortDeplacement`) ; le texte entre en
  fondu avec 80 ms de retard ; un nombre qui change roule (`nombre_rouleaux.dart`, existant). Mouvement réduit : la barre
  change de taille d'un coup, le texte reste.
- Arabe : tout se retourne, les chiffres restent de gauche à droite (règle existante).
- Lecteur d'écran : chaque événement est annoncé une fois, poliment ; le temps est annoncé à la minute (existant).

### 1.1 La file des événements

Un seul événement à la fois. S'il en arrive deux, le plus prioritaire passe ; les autres attendent (trois au plus, les plus
anciens passages sont jetés). Un passage devenu faux avant d'être montré est jeté (quelqu'un entre puis ressort).

| Priorité | Famille | Événements | Durée | Boutons |
| :-- | :-- | :-- | :-- | :-- |
| 0 | **Ce qui empêche d'entendre** | Reconnexion en cours | Tant que c'est vrai | aucun |
| 1 | **Ce qui attend un geste** | Pause proposée (E) ; « La caméra ne s'allume pas » ; « Le micro est bloqué sur cet appareil » ; « Votre enseignant vous appelle » | Jusqu'au geste (pause : 60 s puis repli, rappel selon `rappel_minutes` du serveur) | Oui / Non ; Détails ; Annuler |
| 2 | **Ce qui dure** | Réseau faible ; pause en cours ; « Amina récite » | 6 s déplié, puis un signe reste dans la barre repliée tant que c'est vrai | aucun |
| 3 | **Ce qui passe** | +1, −1, connexion rétablie, page partagée, page cachée, micro fermé par l'enseignant, pause dans 5 min, la pause est finie | 4 s ; 6 s au-delà de 40 caractères | aucun |

- Pendant qu'un élève récite, la priorité 3 attend chez lui et chez l'enseignant (règle existante de `MESSAGES-DE-LA-SALLE`).
- Mode Accessibilité : les durées doublent ; le minuteur s'arrête sous le doigt ou la souris.
- Aucun son pour une entrée, une sortie ou le réseau. Le son reste réservé à l'appel et au chrono de l'enseignant.

### 1.2 Entrées et sorties (PDF p. 2)

| Cas | Enseignant | Élève |
| :-- | :-- | :-- |
| Une entrée | « +1 Amina », « 4 sur 5 » | « +1 Un élève », « 4 sur 5 » |
| Plusieurs entrées en moins de 4 s | Le nombre roule : « +2 », « +3 », sans prénom | idem |
| Une sortie | « −1 Idris », « 3 sur 5 », **après 8 s d'absence** | « −1 Un élève » |
| L'enseignant entre ou sort | sans objet | « Votre enseignant est là » ; sa sortie est une situation (priorité 2), pas un passage |

- Pas d'effet, pas de son : « juste du simple affichage » (PDF).
- 8 s avant d'annoncer une sortie : une coupure de réseau de quelques secondes ne doit pas s'afficher comme un départ suivi
  d'un retour. Une personne revenue avant 8 s ne produit aucun message.
- Les 5 premières secondes après ma propre entrée, rien n'est annoncé (`AppMouvement.calmeEntree`, existant).
- Le compte attendu (« sur 5 ») vient de la liste de la classe, lue une fois à l'entrée.

### 1.3 Le détail (un toucher)

Lignes, dans cet ordre ; une ligne absente quand elle n'a rien à dire :

1. Fin prévue à 18:30, commencée à 16:30.
2. 4 élèves sur 5 présents, avec les avatars (l'absent estompé) ; chez l'enseignant, « Yasmine n'est pas encore arrivée ».
3. Pause : « Pause de prière à 17:40, 10 min » ; chez l'enseignant, le bouton **« Démarrer la pause »**.
4. Réseau : « Votre connexion : bonne » ; chez l'élève, « Votre enseignant : bonne connexion » ; chez l'enseignant, « Tous vos
   élèves vous entendent bien » ou « Amina entend peut-être mal ».
5. « Visite de contrôle possible. » ; chez l'élève, « Votre présence est comptée. »

Quand la barre est ouverte depuis une alerte (réseau, caméra), le détail ne montre que les lignes de cette alerte : la cause,
quoi faire, et un bouton s'il y en a un (« Réessayer »).

---

## 2. L'île des personnes et la barre d'actions (PDF p. 3)

**L'île ne flotte plus sur la page.** Elle prend la droite de la rangée du haut, qui était vide :

- chez l'élève : l'avatar de l'enseignant, son drapeau, son nom, le halo quand il parle ;
- chez l'enseignant : la pile des avatars des élèves présents, « 4 sur 5 », le halo sur celui qui parle ; un toucher ouvre la
  feuille « Élèves ».

Document à l'écran : l'île et les vignettes montrent **l'avatar ou la photo avec le halo, jamais la vidéo** (décision du
30/11), et la piste vidéo n'est plus reçue. Sans document, la vidéo de la personne qui parle prend la scène.

**Effacement (téléphone et tablette sans colonne) :**

| Geste | Effet |
| :-- | :-- |
| Un toucher sur la page | L'île, la barre d'actions et la capsule du partage s'effacent **tout de suite** ; la barre passe en taille réduite |
| 3 s sans geste (`masquageSalle`, inchangé) | Même effet, seul |
| Un toucher sur la page, ou sur la barre réduite | Tout revient ; le minuteur de 3 s repart |
| Glisser, pincer | Tourne la page, zoome : n'efface ni ne rappelle rien |
| L'enseignant, pointeur actif | Le toucher sur la page pointe ; il efface et rappelle par la barre réduite ou par un toucher dans la marge |

Rien ne s'efface tant que : mon micro est bloqué, une alerte de priorité 0 ou 1 est montrée, une feuille est ouverte, le
lecteur d'écran est actif, ou la personne n'a encore aucun document à l'écran.

Mouvement : la barre d'actions descend de sa hauteur et s'estompe (sortie plus courte que l'entrée) ; l'île monte de 12
points et s'estompe ; ce sont des déplacements et des opacités seulement.

**Sur ordinateur, rien ne s'efface** : la colonne et la barre d'actions ont leur place hors de la page.

---

## 3. Le réseau : un seul indicateur (PDF p. 3)

**Ma connexion** se lit à un seul endroit : les trois barres de la barre dynamique. Le point vert et le mot « En ligne »
disparaissent. **La connexion d'une autre personne** ne s'affiche que quand elle est mauvaise : des barres au coin de sa
vignette, et une phrase dans le détail.

| État | Barres | La barre dynamique | Détail |
| :-- | :-- | :-- | :-- |
| Excellente | 3, neutres | rien | « Votre connexion : bonne » |
| Bonne | 2, neutres | rien | idem |
| Médiocre | 1, ambre | Après 8 s : « **Réseau faible.** La voix passe avant l'image. » (6 s) | Quoi faire ; qui entend mal |
| Perdue, reconnexion | 3, corail, qui cherchent | **Tout de suite** : « Reconnexion en cours… », tant que ça dure | |
| Revenue | les barres remontent | « Connexion rétablie » (4 s) | |

Jamais la couleur seule : une icône et des mots accompagnent toujours l'ambre et le corail.

**Réactif sans clignoter (hystérésis).** Les seuils existants de `lib/core/video/seuils_reseau.dart` sont gardés et
complétés :

| Passage | Délai avant de le montrer | Pourquoi |
| :-- | :-- | :-- |
| Vers « perdue » (la salle se reconnecte, ou l'appareil n'a plus de réseau) | 0 s | C'est un fait, pas une mesure : on le dit tout de suite |
| Vers « médiocre » | 3 s (`tenueAvantChangement`, existant) | Une rafale d'une seconde ne compte pas |
| Phrase « Réseau faible » | 8 s (`tenueAvantAlerte`, existant) | Jamais une alerte pour un accroc |
| Retour vers « bonne » | **5 s (nouveau)** | Remonter plus lentement que descendre : sinon les barres battent |
| « Connexion rétablie » | À la reconnexion effective, une fois | |
| Deux phrases « Réseau faible » de suite | 60 s au moins entre deux (nouveau) | Un réseau qui hésite ne redit pas sa phrase toutes les 10 s |

**Aucune lecture ni écriture en base pour l'affichage.** Tout vient de l'appareil : la note de lien de LiveKit, l'état de la
connexion à la salle, l'état du réseau de l'appareil. Le relevé gardé comme preuve (`releve_qualite.dart`) ne change pas.

---

## 4. L'effet du micro ouvert (PDF p. 2)

Aujourd'hui le violet veut dire « fermé » et disparaît à l'ouverture : rien ne dit « ouvert ». Trois signes sur le bouton :

| État | Ce qu'on voit |
| :-- | :-- |
| Fermé | Fond violet, micro barré (inchangé) |
| Ouvert, silence | Un anneau lavande fixe dans le bouton, trois petites barres au repos |
| Ouvert, on m'entend | L'anneau respire et les trois barres bougent **avec le niveau réel de ma voix** |
| Bloqué par l'appareil | Micro barré, point d'alerte ; la barre dynamique dit quoi faire |
| Fermé par l'enseignant ou par la pause | Bouton estompé ; un passage le dit (« Votre enseignant a fermé votre micro ») |

- Quand la barre d'actions est effacée, « micro ouvert » passe dans la barre réduite (trois barres lavande) : on sait toujours
  que son micro est ouvert, même en lisant.
- Le niveau est lu sur l'appareil ; rien n'est envoyé.
- Mouvement réduit : l'anneau et les barres sont fixes ; l'information reste.
- La caméra garde ses deux états actuels.

---

## 5. La pause (PDF p. 2)

Le serveur reste seul juge (`CONTRAT_PORT_PAUSE_SEANCE.md`) : démarrer et finir sont des actions **sensibles**, on attend sa
réponse. La nouveauté est ce que tout le monde voit.

| Moment | Enseignant | Élève |
| :-- | :-- | :-- |
| 5 min avant l'heure prévue | Barre : « Pause de prière dans 5 min » (4 s) | idem |
| À l'heure (`proposer_a`) | Barre : « Pause 10 min ? » **Non / Oui** (existant) | rien |
| Oui, ou « Démarrer la pause » dans le détail | Barre : « Pause de 10 min dans 5 s », **Annuler** | Barre : « Pause de 10 min dans 5 s » |
| Après 5 s | Micros et caméras se ferment pour tous ; la scène de pause prend l'écran | idem |
| Pendant | Praxis, le compte à rebours, « Reprise à 17:50 » ; boutons « Ajouter 2 min » et « Reprendre le cours » | Praxis, le compte à rebours ; micro et caméra estompés |
| 1 min avant la reprise | Praxis regarde sa montre : « On revient dans une minute. » | idem |
| Reprise | Praxis : « C'est reparti. Les micros sont de nouveau disponibles. » (3 s), puis la salle revient ; barre : « La pause est finie. Micros disponibles. » | idem |

Règles :

- **Les 5 secondes d'annonce** laissent finir un verset ; l'enseignant peut annuler. Le serveur n'est appelé qu'à leur terme.
- **Aucun micro ne se rouvre seul.** À la reprise, chacun rouvre le sien ; la caméra de l'enseignant reste fermée s'il a un
  document à l'écran (décision du 30/11).
- La fermeture des micros et des caméras **doit être tenue par le serveur de visio**, pas par la bonne volonté de chaque
  appareil. Non vérifié : la façon dont « Faire réciter » ferme aujourd'hui les micros des autres est à lire avant de coder.
- Le compte à rebours est calculé sur l'appareil depuis l'heure de reprise servie ; il ne dérive pas.
- La barre dynamique reste au-dessus de la scène de pause : « Pause · reprise à 17:50 ».
- Une personne qui entre pendant la pause arrive directement sur la scène de pause.
- « Ajouter 2 min » n'existe pas dans le contrat du serveur : **à décider** (question 5).
- **Pause de prière** : même scène, Praxis paisible, **aucune plaisanterie** ; « Pause de prière. Reprise à 17:50. »

Les mots de Praxis pendant la pause ordinaire (un geste et une phrase toutes les 20 s environ, jamais deux fois de suite) :

| Phrase | Geste | Visage |
| :-- | :-- | :-- |
| « C'est la pause. Je garde le chrono, promis. » | tient le cadran (à créer) | sourire |
| « Je m'étire. Faites pareil, personne ne regarde. » | `etire` | joie |
| « Un verre d'eau, et on repart. » | boit (à créer) | paisible |
| « On respire un bon coup. » | `respire` | paisible |
| « Je garde vos places. » | assis | sourire |
| « Je compte les secondes. J'en suis à beaucoup. » | `compte` | concentré |
| « Les yeux aussi ont droit à leur pause. » | aucun | paisible (yeux fermés) |
| « On revient dans une minute. Je range mon verre. » | `montre` | attente |
| « C'est reparti. Les micros sont de nouveau disponibles. » | `salut` | joie |

Interface guidée (enfant) : mêmes gestes, phrases au tutoiement, plus courtes (« Je m'étire. Fais pareil ! »). Tous ces
textes sont des propositions : le directeur les valide avant d'entrer dans `TEXTES-VALIDES/`.

---

## 6. L'entrée en salle et l'attente (PDF p. 2)

À la place du logo et de la route : **Praxis arrive avec une pancarte** qui dit où en est la classe.

- La scène joue **pendant le vrai délai de connexion, jamais plus** (cahier de la salle, 11/11) ; dès que la salle est prête
  elle s'efface. Elle ne se rejoue ni à une reconnexion ni au retour de veille.
- La pancarte porte une phrase et une ligne de précision. Quand la situation change, elle se retourne.
- Si personne n'est encore là, Praxis reste au centre de la scène, **dans la salle**, avec sa pancarte, à la place du logo
  et des anneaux ; la barre dynamique et la barre d'actions sont là. Un document ouvert le remplace.

| Situation (lue sur le serveur à l'entrée, puis suivie par la visio) | Élève | Enseignant |
| :-- | :-- | :-- |
| Connexion en cours | « Je vous ouvre la salle » | idem |
| Personne d'autre | « Vous êtes le premier arrivé. Votre enseignant arrive bientôt. » | « Vos élèves ne sont pas encore en classe » |
| L'enseignant n'est pas là, des élèves oui | « Votre enseignant arrive bientôt. Deux camarades sont déjà là. » | sans objet |
| Des élèves attendent | sans objet | « 3 élèves vous attendent » |
| Tout le monde est là | « Votre enseignant est là. Le cours commence. » | « Tous vos élèves sont là » |
| En retard | « Le cours a commencé. Entrez sans bruit : votre micro est fermé. » | « Vos élèves vous attendent depuis 4 min » |
| Enseignant en retard de plus de 5 min | « Votre enseignant a du retard. L'académie est prévenue. » | sans objet |
| Remplaçant | « Un remplaçant prend la classe aujourd'hui » | « Vous remplacez cette classe aujourd'hui » |
| Séance reportée | « Séance reportée. Nouvelle date à venir. » | idem |
| Pause en cours | la scène de pause | idem |
| Tuteur qui observe | « Vous observez la séance. Votre micro et votre caméra restent fermés. » | sans objet |
| Connexion impossible | « Je n'arrive pas à ouvrir la salle. » + « Réessayer » | idem |
| Hors connexion | « Pas de connexion. Je réessaie dès qu'elle revient. » | idem |

Chaque phrase dit seulement ce que le serveur sait : aucun « bientôt » quand un remplaçant ou un report est déjà décidé.

---

## 7. L'avant-salle (ordre du 03/12 ; version finale de ce que le lot C1 construit)

De 20 à 5 minutes avant le début, on ne peut pas entrer ; on peut se préparer.

| Élément | Contenu |
| :-- | :-- |
| En-tête | La classe, l'heure, l'enseignant (ou le nombre d'élèves inscrits) |
| Le compte | « La salle ouvre dans 7 min » ; à 5 minutes : « La salle est ouverte » |
| L'aperçu | Ma caméra (ou mon avatar et mon drapeau si elle est fermée), deux boutons : micro, caméra |
| Micro | Une jauge qui suit ma voix ; « On vous entend » ou « On ne vous entend pas : touchez pour régler » |
| Haut-parleur | « Écouter un son » |
| Connexion | Les trois barres et un mot ; faible : « La voix passera avant l'image » |
| Praxis | « Le saviez-vous ? » : une anecdote, « Une autre » ; il change de geste à chaque anecdote |
| Le bouton | « Rejoindre à 16:55 », inactif ; il devient « Rejoindre » **sans recharger la page** |

- Avant 20 minutes : pas d'avant-salle ; la carte de la séance dit l'heure. Après la fermeture de la fenêtre (lot C1) : la
  phrase du serveur, sans bouton.
- Les réglages choisis ici (micro, caméra, appareil) sont ceux avec lesquels on entre.
- Rien n'est envoyé : la caméra et le micro sont testés sur l'appareil, sans connexion à la salle (aucun coût de visio).
- États : chargement (squelette), prêt, micro ou caméra refusés par l'appareil (une phrase et « Ouvrir les réglages »), hors
  connexion, erreur.
- Ordinateur : deux colonnes centrées (aperçu de 560 au plus, panneau de 380), jamais une colonne de téléphone étirée.
- **Les anecdotes sont du contenu** : elles viennent d'une liste validée par le directeur (courtes, vraies, sans avis
  religieux). Les trois des maquettes sont des exemples.

---

## 8. La bibliothèque en salle (PDF p. 4 et 5)

Le parcours, pour l'enseignant :

1. **« Bibliothèque »** (barre d'actions). En tête, le dernier document utilisé par cette classe : « Reprendre : Coran,
   mushaf de Médine. La classe s'était arrêtée page 457. » **Ouvrir**. En dessous, l'étagère.
2. Un toucher sur « Ouvrir » ou sur une couverture : le document s'ouvre **pour lui seul**, à la page d'arrêt. Il feuillette,
   pointe, écrit : la classe ne voit rien.
3. **« Partager »** : un toucher ; la classe reçoit la page où il est.

La fiche intermédiaire, « Afficher », la liste de numéros de page et « Partager à partir d'un autre endroit » disparaissent :
on ouvre, on va où l'on veut, on partage. Du bouton à la classe : **deux touchers** pour reprendre, contre trois ou quatre aujourd'hui (compte fait sur les captures du PDF, pas mesuré dans l'application).

**Où est le geste.** Dans une capsule accrochée au document, toujours au même endroit : au téléphone, juste au-dessus de la
barre d'actions ; sur ordinateur, à gauche de la barre d'actions. Elle dit l'état et porte le seul geste utile :

| État | La capsule dit | Geste | Ce que voit la classe |
| :-- | :-- | :-- | :-- |
| Pour moi seul | « Vous seul voyez la page » | **Partager** | Rien de ce document |
| Envoi | « Partage en cours… » | aucun | |
| Partagé | « La classe voit la page 457 » (fond violet) | **Cacher** | La page, et la barre : « Votre enseignant partage le Coran, page 457 » |
| Écart | « Classe : p. 457 · vous : p. 460 » | **Amener la classe ici** (appui long : « Revenir à la page de la classe ») | Sa page, inchangée |
| Caché | « Page cachée à la classe » | **Montrer** | La page disparaît ; barre : « Votre enseignant a caché la page » |
| Échec | « Le partage n'est pas parti » | **Réessayer** | Rien de neuf |
| Document non partageable | « Ce document ne se partage pas encore en classe » | aucun | |

- Fermer le document chez l'enseignant arrête le partage, après confirmation si la classe le voit.
- Quand la capsule s'efface avec les commandes, l'état « partagé » reste lisible par un petit signe dans la barre réduite.
- Partager est une action instantanée (affichée tout de suite, retour en arrière et « Réessayer » en cas d'échec).
- La page d'arrêt est enregistrée comme aujourd'hui (une écriture groupée, pas une par page tournée).
- Élève : il ne voit jamais la bibliothèque de l'enseignant ; « Reprendre la lecture » reste un passage de 6 s.

---

## 9. Praxis : les gestes

Un seul Praxis (`lib/core/vivant/praxis_vivant.dart` et `lib/core/vivant/entree/`). Yeux inchangés ; la toque au-dessus des
yeux ; lavande, blanc, violet, encre (le corail pour la langue seulement).

**Existants** (`lib/core/vivant/entree/gestes_praxis.dart`, 32 gestes) et employés ici : `salut`, `montre`, `etire`,
`respire`, `compte`, `pause`, `coeur`, `hoche`, `porte`, `cherche`, `reflexion`, `applaudit`, `baille`, assis ; visages :
`sourire`, `joie`, `paisible`, `attente`, `concentre`, `etonne`.

**À créer** (chacun se montre au directeur avant d'entrer dans l'application, règle de la compétence) :

| Geste | Usage | Dessin |
| :-- | :-- | :-- |
| **Tenir une pancarte** | Entrée, attente | Les deux mains sur le bord haut d'un panneau lilas pâle cerné d'encre ; le texte est du vrai texte (traduit, lu par le lecteur d'écran) |
| **Arriver avec la pancarte** | Entrée | La marche existante, la pancarte portée devant lui |
| **Retourner la pancarte** | Changement de situation | Le panneau pivote sur son axe, la phrase change au milieu du tour |
| **Tenir le cadran** | Pause | Les deux mains de part et d'autre de l'anneau du compte à rebours |
| **Boire** | Pause | Un verre lilas pâle cerné d'encre dans une main, porté à la bouche |
| **Tendre l'oreille** | Avant-salle (test du micro), « on vous entend » | Une main levée près du visage, la tête penchée |
| **Frapper à la porte** | Avant-salle, à l'ouverture de la salle | Deux petits coups, puis `porte` |
| **Fermer les yeux un instant** | Pause | Le visage `paisible` tenu 3 s, respiration lente |

Budget : un seul Praxis animé par écran ; il s'endort après 20 s sans geste (existant) et ne coûte alors plus aucune image.

---

## 10. Les fenêtres pleines (PDF p. 4)

« Vous continuez sur l'autre appareil », « Vous avez quitté la salle », « Connexion impossible » : sur ordinateur, **une
fenêtre centrée de 460 points au plus**, les boutons à la largeur de leur texte, côte à côte. Au téléphone, la même fenêtre
occupe l'écran et ses boutons prennent la largeur. Règle écrite depuis trois mois et encore enfreinte : la vérification à
1280 et 1440 fait partie de la fin du lot.

---

## 11. Temps réel : la visio, jamais la base (consigne « performance et base de données d'abord »)

Tout ce qui change pendant la séance passe par la visio (événements de la salle LiveKit et messages de données) ou reste sur
l'appareil. **Aucune écoute de la base en temps réel dans la salle, aucune lecture en boucle.**

| Information | Par où | Lecture ou écriture en base |
| :-- | :-- | :-- |
| Entrées, sorties, nombre de présents | Événements de la salle (une personne rejoint, une personne part) | aucune |
| Qui parle (halo) | Niveaux de parole de la visio | aucune |
| Mon réseau, celui des autres | Note de lien de la visio, état de la connexion, réseau de l'appareil | aucune pour l'affichage |
| Niveau de mon micro | L'appareil | aucune |
| Chrono, compte à rebours de la pause | Calcul sur l'appareil depuis les heures servies | aucune |
| Pause : annonce, début, fin | Message de données de l'enseignant à tous (relais existant) | 2 écritures par séance (début, fin) |
| Partage, page, écart, caché | Message de données (existant) | page d'arrêt : écritures groupées |
| Pointeur, écriture | Message de données (existant) | aucune |
| Micro fermé par l'enseignant, appel | Message de données et droits de la visio | aucune |
| Pancarte de l'entrée | 1 lecture à l'entrée, puis la visio | 1 lecture |

**Les lectures et écritures serveur qui restent** (par appareil et par séance) :

| Appel | Fréquence | Remarque |
| :-- | :-- | :-- |
| Billet d'entrée (jeton de la visio, droits) | 1 à l'entrée, 1 par reconnexion complète | nécessaire |
| Contexte de la séance (heures, liste de la classe, drapeaux, état de la pause, situation de l'enseignant) | **1 à l'entrée** | à regrouper en une seule lecture |
| État de la pause pour qui entre en retard | 0 : l'enseignant le renvoie par la visio à chaque arrivée (existant) | |
| Démarrer, refuser, finir la pause | 2 à 4 par séance, enseignant seul | action sensible |
| Dernier document et page d'arrêt | 1 lecture à l'ouverture de la bibliothèque ; écritures groupées | |
| Liste des documents | 1 lecture à l'ouverture de la bibliothèque, gardée pour la séance | |
| Relevé de qualité (preuve) | Au plus 1 ligne par 10 s **et seulement quand l'état change** ; plafond serveur de 400 par séance (existant) | inchangé |
| Présence | Comme aujourd'hui (comptée par le serveur) | hors de ce lot |
| **Battement « second appareil »** | **1 appel toutes les 5 s par appareil** (`rythmeBattementSalle`, existant) : 720 par heure et par appareil | **Le plus gros poste relevé.** Hors de ce lot ; proposition : le remplacer par un message de données entre les deux appareils, ou le passer à 15 s (le serveur attend 30 s) |
| Avant-salle | 1 lecture de l'heure d'ouverture ; le compte est calculé sur l'appareil ; aucune relecture en boucle | |

Non vérifié : je n'ai pas lu tous les appels de `salle_page.dart` (5 562 lignes). Le lot de construction relève chaque appel
réel avant de coder et corrige ce tableau.

---

## 12. Les références

| Sujet | Référence | Ce qu'on en prend |
| :-- | :-- | :-- |
| Barre à plusieurs tailles | Apple, Human Interface Guidelines, « Live Activities » : présentations minimale, compacte et dépliée de la Dynamic Island | Une même information, trois tailles ; se déplier pour un événement, s'agrandir au toucher |
| Barres effacées | Google Meet et Zoom sur téléphone : un toucher sur l'écran montre ou cache les commandes | Effacer au toucher, et pas seulement après un délai |
| Réseau | Zoom : barres de signal sur la vignette ; Meet et Teams : message « connexion instable » seulement quand elle se dégrade | Un signe permanent discret, une phrase seulement quand c'est mauvais |
| Micro ouvert | Meet : les barres qui bougent avec la voix sur son propre bouton | Voir d'un coup d'œil qu'on est entendu |
| Durées des messages | Material 3, barres de message : 4 à 10 s | 4 s, 6 s au-delà de 40 caractères |
| Accessibilité | WCAG 2.2 : 1.4.1 (couleur), 2.2.1 (délais), 2.3.3 (animations), 2.5.8 (taille des cibles), 4.1.3 (messages d'état) | Jamais la couleur seule ; durées réglables ; cibles de 48 |

**Non vérifié aujourd'hui en ligne** : ces comportements de Meet, Zoom et Teams sont cités de mémoire, sans capture ni lien
relu ce jour. À confirmer par une capture de chacun avant de s'en servir comme preuve.

---

## 13. Clair, sombre, et changement de thème en plein cours (PDF p. 4)

Toutes les maquettes existent dans les deux thèmes. Les commandes posées sur la page (île, barre d'actions, capsule du
partage) sont une couche sombre dans les deux thèmes ; la page reste claire dans les deux (règles existantes). Aucun élément
ne dépend d'une valeur calculée à l'entrée dans la salle : tout se relit dans le thème courant, de sorte qu'un changement de
thème pendant la séance ne demande aucune reconstruction de la salle. Le correctif du plantage lui-même est le lot C7.

---

## 14. Ordre de construction proposé (après validation)

1. Les doublons du réseau et la barre unique (§1, §3) : `dynamique_chrono.dart`, `pilote_dynamique.dart`, `seuils_reseau.dart`.
2. L'île dans la rangée et l'effacement au toucher (§2) : `telephone_plein_ecran.dart`, `telephone_enseignant.dart`.
3. L'effet du micro (§4) : `dock_seance.dart`.
4. La bibliothèque en un geste (§8) : `salle_enseignant/etagere_supports.dart`, `barre_support.dart`.
5. La pause avec Praxis (§5), puis l'entrée et l'attente (§6) : après les gestes de Praxis validés.
6. L'avant-salle finale (§7), sur la base du lot C1.

Un lot, une PR ; aucun écran neuf à côté d'un ancien (invariant du 29/11).
