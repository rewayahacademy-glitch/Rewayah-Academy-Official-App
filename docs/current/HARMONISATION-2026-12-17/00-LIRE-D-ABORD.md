# Harmonisation globale : version finale (directeur, 17/12/2026)

Ordre du directeur (17/12/2026) : « Je veux une harmonisation globale de toute l'application. En commençant par
l'inscription et le paiement » ; « fixe-toi des objectifs clairs, comme on le ferait dans les grands groupes » ;
« Tout doit fonctionner comme un seul corps » ; « Tu es l'orchestrateur absolu ». Les activités ont commencé : il y a de
vrais élèves, de vrais enseignants, de vrais candidats. **Il n'y a plus de base de test : tout ce qui est fusionné se
voit en production.**

Ce dossier prévaut sur les plans antérieurs là où il tranche (demande explicite la plus récente du directeur). Il ne
les efface pas : `GESTION-ELEVES/PLAN-MAITRE-2026-12-13.md`, `CONTRAT-COMPORTEMENT-2026-12-13.md`,
`PARCOURS-ENSEIGNANT/CONTRAT-NAVIGATION.md` et les décisions datées restent la loi de ce qu'ils couvrent. Aucune donnée
personnelle ici : le dépôt est public.

## 0. Ce qui est faux, bloqué ou non prouvé, d'abord (relevés en production du 17/12/2026, lecture seule)

1. **Personne n'a jamais payé dans l'application.** 43 commandes Stripe en mode réel (3 foyers, du 01/11 au 12/12) :
   42 expirées, 1 jamais préparée, **0 payée**. 10 factures émises en tout ; 2 élèves suspendus pour impayé.
2. **La faille du remplacement est confirmée dans le code.** `private.remplacement_titulaire_entre` répond « vrai » dès
   qu'une ligne `joined` du titulaire existe pour la séance, **même s'il est ressorti au bout de 3 secondes**. Dès lors :
   plus de pré-alerte, la pré-alerte ouverte est close pour toujours (`remplacement_inutile`), plus d'absence
   automatique, plus d'alerte à la direction, et la séance n'est jamais déclarée « non tenue ». La règle des 60 s hors
   de la salle (`as_sorties_enseignant`) ne fait qu'un push à la direction : elle ne relance pas le remplacement.
3. **Trop de courriels, et le volume va exploser.** La pré-alerte de remplacement est en liste blanche courriel depuis
   le 01/11 : un courriel par enseignant candidat. 736 profils « enseignant » existent (candidats compris). Quand les
   candidats seront acceptés, **chaque retard d'un enseignant enverrait des centaines de courriels**.
4. **Le push est fragile** : 19 abonnements en tout ; 6 envois sur 12 en échec sur les 7 derniers jours.
5. **La promesse « examen sous 48 heures »** n'est ni dans l'application, ni dans les courriels, ni sur le site, ni en
   base, ni dans l'historique git : un candidat la cite (« it's said that review take less than 48 hours »). Elle vient
   d'un texte publié hors de l'application (annonce de recrutement, réseau social, groupe WhatsApp). **Le directeur
   doit la retirer à la source** ; côté application, aucun délai chiffré n'est promis (test
   `guide_candidat_test.ts` qui l'interdit déjà pour les courriels).
6. La machine de cette session n'avait pas Flutter : installé le 17/12 (3.47.9, la version de la CI).

## 1. Les attentes du directeur, reformulées

