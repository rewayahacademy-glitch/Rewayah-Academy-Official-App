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
