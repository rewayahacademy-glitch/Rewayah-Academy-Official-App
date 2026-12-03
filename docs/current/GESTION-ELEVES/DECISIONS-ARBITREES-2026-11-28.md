# GESTION DES ÉLÈVES : décisions arbitrées (28/11/2026, 23 h 30 UTC)

**Autorité.** Le directeur, le 28/11/2026 : « pour la partie qui attend mes décisions, je te laisse arbitrer et
fais attention pour ne pas tromper » ; « je te donne toutes les autorisations […] aucune limitation » ; « pour le
moteur pédagogique je te donne toutes les autorisations de le mener à bien pour qu'on commence les inscriptions pour
de vrai dès demain soir ». Le pilote arbitre ici par délégation. Chaque décision reste modifiable par le directeur ;
une décision modifiée se réécrit ici avec sa date.

Source des questions : `ETUDE-DOMAINE.md` §11. Toutes les recommandations du §11 sont retenues, avec les ajouts
ci-dessous, tirés des 14 commentaires du directeur sur la page de l'étude (28/11, 22 h 53 à 23 h 22 UTC).

## Règles générales

- **G1. Aucune donnée existante n'est supprimée** (directeur : « la plupart sont des élèves réels »). Migrations
  additives ; toute correction garde l'historique ; rien n'est effacé sauf l'effacement légal déjà en place.
- **G2. « Direction » = le super administrateur et ses collaborateurs.** Partout où l'étude écrit « direction », le
  geste est permis à toute personne qui a la capacité du geste. Le super administrateur a toutes les capacités.