| # | Attente | Ce que « fini » veut dire |
| :- | :- | :- |
| E1 | Qui doit payer peut payer | Toute famille ou tout adulte qui a une somme due la voit, la paie en une fois, sans impasse, et voit l'accès suivre |
| E2 | Qui doit être payé l'est | Chaque enseignant voit chaque séance tenue devenir un montant, et le reçoit au versement mensuel ; le remplaçant aussi |
| E3 | Qui doit récupérer l'argent le récupère | Un remboursement dû part, arrive, et se voit à chaque étape ; l'académie voit ce qui est encaissé, dû, rendu |
| E4 | Une séance est tenue, ou remplacée | Un enseignant absent, en retard **ou sorti** déclenche le remplacement ; aucun passage éclair ne l'arrête |
| E5 | Le bon canal pour chaque message | Courriel pour la trace et l'argent ; push pour l'urgence ; l'application pour tout ; jamais N courriels pour une diffusion |
| E6 | Aucune fausse promesse | Aucun délai, aucun montant, aucune règle annoncée que l'application ne tient pas |
| E7 | Le collaborateur invité travaille sans erreur | Son espace charge tout ce que ses missions ouvrent, rien d'autre, sans « ne se charge pas » ni relance infinie |
| E8 | On ne sort jamais d'un espace par accident | Studio ⇄ compte personnel, fratrie ⇄ profil d'un enfant : facile à faire exprès, impossible à faire sans le vouloir |
| E9 | Tout est rapide et fluide | Pages qui s'ouvrent vite, défilement sans saccade, aucun trait fugitif à l'écran |
| E10 | La base est économe | Rien ne tourne pour rien ; chaque lecture passe par un index ; aucune tâche qui travaille quand rien n'est à faire |
| E11 | Le site public est léger | Il s'ouvre vite sur un téléphone moyen |
| E12 | Un seul corps | Chaque geste a sa chaîne de conséquences écrite et vérifiée ; chaque bouton qui écrit montre « en cours » ; chaque écran a ses états |

## 2. Objectifs chiffrés, par rôle

Chaque objectif devient un test (scénario SQL, test de widget ou mesure). Un objectif sans test n'est pas atteint.

### Famille (tuteur) et élève adulte
| Code | Objectif | Mesure |
| :- | :- | :- |
| FAM-1 | De « Payer » à « Paiement reçu » : 3 écrans au plus, montant identique au centime à celui calculé par le serveur | Test de bout en bout + scénario SQL |
| FAM-2 | 0 commande sans état final : toute commande est `paid`, `stale` ou `failed` au plus 30 min après sa création ; la famille voit la cause en une phrase | Scénario SQL sur la tâche de nettoyage |
| FAM-3 | Après le webhook, la facture est financée et la suspension levée en moins de 10 s ; l'accès à la salle suit sans relancer l'application | Scénario SQL + test |
| FAM-4 | Chaque somme due a un bouton « Payer » sur l'accueil du foyer et dans le compte ; aucun chemin de paiement ne mène à un écran vide | Test de widget de chaque point d'entrée |
| FAM-5 | Remboursement : la famille voit « demandé par la direction le … » puis « envoyé à votre banque le … » avec le délai annoncé par Stripe (pilote, 18/12 : « reçu par votre banque » est retiré, personne ne peut le savoir) | Scénario SQL + test |
| FAM-6 | Le retour (geste ou bouton) ne change jamais de profil ; changer de profil = toucher le sélecteur, qui dit le nom du profil cible | Test de navigation sur chaque racine de profil |

### Élève
| Code | Objectif | Mesure |
| :- | :- | :- |
| ELV-1 | Rejoindre sa classe : 2 touchers au plus depuis l'accueil | Test |
| ELV-2 | Si l'enseignant est absent ou sorti, l'élève lit « Votre enseignant arrive » puis « Un remplaçant arrive » ; jamais une salle muette | Scénario SQL de la phrase d'état + test |

### Enseignant
| Code | Objectif | Mesure |
| :- | :- | :- |
| ENS-1 | Une sortie de la salle de plus de `salle.sorties.delai_secondes` (60 s en production) pendant son cours relance le circuit du remplacement dans la minute qui suit | Scénario SQL temporel |
| ENS-2 | 0 cas où un passage de quelques secondes ferme définitivement une pré-alerte | Scénario SQL « entre 3 s, sort » |
| ENS-3 | Alerte de remplacement : en push et dans la cloche, jamais par courriel ; « J'accepte » → dans la salle en 60 s | Scénario SQL des canaux |
| ENS-4 | Chaque séance tenue devient une ligne de paie le jour même ; le remplaçant est payé à 100 % de la séance | Scénario SQL |
| ENS-5 | 0 réponse 403 sur un écran de l'enseignant (coordonnées de versement, horloge, capacités) | Journaux de l'API après fusion |

### Candidat enseignant
| Code | Objectif | Mesure |
| :- | :- | :- |
| CAN-1 | Aucun délai chiffré promis (examen, entretien, réponse) dans l'application, les courriels, le site | Test de texte (fr, en, ar) |
| CAN-2 | Chaque étape de la candidature dit son état en une phrase, la même partout | Test |

