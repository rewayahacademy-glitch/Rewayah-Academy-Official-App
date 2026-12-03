# Architecture de l'information : famille et élève

Agent de conception D1, 03/12/2026. Proposition à valider par le directeur avant tout code. Rien n'est
codé, rien n'est prouvé en production.

Ce qui n'est pas sûr est dit en premier :

- **Reprise du 03/12 à 21 h 25.** Le directeur : « sur les maquettes je commence à voir que tu déplaces
  des choses que je n'ai pas dit de déplacer comme la barre des actions sur web, son emplacement actuel
  est bon ; ce sont les détails que j'ai cités qui grincent. » Tout déplacement sans source est donc
  revenu à sa place actuelle (§9). Ce que je proposais en plus est rangé au §10, sans dessin.
- **Le mot « Famille »** vient de ses maquettes (images 1, 8, 11) ; `mots-rewayah` dit encore « Foyer ».
- **La qualité du réseau** (« Réseau élève », « Réseau enseignant ») figure sur ses maquettes (images 3,
  8, 11), mais l'application ne la mesure pas aujourd'hui. L'écran réel devra écrire « Non mesuré » ou
  retirer la ligne tant que la mesure n'existe pas.
- **Les lectures serveur groupées** (§6) sont des contrats attendus, pas des fonctions qui existent.
- **Les méthodes citées** (§8) n'ont pas toutes été relues aujourd'hui : chaque ligne dit son statut.
- « Images » renvoie aux fichiers numérotés du dossier `scratchpad/refs/` remis par le pilote : 1 Famille,
  2 fiche de Mariam, 3 Historique, 5 et 9 Classe An-Nour, 8 et 12 Accueil au téléphone, 11 Accueil sur
  grand écran, 14 la tablette en portrait rétrécie (le défaut signalé).

## 1. Navigation

### Famille titulaire

Trois destinations : **Accueil · Famille · Compte**, comme sur les maquettes du directeur (images 1, 3,
8, 11).

| Destination | Ce qu'on y fait | Niveau 2 |
| :--- | :--- | :--- |
| Accueil | Voir la prochaine séance du profil choisi, rejoindre, faire ce qui est à faire | Classe, Historique, suivi d'une demande, séance |
| Famille | Voir tous les profils, en ajouter, régler l'appareil familial | Fiche enfant (identité, paramètres, appareils) |
| Compte | Paiements, préférences, sécurité, aide | Chaque section |

- **La barre garde sa place actuelle** : barre du bas sous 600, rail de 80 à partir de 600, barre
  latérale de 256 avec le mot « Rewayah » à partir de 1200, repliable, Compte en pied de colonne. Ce sont
  les valeurs de `lib/core/widgets/nav_shell.dart` et de `app_gabarit.dart`. Rien n'y bouge.
- **Historique sort de la barre** (aujourd'hui : Accueil · Foyer · Historique · Compte). Source : ses
  images 1, 3, 8 et 11 n'ont que trois onglets, et sur l'image 3 la page Historique s'affiche avec
  l'onglet Accueil actif. Historique devient un niveau 2 sous Accueil (« Voir l'historique »).
- **Messages reste où il est** : on y entre depuis la Classe (« Écrire à Sayyida Amina ») et depuis
  Compte (« Écrire à la direction »). Pas d'onglet.
- **« Famille »** remplace « Foyer » dans la barre : ses images 1, 8, 11.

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

De gauche à droite : le titre de la page, puis les actions d'en-tête **à leur place actuelle** (au bord de
fin, dans cet ordre : bascule clair ou sombre à partir de 600, loupe, cloche), comme les pose
`ActionsEnteteCoquille` dans `lib/core/router/app_router.dart`. La loupe reste une icône : elle ne devient
pas un champ.

- **Niveau 2** : une flèche de retour au téléphone, un fil d'Ariane au-dessus du titre sur grand écran ; le
  titre devient celui de l'objet (« Mariam », « Classe An-Nour »), comme sur ses images 2 et 5.

### La règle du signal (le halo)

