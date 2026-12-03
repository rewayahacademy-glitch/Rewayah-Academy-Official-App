# Ce qui reste à faire au 1er décembre 2026 (à lire par tout agent avant de commencer)

Directeur, 01/12/2026 : « Pour tout ce qui reste à faire, il faut le mettre sur GitHub pour les prochains agents […] on n'a
plus de tokens. » Ce fichier liste, dans l'ordre, ce qui est prévu et pas fait, avec la source à lire. Un lot livré sort
d'ici le jour même (numéro de PR). Registre détaillé : `docs/current/GESTION-ELEVES/LIGNE/taches.json` (branche
`claude/student-management-redesign-c8uhaq`).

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

- Mixité des enfants de 6 à 13 ans : par défaut, ou seulement faute d'enseignante ; allumer `classes.mixite_enfants`.
- Vidéo : 360p ou 420p ; caméra de l'élève fermée par défaut.
- D13 (seuil d'ouverture, mis à 2 par le pilote), D14 (âges, rythmes, trois séances par semaine), D1, D2, D3, D4, D8, D11,
  D12 de l'étude des classes (`docs/current/GESTION-CLASSES/ETUDE-DOMAINE.md`).
- Le guide de l'enseignant contredit l'application : `docs/current/CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md`
  (alerte du 21/11, toujours ouverte).

## 6. Lots plus anciens, jamais livrés

OF-S3, OF-S4 (seuil d'ouverture), OF-E1, OF-E2, CL-S4, CL-E4, CL-E5, CL-E6, horaires souples (minutes, nuit, prière),
LIVRES-3 (suspendu). Détail et statut : `docs/current/GESTION-ELEVES/LIGNE/taches.json` et `docs/current/REGISTRE-LOTS.md`.