### Collaborateur invité (Studio)
| Code | Objectif | Mesure |
| :- | :- | :- |
| STU-1 | Après l'acceptation de l'invitation, 100 % des écrans ouverts par ses missions se chargent (0 « ne se charge pas ») | Parcours rejoué avec un compte de collaborateur de test, journal de l'API |
| STU-2 | Un écran non confié n'apparaît pas ; s'il est atteint par une adresse, il dit « pas dans vos missions », jamais une erreur | Test |
| STU-3 | Le contexte (Studio ou espace personnel) est toujours écrit à l'écran ; on en change par un seul sélecteur ; le retour n'en sort jamais | Test de navigation |

### Direction
| Code | Objectif | Mesure |
| :- | :- | :- |
| DIR-1 | Tableau de bord : premier contenu en moins de 1 s, complet en moins de 2 s ; 3 appels au serveur au plus au chargement | Mesure avant / après |
| DIR-2 | Défilement à 60 images par seconde sans saccade ; 0 trait fugitif | Profil de rendu, captures |
| DIR-3 | Courriels reçus par la direction : 1 résumé par jour au plus ; l'urgent arrive en push | Scénario SQL des canaux |

### Notifications (tous rôles)
| Code | Objectif | Mesure |
| :- | :- | :- |
| NOT-1 | Un événement adressé à plus de `notifications.seuil_diffusion` personnes (50) n'écrit jamais un courriel par personne | Scénario SQL |
| NOT-2 | Courriels non transactionnels : 1 par personne et par jour au plus (résumé) | Scénario SQL |
| NOT-3 | Abonnements push expirés retirés au premier refus définitif (404 / 410) ; taux d'échec sous 5 % | Requête après une semaine |

### Base et site
| Code | Objectif | Mesure |
| :- | :- | :- |
| BAS-1 | Aucune tâche planifiée à la minute ne lit une table entière quand rien n'est à faire (sortie par un `EXISTS` indexé) | Revue de `cron.job` + `EXPLAIN` |
| BAS-2 | 0 avertissement de performance « clé étrangère sans index » ou « `auth.uid()` réévalué par ligne » sur les tables lues par l'application | Conseiller Supabase |
| BAS-3 | p95 des fonctions des écrans principaux sous 150 ms | `pg_stat_statements` |
| SIT-1 | Accueil du site : moins de 500 Ko transférés, LCP sous 2,5 s sur téléphone en 4G | Lighthouse |

## 3. La méthode, pour que tout fasse un seul corps

1. **Carte des conséquences avant le code** (PLAN-MAITRE §1) : pour chaque geste du lot, la chaîne bouton → serveur →
   objet → listes → compteurs → autres rôles → ce qui en découle (paiement, présence, paie) → où l'on se retrouve. Elle
   est dans la PR. Un maillon sans vérification nommée est un maillon oublié.
2. **Un lot, une zone de fichiers, une plage de migrations.** Deux agents ne touchent jamais le même fichier.
3. **Les réglages du directeur se lisent dans `app_config`**, jamais en dur (règle n° 1 de CLAUDE.md).
4. **Chaque bouton qui écrit** a trois formes : prêt, en cours, puis l'état final (ou l'échec dit en mots) ; une action
   sensible (argent, droits, présence) attend le serveur (DECISION-FLUIDITE).
5. **Chaque écran** a ses états chargement, contenu, vide, erreur, hors connexion, et ne relance jamais à l'infini :
   trois essais espacés au plus, puis « Réessayer » à la main.
6. **Vérificateur indépendant** après chaque lot : un agent qui n'a pas écrit le lot rejoue la carte des conséquences.
7. **Fusion** : le pilote fusionne une PR verte ; il installe la migration **avant** la fusion quand l'écran en dépend,
   et vérifie en production après (lecture seule). Compter `DELETE`, `DROP`, `TRUNCATE` avant toute installation.
8. Mode d'emploi commun des agents : `GESTION-ELEVES/LIGNE/RUNBOOK-COMMUN.md`, plus `RUNBOOK-SUPPLEMENT.md` de ce
   dossier.

## 4. Les lots, dans l'ordre