Le directeur a relevé deux défauts : le halo du cercle de profil annonce une notification mais ne mène
nulle part, et l'anneau passe sur l'icône.

1. **Un signal mène toujours à ce qu'il signale.** Toucher un compteur ouvre la liste de ce qu'il
   compte.
2. **Les notifications n'ont qu'une place : la cloche.** Le cercle Compte ne porte ni halo ni point.
3. **Un compteur ne compte qu'une chose** : celui de la cloche, les notifications non lues.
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
| **R8. Le détail est à un toucher.** | Finances et Bibliothèque gardent leur ligne d'accès sur l'Accueil, à leur place actuelle ; le détail s'ouvre derrière. |
| **R9. Un seul bouton plein par écran.** | Les autres actions sont en ton sur ton ou en lien. |
| **R10. À l'enfant, jamais d'argent ni de pile.** | Son accueil ne porte que sa séance, son travail, et « Ton tuteur peut gérer l'accès » si la classe est fermée. |

## 4. Hiérarchie de chaque écran

L'ordre donné est l'ordre de lecture au téléphone, tel qu'il est dessiné dans les maquettes. À partir de
840, les blocs marqués [droite] passent dans la colonne de droite.

**Accueil famille.** L'ordre de l'écran actuel, qui est aussi celui de l'image 11. 1. Rangée des profils.
2. Carte de la situation du profil choisi (identité, date, heures, décompte, bouton). 3. Ligne
« Bibliothèque », sous la carte de la classe. 4. [droite] « À faire ». 5. [droite] « Avant le prochain
cours ». 6. « Dernière séance ». 7. « Finances de Mariam ». Sur grand écran, 6 et 7 sont côte à côte sous
les deux colonnes.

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

| Largeur | Navigation (inchangée) | Composition |
| :--- | :--- | :--- |
| **412** (téléphone) | Barre du bas, trois destinations ; ombre légère vers le haut | Une colonne ; cartes sur toute la largeur moins 16 de marge |
| **600 à 839** (tablette en portrait, 820) | Rail de 80, icône et mot | Une colonne pleine largeur ; « Dernière séance » et « Finances » côte à côte |
| **840 à 1199** (tablette en paysage) | Rail de 80 | Deux colonnes : principale souple, droite de 320 (image 11) |
| **1200 et plus** (1280, 1440) | Barre latérale de 256, logo, repliable ; Compte en pied | Deux colonnes : principale souple, droite de 360 ; contenu plafonné à 1136 |

Règles :

- **La tablette en portrait a sa propre composition.** Ce n'est ni le téléphone élargi ni le paysage
  rétréci : la colonne de droite passe sous la carte principale et ses cartes se rangent par deux.
- **Aucune carte de texte étirée.** Sur grand écran, « Dernière séance » et « Finances » se partagent la
  largeur au lieu de s'étirer chacune ; les listes longues deviennent des tables.
- **Jamais une colonne de téléphone étirée à l'ordinateur.** À 1280 et 1440, l'espace gagné sert à
  montrer la colonne de droite en même temps que la principale, pas à élargir les cartes.
- **La page défile, pas un cadre.** Une seule barre de défilement par écran.
- **La barre du bas** porte une ombre légère vers le haut, pour se détacher du contenu qui passe dessous
  (remarque du directeur sur le PDF). C'est la seule ombre des maquettes.

## 6. Lectures serveur groupées (consigne 29 : performance d'abord)

Une lecture par écran, jamais une par élément. Chaque écran s'ouvre avec un seul appel qui rend tout ce
qu'il affiche ; changer de profil sur l'Accueil ne relance rien, car la lecture porte déjà tous les
profils. Les noms sont des propositions, aucune de ces fonctions n'existe.

| Écran | Lecture unique attendue | Elle rend |
| :--- | :--- | :--- |
| Accueil famille | `accueil_famille` | Pour chaque profil : identité, drapeaux, état court, situation (séance, salle, demande), enseignant, travail à préparer, dernière séance ; pour le foyer : la pile « À faire » triée, le compteur de la cloche |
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

