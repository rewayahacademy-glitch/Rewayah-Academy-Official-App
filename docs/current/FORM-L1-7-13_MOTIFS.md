# FORM-L1, L7, L13 : motifs proposés, phrases-types, valeurs proposées

Étape FORM-L1-7-13 (board5), branche `corrections/form-l1-7-13`. Recensement d'origine :
`origin/pilotage/tuteur-v1:05_recette/FORM-AUTO-1/RECENSEMENT.md` §7-§8.

**Décidé par délégation le 05/10** (décision « motifs » du 05/10, règle DIR-REP-1) : les listes
ci-dessous sont rédigées par l'agent à partir du vocabulaire déjà présent dans l'application et
dans `docs/current` (01, 06, 07). Aucune règle métier n'est créée : une puce n'est qu'un raccourci
de saisie. Statut : `présent dans le code`, `testé localement` ; ni staging ni déploiement.

## Mécanique commune

- Composant partagé `SelecteurMotif` (`lib/core/widgets/selecteur_motif.dart`) : une rangée de
  puces qui passe à la ligne, toutes les puces d'une même ligne à la même hauteur (jamais moins
  que la cible tactile), contenu centré (K-54), « Autre » toujours en dernier, qui ouvre la saisie
  libre. Sans motif proposé, le champ libre s'affiche seul.
- **Le motif reste une chaîne** : la puce choisie part telle quelle vers la même RPC qu'avant
  (aucun contrat serveur modifié). « Autre » sans texte = motif vide.
- **Aucun bouton grisé** (K-56) : presser sans motif affiche « Il manque le motif : choisissez-en
  un dans la liste, ou touchez « Autre » et écrivez-le. » ; si « Autre » est retenu et vide, le
  champ dit « Vous avez choisi « Autre » : écrivez le motif en quelques mots. ».
- Listes : `lib/core/formulaires/motifs_proposes.dart` ; libellés `motifs.*` et `formulaire.*`
  dans `assets/i18n/fr.i18n.json`, déclarés dans `tool/libelles_sources.json`.
- Réserve reprise du recensement (L1) : le journal d'audit reçoit la phrase dans la langue de
  l'écran (français ; ces écrans ne sont pas traduits en arabe).

## L1 : les treize champs « motif »

Aucun de ces écrans n'appartient aux voies Communications, Finance, Comptable ou Tableau :
**aucun champ relayé**.

### 1. Ajouter un élève à une classe (A2)
Écran : Opérations > Classes, feuille « Ajouter un élève » — `lib/features/admin_groupes/groupes_page.dart:716`.

| Motif | Source |
|---|---|
| Placement après diagnostic | 01 « Diagnostic pédagogique à l'entrée… placer au groupe » ; `admin.diagnostics.intro` (« placement ») |
| Sortie de la liste d'attente | 01 / 06 « liste d'attente » |
| Transfert depuis une autre classe | 06 « transfert documentés » ; 07 « transfert humain » |
| Demande de la famille | 01 « choix familial » ; vocabulaire des demandes (`admin.demandes`) |

### 2. Retirer un élève d'une classe (A4)
Feuille « Retirer » — `groupes_page.dart:344` (liste), rendu `groupes_page.dart:900`.

| Motif | Source |
|---|---|
| Demande de la famille | idem 1 |
| Transfert vers une autre classe | 06, 07 « transfert » |
| Écart de niveau durable | 07 « transfert humain si écart durable » |
| Fin de l'inscription | 01 / 06 « inscription » |

### 3. Clore une classe (A4)
Feuille « Clôturer » — `groupes_page.dart:404`, rendu `groupes_page.dart:900`.

| Motif | Source |
|---|---|
| Fin du cycle de la classe | 07 « cycles » ; `admin.progression.filtreTousCycles` |
| Faible remplissage | 07 « faible remplissage commercial » |
| Élèves transférés dans d'autres classes | 06, 07 « transfert » |
| Enseignant absent sans remplacement | 07 « absence enseignant sans remplacement » ; 06 « remplacement » |
| Classe créée par erreur | raisonnement : correction d'une saisie administrative |