- **G3. Les pages remplacées sont supprimées** (directeur : « penser à supprimer les pages qu'on va remplacer ») :
  le lot qui livre une page redirige l'ancienne adresse et supprime l'ancien fichier, avec la liste dans sa PR.
- **G4. Chaque geste de la direction est appelable par un agent IA** (directeur : « penser aux endpoints pour un MCP
  IA ») : une fonction serveur, une capacité, un motif, une clé d'idempotence, une réponse uniforme, une ligne dans le
  catalogue des gestes (voir `CONTRAT-V1.md`).

## Famille (F)

- F1. La famille porte le contact, la décision et le paiement ; l'élève porte la classe. **Ajout : la photo d'un
  élève enfant est obligatoire pour le placer dans une classe** (prérequis serveur au placement, pas à l'acceptation).
- F2. Le second adulte peut payer et écrire ; il ne décide pas (pause, retrait d'un enfant, changement de titulaire).
- F3. Un enfant, un foyer ; les parents séparés ne sont pas modélisés maintenant (limite écrite).
- F4. Le changement de titulaire est un geste de la direction, vérifié, journalisé, les deux adultes prévenus.
- **F5. Arborescence visible** (directeur : « une arborescence visuelle qui permet de visualiser les liens entre
  tuteur et enfants ») : la page Famille montre l'arbre titulaire, second adulte, enfants, adulte qui apprend.

## Corrections de comptes (K), demande du directeur du 28/11

Des personnes se trompent à l'inscription (une sœur inscrite comme élève au lieu de tutrice ; un adulte à la fois
tuteur et « enfant » ; un compte de tuteur portant le nom de l'enfant). La direction doit corriger **côté serveur**,
et la personne voit la correction de son côté.

- K1. Changer un élève adulte en tuteur (le compte garde son matricule ; son profil d'élève est retiré, daté, motivé ;
  il devient titulaire de sa famille ; la direction peut ensuite ajouter l'enfant à cette famille).
- K2. Retirer le profil d'élève d'une personne et garder son compte adulte (sorti des classes, plus aucune facture
  future, historique gardé).
- K3. Corriger l'identité d'un compte (prénom, nom, genre, année de naissance), tuteur compris.
- K4. Ajouter un enfant à une famille depuis la console, et rattacher un profil d'enfant à la bonne famille.
- K5. Changer le type mineur ou adulte (direction seule, preuve, journal).
- K6. Fusionner deux comptes en double : vague 2.
- Toutes : capacité « Corriger les comptes », motif obligatoire, journal, notification à la personne, idempotence,
  relecture Fable avant fusion.

## Argent (A)

A1 à A10 du §11 retenus. **Ajout A11** (directeur : « un élève n'arrive pas à payer plus d'un mois […] il faut
permettre à quelqu'un de payer plusieurs mois y compris sa dette ») : une famille endettée peut régler sa dette et
plusieurs mois dans le même paiement ; la cause exacte du blocage est diagnostiquée d'abord (lot PAIEMENT-CORRECTIF).
La paie des enseignants n'est pas touchée (A9 = l'état actuel ; alerte `REGLES-NOUVELLES.md` respectée).

## Vie de l'élève (V)

V1 à V8 du §11 retenus, avec :
- **V3 amendé** : l'évaluation est faite par un enseignant ou par la direction ; les collaborateurs peuvent la
  déléguer à un ou plusieurs enseignants. **Évaluer = placer l'élève dans un groupe d'évaluation** : une classe de
  type « évaluation », avec sa visio, ses outils et ses évaluateurs (enseignants ou membres de l'équipe).
- **V9. Résultats** : une évaluation produit un résultat écrit (étape d'entrée, niveau, orientation vers une classe),
  visible de la famille ; les attestations et certificats suivent en vague 2.
- **V10. Vacances** (commentaire du directeur sur la phase) : une pause pour vacances s'affiche « En vacances » ;
  les vacances de l'académie restent la fermeture du calendrier.
- **V11. Mixité des enfants** (directeur : « on peut le permettre avec un réglage désactivé par défaut ») : réglage
  « classes mixtes pour les enfants », éteint par défaut, activable par le super administrateur. Adultes : inchangé.

## Console (C)

- C1 amendé (directeur : « en cas de litige on peut retrouver dans les archives ») : les échanges enseignant-famille
  sont archivés ; la direction en voit la date et le nombre, et les lit sur litige ou signalement (lecture tracée).
- **C1 bis. Protection contre le détournement d'élèves** (directeur : empêcher l'échange de numéros entre enseignants
  ou membres de la direction et les familles, « à consommer avec modération ») : le serveur repère dans les messages
  entre enseignant ou collaborateur et famille ou élève les numéros de téléphone, adresses e-mail, liens et pseudos de
  messageries externes ; il les masque, prévient l'expéditeur une fois, et signale à la direction. Le super
  administrateur n'est pas filtré. Aucun blocage automatique de compte.
- C2. Un signalement pour la sécurité de l'enfant n'est jamais notifié à la famille.
- C3. Notes internes : direction seulement, jamais d'information médicale, effacées avec le compte.
- C4. Barre latérale du §9 retenue.
- C5. Droits de l'équipe : voir les dossiers, décider les inscriptions et les placements ; l'argent, la radiation, le
  remboursement, le changement de titulaire et la correction des comptes restent au super administrateur **par
  défaut**, et il peut les déléguer un par un. **Le catalogue des capacités est classé par rubrique et détaillé** ;
  l'invitation d'un collaborateur doit marcher (elle ne marche pas aujourd'hui : lot ÉQUIPE).
- C6. Deux décisions en même temps : la première gagne, la seconde voit qui a décidé et quand.
- **C7. Signalements** : ceux de l'enseignant, de la famille et de l'élève adulte apparaissent sur le dossier de
  l'élève et dans le dossier de l'enseignant, visibles par la direction.
- **C8. Notifications des responsables** (« quand, comment, à qui ») : réglage par type d'événement. Par défaut : le
  responsable du dossier ; s'il n'y en a pas, tous ceux qui ont la capacité ; le super administrateur en copie pour
  l'argent, la radiation et la sécurité de l'enfant.
- **C9. Le formulaire qui écrit à une famille dit « e-mail »** (directeur : « qui ne dit pas e-mail, je pensais que
  c'était une communication interne »).

## Moteurs (M), sans IA

- M1. Classes conseillées pour un élève, enseignants conseillés pour une classe : un moteur à règles et à scores,
  explicable, qui range tout et n'écarte rien de valide ; les incompatibilités dures (genre, âge, fratrie, place,
  horaire impossible) sont montrées comme telles, jamais cachées. Conçu par Fable (`MOTEURS.md`).
- M2. Regroupement des profils qui se ressemblent pour agir en groupe (message, placer dans une classe, évaluer) :
  même moteur de similarité, sélection groupée côté serveur.

- **M3. Questions ouvertes de `MOTEURS.md` §0, arbitrées le 29/11 à 0 h 10 UTC** : la plage de nuit, le blocage à partir
  de deux tranches d'âge d'écart et la langue de cours en « réserve » (choisissable mais jamais « conseillée ») plutôt
  qu'en blocage sont retenus comme valeurs de départ, toutes réglables dans `app_config`. « Connaît déjà la classe »
  en remplacement reste à poids 0. Les portes d'écriture (`ajouter_eleve_groupe` : genre et public d'un compte élève,
  photo, mixité ; transfert et fusion : fratrie) sont alignées sur les contraintes dures du moteur par le lot
  V1-S-PLACEMENT.

## Ce qui ne change pas

Le plan Boucle 1 n'est pas clos ; la demande du directeur du 28/11 prévaut sur sa règle « aucune nouvelle règle ».
`REPRISE-PROGRAMME-PEDAGOGIQUE.md` : le directeur autorise le moteur pédagogique ; on reprend les branches existantes
avant d'écrire du neuf.

## Évaluation (E), arbitrées le 29/11 à 0 h 50 UTC par délégation

Source : `EVALUATION.md` §6 (Fable, 893 lignes). Le pilote retient les recommandations, avec ces précisions.

- **E1 (D1)** : une classe d'évaluation n'est pas une ligne de `groupes`. C'est un objet à part (`classes_evaluation`),
  qui a ce que le directeur demande pour V3 : sa visio (la même salle), ses outils, ses évaluateurs. Raison
  prouvée en production : `groupes` imposerait « une seule classe active », déclencherait le premier paiement, et
  toucherait 10 déclencheurs et 190 lectures. Pour la famille et la direction, l'écran dit « classe d'évaluation ».
- **E2 (D2)** : un collaborateur confie une évaluation à un enseignant en le désignant sur une classe d'évaluation ;
  l'enseignant n'évalue que ces élèves-là.
- **E3 (D3)** : aucune paie ni facture automatique pour une séance d'évaluation en vague 2 ; le nombre de séances
  menées par personne est lisible. La paie des enseignants n'est pas touchée (alerte `REGLES-NOUVELLES.md`).
  **À trancher par le directeur** avant tout paiement d'un évaluateur.
- **E4 (D4)** : un élève suspendu pour impayé ne passe pas d'évaluation (règle de la salle inchangée).
- **E5 (D5)** : l'étape d'entrée posée par un évaluateur attend une confirmation de la direction (un toucher).
- **E6 (D6)** : examen par un autre que l'enseignant de la classe, avec deuxième regard, réglages allumés. **Limite
  dite au directeur** : l'équipe n'a aucun collaborateur le 29/11 ; aucun examen ne peut se tenir tant que personne
  d'autre n'est désigné, et l'écran le dit. L'entretien d'entrée n'est pas concerné.
- **E7 (D7)** : les listes `EV-NNNN` (12/10) ne sont pas employées ; leur retrait attend la confirmation du directeur
  (elles ne gênent rien, aucun écran ne les montre).
- **E8 (D8)** : les pages Diagnostics et Progression restent en vague 2 (correction manuelle), puis se fondent dans
  le dossier de l'élève au ménage.
- **E9 (D9)** : attestation en image seulement en vague 2 ; le PDF demande le paquet `pdf` dans `pubspec.yaml`, que
  les agents ne touchent pas : à faire sur ordre du directeur.
- **E10 (D10)** : texte de l'attestation et signataire : **au directeur** ; rien n'est émis avant (réglage éteint).
- **E11 (D11)** : attestation d'inscription : plus tard, sur demande réelle.
- **E12 (D12)** : le deuxième regard paraît sous « Administration Rewayah » en vague 2.
- **E13 (D13)** : l'orientation après les bases attend la validation du programme d'après les bases.
- **E14 (D14)** : pas d'observation du tuteur en vague 2.
- **Écart corrigé** : la capacité d'évaluation est `evaluation.organiser` (contrat), pas `eleves.evaluer` (`MOTEURS.md` §7.2).
- **Ce que cela veut dire pour demain soir** : l'évaluation n'est pas nécessaire pour inscrire ; un élève accepté se
  place avec son niveau déclaré. Le plus court chemin utile (EV-S0, EV-S1, EV-S2, EV-E1, EV-E2) suit la vague 1.

## Placement, arbitré le 29/11 à 1 h 05 UTC après la relecture Fable de #734

- **F1 bis.** La photo obligatoire pour placer un enfant (F1, demande du directeur) devient un réglage
  `placement.photo_enfant_obligatoire`, **allumé par défaut**. Raison, dite au directeur : le 29/11, 13 enfants sur 13
  n'ont pas de photo, dont 10 acceptés qui attendent une classe, et seul le tuteur peut la déposer ; la règle bloque
  donc tout placement d'enfant tant que les familles n'ont pas déposé la photo. Le réglage permet au super
  administrateur de la suspendre sans nouveau code (interrupteur ajouté à côté de la mixité des enfants : la première
  version ne l'avait pas, corrigé après la seconde relecture). L'écran dit pourquoi (refus `photo_manquante`).
- **M4.** Les portes d'écriture suivent le moteur (`MOTEURS.md` D3, D4) là où le contrat §3.3 l'oubliait : on ne
  place personne dans une classe dont le genre n'est pas réglé (décision du directeur du 29/10, Q1) ; une classe
  d'enfants mixte refuse tant que `classes.mixite_enfants` est éteint. **Correction du 29/11, 1 h 35 UTC : la phrase
  « aucune classe de production n'est dans ce cas » était fausse** (seconde relecture Fable, lecture de la production) :
  sur 23 classes actives, 15 ont un genre « à régler » (8 d'adultes, 7 d'enfants, toutes avec enseignant, aucun
  membre) et 1 classe d'enfants est mixte. À l'installation, ces 16 classes refusent tout nouvel élève tant que la
  direction n'a pas réglé leur genre (réglages de la classe, `regler_genre_classe_admin`, déjà en place) ; il reste
  ouvertes 5 classes d'adultes mixtes et 2 classes de garçons. Dit au directeur, qui peut choisir de limiter la règle
  aux enfants.
- **M5.** Les anciennes portes `ajouter_eleve_groupe` et `retirer_eleve_groupe` ne sont plus appelables par
  `service_role` (un agent IA passe par les gestes du catalogue) et prennent leurs verrous (fratrie).

## Protection des messages, arbitré le 29/11 à 3 h 15 UTC après la relecture Fable de #730

- **C1 ter.** La migration ANTIFUITE n'est pas installée tant que ses motifs altèrent des messages normaux. Fable a
  trouvé, en essayant de vraies phrases, des masquages à tort : années scolaires (« 2026-2027 »), listes de pages ou de
  versets (« versets 255 256 257 258 »), numéros de facture, phrases anglaises (« I was at school. Me and my son »),
  points collés (« madame.me voici »), « @Prénom ». Correctif en cours (lot ANTIFUITE-CORRECTIF) ; chaque phrase devient
  un cas de test. L'écran affichera « Coordonnées masquées » (traduit) au lieu du signe brut.
- **C1 quater.** Le filtre s'applique dans les deux sens des fils enseignant ou collaborateur ↔ famille ou élève (la
  famille qui donne son numéro à l'enseignant est masquée aussi), selon la lettre de C1 bis (« empêcher l'échange de
  numéros entre enseignants […] et les familles »). Le super administrateur et les fils famille ↔ direction ne sont
  jamais filtrés. Modifiable par le directeur.

## Arbitrages du 29/11 à 3 h 35 UTC (directeur : « Il n'y a rien qui est bloqué par ma réponse. Je t'ai dit de choisir. »)

- **M4 bis (remplace l'attente de réponse sur M4).** Une classe vide dont le genre n'est pas réglé (« indéterminé »,
  non mixte) reçoit son genre du **premier élève placé** : le placement règle le genre de la classe dans la même
  transaction (hommes ou femmes pour les adultes, garçons ou filles pour les enfants), l'écrit au journal et le dit à
  l'écran. Ensuite la règle de genre s'applique normalement : personne d'autre genre n'y entre. Une classe non vide
  dont le genre n'est pas réglé reste fermée (aucune ne l'est le 29/11). Raison : la décision du 29/10 (« tant que la
  direction n'a pas choisi, on n'y ajoute personne ») est tenue, puisque placer est un geste de la direction ; et les
  16 classes concernées ne bloquent plus personne. Le moteur montre ces classes « possibles » avec la raison « le
  premier élève fixe le genre ». La classe d'enfants mixte reste fermée tant que la mixité des enfants est éteinte.
- **F1 ter.** La photo obligatoire pour placer un enfant reste **allumée** (demande du directeur) ; le réglage
  « Photo obligatoire pour placer un enfant » (Configuration > Fonctionnalités) permet de la suspendre.
- **G3 bis (directeur : « pourquoi vous créez une surcouche ? »).** Une refonte remplace la page elle-même : le lot qui
  livre une nouvelle page **supprime l'ancienne dans la même PR** et redirige son adresse ; plus aucun lien provisoire
  vers une ancienne page. Un inventaire de toutes les pages en double de la console est lancé (V1-MENAGE élargi).
- **V12. Classes vitrines (directeur, 29/11 : « ce qu'on doit faire en premier sans l'oublier, c'est les classes
  vitrines »).** Les familles choisissent elles-mêmes leur classe selon leur créneau ; le moteur de suggestion est le
  même, réutilisé côté famille (sans jamais montrer d'autres enfants ni de données d'autres familles). Étude lancée,
  lot V2-VITRINE ; le placement en un clic par la direction est gardé et perfectionné.

## Vitrine (V12), arbitrée le 29/11 à 3 h 45 UTC

Les recommandations VT-1 à VT-14 de `VITRINE.md` sont retenues : la famille choisit un créneau et demande, la
direction place d'un clic (placement direct par la famille : réglage éteint) ; une carte est un créneau, jamais une
classe ni un nombre ; la famille ne voit que ce qui lui convient (contraintes dures cachées, sans motif) ; la page
existante du parcours des offres est remplacée, pas recouverte ; le rang de la carte choisie est journalisé pour
mesurer la pertinence. Précision : un candidat pas encore accepté continue de choisir un créneau dans sa demande
(offres compatibles) ; la vitrine rangée par le moteur s'ouvre à l'élève accepté sans classe. Lots VT-S1, VT-F, VT-D,
après l'installation des moteurs et du placement.

## Noms (N), arbitrés le 29/11 à 4 h 30 UTC

Le directeur, le 29/11 : « doter le système des filtres qui détectent les noms de famille en double ». Puis :
« Assumer automatiquement que les enfants sont les fils du tuteur est une erreur […]. Un tuteur peut inscrire des
proches, des nièces, des cousins qui sont sous sa responsabilité mais pas forcément le même nom de famille. » Et :
« à toi de tout faire pour ne pas que je sois obligé d'intervenir. »

Constat en production (lecture seule) : le nom répété (« X X ») est déjà dans le compte du titulaire et dans sa
demande ; ses enfants en héritent parce que le système leur donne le nom du titulaire (`mes_apprenants_demande`,
`creerProfilsDemande`). Cause exacte du doublement chez le titulaire : à prouver par le lot V1-NOMS-DOUBLES.

- **N1. Le nom de l'enfant n'est jamais supposé.** Pour chaque enfant, l'inscription demande son nom de famille
  (« Le même nom que vous : X » ou « Un autre nom », rien de précoché) et le lien avec le titulaire (parent,
  grand-parent, oncle ou tante, frère ou sœur, autre proche dont il a la charge, « Autre »). Le lien sert à l'arbre
  de la famille et au dossier.
- **N2. Aucune correction automatique d'un nom.** Des noms répétés sont réels (« Mohamed Mohamed »). Le système
  détecte (mot répété dans le nom, nom dans le prénom, mot répété dans le prénom, nom supposé), pose la question à
  la saisie, et liste pour la direction les noms à vérifier ; la correction passe par un geste avec motif,
  journalisé.
- **N3. Demandes anciennes.** Un enfant créé avec le nom du titulaire sans confirmation porte le motif « nom
  supposé » jusqu'à ce que la direction le confirme ou le corrige. La migration ne modifie aucune donnée existante.
- **N4. Les trois profils de production au nom répété** sont corrigés par le geste, par la direction, une fois le
  lot installé. Le pilote prépare la correction, le directeur la valide d'un geste.

## Composition de la famille (K7), arbitrée le 29/11 à 14 h UTC

Directeur (29/11, capture d'une famille) : une titulaire voulait être tutrice seulement et apparaît « Apprend aussi » ;
« le système ne permet pas de changer son statut. Il faut ajouter cette fonction […] et vois ce qui manque pour que la
direction puisse bien tout gérer. Et attention au bricolage par-ci par-là. »

Constat (lecture seule) : la titulaire a touché « Je suivrai aussi des cours » à l'inscription et a répondu à ses
propres questions. Le serveur sait déjà retirer ce profil (K2 accepte son cas) ; l'écran ne l'offre que dans le dossier
d'élève, sous « Corriger le compte », et l'arbre montre son profil d'élève comme une seconde personne sans nom.
Sept titulaires ont un profil d'élève (cinq avec des enfants, deux dans une classe).

- **K7. Une personne, une carte.** Dans l'arbre, le profil d'élève d'un adulte se lit dans la carte de cet adulte ;
  aucune carte sans nom.
- **K8. Les gestes de comptes se font depuis la page Famille**, sur la carte de la personne, et depuis le dossier
  d'élève, par la même feuille (champs, aperçu, motif, confirmation). Seuls les gestes qui s'appliquent à la personne
  sont proposés ; le serveur fournit l'état qui permet de les choisir (rôle, profil d'élève retiré).
- **K9. Un adulte de la famille peut devenir élève par la direction** (inverse de K2), sauf s'il a un profil retiré :
  on le rétablit alors, jamais deux gestes pour la même chose.
- **K10. L'inscription dit sans ambiguïté qu'un adulte qui s'ajoute devient lui-même élève**, et le lui redit avant
  l'envoi, avec un retour en arrière.
- Restent hors de ces lots, déjà décidés : F4 (changer de titulaire) et K6 (fusionner deux comptes, vague 2).
- **K11. Profil en double** (directeur, 29/11 : « je dois pouvoir supprimer l'un de ses profils […] garder un seul
  profil pour l'enfant »), arbitré le 29/11 à 14 h 30 UTC. Un profil en double n'est pas une personne : le geste
  « Profil en double » retire le double au profit d'un profil gardé de la même famille ; le double quitte ses classes,
  ses factures non financées sont annulées, **celle du mois courant comprise** (motif `profil_double`), son historique
  de séances reste où il est (rien sur la paie), rien n'est anonymisé, et le geste se défait. S'il porte de l'argent
  (facture financée, paiement, portefeuille, bourse) ou un historique pédagogique, le geste est refusé : ce cas attend
  la vraie fusion (K6, vague 2). « Supprimer ce compte » n'est pas le bon geste pour un double : il n'annule aucune
  facture et anonymise après 30 jours.
  **Précisé le 29/11 à 15 h UTC après relecture :** une facture non financée du double pour un mois M n'est annulée
  que si le profil gardé a une facture non annulée pour ce même mois (double facturation), ou si M est un mois à venir ;
  sinon le geste est refusé (une vraie dette ne disparaît jamais). Le double est toujours un profil de rôle élève, jamais
  un compte de la direction, un tuteur ou l'auteur du geste ; un paiement en cours sur lui bloque le geste. La remise
  de fratrie n'est pas recalculée : l'aperçu le dit.
  **Précisé le 29/11 à 17 h 45 UTC (essai du directeur, famille au profil enfant en double) :** une bourse active du
  double ne bloque pas le geste si le profil gardé porte une bourse active de même nature, couvrant au moins les mêmes
  mois, d'un taux au moins égal (ou du même montant) ; le geste ferme alors la bourse du double, l'inverse la rouvre.
  Sinon, refus « bourse à reporter » : la direction reporte d'abord la bourse sur le profil gardé.

## Garde-fou et vitrine, 29/11 à 19 h UTC

- **Directeur : « oui, retire parcours_offres du garde-fou. »** Le garde-fou principal (`garde.py`) ne protège déjà plus
  `lib/features/parcours_offres` ; seuls `zones_apres.sh` (qui bloque après chaque commande) et le rappel de
  `demarrage.sh` le citent encore. Le pilote a tenté la modification : le garde-fou la refuse, il refuse toute écriture
  dans `.claude/hooks`, quel que soit l'ordre. Le pilote ne le contourne pas ; le directeur fait la modification d'une
  ligne lui-même (instructions données dans la conversation), puis VT-F reprend.
- **Classes et vitrine** : le directeur demande une étude « optimale », qui peut contredire son idée des classes
  vitrines « échantillons » ; un moteur d'offre (toutes les combinaisons possibles à partir des enseignants et des
  candidats prêts : créneau, langue, genre, tranche d'âge), le choix entre les deux langues de la famille, des cartes
  qui vendent sans tromper. Étude en cours : `docs/current/GESTION-CLASSES/`.