1. La même barre, à sa place actuelle : destinations du métier, puis Compte en dernier (en pied sur
   grand écran).
2. Le même en-tête, à sa place actuelle : titre, puis bascule du thème, loupe, cloche ; la cloche seule
   porte les notifications.
3. La même première carte : « ce qui vient maintenant » (la séance), avec le temporaire dedans.
4. La même pile « À faire », triée par gravité, un bouton par ligne.
5. Les mêmes seuils et la même colonne (80, puis 256), la même colonne de droite (320, puis 360).
6. Le même avatar : anneau dehors, drapeaux en bas à gauche, point d'état en bas à droite.

D1 n'a pas lu le travail de D2 : cette liste est une offre, pas un accord.

## 8. Méthodes citées et leur statut

| Méthode | Ce qu'elle justifie ici | Statut |
| :--- | :--- | :--- |
| Material 3, barre de navigation (trois à cinq destinations de même rang) | Trois destinations, Historique hors de la barre | Relu aujourd'hui sur le site de Material |
| Material 3, volet d'appui (supporting pane) | Colonne principale et colonne de droite à l'ordinateur | Relu aujourd'hui |
| Material 3, classes de largeur et rail de navigation | Seuils 600, 840, 1200 ; rail puis rail étendu | Cité d'après `docs/current/DEFINITION-PAGE-ORDINATEUR-2026-11-06.md`, non relu aujourd'hui |
| Apple, Human Interface Guidelines (barre d'onglets, mise en page adaptative) | Barre du bas attachée, compositions propres à la tablette | De mémoire, non relu aujourd'hui |
| Nielsen Norman Group, divulgation progressive | Trois lignes dans la pile puis « Voir tout » ; le détail à un toucher | De mémoire ; la recherche d'aujourd'hui n'a rien rendu |
| Loi de Hick | Un seul bouton plein, peu de choix sur l'Accueil | De mémoire |
| Loi de Fitts | Bouton principal large, en bas de la carte, à portée de pouce | De mémoire |
| Lois de la Gestalt (proximité, région commune) | Le temporaire dans la carte de la séance ; une file unique | De mémoire |
| WCAG 2.2 (contraste, taille des cibles) | Cibles de 48 points, contraste du texte | De mémoire ; contrastes non mesurés à l'outil |
| Décisions du dépôt : `DECISION-DEFILEMENT-2026-11-01`, `DECISION-LISTES-2026-10-23`, `DESIGN-GOV-2026-09-26` | Une barre de défilement, tables à l'ordinateur, jetons du thème | Lues dans le dépôt |

## 9. Ce qui bouge par rapport à l'application actuelle

Règle (directeur, 03/12 à 21 h 25) : un déplacement a une source, sinon l'élément reste à sa place. La
source est une de ses images, ou sa phrase mot pour mot. Les phrases que je n'ai que par le mandat du
pilote sont marquées « rapportée ».

### Ce qui bouge, avec sa source

| Élément | Emplacement actuel (code de `lib/`) → emplacement dans la maquette | Source |
| :--- | :--- | :--- |
| Onglet « Historique » | Troisième onglet de la barre (`destinationsPour`, `nav_shell.dart`) → niveau 2 sous Accueil, lien « Voir l'historique » de « Dernière séance » | Images 1, 3, 8, 11 : trois onglets ; image 3 : la page Historique avec l'onglet Accueil actif |
| Nom de l'onglet « Foyer » | « Foyer » → « Famille » (même place) | Images 1, 8, 11 |
| Barre du bas au téléphone | Barre flottante (`_BarreFlottante`) → barre posée en bas, avec une ombre légère | Images 1, 3, 8, 12 ; remarque du PDF, rapportée : la barre du bas a besoin d'une petite ombre |
| Halo du cercle Compte | Halo de notification sur le cercle Compte (`EtatHaloCompte`) → retiré ; les notifications ne sont que dans la cloche | Remarque du PDF, rapportée : le halo du profil annonce une notification et ne mène nulle part, l'anneau passe sur l'icône |
| Alerte « Aucun appareil prêt » et les autres demandes de geste | Bandeau en pleine largeur au-dessus des cartes, et cartes empilées avant la grille (`CarteSuiviAttente`, `CarteDemandePresentation`, `InviteConsentementObservation`, `LigneWhatsappFamille`) → une seule pile « À faire » : sous la carte de la séance au téléphone, en tête de la colonne de droite sur grand écran | Images 8 et 12 (l'alerte sous la carte), image 11 (l'alerte en tête de la colonne de droite) ; « tout est éparpillé » ; demande rapportée : classer le temporaire, l'occasionnel et le permanent, l'important d'abord |
| Pays d'origine manquant | Nulle part → une ligne de la pile « À faire » | Précision du directeur du 03/12 à 21 h 05, rapportée : le pays d'origine est obligatoire, on le demande dans la pile des choses à faire, sans bloquer l'accueil |
| Drapeaux | Nulle part chez la famille → une ou deux pastilles en bas à gauche de chaque avatar | « Chacun doit avoir son drapeau affiché à côté de lui dans toute l'app. » |
| Demande de classe d'un profil sans classe | Carte à part au-dessus de la grille (`CarteSuiviAttente`) → à la place de la carte de la séance de ce profil | « tout est éparpillé ». **Source faible** : aucune image ne montre ce cas. À confirmer par le directeur ; sinon la carte revient au-dessus |
| Tablette en portrait | Même grille que le paysage, rétrécie → une colonne pleine largeur, deux cartes côte à côte en bas | Image 14 et remarque du PDF, rapportée : la tablette en portrait est trop étroite, c'est un paysage rétréci |
| « Dernière séance » et « Finances » sur grand écran | Chacune sur toute la largeur → côte à côte, même rang, même ordre | Règle du directeur : jamais une carte de téléphone étirée sur toute la largeur. L'ordre et la place ne changent pas, seule la largeur |
| Anneau de sélection d'un profil | Sur le bord de la photo → à l'extérieur, avec un espace | Remarque du PDF, rapportée : l'anneau passe sur l'icône |

### Ce qui est revenu à sa place (retiré des maquettes le 03/12 au soir)

| Élément | Ce que j'avais dessiné | Place actuelle, rétablie |
| :--- | :--- | :--- |
| Actions d'en-tête sur ordinateur | Un champ de recherche large, plus de bascule du thème | Bascule clair ou sombre, loupe en icône, cloche, au bord de fin (`ActionsEnteteCoquille`) |
| Colonne de navigation | Rail de 88, barre de 240 | Rail de 80, barre de 256 (`AppGabarit`) ; Compte en pied |
| Onglet « Messages » | Quatrième onglet | Aucun onglet ; entrée depuis la Classe et depuis Compte |
| Ligne « Bibliothèque » | Retirée de l'Accueil, déplacée dans la Classe | Sur l'Accueil, sous la carte de la classe (`LigneBibliothequeClasse`) |
| Carte « Finances » | Retirée de l'Accueil, déplacée dans Compte | Sur l'Accueil, après « Dernière séance » (`CarteAccesFinance`) |
| Ligne WhatsApp | Déplacée dans l'Aide | Sur l'Accueil, pour les comptes sans numéro seulement (`LigneWhatsappFamille`) ; non dessinée, car le compte de la maquette a déjà donné son numéro |
| « Dernière séance » | Dans la colonne principale, à côté de la colonne de droite | Sous les deux colonnes, comme aujourd'hui et comme l'image 11 |

## 10. Propositions non dessinées

Elles n'ont pas de source : elles ne sont dans aucune maquette. Le directeur peut en retenir une par une
décision datée.

1. Un onglet « Messages », pour qu'un message non lu ait une place fixe.
2. Un champ de recherche large dans l'en-tête sur ordinateur.
3. Bibliothèque seulement dans la Classe, Finances seulement dans Compte, pour alléger l'Accueil. À noter :
   ses images 8, 11 et 12 ne montrent ni Bibliothèque ni Finances sur l'Accueil, mais il n'a pas dit de
   les retirer.
4. Praxis dans l'état « aucun enfant » (retiré des maquettes).