| Lot | Objectifs | Cahier | Zone | Migrations | Agent |
| :- | :- | :- | :- | :- | :- |
| **H1 Paiement** | FAM-1 à 5, ENS-4, ENS-5 (versement), E3 | `H1-PAIEMENT.md` | paiement des familles, remboursement, paie des enseignants (lecture et correctifs) | `20261217100000`–`20261217199999` | Fable (étude des scénarios) |
| **H2 Séances et remplacement** | ENS-1, ENS-2, ELV-2 | `H2-SEANCES-REMPLACEMENT.md` | fonctions du remplacement, présence | `20261217200000`–`20261217299999` | Opus, sur spécification du pilote |
| **H3 Notifications** | ENS-3, DIR-3, NOT-1 à 3 | `H3-NOTIFICATIONS.md` | canaux courriel / push, diffusion | `20261217300000`–`20261217399999` | Sonnet, sur spécification du pilote |
| **H5-H6 Studio et contextes** | STU-1 à 3, FAM-6 | `H5-H6-STUDIO-CONTEXTES.md` | espace du collaborateur, sélecteur de contexte, retour | `20261217400000`–`20261217499999` | Opus |
| H4 Candidats | CAN-1, CAN-2 | dans ce fichier (§0, point 5) | textes du candidat | aucune | petit modèle |
| H7 Fluidité de la direction | DIR-1, DIR-2 | `H7-FLUIDITE.md` (après H1) | tableau de bord, coquille, rendu | `20261217700000`– | Opus |
| H8 Site public | SIT-1 | `H8-SITE.md` (après H1) | `site-public/` | aucune | Sonnet |
| H9 Base économe | BAS-1 à 3 | `H9-BASE.md` (après H2, H3 : mêmes tâches planifiées) | index, politiques, cron | `20261217900000`– | Sonnet |

Quatre agents au plus en même temps : H1, H2, H3, H5-H6 d'abord ; H7, H8, H9 ensuite.

### État des lots (pilote, nuit du 17 au 18/12/2026 ; « fait » = prouvé par le directeur en production, aucun ne l'est encore)

