# Inventaire des actions : tout ce qu'un collaborateur doit pouvoir faire (13/12/2026)

Ordre du directeur (13/12/2026) : « lister les actions qui manquent pour que n'importe quel collaborateur puisse gérer
les élèves, classes, familles, enseignants […] toutes les actions nécessaires, tous les gestes » ; « je te mets au défi
de respecter 100 % de ces éléments ». Cette liste reprend celle de la session du 09-13/12 (listes de 04 h 29 et 04 h 51
du 13/12), relue en entier, puis complétée par deux relectures (points 66 à 91).

**Règles de ce fichier.**
- Aucune donnée d'élève, de famille ou d'enseignant : le dépôt est public.
- État par défaut : **NON FAIT**. Une ligne ne passe à « FAIT » qu'avec le numéro de PR **et** la preuve du directeur
  en production (règle du 24/10 : « fait » veut dire « prouvé par le directeur en production »). « Codé » ou « test
  vert » s'écrit « CODÉ, NON PROUVÉ ».
- Chaque ligne a son lot du `PLAN-MAITRE-2026-12-13.md`. Aucun lot ne se ferme tant qu'une de ses lignes est NON FAIT.
- Chaque ligne passe par la carte des conséquences (`CARTE-CONSEQUENCES.md`, lot 0) : un geste, toute sa chaîne.
- Existant : ce qui fait déjà une partie de la chose, à **corriger, jamais recréer**.

## A. Données et règles fausses (lot 1, vérité serveur)

| # | Action ou correction | Existant à reprendre | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Seuil d'ouverture lu du seul réglage `groupe.minimum_lancement` (4 au 13/12 ; directeur, 13/12 : « le vrai existe il faut juste supprimer le doublon ») ; supprimer le doublon `demandes_creneaux.seuil_ouverture` (2), le 3 par défaut côté Flutter (`offre_horaire.dart`) et le 3 de la compétence programme ; le serveur refuse de créer une classe sous le minimum | `groupe.minimum_lancement` (`20261017110800`) ; `20261210207000/7100/7200` | 1 | CODÉ, NON PROUVÉ (lot 1-A, migrations `20261213300000` à `20261213300200`) |
| 2 | Aucune classe de test proposée nulle part (vitrine, moteur, placement, compteurs) | moteur #737 | 1 | PARTIEL, NON PROUVÉ (lot 1-A : vitrine, demandes, compteurs ; le moteur `private.moteur_*` reste à brancher sur `est_classe_test` / `est_compte_test`) |
| 3 | Vrais enseignants séparés des comptes de test | `nos_enseignants_v` | 1 | NON FAIT |
| 4 | Compteurs de la page Familles justes (« en classe », accord du pluriel) | #736 | 1 | NON FAIT |
| 5 | Plus de faux « refusé » dans le journal | journal #742 | 1 | NON FAIT |
| 6 | Langue de cours rangée à un seul endroit | `moteur_sujets` (`coalesce`) | 1 | NON FAIT |
| 7 | Enfants inscrits sans titulaire rattachés | S-COMPTES #731 | 1 | NON FAIT |
| 8 | Comptes sans profil expliqués et relancés | `EN-PAUSE…`, `RETOURS-TERRAIN-INSCRIPTIONS.md` | 1 | NON FAIT |

## B. Reconnaître l'élève et sa famille (lots 3 et 5)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 9 | Ligne d'identité : prénom, âge, langue, pays, situation | dossier #742 | 3 | NON FAIT |
| 10 | Famille avec ses frères et sœurs, d'un clic | arbre #736 | 5 | EXISTAIT, NON PROUVÉ (relevé LOT 5A du 14/12 : l'en-tête du dossier, `TeteDossier`, montre « Fait partie de la famille X », les frères et sœurs, chacun un lien vers son dossier, et « Ouvrir la famille » ; rien n'a été recréé) |
| 11 | Langues écrites en toutes lettres, jamais un code | `mots-rewayah` | 3 | NON FAIT |
| 12 | Pays en toutes lettres et drapeau (détail seulement) ; heure locale de la personne, Paris n'est plus la référence affichée | `DECISION-DRAPEAUX-2026-12-03.md` | 3 | NON FAIT |
| 13 | « Détails » fermé par défaut | dossier #742 | 3 | NON FAIT |
| 14 | Aperçus avec « Tout lire » | — | 3 | NON FAIT |
| 15 | Photo cliquable, en grand | — | 3 | NON FAIT |

