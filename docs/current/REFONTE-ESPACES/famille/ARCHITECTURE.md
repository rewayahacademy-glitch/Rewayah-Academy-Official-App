# Architecture de l'information : famille et élève

Agent de conception D1, 03/12/2026. Proposition à valider par le directeur avant tout code. Rien n'est
codé, rien n'est prouvé en production.

Ce qui n'est pas sûr est dit en premier :

- **Deux écarts aux maquettes du directeur sont à trancher par lui** : un quatrième onglet « Messages »
  (ses maquettes en montrent trois) et le mot « Famille » à la place de « Foyer », qui est le mot décidé
  dans `mots-rewayah` (§1).
- **La qualité du réseau** (« Réseau élève », « Réseau enseignant ») figure sur ses maquettes, mais
  l'application ne la mesure pas aujourd'hui. Les maquettes l'affichent ; l'écran réel devra écrire
  « Non mesuré » ou retirer la ligne tant que la mesure n'existe pas.
- **Les lectures serveur groupées** (§6) sont des contrats attendus, pas des fonctions qui existent.
- **Les méthodes citées** (§8) n'ont pas toutes été relues aujourd'hui : chaque ligne dit son statut.

## 1. Navigation

### Famille titulaire

Quatre destinations : **Accueil · Famille · Messages · Compte**.

| Destination | Ce qu'on y fait | Niveau 2 |
| :--- | :--- | :--- |
| Accueil | Voir la prochaine séance du profil choisi, rejoindre, faire ce qui est à faire | Classe, Historique, suivi d'une demande, séance |
| Famille | Voir tous les profils, en ajouter, régler l'appareil familial | Fiche enfant (identité, paramètres, appareils) |
| Messages | Écrire à la direction ou à l'enseignant | Une conversation |
| Compte | Paiements, préférences, sécurité, aide | Chaque section |

Pourquoi ces choix :

- **Historique sort de la barre.** On le consulte une fois par mois ; il devient un niveau 2 sous
  Accueil, comme sur la maquette « Historique » du directeur, où l'onglet actif reste Accueil. Une barre
  du bas ne porte que des destinations de même rang et d'usage fréquent (Material 3, barre de
  navigation : trois à cinq destinations).
- **Messages entre dans la barre.** C'est un écart assumé : les maquettes du directeur montrent Accueil ·
  Famille · Compte. Raison : un message non lu a besoin d'une place fixe et visible, et la cloche ne doit
  pas porter deux choses. L'enseignant a déjà « Messages » dans sa barre : même grammaire pour les deux
  rôles. Si le directeur refuse, Messages devient une icône de l'en-tête, à côté de la cloche.
- **« Famille » ou « Foyer ».** Les maquettes du directeur et sa demande du 03/12 disent « Famille ».
  `mots-rewayah` dit « Foyer ». Les maquettes suivent le directeur ; le mot ne change dans le
  vocabulaire que sur une décision datée de sa part.

### Enfant sur un appareil partagé (Interface guidée)

Entrée : l'appareil familial s'ouvre sur « Qui apprend aujourd'hui ? » ; l'enfant touche son prénom puis
saisit son code PIN. Une fois entré : **Accueil · Ma classe · Apprendre · Mon espace** (la navigation du
code actuel, gardée), de grandes cibles, le tutoiement, jamais un mot d'argent. « Je suis un parent »
ramène à la connexion du titulaire. L'appareil familial se règle dans Famille, carte « Appareil
familial ».

### Adulte apprenant

**Aujourd'hui · Apprendre · Suivi · Profil**, comme décidé dans `mots-rewayah`. Il est son propre
titulaire : sa pile « À faire » et ses finances sont dans son espace, sans rangée de profils.

## 2. L'en-tête commun

De gauche à droite : le titre de la page, la recherche, la cloche.

- **Téléphone** : grand titre, loupe, cloche avec son compteur.
- **À partir de 840** : la loupe devient un champ de recherche.
- **Niveau 2** : une flèche de retour remplace le logo, le titre devient celui de l'objet (« Mariam »,
  « Classe An-Nour »).

### La règle du signal (le halo)

Le directeur a relevé deux défauts : le halo du cercle de profil annonce une notification mais ne mène
nulle part, et l'anneau passe sur l'icône.

1. **Un signal mène toujours à ce qu'il signale.** Toucher un compteur ouvre la liste de ce qu'il
   compte.