| Lot | PR | Dans `main` | Migration en production | Ce qui manque |
| :- | :- | :- | :- | :- |
| H3 Notifications | #985 | oui (`092f87f`) | **installées et vérifiées** (`h3_canaux_garde_courriel`, `h3_diffusion_et_push`) | preuve du directeur : iPhone réabonné au push à la prochaine ouverture de l'application |
| H2 Présence | #987 | oui (`a749780`) | **Installée le 18/12/2026 à 02:53 UTC** (version distante `20261218025317 h2_presence_reelle`), sur l'accord du directeur (« oui installe H2 »), après la confirmation des 2 `DROP` au serveur Supabase. Vérifié en lecture seule : les 11 corps remplacés ont l'empreinte attendue (définisseur, `search_path` vide) ; 6 fonctions nouvelles ; nouvel index des cycles présent, ancien retiré ; clé des candidats sur 3 colonnes ; 42 lignes de préparation (toutes au cycle 1) et 3 candidats, inchangées ; aucune fonction privée exécutable par `anon` ou `authenticated`, `anon` sans droit sur les deux RPC des enseignants ; `tache-minute` réussie à 02:53 et 02:54 ; aucune erreur ni alerte dans les journaux Postgres | le geste du directeur : un enseignant de test entre dans la salle 5 s puis ressort pendant son cours ; au-delà de `salle.sorties.delai_secondes` (60 s), une nouvelle pré-alerte part aux enseignants candidats |
| H1 Paiement | #986 | oui (`e1760c0`) | **installée et vérifiée** (version `20261217230758`) ; fonction `recharge-payer` redéployée (version 90) | un vrai paiement du directeur ; suite H1 (paie en file, états du remboursement) non commencée |
| H5-H6 Contextes | #988 | oui (`b878a0a`) | **installée et vérifiée** (version `20261217233540`) | connexion du directeur avec un compte de collaborateur ; STU-3 (sélecteur de contexte au téléphone) attend son ordre |
| H8 Site | #989 | oui (`f52826b`) | aucune | mesure sur le site en ligne ; décision sur la politique de cache |
| H2-bis Textes | #991 | oui (`dc667e9`) | aucune ; textes des notifications et courriels partis avec les fonctions à la fusion de #990 (le déploiement de `dc667e9` a échoué : GitHub a limité la recherche de la version « latest » de l'outil Supabase dans `deploy.yml`) | lecture par le directeur des phrases (fr, en, ar) ; fixer la version de l'outil dans `deploy.yml` (fichier protégé : ordre du directeur) |
| H9 Base | #990 | oui (`af6b221`) | **les trois migrations installées et vérifiées** : `h9_messagerie_lot` et `h9_index_et_rls` (`20261218001405`, `20261218001445`) ; `h9_publication_realtime` le 18/12 à 02:56 UTC (`20261218025655`), décidée par le pilote (Q2), après vérification qu'aucun écran ni abonnement actif n'écoute `session_shared_content` (0 abonnement en base, lecture seule par `select` et écriture par RPC dans `lib/`) : la publication porte les huit tables écoutées, la RLS et les 2 politiques de `session_shared_content` sont inchangées, aucune erreur dans les journaux | mesure en production du temps de la messagerie et de la charge du temps réel (statistiques de la base, après une journée d'usage) |
| H9-BIS Lectures lentes | #992 | oui (`47f70fb`) | **3 migrations installées et vérifiées le 18/12 vers 01:19** (`h9bis_direction_dossiers`, `h9bis_villes_proposees`, `h9bis_lister_enseignants` ; md5 des corps identiques au rejeu du pilote, droits inchangés, `anon` sans exécution) | mesure en production (statistiques de la base après une journée) ; `vitrine_pour_eleve` et `lister_candidatures` non accélérés |
| H4 Candidats | #993 | oui (`3788d57`, 18/12) | aucune ; Vercel déployé ; déploiement des fonctions Edge échoué (limite GitHub sur la version « latest » de l'outil, aucun code de fonction changé) | Q7 (phrases de refus et de pause), Q8 (courriel et push sur refus), Q9 (promesse « nous vous écrirons » du courriel et du push `retenu_entretien`, fausse) |
| H7 Fluidité | #995 | oui (`1fa42b3`, 18/12 vers 02:55 UTC) | aucune | preuve du directeur au téléphone (tableau de bord, une vraie séance) ; la minuterie d'une minute des alertes reste (signal `student_concern` absent) |
| H1-SUITE Paie en file, remboursement vu par la famille | #996 | oui (`c6ea49b`, 18/12) | **les deux migrations installées le 18/12 et vérifiées** : `h1_suite_paie_file` à 03:43 UTC (`20261218034339`) et `h1_suite_remboursement_famille` à 03:45 UTC (`20261218034550`). Vérifié en lecture seule : les 24 corps ont exactement l'empreinte du rejeu du pilote ; 4 colonnes de trace sur la file ; plafond d'une séance 10000 (100 $) et son déclencheur ; fonctions privées fermées à `anon` et `authenticated`, les 4 gestes ouverts au seul `authenticated` (garde direction, `aal2`) ; file passée de 20 lignes (12 séances) à 18 (10 séances, octobre) : seules les 2 lignes de novembre (14/11, 26/11) ont été fermées, avec 2 lignes d'audit ; aucun mouvement d'argent écrit ; aucune demande ni aucun fait de remboursement en base (rien ne change pour les familles avant le premier remboursement) ; `tache-minute` réussie ; aucune erreur dans les journaux | octobre réglé : les 10 séances (18 lignes) fermées « rien n'est dû » sur la décision du directeur du 18/12, migration `paie_octobre_seances_direction` installée à 05:14 UTC (`20261218051445`), file de paie vide ; Q11 (fonds engagé jamais sous zéro) non codé ; échec tardif d'un remboursement chez Stripe non traité ; le geste brut `decider_tresorerie_duree` n'est pas gardé contre une séance déjà payée (le geste de l'écran l'est) |
| H11 Gestes (attente des boutons) | #997 | oui (`c2259a6`, 18/12) | aucune | preuve du directeur : « Recevoir le lien » et « Continuer avec Google » montrent leur attente ; la cloche marque lu tout de suite. Restent 102 gestes sans attente reconnue dans la zone et 12 hors zone (`H11-GESTES.md` §5 et §6) : lot H11-SUITE |
| H12 Profils et réglages | #998 | oui (`3126fda7`, 18/12) | **installée et vérifiée le 18/12 à 04:41 UTC** (`20261218044146 h12_trace_compte` : deux déclencheurs actifs, fonctions définisseur à `search_path` vide, fermées à anon et authenticated, empreintes identiques au rejeu local, journaux sans erreur) ; « Secure email change » actif par défaut d'après la documentation de supabase-js (aucune demande de changement d'adresse jamais faite en base, donc non observé) | preuve du directeur : changer l'adresse d'un de ses comptes, recevoir deux courriels en français ; reste H12-BIS : largeur de `PageCompte` sur ordinateur, ville et fuseau à deux éditeurs, scénario H12 absent de `ci.yml` (fichier protégé) |
| H4-BIS Candidats, la vérité courte | #999 | oui (`dad59982`, 18/12) | **les trois migrations installées et vérifiées le 18/12** après le déploiement réussi des fonctions Edge : `h4bis_verite_entretien` 05:49 UTC (`20261218054940`), `h4bis_refus_pause_canaux` 05:50 (`20261218055046`), `h4bis_pas_clair` 05:51 (`20261218055127`) ; empreintes identiques au rejeu, contraintes validées, droits fermés, journaux sans erreur | preuve du directeur : refuser puis mettre en pause un candidat de test et lire la cloche et le courriel ; lire les « pas clair » dans les commentaires du guide. Restent : push jamais reçu par un candidat (`pending_kyc` écarté), textes es/pt non relus, contradiction de l'état « en pause », scénario absent de `ci.yml` |
| H10 Tableau de bord sans doublon | #1000 | oui (`9ede45bd`, 18/12) | aucune | preuve du directeur : son tableau de bord au téléphone et à l'ordinateur ; « Demandes à trancher » et « Élèves à placer » portent les nombres de leurs pages. Reste H10-BIS (« Dossiers à valider » recoupe le parcours des candidats, compteurs serveur d'avant les classes) |
| H10-BIS « Dossiers à valider » sans doublon, barre latérale alignée | #1010 | oui (`97e481d9`, 18/12) | `20261218102106 h10bis_tableau` installée à 10:21 UTC ; empreintes et droits identiques au rejeu local ; 0 personne hors parcours, la case disparaît | le directeur ouvre son tableau de bord : plus de case « Dossiers à valider » ; le nombre à côté de « Élèves et familles », dans la barre de gauche, est celui de la case « Élèves à placer » (geste 9) |
| H11-SUITE Attente des boutons | #1001 | oui (`17244578`, 18/12) | aucune | preuve du directeur : quelques boutons de la famille, de l'enseignant et de la direction montrent leur attente ; les interrupteurs bougent au toucher et reviennent si le serveur refuse. Restent 26 gestes hors zone (salle 15, candidature 5, finances 3, autres 3). Le test de la salle qui dépendait de l'heure réelle (début du chrono à « :42 ») est corrigé par le pilote (heure fixe dans le test) |
| H1-TER Facturation sans défaut | #1004 | oui (`20abbb7a`, 18/12) | **les trois migrations installées et vérifiées le 18/12 vers 07:41 UTC** (`h1ter_factures_nulles`, `h1ter_avis_avant_suspension`, `h1ter_remboursement_echoue`) ; `stripe-webhook` déployée | le directeur abonne le webhook Stripe aux trois événements de refus ; preuve : une facture de 0 $ n'apparaît plus comme due ; une suspension n'arrive jamais sans avis |
| H14-A Notifications sur iPhone | #1007 | oui (`28a782ec`, 18/12) | **installée et vérifiée le 18/12 à 07:46 UTC** (`h14a_push_iphone`) ; `push-envoi` déployée à 07:47 | le directeur réactive les notifications sur un appareil et appuie « Recevoir une notification d'essai » ; le pilote lit la forme du sujet et l'issue de l'essai |
| H14-B et H14-C Installer l'application (page `/installer`, ligne sur les accueils) | #1008, #1009 | oui (`21b5ec30`, `112097fe`, 18/12) | aucune migration ; application déployée (Vercel, `21b5ec30` à 09:47 UTC, `112097fe` à 09:54 UTC) | le directeur installe Rewayah sur son iPhone depuis la ligne de l'accueil, ouvre l'icône, active les notifications, reçoit la notification d'essai (geste 13 de sa page) ; reste : QR sur ordinateur, ligne du candidat sur ordinateur, lien dans les courriels (H15) |
| H15 Courriels de secours et lien d'installation dans les courriels | #1005 | oui (`d84ae465`, 18/12) | `20261218100518 h15_repli_sans_push` installée à 10:05 UTC, après le déploiement de `courriels-envoi` (10:02 UTC) ; empreintes identiques au rejeu local | pendant l'essai du remplacement, un enseignant de test sans notifications reçoit « Un remplacement se prépare » par courriel avec le bouton d'installation ; un enseignant dont le téléphone reçoit les notifications ne reçoit rien (geste 14) |
| H14 suite : la question au bon moment, la ligne du Compte, les candidats, le QR code sur ordinateur | #1011 | oui (`442603b6`, 18/12) | `20261218105243 h14_push_candidats_moments` installée à 10:52 UTC ; empreintes et droits des 8 fonctions identiques au rejeu local ; fonctions Edge déployées (run `50279956781`) ; application déployée à 10:59 UTC (run `50279956818`, « Controle du bundle SERVI » vert) | le directeur ouvre `/installer` sur son ordinateur et vise le code avec son téléphone ; un compte de candidat de test active les notifications depuis son dossier puis reçoit « Recevoir une notification d'essai » (geste 15) |
| H16 La caisse des familles ne passe jamais sous zéro (Q11) ; retrait du « Seuil d'absence » mort et de la durée minimale payée par élève | en cours (agent, 18/12 vers 11:00 UTC) | non | plage `20261219100000`– | tout |
| H17 Vérification indépendante du remplacement et des notifications, de bout en bout (ordre du directeur : « Assure-toi que les notifs marchent ») ; correctif F1 (le remplaçant retenu n'était jamais prévenu) et F2 (fausse proposition à l'équipe) | #1012 | oui (`a6083a60`, 18/12) | `20261218121425 h17_remplacant_prevenu` installée à 12:14 UTC, après le déploiement de `push-envoi` (v78) et `courriels-envoi` (v122) ; préflight identique (3 corps), empreintes, droits et réglage `courriels.repli_sans_push` identiques au rejeu local ; vérifié avant installation qu'une absence d'origine `auto` est toujours suivie d'une prise depuis A3-bis (les 2 cas sans prise datent des 01 et 02/11) | geste 16 du directeur. Restent, hors zone (H17 §5) : ELV-2 (phrase d'état de la salle venue du serveur), famille sans nouvelles pendant 30 min, rattrapage sans date (décision du 03/11, point 3 : 15 reportées, 0 date, toutes sur les comptes du directeur), DIR-3 (résumé quotidien absent), H2 point 6 (remplaçant sorti), `scenarios_h17_bout_en_bout.sql` à ajouter à `ci.yml` (garde-fou) |
| H11-TER Les 26 derniers boutons sans attente (salle, candidature, finances, autres) | en cours (agent) | non | aucune | tout |
| H12-BIS Le Compte tenu sur ordinateur ; une seule façon de changer de ville et de fuseau | en cours (agent) | non | plage `20261219300000`–, si nécessaire | tout |
| H13 Paie juste (PR 1 : réglages, partage au prorata, phrase par séance) | #1003 | oui (`44e9fdad`, 18/12) | **installée et vérifiée le 18/12 à 08:26 UTC** (`20261218082602 h13_paie_reglages_prorata`) : préflight identique à la production ; après installation, empreintes des 23 fonctions, contraintes et colonnes identiques au rejeu du fichier exact ; réglages 45 / 70 / 10 / 15, rien ne change à l'installation ; table des parts fermée et vide. L'historique de production garde un en-tête et un préflight rédigés par le pilote (texte différent du dépôt, état identique) | le directeur change « Durée minimale payée » dans ses réglages et lit la valeur ; une séance remplacée en cours de route montre deux lignes (titulaire, remplaçant) dans « Mes revenus ». |
| H13 Paie juste (PR 2 : contestation par l'enseignant, retenue d'un cours signalé) | #1006 | oui (`039e354c`, 18/12) | **installée et vérifiée le 18/12 à 08:59 UTC** (`20261218085916 h13_contestation_signalement`) : texte = fichier du dépôt ; préflight identique ; empreintes des 23 fonctions, contraintes et colonnes identiques au rejeu ; délai de contestation 30 jours (réglage) ; table des examens fermée et vide ; avis par cloche et push, jamais par courriel | le directeur conteste un cours avec un compte d'enseignant, le retrouve dans « Séances à décider », décide ; puis retient la paie d'un autre cours depuis la paie de l'enseignant (geste 12 de sa page) |

