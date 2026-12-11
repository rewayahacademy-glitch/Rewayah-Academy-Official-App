# Ce qui reste à faire au 1er décembre 2026 (à lire par tout agent avant de commencer)

Directeur, 01/12/2026 : « Pour tout ce qui reste à faire, il faut le mettre sur GitHub pour les prochains agents […] on n'a
plus de tokens. » Ce fichier liste, dans l'ordre, ce qui est prévu et pas fait, avec la source à lire. Un lot livré sort
d'ici le jour même (numéro de PR). Registre détaillé : `docs/current/GESTION-ELEVES/LIGNE/taches.json` (branche
`claude/student-management-redesign-c8uhaq`).

## Mise à jour du 11/12/2026 (branche `claude/vt-paiement`) : VT-PAIEMENT codé, rien installé, rien essayé

Ce qui est faux, bloqué ou non prouvé, d'abord : **rien n'est fusionné ni installé**, le directeur n'a rien essayé, aucun paiement réel. Le serveur proposait déjà un mois à une demande vivante (`rch_etat`) : la phrase « le serveur refuse toute avance sans classe » du §3 était fausse pour une demande de la vitrine. Codé : le mois payé est suivi pour la demande (`garanties_demande`, journal en ajout seul), servi à la Classe au placement, à rembourser en entier si la famille retire, si la direction ferme, si aucune Classe n'est placée avant le délai de remboursement de la politique (14 jours, arbitrage de l'agent : aucun délai écrit), ou en cas de double paiement ; le second mois est refusé ; la direction rembourse par « Rembourser » (FN-115c, règle « garantie »). **Reste** : prévenir la direction d'un remboursement dû (événement de notification à créer) ; ajouter `scenarios_vt_paiement.sql` à `ci.yml` (directeur) ; un paiement réel de bout en bout.

## Mise à jour du 11/12/2026 (branche `claude/horaires-minutes-fin`) : derniers restes des horaires à la minute codés, rien installé, rien essayé

Ce qui est faux, bloqué ou non prouvé, d'abord : **rien n'est fusionné ni installé**, le directeur n'a rien essayé. Migration
`20261211230000_horaires_minutes_fin` (après `20261211150100`) et scénario `supabase/tests/scenarios_horaires_minutes_fin.sql`
(7 cas), rejoués sur un Postgres 16 nu (la CI joue la 17). Codé : le pilotage compte libres et occupés à la minute,
`pilotage_admin_page` rend `minute`, les créneaux d'une même classe se comparent à la minute, `enseignants_pour_classe` et
`enseignants_pour_public` lisent la minute, la fiche élève de la direction affiche 18:30. **Décidé, pas un oubli** : les
disponibilités déclarées restent des heures entières. **Reste** : la lecture de la prière sur un créneau
(`priere_lecture_classe`), l'annonce de changement d'heure d'été, le déclencheur de notification sur `minute_local` seule,
`scenarios_horaires_minutes_fin` absent de la liste de `ci.yml` (le fichier est interdit à cet agent).

## Mise à jour du 11/12/2026 (branche `claude/restes-classes-horaires`) : restes R-07 et R-08 codés, rien d'installé, rien essayé

Ce qui est faux, bloqué ou non prouvé, d'abord : **rien n'est fusionné ni installé**, le directeur n'a rien essayé. Deux
migrations nouvelles (`20261211150000_restes_cl_demande_classe_sans_prof`, `20261211150100_restes_cl_horaires_minutes`),
rejouées sur un Postgres 16 nu (la CI joue la 17) avec le scénario `supabase/tests/scenarios_restes_cl.sql` (9 cas).
Codé : la notification poussée d'une seule demande ouvre la demande (R-07a) ; « attente dépassée » et le délai prévu sur la
page d'une demande (R-07b) ; `groupes_admin()` rend une classe sans enseignant (R-07c) ; « Affecter un enseignant » n'exige
plus de disponibilité déclarée, il avertit (R-07d) ; l'horaire d'une classe existante se modifie à la minute, le prédicat
d'affectation mesure à la minute, `groupes_admin_avec_minutes`, le pilotage par horaire à la minute et l'aperçu « heure de
La Mecque » à la minute (R-08). Restent : voir « CE QUI EST FAUX » en tête de la seconde migration (disponibilités
déclarées en heures entières, pilotage qui compte libres et occupés à l'heure de départ, `pilotage_admin_page` et autres
lecteurs d'affichage). Captures de démonstration : `docs/current/captures/E2E/RESTES-CL-HORAIRES/`.

## Mise à jour du 04/12/2026 (pilote) : à lire en premier

Ce qui est faux, bloqué ou non prouvé, d'abord :
- Le directeur n'a encore rien essayé lui-même en production de ce qui suit : rien n'est « fait » à son sens.
- Points 1, 2 et 5 du §1 : écrans en production depuis le 04/12 (#822, #823, voir plus bas), **pas encore essayés par
  le directeur**. Limites connues : toucher une notification poussée ouvre encore la liste et non la demande (seule la
  cloche ouvre la demande ; il faut une adresse par demande côté serveur) ; une demande à la minute (19:30) n'entre
  dans aucun regroupement tant que HORAIRES-MINUTES-CLASSES (04/12, PR #840, migration `20261210216000` à installer)
  n'est pas livré ; la page d'une demande ne dit pas « attente
  dépassée » ; la famille ne voit pas la raison d'une fermeture ; une classe sans enseignant ouverte par un lien
  direct est introuvable (`groupes_admin()` joint l'enseignant, dette CL-E3) ; « Affecter un enseignant » exige une
  disponibilité déclarée à l'horaire de la classe (règle écrite, non touchée).
- Décision attendue du directeur, facturation d'une classe créée sans enseignant : installé, aucune facture tant
  qu'elle n'a pas d'enseignant, puis facture avant le premier cours ; ses décisions A5 et A8 du 28/11 se contredisent
  (voir plus bas). À confirmer, ou « facture après la première séance » (nouveau lot).
- **Mise à jour du 04/12/2026 (soir), pilote :**
  - « Nos enseignants » LIVRÉE : #830 fusionnée et migration installée en production (détail dans REGISTRE-LOTS).
  - Lot ADULTE-STANDARD-PAR-DEFAUT (porté par la session pilote « Refonte du 3 décembre ») : directeur, 04/12 : « il
    ne doit [pas] être activé par défaut pour un adulte ». Fait prouvé : `student_profiles.interface_mode` a pour
    défaut `'child'` en base ; tout profil élève créé sans valeur part en Interface guidée, adulte compris. L'Interface
    guidée reste appliquée à toute l'interface du compte qui l'active (directeur, 04/12). Aujourd'hui : 8 adultes, tous
    en standard. Ne réécrire aucune donnée existante sans décision du directeur.
  - PR #789, #786 et #739 en conflit avec `main` depuis le 04/12 au soir ; #789 est remplacée, à fermer ; #786 et #739
    ne sont reprises que sur ordre du directeur.
  - **Facturation d'une classe sans enseignant : TRANCHÉ par le directeur le 04/12/2026** : « on garde le paiement du
    premier cours », c'est-à-dire la règle A5 déjà en production depuis #807 (aucune facture tant que la classe n'a pas
    d'enseignant, puis facture avant le premier cours). A8 est caduque sur ce point. Souhait du directeur, pour plus
    tard (lot non commencé, à ne lancer que sur son ordre) : un réglage de la direction qui choisit « paiement avant »
    ou « paiement après » le premier cours.
- La page « Nos enseignants » (PR #830) : **réponse du directeur, 04/12/2026** : on installe sans les personnes qui
  n'ont pas de photo (125 écartées), et **plus aucun « En recrutement »** : « ces personnes ne sont pas à recruter, elles
  sont déjà recrutées » ; le recrutement est un terme interne à la direction. Le directeur les garde volontairement à
  l'état de candidat : confirmées, elles verraient l'espace de l'enseignant (en refonte) et recevraient les alertes et
  courriels de remplacement de ses classes de test, ce qui saturerait le quota de courriels. La page présente donc
  les 574 personnes comme « Enseignant(e) de l'académie », sans statut, et le serveur ne rend plus aucun statut.
- Le garde-fou interdit au pilote de fermer une PR ou d'en changer la base : #789, #825 et #826 (remplacées) restent
  ouvertes, à fermer par le directeur ou sur son ordre de changer le garde-fou.
- `ci.yml` ne rejoue toujours pas `scenarios_cy_s2`, `scenarios_cl_sans_prof`, `scenarios_horaires_minutes`,
  `scenarios_vt_demande_rang` ni `scenarios_vitrine_regles` (même blocage qu'au §4 ci-dessous).
- `scenarios_vitrine_regles.sql` était rouge sur `main` depuis #796 (le cas mixité supposait le réglage fermé) : corrigé
  dans la PR de ce fichier (le cas ferme lui-même le réglage), vert avec et sans les migrations du 04/12.

En production le 04/12 (fusionné, installé et vérifié par le pilote : empreintes md5 et droits) :
- **#820 (HORAIRES-MINUTES)** : un créneau publié et le vœu de la famille se choisissent ou s'écrivent au quart d'heure
  (21:30) ; point 8 du §1. Migration installée (version distante `20261204013341`). Limite connue : une classe ne
  porte pas de minute (« Créer la classe » depuis des demandes à la minute est refusé) : lot suivant, zone CL,
  HORAIRES-MINUTES-CLASSES (04/12), PR ouverte, non fusionnée (voir `REGISTRE-LOTS.md`).
- **#827 (VT-DEMANDE-RANG)** : à pertinence égale, la place qui a déjà des demandes passe devant et sa carte dit « Ce
  créneau ouvre plus vite », jamais un nombre ; point 7 du §1, et levier doux du point 4 (éteindre
  `vitrine.source_cellules` reste une décision du directeur, non prise). Migration installée (version distante
  `20261204020017`) ; réglage `vitrine.poids_demandes` = 1 (à monter si le directeur le veut ; aucun écran ne le règle).
- **#822 (CY-E2)** : la demande en entier depuis la cloche (l'enfant, la famille, le créneau, « Ce qui a déjà été
  fait », les liens vers les dossiers), le bon geste selon l'origine (jamais « Créer la classe » pour une famille
  seule), « Proposer un autre créneau » à la minute ; l'ancienne feuille « Voir la demande » supprimée. Point 5 du §1,
  écrans des points 2 et 6. Sans migration.
- **#823 (CL-SANS-PROF écrans)** : « Sans enseignant pour l'instant » dans « Créer une classe », « Affecter un
  enseignant » sur la fiche et dans le menu de la ligne, « Réglages des classes » (mixité des enfants, photo
  obligatoire, chacune avec un motif), l'accueil de la famille « Classe confirmée, enseignant à venir ». Point 1 du §1.
  Sans migration. Le déploiement des fonctions Edge du passage de #822 a échoué sur une limite de GitHub au
  téléchargement de l'outil Supabase, sans effet (aucune fonction touchée) ; celui de #823 a réussi (application et
  fonctions Edge).
- **#824 (DRAPEAUX-ENSEIGNANTS 1/3)** : un seul pays, celui du fuseau, et seulement dans la fiche détaillée ; plus aucun
  pays ni drapeau sous un nom (règle du 03/12 à 21 h 40). Sans migration. Restent : la résidence déclarée encore
  montrée par deux écrans, l'entrée pour un mineur en Interface guidée, la page « Nos enseignants » (#830) et les
  visages sur les cartes de la vitrine (3/3, non commencé).

## Mise à jour du 03/12/2026 au soir (pilote) : à lire ensuite

Ce qui est faux, bloqué ou non prouvé, d'abord :
- Rien de ce paragraphe n'est « fait » au sens du directeur : il n'a encore rien essayé lui-même en production.
- Les écrans des points 1, 2 et 5 du §1 ne sont pas encore livrés (lots en cours ci-dessous). Une famille ne voit donc
  pas encore « Classe confirmée, enseignant à venir », ni la prise en charge.
- Une demande faite sur un créneau à minutes (21:30) n'est jamais regroupée avec d'autres tant que `groupe_creneaux` ne
  connaît que des heures entières (règle de prudence CY-S2, voulue : elle évite de mettre une famille de 21:30 dans une
  classe de 21:00). La feuille « Proposer un autre créneau » reste aux heures entières. HORAIRES-MINUTES-CLASSES (04/12,
  PR ouverte, non fusionnée) lève cette règle : une classe porte sa minute, 18:30 se regroupe avec 18:30, jamais 18:00.
- Trois scénarios de la base sont rouges sur `main` hors CI, avant et après chaque lot (dette, cause à corriger dans
  les tests eux-mêmes) : `scenarios_cy_s1.sql` cas « deux courriels » (le jeu d'essai dépend du jour où on le joue),
  `scenarios_suivi_attente.sql` (attend un courriel d'affectation, sans doute dépassé depuis la réduction des courriels
  du 01/12), `scenarios_fac_e_tarifs_v2.sql` (doublon sur `politiques_commerciales_date_effet_key`).
- Le conteneur a redémarré le 03/12 vers 23 h 45 et a coupé les quatre agents en cours : leur travail a été retrouvé
  intact et sauvegardé sur GitHub (branches ci-dessous), puis les agents ont été relancés. Rien n'était perdu.

En production le 03/12 (fusionné, installé et vérifié par le pilote : empreintes md5 et droits) :
- **#796** : mixité des enfants de 6 à 13 ans allumée par défaut (directeur, 03/12 : « Oui Garde mixité »).
- **#803 (CY-S2)** : la prise en charge et la proposition d'un autre créneau sont lues par le suivi de la famille
  (`suivi_demandes_horaires_foyer_v2`) ; la minute du vœu est gardée ; les alertes « demande en attente » sont
  regroupées en une seule ; une demande se lit en entier en un seul appel (`demande_creneau_direction`) ; les textes
  poussés des 9 nouveaux événements sont écrits (`supabase/functions/_shared/push/textes.ts`). Points 2, 3 et 6 du §1
  (serveur), et partie serveur du point 5.
- **#807 (CL-SANS-PROF, serveur)** : créer une classe et y placer des élèves sans enseignant (`creer_classe`,
  `creer_classe_creneaux_admin`) ; la classe naît « en attente d'enseignant » ; aucune facture tant qu'elle n'a pas
  d'enseignant ; dès l'enseignant affecté, la facture part avant le premier cours, sans compter les jours d'avant
  l'affectation (`private.cl_affectations_enseignant`, `cl_adhesion_facturable`, `cl_debut_prorata`). Point 1 du §1
  (serveur).

En cours au 03/12 au soir :
- **CL-SANS-PROF écrans** et **CY-E2** : livrés le 04/12 (#823, #822), voir la mise à jour du 04/12.
- **HORAIRES-MINUTES** puis **VT-DEMANDE-RANG** : livrés le 04/12 (#820, #827), voir la mise à jour du 04/12.
- **DRAPEAUX-ENSEIGNANTS** (branches `…-drapeaux`, `…-nos-enseignants`) : règle du directeur du 03/12 à 21 h 40,
  qui remplace celle de 21 h 05 : « il faut peut-être les laisser dans les détails des profils, et aussi se limiter à
  un seul pays (celui du fuseau horaire du user) car l'interface commence à être polluer ». Donc aucun drapeau sur un
  avatar ni dans une liste ; un seul pays, celui du fuseau ; le drapeau dans la fiche détaillée. Page « Nos
  enseignants » : tous les candidats et enseignants visibles dans l'application sans leur demander (ils ont signé) ;
  l'affichage sur le site public demande une autorisation à part. La troisième PR (visages sur les cartes de la
  vitrine) attend VT-DEMANDE-RANG.

Corrections de ce fichier :
- §3, CL-E3 : les 15 fichiers « sans doute perdus » ne l'étaient pas. Ils sont sauvegardés sur la branche
  `claude/student-management-redesign-c8uhaq-cl-e3-sauvegarde` (b2ac3da8a1), ni relus ni testés : à reprendre avant
  d'écrire quoi que ce soit sur le dossier d'une classe. Ne pas fusionner tels quels.
- §2, point 1 (vidéo) : confié à l'autre session de refonte (PR #804, « C2 : vidéo sobre dans la salle »). Caméra de
  l'élève silencieux fermée par défaut (directeur, 03/12).
- §5 : la mixité n'est plus ouverte (tranchée le 03/12, #796). Nouvelle décision ouverte, à demander au directeur :
  facturation d'une classe créée sans enseignant. Ses décisions du 28/11 se contredisent à la lettre : A5 « premier
  paiement avant le premier cours » et A8 « aucune facture tant que la classe n'a pas eu sa première séance ». Installé
  par #807 : aucune facture tant que la classe n'a pas d'enseignant, puis facture avant le premier cours. À confirmer,
  ou à changer en « facture après la première séance » (nouveau lot).
- §4 : il faut aussi ajouter à `ci.yml` `scenarios_cy_s2.sql` et `scenarios_cl_sans_prof.sql` (puis ceux des lots en
  cours à leur fusion). Bloqué : le garde-fou interdit `.github/` aux agents et le directeur ne touche plus GitHub ; il
  faut un ordre du directeur (autoriser le pilote à modifier `ci.yml`, ou changer le garde-fou).
- Règle générale du directeur, 03/12 (consigne 29) : « Tout ce qu'on fait on pense d'abord à performance et
  optimisation BD. » Chaque lot met dans sa PR l'EXPLAIN (ANALYZE, BUFFERS) avant/après de ses lectures.

## 0. En production le 01/12 (pour savoir d'où l'on part)

- Vitrine famille : places réelles (35 combinaisons de jours × heures déclarées par les enseignants), parcours en étapes
  (genre sur place, jours un par un, heure en champ déroulant, places, photo, envoi), cartes complètes avec le prix.
  PR #787, #788, #791. Contrat : `docs/current/GESTION-CLASSES/VT-STOCK.md`.
- Vitrine vue par la direction pour un profil (Classes → « Créneaux vitrine »). PR #790, #791.
- Cycle des demandes : page « Demandes de créneaux » (Par créneau, Une par une, gestes), notifications de la direction,
  capacité réelle, deux courriels seulement pour la famille (affectation, veille du premier cours). PR #792, #793.
  Référence : `docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md`.

## 1. Urgent : ce qui bloque le directeur maintenant

1. **Créer une classe et placer des élèves SANS enseignant.** Directeur, 01/12 : « pour la création de classe manuelle et
   le placement manuel, je dois avoir un prof, c'est obligatoire, alors que je ne vais pas avoir un prof pour
   l'instant. » Attendu : créer une classe « en attente d'enseignant », y placer des élèves, affecter l'enseignant plus
   tard ; la famille voit « Classe confirmée, enseignant à venir » ; aucune facture avant la première séance (A8,
   `GESTION-ELEVES/DECISIONS-ARBITREES-2026-11-28.md`). À vérifier d'abord : la porte du placement (AR2,
   `private.ge_placement_refus`) refuse une classe sans enseignant recruté ; `creer_classe` exige un enseignant ;
   `creer_classe_depuis_demandes` (CY-S1) sait déjà créer une classe sans enseignant : réutiliser ce chemin pour la
   création manuelle et le placement manuel (Classes, dossier de l'élève).
2. **La famille ne voit ni la prise en charge ni la proposition d'un autre créneau.** L'écran les lit déjà (PR #793) ; il
   manque au serveur les champs `pris_en_charge`, `prise_en_charge_le`, `contre_proposition`,
   `contre_proposition_echeance` dans `suivi_demandes_horaires_foyer`. Petit lot serveur (CY-S2).
3. **Notifications poussées des 9 nouveaux événements** (direction : `creneaux_*` ; famille : `demande_prise_en_charge`,
   `creneau_contre_propose`, `places_disponibles`, `premier_cours_demain`) : textes à écrire dans
   `supabase/functions/_shared/push/textes.ts`. La cloche et le panneau sont faits.
4. **Concentrer les familles sur les créneaux publiés à l'ouverture** (directeur, 01/12 : éviter que chaque famille
   choisisse une salle différente). Levier prêt : éteindre `vitrine.source_cellules` (réversible) ; ou proposer un autre
   créneau depuis la page des demandes, une fois le point 2 livré. Décision du directeur à demander.

5. **Voir qui a fait la demande, en entier, depuis la notification.** Directeur, 01/12 : « quand je clique sur la notif elle
   montre bien une carte qui affiche des infos et un CTA pour créer la salle, mais c'est encore incomplet ; ça ne permet
   pas de visualiser totalement ». Attendu : le détail d'une demande montre l'enfant (photo, âge, genre, niveau), la
   famille (titulaire, contact, fuseau), le créneau demandé (heure de la famille et de Paris), la date et l'origine, ce
   qui a déjà été fait (prise en charge, propositions), un lien vers le dossier de l'élève et celui de la famille, et le
   bon geste selon l'origine (« Inviter à choisir dans la vitrine » pour une demande d'avant la vitrine, jamais « Créer la
   classe » pour une famille seule).
6. **Regrouper les alertes « demande en attente ».** Constaté le 01/12 : le premier passage de la tâche horaire a envoyé 5
   notifications séparées « une demande attend depuis plus de 48 h », une par famille d'avant la vitrine (demandes du 23
   au 26/11), au seul membre de la direction. Attendu : une seule notification regroupée (« 5 demandes attendent depuis
   plus de 48 h »), comme pour les nouvelles demandes. Au 01/12, une seule demande de la vitrine existe en production :
   celle du compte d'essai du directeur.

7. **Faire remonter les créneaux déjà choisis et dire « Ce créneau ouvre plus vite ».** Directeur, 01/12 : « plus un
   créneau est choisi plus il remonte dans la file des vitrines ? […] est-ce que le créneau signale que "ce créneau ouvre
   plus vite" pour inciter à compléter ? » Constaté au 01/12 : non. Le classement suit le vœu de la famille (jours, heure)
   puis le nombre d'enseignants ; les demandes déjà reçues ne font que retirer des places (« Dernières places » près du
   plein). Le badge « ouvre bientôt » des créneaux publiés a été retiré le 01/12 (VT-ADMIN, « aucune différence entre
   vitrine de la main et d'autres vitrines »). Attendu : à pertinence égale, un créneau qui a déjà des demandes vivantes
   passe devant (après les vraies classes), et sa carte dit « Ce créneau ouvre plus vite », sans jamais donner un nombre de
   familles (R11). Réglage serveur pour le poids de ce critère. But : remplir les classes plus vite au lieu d'éparpiller.

8. **Les minutes dans les horaires (demandé explicitement, jamais livré).** Directeur, 01/12 : « Je veux changer un créneau
   et choisir 21h 30 mais je ne vois nulle part où choisir les minutes alors que je l'avais explicitement demandé. »
   Constaté : le lot « horaires souples » (minutes, nuit, prière) n'a jamais été livré ; les créneaux publiés
   (`offres_horaires.heure_locale`), les places de la vitrine (cellules) et le champ `ChampHeure` ne connaissent que des
   heures entières, alors que les cartes de classe portent déjà une `minute`. Attendu, partout où l'on choisit une heure
   (créer ou changer un créneau, créer ou régler une classe, proposer un autre créneau, vœu de la famille) : un seul champ
   où l'on choisit ou écrit « 21:30 » (pas de 15 minutes au moins), stocké et comparé en minutes par le serveur et le
   moteur. À faire en premier parmi les points de ce paragraphe, avec le point 1.
   Suite (04/12) : HORAIRES-MINUTES-CLASSES, PR #840 : créer une classe à 18:30 (feuille de la direction, geste
   « Créer la classe », classe depuis des demandes), séances à 18:30, regroupement à la minute. Restent à l'heure pleine :
   changer l'horaire d'une classe existante, le contrôle de disponibilité de l'enseignant, `groupes_admin`, le pilotage
   par horaire, l'aperçu « heure de La Mecque » de la feuille (masqué à la minute).

## 2. Prochains chantiers annoncés par le directeur (01/12)

1. **La salle et la vidéo, pour réduire les coûts** : `docs/current/DECISION-VIDEO-SOBRE-2026-11-30.md` (caméras fermées
   hors parole, désabonnement des pistes, qualité 360p ou 420p à faire trancher), coûts dans
   `docs/current/ETUDE-CAPACITE-COUTS-2026-11-30.md`. Une seule salle : `/salle` (`lib/features/salle`).
2. **Les autres parties de l'interface de la salle.**
3. **Les documents** (Bibliothèque) : `docs/current/pedagogie/lots/LOT-DEPOT-SIMPLE.md`,
   `docs/current/DECISION-ACCES-RESSOURCES-2026-11-30.md`.
4. **Harmoniser le parcours de l'élève, de l'enseignant et de la direction**, surtout leur rencontre de l'inscription à la
   création de la classe : une seule carte de bout en bout, comme `CYCLE-DEMANDE-CRENEAU.md` (chaque écran, chaque bouton,
   où il mène, qui est prévenu, par quel canal), AVANT tout code. Directeur, 01/12 : « il faut une vision globale de chaque
   fonctionnalité qu'on ajoute, sinon elle aura toujours quelque chose qui manque ».

## 3. Commencé, en pause ou bloqué

- **PR #786 (CL-E3)** : dossier d'une classe et pages des gestes (changer d'enseignant, régler, fixer la date, fermer).
  En pause, en conflit, CI rouge ; 15 fichiers non enregistrés dans la copie de travail de l'agent au moment d'un
  redémarrage, sans doute perdus.
- **PR #789** : liste des créneaux de la direction refusée par le serveur (403, colonne `retrait_motif` non accordée).
  Seul utilisateur (`publier_creneau.dart`) supprimé par #793 : vérifier s'il en reste un, puis fusionner ou fermer.
- **PR #739 (EV-S1)** : socle de l'évaluation et étanchéité de l'argent, en conflit.
- **Vitrine, encore à faire** : gestes en lot et filtres langue/public calculés au serveur (page des demandes) ;
  « Publier ce créneau » depuis un regroupement, perdu avec « À ouvrir » ; regroupement strict par tranche d'âge.
- **VT-PAIEMENT** : paiement du premier mois à l'envoi, comme garantie, remboursé si la classe ne commence pas
  (`VT-STOCK.md`, dernière section) ; le serveur refuse aujourd'hui toute avance sans classe (V0-DIAG-PAIEMENT).

## 4. Pour le directeur (le garde-fou interdit ces gestes aux agents)

- Ajouter à `.github/workflows/ci.yml` les scénarios `scenarios_vt_stock.sql`, `scenarios_vt_admin.sql`,
  `scenarios_cy_s1.sql` et le script `supabase/tests/concurrence_cy_s1.sh` (aujourd'hui rejoués seulement par les agents).
- La CI échoue au hasard depuis le 01/12 vers 04 h UTC : le binaire de `sqlite3` téléchargé arrive avec une empreinte
  fausse (« Hash of downloaded file libsqlite3.x64.linux.so »). Correctif possible : figer ou mettre en cache ce binaire,
  ou utiliser le sqlite du système (`pubspec.yaml` ou `ci.yml`, zones protégées). Le garde-fou interdit aussi de relancer
  une vérification.

## 5. Décisions toujours ouvertes

- Facturation d'une classe créée sans enseignant (A5 contre A8) : voir la mise à jour du 03/12 en tête.
- Vidéo : qualité laissée à l'autre session (« 300 c'est petit, à toi de voir ») ; caméra de l'élève fermée par défaut (tranché le 03/12).
- D13 (seuil d'ouverture, mis à 2 par le pilote), D14 (âges, rythmes, trois séances par semaine), D1, D2, D3, D4, D8, D11,
  D12 de l'étude des classes (`docs/current/GESTION-CLASSES/ETUDE-DOMAINE.md`).
- Le guide de l'enseignant contredit l'application : `docs/current/CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md`
  (alerte du 21/11, toujours ouverte).

## 6. Lots plus anciens, jamais livrés

OF-S3, OF-S4 (seuil d'ouverture), OF-E1, OF-E2, CL-S4, CL-E4, CL-E5, CL-E6, horaires souples (minutes, nuit, prière),
LIVRES-3 (suspendu). Détail et statut : `docs/current/GESTION-ELEVES/LIGNE/taches.json` et `docs/current/REGISTRE-LOTS.md`.