2. **Les notifications n'ont qu'une place : la cloche.** Le cercle Compte ne porte ni halo ni point.
3. **Le compteur de Messages** compte les conversations non lues, sur l'onglet Messages, et rien d'autre.
4. **L'anneau de sélection d'un profil** se dessine à l'extérieur de la photo, avec un espace de 2 points
   entre les deux. Il ne recouvre jamais le visage ni les drapeaux.
5. **Trois signes autour d'un avatar, trois places fixes** : l'anneau (sélection) tout autour, les
   drapeaux en bas à gauche, le point d'état en bas à droite. Ils ne se touchent pas.

### Les drapeaux (directeur, 03/12/2026)

Chaque personne porte son drapeau partout : enfants, enseignant, titulaire, camarades.

- Une pastille : le pays d'origine. Deux pastilles quand le pays de résidence diffère : origine puis
  résidence, la seconde chevauchant un peu la première.
- Toujours en bas à gauche de l'avatar. Taille proportionnelle à l'avatar, jamais moins de 12 points.
- Le pays d'origine est obligatoire. Quand il manque, la pastille est un cercle en pointillés, et la pile
  « À faire » porte la ligne « Pays d'origine de Yusuf · Indiquer ». Cette ligne ne bloque jamais
  l'accueil ni la séance.
- Le lecteur d'écran dit le nom du pays (« Mariam, Côte d'Ivoire, vit en France »).
- Le composant réel sera unique et construit dans `lib/core` par une autre session ; les drapeaux des
  maquettes sont des dessins simplifiés.

## 3. Les règles de placement

C'est la réponse à « tout est éparpillé » : la nature d'une chose décide de sa place, et chaque chose n'a
qu'une place.

| Règle | Énoncé |
| :--- | :--- |
| **R1. Le temporaire vit dans l'objet qu'il concerne.** | « Salle ouverte », le compte à rebours et « Rejoindre » sont dans la carte de la séance. Ils n'ajoutent ni bandeau ni carte. Le bouton change : « Voir la classe » en temps normal, « Rejoindre avec Mariam » plein quand la salle est ouverte. |
| **R2. L'occasionnel a une seule file : « À faire ».** | Tout ce qui attend un geste de la famille y est, pour tous les profils, chaque ligne nommant le profil, avec un seul bouton. Quand c'est fait, la ligne disparaît. Vide, la pile disparaît entière. |
| **R3. La pile est triée par gravité.** | D'abord ce qui empêche le cours (ambre), puis l'argent, puis le reste. Trois lignes visibles, « Voir tout » au-delà. |
| **R4. Un occasionnel attaché à un objet affiché est une puce sur cet objet.** | « Photo à fournir » sur l'identité, comme sur les maquettes du directeur. Pas de doublon dans la pile. |
| **R5. Le permanent a une place fixe.** | « Avant le prochain cours » et « Dernière séance » sont toujours au même endroit, même vides (une phrase dit qu'il n'y a rien). |
| **R6. Une place, plusieurs états.** | La première carte de l'Accueil est toujours « la situation du profil choisi » : séance à venir, salle ouverte, séance reportée, classe confirmée avec enseignant à venir, demande en cours, aucune classe. On ne crée pas une carte par cas. |
| **R7. L'important est au-dessus du pli, l'action à portée de pouce.** | Au téléphone, la carte de la séance et son bouton tiennent dans le premier écran. Le bouton principal est en bas de la carte, sur toute la largeur. |
| **R8. Le détail est à un toucher, pas sur l'Accueil.** | Finances, documents, réglages : un lien y mène. L'Accueil ne montre que ce qui sert aujourd'hui. |
| **R9. Un seul bouton plein par écran.** | Les autres actions sont en ton sur ton ou en lien. |
| **R10. À l'enfant, jamais d'argent ni de pile.** | Son accueil ne porte que sa séance, son travail, et « Ton tuteur peut gérer l'accès » si la classe est fermée. |

## 4. Hiérarchie de chaque écran

L'ordre donné est l'ordre de lecture au téléphone, tel qu'il est dessiné dans les maquettes. À partir de
840, les blocs marqués [droite] passent dans la colonne de droite.

**Accueil famille.** 1. Rangée des profils. 2. Carte de la situation du profil choisi (identité, date,
heures, décompte, bouton). 3. [droite] « À faire ». 4. [droite] « Avant le prochain cours ». 5. « Dernière
séance ».