## 5. Arbitrages du pilote (17/12/2026), sur délégation du directeur (« Tu es l'orchestrateur absolu »)

1. **Les alertes de remplacement ne partent plus par courriel** (amende la liste blanche du 01/11 pour
   `remplacement_pre_alerte` et `remplacement_avertissement`). Raison : une alerte qui doit être prise dans la minute ne
   sert à rien dans une boîte de courriel, et elle multiplie les envois par le nombre d'enseignants. Push et cloche.
2. **La direction ne reçoit plus de courriel par incident de séance** (`remplacement_personne_en_salle`,
   `seance_reportee_direction`) : push et cloche, plus un résumé quotidien.
3. **Une diffusion n'est jamais un envoi par personne** : au-delà de 50 destinataires, une annonce (une ligne, lue par
   chacun), un push envoyé par lots, et un courriel seulement si la direction marque l'annonce « importante », envoyé par
   l'API d'envoi groupé du fournisseur (`/emails/batch`, 100 par appel).
4. **Présence d'un enseignant = présence réelle**, pas « est entré une fois » : après une sortie de plus de
   `salle.sorties.delai_secondes`, la séance redevient « sans enseignant » et le circuit unique du remplacement reprend.
5. **Le retour ne change jamais de contexte** (profil, Studio) : on change de contexte par le sélecteur, au même endroit
   partout (le cercle Compte), qui écrit le nom du contexte cible.