### 4. Attribution hors heure posée (A5)
Écran : Attribution, « Pourquoi passer outre ? » — `lib/features/admin_attribution/attribution_page.dart:758`.

| Motif | Source |
|---|---|
| Heure confirmée avec la famille | `admin.attribution.motifRequis` (« n'a pas posé cette heure ») |
| Aucune heure commune | `admin.attribution.sansHeureCommune` |
| Continuité avec le même enseignant | 01 « L'élève suit durablement le même enseignant » |
| Demande de la famille | idem 1 |

### 5. Refus d'une demande (A6)
Écran : Demandes et règles, « Refuser » — `lib/features/admin_demandes/demandes_page.dart:236`. La phrase part à la partie.

| Motif | Source |
|---|---|
| Aucun enseignant disponible sur cet horaire | 01 « collisions d'enseignant » ; `admin.attribution` (disponibilités) |
| Un changement d'enseignant reste exceptionnel | 01 « Un changement de professeur est un événement exceptionnel » |
| La règle de la plateforme s'applique | `admin.demandes.sansSurcharge` / `clore` (« règle de la plateforme ») |
| Plafond d'élèves déjà atteint | `admin.demandes.reglePlafond`, `admin.attribution.complet` |
| Informations insuffisantes pour trancher | `tuteur.reglages.demandeMotifRequis` (« permet de trancher ») |

### 6. Poser une règle individuelle (A6), et la clore
Feuille `FeuilleRegle` — `demandes_page.dart:675` (poser : `poserRegle`, clore : `cloreSurcharge`).

Poser :

| Motif | Source |
|---|---|
| Demande de la famille accordée | `admin.demandes.accorder` |
| Besoin pédagogique de l'élève | 07 « progression individuelle » |
| Durée adaptée à l'âge | 07 « enfants … 60 minutes, adultes … 90 minutes » |
| Charge de l'enseignant | 07 « charge enseignants » |
| Correction d'une erreur de saisie | raisonnement : correction administrative |

Clore (revenir à la règle de la plateforme) :

| Motif | Source |
|---|---|
| Besoin ponctuel terminé | raisonnement : une surcharge est une exception datée (`admin.demandes.historiqueLigne`) |
| Demande de la famille | idem 1 |
| Changement de classe ou d'enseignant | 01 « changement de professeur » ; 06 « transfert » |
| Règle posée par erreur | raisonnement : correction administrative |

### 7. Annuler une évaluation (A8)
Écran : Pédagogie > Évaluations — `lib/features/admin_pedagogie_evaluations/evaluations_page.dart:312`, rendu `:666`.

| Motif | Source |
|---|---|
| Absence de l'élève | 06 « absence » |
| Absence de l'enseignant | 06 « absence, remplacement » |
| Élève pas encore prêt | 07 « prérequis stables », « Gate » |
| Report à une autre date | 01 « Annulations, reports » |
| Évaluation planifiée par erreur | raisonnement : correction administrative |

### 8. Changer le niveau, promotion (A9)
Écran : Pédagogie > Progression, « Changer de niveau » — `lib/features/admin_pedagogie_progression/progression_page.dart:429`.

| Motif | Source |
|---|---|
| Évaluation réussie | `admin.evaluations.resultatReussi` |
| Unité acquise et stable | 07 « `Acquis`, `Stable` » |
| Décision de l'enseignant | 07 « L'enseignant décide » |
| Réévaluation demandée par la famille | 07 « la famille peut demander réévaluation » |
| Correction du niveau de placement | `admin.diagnostics.champNiveau` (« Niveau de placement ») |

### 9. Exception : blocage, dérogation, clôture (A9)
`progression_page.dart:283` (blocage / dérogation), `:310` (clore), rendu `:547`.

Blocage :

| Motif | Source |
|---|---|
| Prérequis pas encore stables | 07 « prérequis stables » |
| Renforcement nécessaire avant d'avancer | 07 « renforcement ciblé » |
| Évaluation à revoir | `admin.evaluations.resultatARevoir` |
| Absences répétées | 06 « absence » |

Dérogation :

| Motif | Source |
|---|---|
| Aucune classe appropriée | 01 « exception documentée si aucun groupe approprié » (à l'écran : « classe », `lib/CLAUDE.md`) |
| Progression plus rapide que la classe | 07 « progression individuelle bornée » |
| Décision de l'enseignant | 07 « motive brièvement une exception » |
| Accord de la direction pédagogique | 07 « approbation académique » |

Clore l'exception :

| Motif | Source |
|---|---|
| Prérequis désormais stables | 07 |
| Élève placé dans une classe adaptée | 01 « placer au groupe existant » (à l'écran : « classe ») |
| L'exception n'est plus nécessaire | raisonnement |
| Exception posée par erreur | raisonnement : correction administrative |

### 10. Décider un placement (A11)
Écran : Pédagogie > Diagnostics — `lib/features/admin_pedagogie_diagnostics/diagnostics_page.dart:282`.

| Motif | Source |
|---|---|
| Débutant : parcours de base | 01 « Débutant : parcours de base » |
| Niveau constaté à la lecture | 07 « lecture/récitation réelle » |
| Pré-diagnostic déclaratif confirmé | 06 « Pré-diagnostic déclaratif » |
| Classe la plus proche du niveau évalué | 01 « placer au groupe existant le plus proche du niveau évalué » (à l'écran : « classe ») |
| Placement provisoire, à réévaluer | 07 « réévaluation » |

### 11. Refuser un dossier (A12)
Écran : Personnes > Dossiers à valider, surface de refus — `lib/features/admin_dossiers/surfaces_decision.dart:261`. La phrase est montrée à la personne.

| Motif | Source |
|---|---|
| Pièce d'identité illisible | `dossiers.pointLisible` |
| Pièce d'identité expirée | `dossiers.pointValidite` |
| Nom différent de celui du compte | `dossiers.pointNom` |
| Pièce requise non transmise | `dossiers.revue.pieceNonTransmise` |
| Accord requis manquant | `dossiers.revue.etats.accordManquant` |

### 12. Correction de présence (E2)
Écran : cahier de transmission, « Corriger la présence » / « Excuser l'absence » — `lib/features/presence_correction/presence_correction_page.dart:304`, listes passées par `lib/features/cahier/cahier_page.dart:1383`.

Corriger la présence :

| Motif | Source |
|---|---|
| Présence non détectée par l'application | 06 « Présence … incident réseau identifié » |
| Coupure réseau pendant le cours | 06 « incident réseau » |
| Arrivée en retard | 06 « retard » |
| Connexion depuis un autre appareil | 06 « gestion des appareils » |
| Erreur de saisie | raisonnement : correction auditée (06) |

Excuser l'absence :

| Motif | Source |
|---|---|
| Absence prévenue à l'avance | 06 « absence » ; L7 « prévenir l'académie » |
| Coupure réseau signalée | 06 « incident réseau » |
| Jour férié ou congé | 01 « jours fériés » ; 06 « congés » |
| Raison familiale | raisonnement ; aucun motif de santé proposé (donnée sensible) |

### 13. Réglages enfant, demande du tuteur (T3)
Écran : Réglages par enfant, « Demander un changement » — `lib/features/reglages_enfant/reglages_enfant_page.dart:418` (liste choisie `:448`).

Changer d'enseignant :

| Motif | Source |
|---|---|
| Horaire qui ne convient plus | 01 « horaires » |
| Niveau qui ne correspond plus | 01 « niveau » |
| Changement de fuseau horaire | 01 « fuseau » |
| Réunir les enfants du foyer | 06 « Tuteur et plusieurs enfants » |

Changer la durée des cours :

| Motif | Source |
|---|---|
| Durée trop longue pour l'âge | 07 durées enfants / adultes |
| Besoin de plus de temps | raisonnement |
| Pause nécessaire pendant le cours | 07 « 60 minutes dont pause » |
| Contraintes d'horaire de la famille | 01 « horaires » |

Changer la durée minimale payable :

| Motif | Source |
|---|---|
| Séances souvent écourtées | `admin.regles.dureeMinimalePayeeDetail` (« séance écourtée ») |
| Coupures réseau fréquentes | 06 « réseau faible », « incident réseau » |
| Durée des cours modifiée | `tuteur.reglages.demandeDuree` |
| Contraintes d'horaire de la famille | 01 « horaires » |

## L7 : phrases-types des signalements enseignant

Même composant, mêmes listes pour les deux écrans, par catégorie ; facultatif (rien retenu
d'office). Une phrase-type de l'ancienne catégorie s'efface quand la catégorie change ; un texte
écrit à la main reste. Catégorie « Autre » : pas de phrase-type, champ libre seul.

- Fiche de l'élève, « Résumé partageable » — `lib/features/fiche_groupe/fiche_eleve_enseignant.dart:601`.
- Signalement de séance, « Message pour la famille » — `lib/features/tc_flux_academique/feuille_signalement.dart:173`
  (la note interne y devient obligatoire sans bouton grisé : l'erreur s'affiche sous le champ).

| Catégorie | Phrase-type | Source |
|---|---|---|
| Pédagogique | Un renforcement est conseillé sur la leçon en cours. | 07 « renforcement ciblé » |
| Pédagogique | Un peu de révision à la maison aidera avant le prochain cours. | 07 « `Avant le prochain cours` », « Révision » |
| Pédagogique | La régularité du travail à la maison fera la différence. | 07 « Tuteur soutient la régularité » |
| Pédagogique | Un échange avec l'académie est proposé. | 01 « Aucun contact privé des familles » : l'académie transmet |
| Présence | Plusieurs absences récentes : la régularité aide à progresser. | 06 « absence » ; 07 « régularité » |
| Présence | Arrivées en retard lors des dernières séances. | 06 « retard » |
| Présence | Merci de prévenir l'académie en cas d'absence. | 06 « absence » |
| Technique | Le son ou la connexion a gêné le cours. | 01 « qualité audio prioritaire » ; 06 « réseau faible » |
| Technique | Un essai de l'appareil avant le cours est conseillé. | 06 « gestion des appareils » ; pré-vol de salle |
| Technique | La caméra ou le micro n'a pas fonctionné. | 01 « Micro/caméra » |
| Changement | Un changement de classe est à l'étude. | 07 « transfert humain » |
| Changement | Le niveau de la classe ne semble plus adapté. | 07 « écart durable » |
| Changement | L'académie reviendra vers vous pour en parler. | 01 « information de la famille » |

## L13 : valeurs proposées des treize réglages entiers

Feuille commune `ConfigLigneEntiere` (`lib/core/admin/config_edition.dart`, table
`reglagesEntiersProposes`). Choix dans les puces, valeur courante retenue d'office ; « Autre »
ouvre la saisie libre.

**Correction du 08/10 (décidé par délégation le 08/10, vérification croisée)** : les puces ne
sont que des raccourcis. Une valeur saisie par « Autre » est acceptée dès qu'elle est un entier
≥ 0, exactement comme avant la branche. L'écran n'ajoute aucune borne sans source écrite : les
bornes proposées le 05/10 sans source (seuil d'absence ≤ 30, horizon ≤ 12, durée payée ≥ 15,
pause ≥ 15, et les autres bornes de raisonnement) sont retirées. Une valeur de production hors
des puces se relit dans « Autre » et se réenregistre telle quelle. **Seule exception** : le
plafond de 2 appareils par élève, source écrite (règle C11, `0001_fondations.sql`, garde
`guard_devices_max`) ; au-delà : « Choisissez une valeur entre … et …, ou l'une des valeurs
proposées. ». La colonne « Bornes » ci-dessous dit donc « ≥ 0 » partout sauf là et, depuis le 22/10,
pour `enseignant.classes_max` (1 à 80, bornes écrites par le serveur, voir sa ligne).

| Réglage (écran) | Clé | Proposées | Bornes | Source / raisonnement |
|---|---|---|---|---|
| Seuil d'absence (Règles) | `absence_threshold_minutes` | 5, 10, 15 | ≥ 0 | Défaut 5 (`0001_fondations`). 10 et 15 : multiples, simples raccourcis. |
| Durée de séance | `session_duration_minutes` | 30, 45, 60, 90 | ≥ 0 | Défaut 60 (`0005`) ; 45, 60, 90 : 07 ; liste déjà proposée par `FeuilleRegle.proposees`. |
| Durée minimale payée | `session_paid_minimum_minutes` | 30, 45, 60 | ≥ 0 | Défaut 45 (`0005`) ; liste de `FeuilleRegle`. |
| Pause entre deux séances | `break_minutes_between_sessions` | 15, 30, 45 | ≥ 0 | Défaut 30 (`0005`) ; liste de `FeuilleRegle`. |
| Élèves par enseignant | `max_students_per_teacher` | 3, 4, 5, 6 | ≥ 0 | Défaut 5 (`0005`) ; liste de `FeuilleRegle` ; 6 = capacité adultes maximale (07). |
| Classes par enseignant (Règles, à ajouter) | `enseignant.classes_max` | 2, 3, 4, 5 | 1 à 80 | Défaut 3, décision du directeur du 22/10 (`20261022000200`) ; bornes écrites par le serveur (un entier de 1 à 80 : au-delà, `22023`) ; 80 = plafond horaire maximal d'un enseignant ; 2, 4, 5 : voisins du défaut, simples raccourcis. |
| Horizon d'affectation | `matching_horizon_weeks` | 2, 4, 8 | ≥ 0 | Défaut 4 (`0005`, `0033`). 2 et 8 : moitié et double, simples raccourcis. |
| Âge minimum caméra automatique | `camera_auto_allow_min_age` | 11, 15, 18 | ≥ 0 | Défaut 11 (`0001`) ; 15 et 18 : bornes des tranches d'âge `cohortes_age` (`0043`). |
| Âge maximum interface enfant | `child_ui_mode_max_age` | 7, 8, 10 | ≥ 0 | Défaut 8 (`0001`, « à trancher ») ; 10 relevé le 22/09 (`0043`) ; 7 : fin de la tranche 5-7. |
| Appareils par élève | `max_devices_per_student` | 1, 2 | 0 à 2 | Défaut 2, règle C11 (`0001`) « deux appareils actifs max » : seul plafond à source écrite. |
| Séances simultanées par profil | `max_concurrent_sessions_per_profile` | 1, 2 | ≥ 0 | Défaut 1 (`0001`). 2 = plafond d'appareils, simple raccourci. |
| Participants maximum (Fonctionnalités) | `max_participants_per_session` | 2, 5, 6, 7 | ≥ 0 | Défaut 2 (`0001`), porté à 7 (`0017`) ; 5 et 6 = capacités 4 et 5 de 07 plus l'enseignant. |
| Enregistrements de séance (Conservation) | `recording_retention_days` | 7, 15, 30 | ≥ 0 | Défaut 30 (`0001`, 06 « rétention 30 jours »). |
| Documents d'identité (Conservation) | `kyc_retention_days` | 30, 60, 90 | ≥ 0 | Défaut 90 (`0004`). |
| Minimum d'élèves pour ouvrir une classe (Règles, section « Classes », 13/12/2026) | `groupe.minimum_lancement` | 3, 4 | 1 au plus petit des trois maximums | 3 : semis de `0043_offres_horaires_et_intentions` ; 4 : `20261017110800` (valeur de production). Bornes écrites par le serveur : déclencheur `app_config_classes_bornes` (`20261213400000`), entier de 1 à 1000 (`22023`), jamais au-dessus d'un maximum (`23514`). |
| Élèves au plus par classe d'enfants | `groupe.capacite_enfant` | 4, 5, 6 | minimum à 1000 | 5 : semis de `0043` ; 4 et 6 : semis des deux autres capacités (`groupe.capacite_debutant`, `20261017110800` ; `groupe.capacite_adulte`, `0043`). Bornes : `20261213400000` (jamais sous le minimum, `23514` ; 1000 au plus, plafond de garde, `22023`). |
| Élèves au plus par classe d'adultes | `groupe.capacite_adulte` | 4, 5, 6 | minimum à 1000 | 6 : semis de `0043` ; 4 et 5 : semis des deux autres capacités (`20261017110800`, `0043`). Bornes : `20261213400000` (jamais sous le minimum, `23514` ; 1000 au plus, plafond de garde, `22023`). |
| Élèves au plus par classe de débutants | `groupe.capacite_debutant` | 4, 5, 6 | minimum à 1000 | 4 : `20261017110800` ; 5 et 6 : semis des capacités enfants et adultes (`0043`). Bornes : `20261213400000` (jamais sous le minimum, `23514` ; 1000 au plus, plafond de garde, `22023`). |
| Mois payables en une fois (Règles, section « Paiement des familles », H22, 18/12/2026) | `paiement.mois_max` | 1, 3, 6, 12 | 1 à 12 | 1 : défaut, décision du directeur du 18/12/2026 (« par défaut, il ne peut payer qu'un seul mois ») ; 3 : la remise du trimestre de la politique commerciale ; 12 : celle de l'année ; 6 : un semestre, entre les deux. Bornes écrites par le serveur : déclencheur `app_config_paie_reglages_h13` (`20261220200000`), entier de 1 à 12 (`22023`). |

## Corrections du 08/10 (vérification croisée refusée)

Décidé par délégation le 08/10 (règle DIR-REP-1). Statut : `présent dans le code`, `testé
localement` ; ni staging ni déploiement.

- **Liste de motifs qui change** (catégorie d'un signalement, L7) : `SelecteurMotif` relit la
  liste à chaque changement. Une liste vide (catégorie « Autre ») ouvre le champ libre seul, avec
  ou sans phrase choisie avant ; un « Autre » choisi parmi des puces reste ouvert. Vaut pour
  `FeuilleSignalement` et pour « Résumé partageable » (`fiche_eleve_enseignant.dart`).
- **Focus du refus de dossier (02D)** : à l'ouverture, après « Refuser » à vide et après
  « Continuer la saisie », le focus va dans la zone du motif : la première puce, ou le champ si
  « Autre » est ouvert (`SelecteurMotif.autofocus`, `SelecteurMotifEtat.focaliser`).
- **« Classe, jamais groupe »** (`lib/CLAUDE.md`) : « Aucune classe appropriée », « Progression
  plus rapide que la classe », « Élève placé dans une classe adaptée », « Classe la plus proche du
  niveau évalué » ; « L'exception n'est plus nécessaire ». Clés renommées
  `motifs.derogation.aucuneClasse` et `motifs.cloreException.classe`.
- **Motif manquant** : repéré par un drapeau (`motifManquant`), jamais en comparant des textes ;
  l'ajout d'un élève passe `erreur` au sélecteur.
- **L13** : voir la section ci-dessus (aucune borne sans source écrite).

### Captures du 08/10 (seconde vérification)

`docs/current/captures/FORM-L1-7-13/` : `ad8/` (110 PNG, `ad8_decisions_capture_test`, 70/0),
`hl_a5/` (96 PNG, `hl_a5_planche_capture_test`, 48/0), `correctifs/` (6 PNG, 320 ×2 clair et
sombre : refus de dossier, deux signalements L7 en « Autre »). Ces deux tests AD-8 et HL-A-5
passent désormais par « Autre » avant d'écrire le motif, et vérifient qu'à l'ouverture 02D montre
les puces, sans champ, focus sur la première. L'aide « Détails internes » de la fiche élève passe
à la ligne sans ellipse à 320 ×2 (`helperMaxLines: 8`).