## C. Situation et blocage (lots 1 et 3)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 16 | Phrase d'état calculée par le serveur, la même partout (ligne, volet, dossier, famille) | `CONTRAT-COMPORTEMENT` §4 | 1 puis 3 | NON FAIT |
| 17 | Liste de ce qui manque, chaque manque avec son geste | — | 3 | NON FAIT |
| 18 | Chronologie de la famille en mots humains | journal #742 | 3 | NON FAIT |
| 19 | Noter un contact hors application | NOTES-INTERNES #743 | 5 | CODÉ, NON PROUVÉ (LOT 5A : « Un contact hors de l'application » dans les notes internes, canal et jour, `noter_contact_eleve` ; la note dit « Appel, le … », son auteur et son heure) |

## D. Listes et tableau de bord (lot 3)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 20 | Une liste par situation : à placer, bloqués, demandes, en classe, pause ou vacances, partis | page Élèves #736 | 3 | NON FAIT |
| 21 | La ligne montre la situation | #736 | 3 | NON FAIT |
| 22 | « À faire aujourd'hui » | — | 3 | NON FAIT |
| 23 | Tableau de bord qui parle des élèves | E-BARRE #738 | 3 | NON FAIT |
| 24 | Résumé du matin refait | — | 3 | NON FAIT |