6. **Un report d'avant H18 reste à la direction seule** (18/12, 16 h) : les 15 reports sans échéance lus le 18/12
   n'apparaissent ni dans « Aujourd'hui » de l'enseignant ni sur l'accueil de la famille ; la direction les lit dans le
   planning et peut les dater. Raison : l'application ne leur a promis aucune date ; quatre sont ceux de la classe de
   Thierno (vraie famille, compte suspendu depuis le 15/11, vendredis 20/11 à 11/12). Contrôle : scénario H18 « D bis ».
7. **Une séance dont aucun élève ne peut entrer (tous suspendus ou partis) ne lance ni alerte de remplacement ni
   report** (18/12, 16 h ; à coder, lot suivant des séances, avant le vendredi 25/12) : sans élève, il n'y a pas de cours
   à rattraper, et l'alerte à toute l'équipe est du bruit. La direction garde la ligne dans le planning.
8. **H21, la bio de l'enseignant** (directeur, 18/12 : « version 2 et tu permets à l'enseignant accepté de le modifier
   dans son profil, "la bio" ») : la bio est la carte du haut de la fiche, stockée dans `teacher_profiles.mot_presentation`
   (aucune colonne nouvelle) ; tant qu'elle est vide, l'académie l'écrit à partir des réponses ; les rubriques (Coran,
   riwayat, élèves) restent écrites par l'académie ; le serveur refuse téléphone, courriel et lien ; aucune relecture
   préalable par la direction (règle déjà écrite au commentaire de la colonne).
9. **Un mois à la fois par défaut** (directeur, 18/12 vers 16 h UTC, vidéo : « Pour chaque personne, par défaut, il
   ne peut payer qu'un seul mois. On ne peut pas accumuler. […] Ça doit être activable pour plusieurs mois dans les
   réglages de l'admin ») : lot H22. Réglage `paiement.mois_max`, 1 par défaut. En un paiement, un profil paie au plus
   ce nombre de mois, ce qui est dû compris ; **ce qui est dû se paie toujours en entier** (le couper laisserait
   l'élève bloqué) ; avec 1, un profil qui doit quelque chose paie ce qu'il doit, sinon un mois. Les remises de
   paiement d'avance (5 % dès 3 mois, 10 % à 12) ne s'appliquent que si le réglage le permet ; aucune page ne les
   promet tant qu'il est à 1. Même lot : une facture couverte par un accès offert, une bourse ou un prix spécial
   accordé après son émission est recalculée (2 factures de novembre réclamées à tort au 18/12, dont une vraie
   famille qui avait payé hors de l'application).