**Famille.** 1. Résumé en trois chiffres (profils élèves, appareil familial, à traiter). 2. « Profils
élèves » : une ligne par membre (avatar et drapeaux, âge et classe, appareils, état, chevron).
3. [droite] « Appareil familial » (l'appareil partagé, « Gérer »). 4. [droite] « Actions utiles »
(connecter un appareil, demander une classe, inviter un second parent, demander une pause d'un mois).
« Ajouter » est le bouton de l'en-tête.

**Fiche enfant.** 1. Identité (photo, prénom, âge, classe, matricule, bouton « Photo »).
2. « Paramètres de Mariam » : classe, Interface guidée, caméra, accès, pays et drapeaux, finances du
profil, une ligne chacun. 3. [droite] « Appareils » (liste, « Retirer », « Connecter un appareil »).
4. [droite] Note sur le choix du profil et le code PIN.

**Classe d'un enfant.** 1. Prochaine séance (date, heures, décompte, « Observer la classe »). 2. « Où en
est Mariam » (étape, jauge, date limite). 3. [droite] Horaire habituel (chez vous, à La Mecque).
4. « Avant le prochain cours ». 5. [droite] Historique récent. 6. Bibliothèque de la classe, puis
« Écrire à Sayyida Amina ».

**Historique.** 1. Rangée des profils (elle sert de filtre). 2. Filtres : classe, période, présence.
3. Au téléphone, une ligne par séance (date et heure, classe et enseignant, présence, réseau) ; à partir
de 600, une table (date, classe, présence, réseau de l'élève, réseau de l'enseignant). La page défile,
jamais un cadre.

**Compte.** 1. Identité du titulaire et matricule. 2. « Paiements » : ce qui est à régler et son bouton,
paiements et reçus, accès des profils, « Nos prix, en toute transparence ». 3. [droite] Préférences
(thème, langue, notifications). 4. [droite] Compte et sécurité. 5. [droite] Aide. 6. « Se déconnecter ».

**Suivi d'une demande.** 1. « Étape 2 sur 5 » et ce qu'il y a à faire (souvent « Rien à faire pour
l'instant »), ou la proposition de la direction avec « Accepter » et « Refuser ». 2. Frise des cinq
étapes, chacune avec sa phrase. 3. [droite] Rappel de la demande (jours, heure chez vous et à La Mecque,
langue). 4. [droite] « Écrire à la direction ».

**Espace élève, enfant guidé.** « Qui apprend aujourd'hui ? » (grandes cases, « Je suis un parent »),
puis le code PIN (pavé, « Changer de profil »), puis son accueil : sa séance et un seul grand bouton
« Rejoindre », son travail en deux lignes, son étape.

**Espace élève, adulte.** « Aujourd'hui » : sa séance, « À faire », « Avant le prochain cours », « Mon
étape ».

## 5. Règles d'adaptation

Le contenu ne s'étire pas : il se recompose. Seuils du thème réel : 600, 840, 1200.

| Largeur | Navigation | Composition |
| :--- | :--- | :--- |
| **412** (téléphone) | Barre du bas, quatre destinations, coins hauts arrondis, filet et ombre légère vers le haut | Une colonne ; cartes sur toute la largeur moins 16 de marge |
| **600 à 839** (tablette en portrait, 820) | Rail de 88 à gauche, icône et mot | Une colonne principale pleine largeur ; la pile « À faire » en lignes larges ; les cartes secondaires par deux côte à côte |
| **840 à 1199** (tablette en paysage) | Rail de 88 | Deux colonnes : principale souple, droite de 320 |
| **1200 et plus** (1280, 1440) | Rail étendu de 240, logo, réductible ; Compte en bas du rail | Deux colonnes : principale souple, droite de 360 ; contenu plafonné à 1136 et centré dans l'espace restant |

Règles :

- **La tablette en portrait a sa propre composition.** Ce n'est ni le téléphone élargi ni le paysage
  rétréci : la colonne de droite passe sous la carte principale et ses cartes se rangent par deux.
- **Aucune carte de plus de 760 de large environ.** Au-delà, un texte ne se lit plus d'un regard. Les
  listes longues deviennent des tables.
- **Jamais une colonne de téléphone étirée à l'ordinateur.** À 1280 et 1440, l'espace gagné sert à
  montrer la colonne de droite en même temps que la principale, pas à élargir les cartes.
- **La page défile, pas un cadre.** Une seule barre de défilement par écran.
- **La barre du bas** porte un filet et une ombre légère vers le haut, pour se détacher du contenu qui
  passe dessous.

## 6. Lectures serveur groupées (consigne 29 : performance d'abord)

Une lecture par écran, jamais une par élément. Chaque écran s'ouvre avec un seul appel qui rend tout ce
qu'il affiche ; changer de profil sur l'Accueil ne relance rien, car la lecture porte déjà tous les
profils. Les noms sont des propositions, aucune de ces fonctions n'existe.

| Écran | Lecture unique attendue | Elle rend |
| :--- | :--- | :--- |
| Accueil famille | `accueil_famille` | Pour chaque profil : identité, drapeaux, état court, situation (séance, salle, demande), enseignant, travail à préparer, dernière séance ; pour le foyer : la pile « À faire » triée, les compteurs de la cloche et de Messages |
| Famille | `foyer_resume` | Les trois chiffres, une ligne par membre avec ses appareils et son état, l'appareil familial |
| Fiche enfant | `fiche_eleve(eleve)` | Identité, progression, classe et prochaine séance, appareils et réglages, paiement du profil |
| Classe | `classe_famille(classe, eleve)` | En-tête, prochaine séance, travail, documents des cours, horaire, camarades avec drapeaux |
| Historique | `historique_famille(profil, mois, page)` | Une page de vingt séances, déjà jointe à la classe, à l'enseignant et au point de fin de séance |
| Compte | `compte_titulaire` | Identité, solde et dernier paiement, appareils, préférences |
| Suivi d'une demande | `suivi_demande(demande)` | Étape, phrase, proposition éventuelle, rappel de la demande |
| Choix du profil élève | aucune nouvelle | Lue dans la charge de l'Accueil déjà en mémoire |
| Accueil élève (enfant, adulte) | `accueil_eleve` | Sa séance, son travail, sa dernière séance ; pour l'adulte, sa pile et ses compteurs |

Règles qui vont avec :

- La rangée des profils, la cloche et la barre ne font aucun appel à elles : elles lisent la charge de
  l'écran.
- L'état « Salle ouverte » arrive par l'abonnement temps réel déjà ouvert, pas par un nouvel appel
  périodique.
- Les drapeaux sont des images locales : le serveur ne rend que deux codes de pays.
- Hors ligne, on montre la dernière charge connue avec son heure.

## 7. Grammaire commune avec l'enseignant (D2)

Pour que les deux espaces se ressemblent, D1 propose à D2 de partager :

1. La même barre : destinations du métier, puis Messages, puis le cercle Compte en dernier.
2. Le même en-tête : titre, recherche, cloche ; la cloche seule porte les notifications.
3. La même première carte : « ce qui vient maintenant » (la séance), avec le temporaire dedans.
4. La même pile « À faire », triée par gravité, un bouton par ligne.
5. Les mêmes seuils et le même rail (88, puis 240), la même colonne de droite (320, puis 360).
6. Le même avatar : anneau dehors, drapeaux en bas à gauche, point d'état en bas à droite.

D1 n'a pas lu le travail de D2 : cette liste est une offre, pas un accord.

## 8. Méthodes citées et leur statut

| Méthode | Ce qu'elle justifie ici | Statut |
| :--- | :--- | :--- |
| Material 3, barre de navigation (trois à cinq destinations de même rang) | Quatre destinations, Historique hors de la barre | Relu aujourd'hui sur le site de Material |
| Material 3, volet d'appui (supporting pane) | Colonne principale et colonne de droite à l'ordinateur | Relu aujourd'hui |
| Material 3, classes de largeur et rail de navigation | Seuils 600, 840, 1200 ; rail puis rail étendu | Cité d'après `docs/current/DEFINITION-PAGE-ORDINATEUR-2026-11-06.md`, non relu aujourd'hui |
| Apple, Human Interface Guidelines (barre d'onglets, mise en page adaptative) | Barre du bas attachée, compositions propres à la tablette | De mémoire, non relu aujourd'hui |
| Nielsen Norman Group, divulgation progressive | Trois lignes dans la pile puis « Voir tout » ; le détail à un toucher | De mémoire ; la recherche d'aujourd'hui n'a rien rendu |
| Loi de Hick | Un seul bouton plein, peu de choix sur l'Accueil | De mémoire |
| Loi de Fitts | Bouton principal large, en bas de la carte, à portée de pouce | De mémoire |
| Lois de la Gestalt (proximité, région commune) | Le temporaire dans la carte de la séance ; une file unique | De mémoire |
| WCAG 2.2 (contraste, taille des cibles) | Cibles de 48 points, contraste du texte | De mémoire ; contrastes non mesurés à l'outil |
| Décisions du dépôt : `DECISION-DEFILEMENT-2026-11-01`, `DECISION-LISTES-2026-10-23`, `DESIGN-GOV-2026-09-26` | Une barre de défilement, tables à l'ordinateur, jetons du thème | Lues dans le dépôt |