## E. Placement et regroupement (lots 1 et 4)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 25 | Corriger le moteur existant, ne pas en écrire un autre | moteurs #737, `MOTEURS.md` | 1 | NON FAIT |
| 26 | Le moteur lit les candidats sérieux : disponibilités converties, langues, public, genre, état du dossier | `nos_enseignants_v`, `candidature_reponses` | 1 | NON FAIT |
| 27 | Créneaux en formation comptés | `demandes_creneaux` | 1 | NON FAIT |
| 28 | Langue de secours prise « en réserve » (M3) | `DECISIONS-ARBITREES` M3 | 1 | NON FAIT |
| 29 | « Où le placer » classé, trois sortes de places (classe ouverte, créneau en formation, nouvelle classe) | S-PLACEMENT #734 | 4 | NON FAIT (LOT 4, 14/12 : non traité ; « où le placer » reste celui du dossier de l'élève, hors de la zone du lot 4 occupée par le lot 3-B) |
| 30 | Glissement d'horaire proposé | — | 4 | NON FAIT (LOT 4, 14/12 : aucune règle de glissement écrite ; à décider avant tout code) |
| 31 | Tableau de placement (maquette B) | maquette B | 4 | PARTIEL, NON PROUVÉ (LOT 4, PR #953 : la vue « Par créneau » a son dossier dans la page, style B ; le tableau de placement élève par élève n'est pas fait) |
| 32 | Regroupements proposés automatiquement, gestes de groupe | `CYCLE-DEMANDE-CRENEAU.md` | 4 | NON FAIT (LOT 4, 14/12 : `regroupements_conseilles` du lot 1 toujours sans écran) |
| 33 | Placer après un « D'accord » donné hors application | — | 4 | NON FAIT (LOT 4, 14/12 : non traité) |
| 34 | Changer de classe, suspendre, mettre en pause, reprendre, faire partir | S-PLACEMENT #734 | 4 | NON FAIT (LOT 4, 14/12 : `FeuilleTransfert` et `enregistrer_depart` inchangés ; gestes du dossier de l'élève, zone du lot 3-B) |
| 35 | Enseignants et élèves vus comme un seul ensemble au placement | — | 4 | PARTIEL, NON PROUVÉ (LOT 4, PR #953 : le dossier d'un créneau montre ensemble ses élèves et ses enseignants possibles, candidats compris ; pas encore au placement d'un élève seul) |

## F. Créneaux et vitrine (lots 1 et 4)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 36 | Tranche d'âge et genre par créneau | `ge_vitrine_coeur` | 1 | PARTIEL, NON PROUVÉ (lot 1-A : la vitrine écarte une classe enfant qui mêlerait adolescents et enfants ; les créneaux publiés n'ont toujours ni tranche ni genre) |
| 37 | La vitrine lit aussi la langue de secours | `ge_vitrine_coeur.sql:259` | 1 | CODÉ, NON PROUVÉ (lot 1-A, cartes de classes seulement, pas les cellules) |
| 38 | Moins de créneaux publiés, mieux choisis | vitrine | 4 | NON FAIT (LOT 4, 14/12 : vitrine non touchée) |
| 39 | Une vue par créneau : ses élèves, ses enseignants possibles, ce qui manque (4/5) | — | 4 | CODÉ, NON PROUVÉ (LOT 4, PR #953 : `dossier_creneau.dart`, ses élèves, ses enseignants possibles, ce qui manque au seuil du réglage `groupe.minimum_lancement`) |
| 40 | Prise en charge par un bouton, jamais à l'ouverture (`CONTRAT-COMPORTEMENT` §1) | `CYCLE-DEMANDE-CRENEAU.md:31` | 4 | CODÉ, NON PROUVÉ (LOT 4, PR #953 : bouton « Prendre en charge », l'ouverture n'écrit plus rien ; la phrase « Prise en charge par… » sur l'objet) |

## G. Contact (lot 5)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 41 | Un seul bouton WhatsApp, un seul composant | CONTACT-FAMILLE #741 | 5 | CODÉ, NON PROUVÉ (LOT 5A : `LigneWhatsappDirection` partout, les deux lignes recomposées de la page Famille et de la demande de créneau retirées) |
| 42 | « Demander le numéro » et « Ajouter le numéro » | #741 | 5 | CODÉ, NON PROUVÉ (LOT 5A, migration `20261214500000` installée en production sous la version 20261214090757, relevé du pilote du 15/12) |
| 43 | Écrire à plusieurs familles à la fois | annonces | 5 | NON FAIT |
| 44 | Courriels avec affiche | `affiches-rewayah` | 5 | NON FAIT |
| 45 | Langue du message selon la famille | `DECISION-ANNONCES-NOTIFS` | 5 | NON FAIT |
| 46 | Courriel d'invitation au foyer clair | — | 5 | NON FAIT |

## H. Modifier et pédagogie (lot 5)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 47 | Corriger toute donnée, la photo et la langue de cours, avec un motif | dossier #742 | 5 | CODÉ, NON PROUVÉ (LOT 5A : photo et langue de cours ; les autres données passent par `corriger_identite`, déjà là) |
| 48 | Niveau défini à la main, relié au programme | `programme-rewayah` | 5 | CODÉ, NON PROUVÉ (LOT 5A : « Définir l'étape », version publiée seulement) |

## I. Recherche (lot 3)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 49 | Une recherche sur tous les champs (nom, téléphone, e-mail, matricule), résultats groupés | recherche #347, #351, #361 | 3 | NON FAIT |

## J. Notifications et retours (lots 0, 2, 4)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 50 | Une notification ouvre le bon dossier | `DECISION-ANNONCES-NOTIFS` | 4 | CODÉ, NON PROUVÉ (lot 2 : liste blanche des dossiers ; LOT 4, PR #953 : « La classe peut ouvrir » ouvre le dossier de son créneau ; limite : un créneau hors de la première page lue n'est pas retrouvé) |
| 51 | Aucune action fantôme (bouton sans effet, effet sans bouton) | — | 0 puis chaque lot | NON FAIT |
| 52 | Un seul canal de message, en haut ; la vérité écrite sur l'objet | `avis_flottant.dart`, `local_feedback.dart` | 4 | PARTIEL, NON PROUVÉ (LOT 4, PR #953 : un seul canal, l'avis en haut, pour `LocalFeedback` et les pages des demandes de créneaux ; les textes de retour en ligne des autres écrans restent) |
| 53 | Réactivité : listes et compteurs changent ensemble | — | 2 | NON FAIT |

## K. Collaborateur invité (lot 6)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 54 | Mêmes pages, limitées par la mission | E-EQUIPE #740, S-EQUIPE #732 | 6 | NON FAIT |
| 55 | Numéro masqué | ANTIFUITE #730 | 6 | NON FAIT |
| 56 | Gestes activés par mission, sinon « Proposer à la direction » | — | 6 | NON FAIT |
| 57 | « Premiers pas » du collaborateur | — | 6 | NON FAIT |
| 58 | Missions existantes, environ 80 gestes, journal ; aucun outil extérieur | #740 | 6 | NON FAIT |

## L. Fiches (lot 7)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 59 | Fiches A4 et story : quatre fiches | maquettes du 13/12 (refusées) | 7 | NON FAIT |
| 60 | Scénarios : en classe, sans classe, en pause, suspendu ; paiement, présence, niveau, mot de l'enseignant | — | 7 | NON FAIT |
| 61 | Aucune donnée sensible ; prénom, âge et horaire permis (directeur, 13/12) | — | 7 | NON FAIT |
| 62 | Style de Claude Design, pied de page à médaillon, tableaux simples, signature QR, story refaite | `marque-rewayah`, `affiches-rewayah` | 7 | NON FAIT |

## M. Fluidité et inscriptions (lots 1 et 2)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 63 | Cibles de fluidité (retour < 200 ms, 90 Hz, première donnée < 1 s, p95 < 150 ms), mesurées avant et après | PR #943 (cache du texte) | 2 | NON FAIT |
| 64 | Inscriptions bloquées et comptes sans profil | `EN-PAUSE…` | 1 | NON FAIT |
| 65 | Admis qui n'ont jamais ouvert les horaires : liste et relance | — | 1 puis 3 | NON FAIT |

## N. Ce que les deux relectures ont ajouté (66 à 91)

| # | Action | Existant | Lot | État |
| :--- | :--- | :--- | :--- | :--- |
| 66 | Créneau de référence mis en avant dans la vitrine | vitrine | 4 | NON FAIT (LOT 4, 14/12 : vitrine non touchée) |
| 67 | Prévenir les familles compatibles en attente quand un créneau est publié | notifications | 4 | NON FAIT (LOT 4, 14/12 : aucune notification nouvelle ; demande une migration et la règle de compatibilité) |
| 68 | Proposer un autre horaire à une famille | — | 4 | EXISTANT NON RETOUCHÉ, NON PROUVÉ (« Proposer un autre créneau » de la page de la demande, CY-S2, à la minute ; le lot 4 n'y a rien changé) |
| 69 | Proposer une classe à un enseignant et recevoir son accord ; envoyer un candidat en entretien depuis le placement | `PLAN-TROIS-SALLES` | 4 | NON FAIT (LOT 4, 14/12 : les candidats sont montrés dans le dossier du créneau, sans geste « proposer la classe » ni « envoyer en entretien » ; aucun circuit d'accord de l'enseignant côté serveur) |
| 70 | Disponibilités des candidats lues une seule fois (aucun doublon par ligne de réponse) | `candidature_reponses` | 1 | NON FAIT |
| 71 | Comptes de test marqués une fois, exclus partout | — | 1 | PARTIEL, NON PROUVÉ (lot 1-A : geste `marquer_test` journalisé, sans écran ; moteur non branché) |
| 72 | Liste des admis jamais invités, relance groupée | — | 3 | NON FAIT |
| 73 | Fuseau horaire manquant signalé | — | 1 puis 3 | NON FAIT |
| 74 | Réponses reçues dans la boîte de l'académie reliées au dossier | — | 5 | NON FAIT |
| 75 | Mixité par réglage : petits et adolescents selon V11, jamais adolescents avec enfants, adultes séparés | V11 | 1 | PARTIEL, NON PROUVÉ (lot 1-A : jamais adolescents avec enfants dans la vitrine ; adultes séparés et réglage `classes.mixite_enfants` déjà en place, non modifiés) |
| 76 | Transfert vers un autre horaire ou un autre niveau | S-PLACEMENT #734 | 4 | NON FAIT (LOT 4, 14/12 : non traité) |
| 77 | Suspension par la direction, radiation, réinscription | — | 4 | NON FAIT (LOT 4, 14/12 : non traité) |
| 78 | Classe sous le minimum (alerte, fusion, dissolution) ; classe sans enseignant | `ETUDE-DOMAINE` situation 20 | 4 | NON FAIT (LOT 4, 14/12 : non traité) |
| 79 | Évaluation d'entrée (écrans à faire) | PR #739 (EV-S1) | 4 | NON FAIT (LOT 4, 14/12 : non traité ; PR #739 non reprise) |
| 80 | Absences répétées, séances à rattraper | — | 3 | NON FAIT |
| 81 | Signalements visibles sur les deux dossiers (C7) | — | 5 | NON FAIT |
| 82 | Changement de titulaire, second adulte, passage à 18 ans | — | 5 | NON FAIT |
| 83 | Fusionner les doublons ; comptes perdus visibles | V2-FUSION-DOUBLONS | 5 | NON FAIT |
| 84 | Journal daté complet (V2-EVENEMENTS) | journal #742 | 3 | NON FAIT |
| 85 | Paiement par élève et par mois | PAIEMENT-SUITE #735, V2-PAIEMENT-UN | 5 | NON FAIT |
| 86 | Listes utilisables : pages de 50 côté serveur, filtres, vues enregistrées, « Qui s'en occupe » et « Mes dossiers », gestes par ligne et par groupe, au moins 10 lignes à 1440 | `DECISION-LISTES` | 3 | NON FAIT |
| 87 | Photo de l'enfant exigée pour le placer | — | 4 | NON FAIT (LOT 4, 14/12 : la règle est décidée (ligne 87) mais aucun refus serveur n'est écrit dans les cinq chemins de placement ; demande une migration sur `placer_*` et `ajouter_eleve_groupe`, non faite) |
| 88 | Réglages des notifications (C8) ; décision concurrente : « déjà fait par X » (C6) | — | 6 | NON FAIT |
| 89 | Dossier de classe repris | PR #786 (CL-E3) | 4 | NON FAIT (LOT 4, 14/12 : branche CL-E3 non reprise) |
| 90 | Ménage des pages d'administration en double (V1-MENAGE) | `V1-INVENTAIRE-SURCOUCHES.md` | 3 | NON FAIT |
| 91 | Contacter par WhatsApp : une capacité par mission, sinon « Proposer à la direction » (arbitrage entre antifuite et contact) | #730, #741 | 6 | NON FAIT |

## Correspondance lots vers lignes

| Lot | Lignes |
| :--- | :--- |
| 0 | 51 (règle), carte des conséquences de tous les gestes ci-dessus |
| 1 | 1-8, 16 (serveur), 25-28, 36, 37, 64, 65 (serveur), 70, 71, 73 (serveur), 75 |
| 2 | 53, 63 |
| 3 | 9, 11-18, 20-24, 49, 65, 72, 73, 80, 84, 86, 90 |
| 4 | 29-35, 38-40, 50, 52, 66-69, 76-79, 87, 89 |
| 5 | 10, 19, 41-48, 74, 81-83, 85 |
| 6 | 54-58, 88, 91 |
| 7 | 59-62 |
