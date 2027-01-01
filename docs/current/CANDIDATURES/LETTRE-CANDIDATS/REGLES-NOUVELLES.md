# Ce que la lettre aux candidats dit et que l'application ne fait pas (20/11/2026)

## 11/12/2026 : le guide prime (décision du directeur)

> « le guide et l'application. Le guide est déjà en vigueur. Il est déjà en vigueur côté enseignant. Donc, il prime. Et tous les restes, ce sont des faux problèmes. » (directeur, 11/12/2026)

Partout où l'application contredit le guide (`LETTRE-fr.md`, en ligne depuis le 21/11/2026), **l'application change** ; quand le guide est muet, la règle écrite la plus récente de `docs/current/` s'applique. Plus aucune ligne n'attend une question au directeur. Lot **GUIDE-PRIME**, branche `claude/guide-prime` : trois migrations (`20261211210000_guide_prime_paie_decembre.sql`, `20261211211000_guide_prime_arabe_langue_de_cours.sql`, `20261211212000_guide_prime_assiduite.sql`), **aucune installée** ; rien n'est prouvé par le directeur en production. « Fait » ci-dessous veut dire « codé et testé localement sur une base neuve », pas plus.

| # | Ce que dit le guide | Ce que faisait l'application (fichier:ligne, `main` du 11/12) | Correction | État |
| --- | --- | --- | --- | --- |
| P1 | 47 % adulte, environ 45 % enfant (partie 4) | 45 % codé par #853, mais daté du 01/01/2027 (`supabase/migrations/20261211143000_paie_45_47_absence_moitie.sql:129`) | La paie de `v2.3.0` s'applique dès le 01/12/2026 (table `politique_paie_effet`, `private.pai_politique_au`) ; les familles restent sous `v2.2.0` en décembre | Fait (GUIDE-PRIME, `20261211210000`). Les séances de décembre déjà payées avant l'installation : **corrigées par PAIE-SUITE** (`20261211260000_paie_suite_correction_decembre.sql`, branche `claude/paie-suite`, non installée) : une écriture d'écart en trésorerie par séance (ajout seul, motif « correction : guide en vigueur au 01/12/2026 »), vue par l'enseignant sous la séance et par la direction dans son relevé ; une séance que l'ancienne règle payait 0 (classe sans présent) est payée par le chemin ordinaire. Le nombre de corrections est dit à l'installation (NOTICE) |
| P2 | Élève absent : moitié de sa part pour la séance (parties 5 et 13) | Même date du 01/01/2027 (#853) ; absence excusée = absence ; classe vide « à l'heure » = 5 minutes (`20261211143000…sql:206`) | Dès le 01/12/2026 ; absence excusée : moitié (le guide ne fait pas d'exception) ; « à l'heure » = avant 8 minutes (guide, partie 6), lu dans `remplacement.perte_acces_minutes` | Fait (GUIDE-PRIME) |
| P3 | Les montants en dollars sont donnés (environ 24 $, 30 $, 70 à 180 $ par classe) | Aucun écran ne les contredit (le guide lui-même les affiche) ; la règle « pourcentages seulement » vivait dans `DECISION-TARIFS-2026-10-18.md:94` et `.claude/skills/savoir-rewayah/SKILL.md:55` | Règle amendée : les montants du guide peuvent être redits aux enseignants et aux candidats ; pourcentages seulement pour la répartition montrée aux familles | Fait (documents, GUIDE-PRIME) |
| P4 | Le remplaçant reçoit 100 % de la séance (partie 6) | Déjà vrai : la paie suit l'enseignant effectif (`supabase/migrations/20261124900000_paie_fenetre.sql:354`) | Rien | Conforme (vérifié dans le code le 11/12, non prouvé en réel) |
| P5 | Gains de remplacement versés à partir d'un montant minimum fixé par la direction (partie 6) | Rien : les versements sont notés à la main (`supabase/migrations/20261110710000_versements_paie_notes.sql:89`), sans seuil | Un réglage de la direction et un relevé des gains de remplacement retenus sous le seuil | Codé par **PAIE-SUITE** (`20261211261000_paie_suite_minimum_remplacant.sql`, branche `claude/paie-suite`, non installée) : sous le minimum, les gains de remplacement sont gardés et reportés, jamais perdus ; le relevé de la direction et le total à recevoir de l'enseignant en tiennent compte, avec le motif. **Aucun montant fixé** (le guide n'en donne pas) : 0 tant que la direction ne le fixe pas (`fixer_minimum_remplacement`). Écran de la direction : codé par **REGLAGES-PAIE**, PR #890 (Finance > Paie des enseignants, « Changer le minimum » ; arbitrage du 11/12/2026 : le mois en cours ou un des onze suivants, jamais un mois passé, 0 permis) |
| P6 | Classe reçue en cours de mois : payée sur les séances restantes (partie 5) | Déjà vrai : la paie s'écrit séance par séance à la clôture (`supabase/migrations/20261012120101_x2_17_treasury_triggers.sql:401`) | Rien | Conforme (par construction) |
| P7 | « Tant que ce point manque, la paie du mois attend » (partie 5) | Le point de fin de séance n'est pas dans `main` (branche `claude/point-de-seance`) ; l'arbitrage du 03/12 (point 6) disait « seules les séances sans point attendent » | Le guide prime : c'est la paie du mois qui attend (écrit dans `DECISION-TARIFS` §11/12) | **Codé par POINT-DE-SEANCE, PR #883 (branche `claude/point-de-seance-2`, migration `20261211294000_point_de_seance.sql`, non installée)** : le point de fin de séance (lot 6, repris de la branche du 13/11) ; une séance close du mois, avec un présent, sans point, depuis l'installation, fait attendre le **versement** du mois (le montant reste calculé) ; l'enseignant le voit dans ses revenus avec les séances et le geste pour écrire le point, la direction dans son relevé ; le versement ne se note pas et Wise met l'enseignant à part ; le point tient lieu de cahier. Détail : `pedagogie/lots/LOT-6-POINT-DE-SEANCE.md`. Non prouvé par le directeur |
| P8 | Les remises (plusieurs enfants, nouveau converti, autres cas) ne touchent jamais la part de l'enseignant (partie 4) | Déjà vrai : la paie vaut taux × élèves × durée, sans lire le prix payé (`20261211143000…sql:480`) ; une remise de nouveau converti passe par un tarif particulier de la direction | Rien | Conforme |
| P9 | Versement au plus tard le 5 ; fermetures et pauses non payées (partie 5) | Pas de séance, pas de paie (conforme) ; le versement est noté à la main, sans échéance surveillée | Rien dans ce lot | Conforme pour le calcul. **Codé par ALERTES-SERVEUR, PR #884 (11/12/2026)** : à partir du 3 du mois (fuseau comptable), chaque administrateur est prévenu une fois si un enseignant au relevé positif du mois écoulé n'a aucun versement noté (`private.as_paie_versements_manquants`, tâche des 3, 4 et 5 ; notification `paie_versement_manquant`, écran « Noter un versement fait ») ; migration non installée, non prouvé |
| L1 | L'arabe est une langue de cours ; classe arabophone, enseignant arabophone (partie 3) | `ar` était déjà une langue de cours active, mais écartée de la file des entretiens et des nombres de la vitrine (`supabase/migrations/20261210198600_of_s1_entretiens.sql:183`, `private.of_nombres_profil`), et du nom des langues en entretien (`lib/features/admin_candidatures/entretiens_premier.dart:61`) ; le questionnaire disait « L'arabe n'est pas une langue de cours » | Filtre retiré (serveur et écran), texte du questionnaire corrigé (fr, en, ar), `savoir-rewayah` §5 et `DECISION-TARIFS` corrigés | Fait (GUIDE-PRIME, `20261211211000`) |
| L2 | Une classe s'ouvre à 3 élèves ; 3 à 5 enfants, 3 à 6 adultes (partie 4) | Base : ouverture à 3, 5 enfants, 6 adultes (conforme) ; `programme-rewayah` disait 4 ; la base garde un plafond de 4 débutants (`politiques_commerciales.capacite_debutant`) | `programme-rewayah` §5 corrigé (3 pour ouvrir) | Fait pour l'ouverture ; **lot suivant : plafond des débutants à 5** (nouvelle version de la politique, publiée par la direction) |
| L3 | Les cours individuels sont étudiés, sans date (partie 7) | Rien, et rien n'est promis | Rien | Conforme |
| A1 | Salle ouverte 20 minutes avant ; avertissement à 3 ; trop tard à 8 ; remplaçant à 11 au plus (partie 6) | 3, 8 et 11 minutes : conformes (`app_config` `remplacement.*`) ; la salle n'ouvre qu'à 5 minutes, l'avant-salle (caméra, micro) à 20 (`supabase/migrations/20261210211000_c1_salle_ouvre_5_minutes_avant.sql:149`, décision du 03/12 sur le coût de LiveKit) | Ouvrir la salle à 20 minutes pour l'enseignant | Codé par **SALLE-20-ENSEIGNANT**, PR #885 (`20261211296000_salle_20_enseignant.sql`, non installée). Arbitrage de l'agent du 11/12/2026 entre le guide et la décision du 03/12 sur le coût : l'enseignant reçoit son jeton dès `salle_ouverture_enseignant_minutes` (`app_config`, 20, borné de 5 à 60) ; élève, tuteur et visite restent à 5 minutes, **sauf** si l'enseignant est déjà dans la salle (dernier évènement de présence = entrée) : l'élève entre alors dès l'ouverture de l'enseignant. Côté application, l'enseignant n'a plus d'étape « Essayer la caméra et le micro ». Non prouvé en production |
| A2 | Remplacé une fois : rien ; si cela se répète : des avertissements ; si cela continue : la classe passe à un autre (parties 6 et 13) | Rien | Table `avertissements_assiduite`, déclencheur sur `remplacements_seance` : 1er remplacement non prévenu rien, 2e et 3e avertissement à l'enseignant, 4e la direction prévenue que la classe est à confier (sur 90 jours ; nombres réglables par la direction, le guide n'en fixe pas) ; l'absence déclarée ne compte pas ; textes de notification fr, en, ar | Fait (GUIDE-PRIME, `20261211212000`). Pas d'écran de lecture pour l'enseignant (la cloche suffit ; `mes_avertissements_assiduite()` existe) |
| A3 | Absence prévenue avec dates de départ et de retour ; remplaçant temporaire ; non-retour = perte de la classe (partie 6) | Une absence se déclare séance par séance (`remplacements_seance.evenement = 'absence_declaree'`), sans date de retour | Une absence sur une période, ses remplacements, l'alerte au non-retour | Codé par ABSENCE-PERIODE (`20261211295000`, branche `claude/absence-periode`, PR #886), non installé. Arbitrages de l'agent, réglables : préavis 1 jour, 30 jours au plus, annonce 180 jours avant au plus, chaque séance au remplacement 48 h avant elle ; non-retour = direction prévenue (A4 : rien n'est retiré) |
| A4 | Perdre une classe ne fait pas perdre l'accès (partie 6) | Vrai : rien ne retire l'accès ; A2 ne fait que prévenir la direction | Rien | Conforme |
| A5 | Enseigner ailleurs est permis, sauf aux mêmes heures (partie 13) | Aucune règle, aucun texte validé ni code ne l'interdit (recherche du 11/12 dans `TEXTES-VALIDES/`, `supabase/migrations/`, `assets/i18n/`) | Rien | Conforme |
| A6 | Hors de la salle plus de 30 secondes : l'application vous en sort et prévient la direction (partie 10) | L'enseignant n'était jamais coupé (`lib/core/tc_classe/garde_hors_application.dart:75` dans `main`, HORS-SALLE-1 du 12/11) | Après le délai (`salle.sorties.delai_secondes`, 30), l'application sort l'enseignant d'un cours (jamais d'un entretien) et appelle `signaler_sortie_enseignant` ; le serveur vérifie, écrit l'heure, prévient chaque administrateur (`enseignant_sorti_salle`) | Fait (GUIDE-PRIME). Une application tuée n'appelle rien : **codé par ALERTES-SERVEUR, PR #884 (11/12/2026)** : le serveur lit le journal de présence (`session_events`) chaque minute et note une sortie de l'enseignant effectif d'un cours au-delà du délai, non signalée par l'application, une seule fois par sortie, jamais pour un entretien (`private.as_sorties_enseignant`, même notification) ; migration non installée, non prouvé |
| A7 | La visite d'une enseignante est toujours faite par une femme (partie 10) | Aucune règle de genre à l'attribution d'une mission de contrôle ni à l'entrée de la direction (`private.c29_attribuer_mission_controle`, `public.entrer_observation`) | `private.visite_genre_permis` dans les deux | Fait (GUIDE-PRIME, `20261211212000`) ; **amendée le 01/01/2027** (directeur : « un accès dans toutes les salles ouvertes ») : la direction **visible**, sous le nom « Direction », rejoint toutes les salles ; la visite sans être vu garde la règle. Guide réécrit (`20261227100100`) |
| C1 | Une formation à l'application avant la première classe (partie 7) | Rien dans l'application | Geste de l'académie, pas une fonction de l'application | Hors application (rien à coder) |
| C2 | Un matricule officiel, sans format (partie 7) | `RA-26-4817` (`DECISION-IMMATRICULATION-2026-10-12.md`) | Le guide ne donne aucun format : rien | Conforme au guide (le format « #xxxxxx@ra » reste un souhait à part, non urgent) |
| C3 | Retrait, suppression des données par support@rewayahacademy.com ; reprise pendant 7 jours (partie 12) | Reprise : en production (#662) ; suppression sur demande : traitée par la direction | Rien | Conforme (suppression : geste de la direction) |
| C4 | Praxis ne décide rien (partie 11) | Praxis en pause | Rien | Conforme |

PAIE-SUITE (11/12/2026) ferme P5 et la correction des séances de décembre (ligne P1) : codé et testé localement sur une base neuve, rien n'est installé ni prouvé en production.

## 18/12/2026 : quand une séance est payée (H13, ordre du directeur)

> « Quand est-ce que le prof mérite un tarif de cours ? Actuellement, je pense que c'est 45 minutes. Il faut que ce réglage soit fonctionnel pour qu'on puisse changer cela. Et éviter tout litige. » (directeur, 18/12/2026)

Le guide (`LETTRE-fr.md`) ne dit nulle part quand une séance est payée en entier, ni comment se paie une séance où l'enseignant est remplacé en cours de route : il ne promet ni 45 minutes, ni un partage. Rien ne le contredit ; l'application ajoute des règles que le guide ne dit pas, notées ici pour qu'une prochaine version du guide les reprenne. Lot **H13**, branche `claude/h13-paie-juste`, migration `20261218600000_h13_paie_reglages_prorata.sql`, **non installée**, rien n'est prouvé par le directeur en production. Détail : `docs/current/HARMONISATION-2026-12-17/H13-PAIE-JUSTE.md`.

| # | Ce que l'application fait (H13) | Ce que dit le guide | État |
| --- | --- | --- | --- |
| P10 | Un enseignant présent dans la salle au moins la durée réglée par la direction (45 minutes pour les enfants, 70 pour les adultes au départ, page des réglages, « Paie des enseignants ») est payé pour toute la séance ; en dessous, ses minutes de présence. La valeur employée est écrite sur la séance ; un changement ne touche jamais une séance déjà comptée | Rien (ni durée, ni minutes) | Codé (H13, PR #1003), non installé |
| P11 | Un remplacement pendant la séance : la séance se partage entre les enseignants selon leurs minutes de présence (par exemple 20 et 40 minutes : un tiers et deux tiers) ; un remplaçant pris la veille qui ne vient pas n'a rien, l'enseignant qui a fait le cours a tout | « Le remplaçant reçoit 100 % de la séance » (partie 6), vrai pour un remplacement de toute la séance | Codé (H13, PR #1003), non installé |
| P12 | Sous chaque séance de « Mes revenus », une phrase dit pourquoi elle est payée cette durée (minutes de présence, durée réglée, partage) | Rien | Codé (H13, PR #1003), non installé |
| P13 | L'enseignant peut contester la paie d'une séance, en une phrase, depuis « Mes revenus », jusqu'à 30 jours après la fin du mois de paie de la séance (réglage de la direction) ; la direction relit ses entrées et sorties mesurées, maintient le montant ou en fixe un autre, avec une phrase que l'enseignant lit sous la séance ; prévenu par la cloche et le push, jamais par courriel | Rien | Codé (H13 PR 2, branche `claude/h13-paie-juste-contestation`, migration `20261218600100`), non installé |
| P14 | Quand une famille, un élève ou la direction signale une séance, la direction peut retenir la paie de cette séance seule : le reste du mois est versé ; l'enseignant lit que la séance est signalée et par qui (famille, élève, direction), puis la décision ; la note de la direction ne lui est jamais montrée | Rien | Codé (H13 PR 2), non installé |

Toutes les lignes ci-dessous (20/11) sont **fermées par ce tableau** : une ligne marquée « lot suivant » reste à faire sous le nom donné, sans question au directeur.


Ordre du directeur (20/11/2026) : « Pour les nouvelles règles introduites qui ne font pas partie de
l'app tu les mentionnes dans le repo... Comme tout ce qui a été ajouté ici et qui n'existe pas ou
contradictoire. »

La lettre (`LETTRE-fr.md`) est validée par le directeur. Chaque ligne ci-dessous est une phrase de la
lettre qui n'a **pas** son équivalent dans l'application, ou qui contredit une règle écrite. Tant
qu'une ligne est ouverte, la lettre promet quelque chose que l'application ne tient pas.

**Avant de toucher à la paie, au remplacement, aux absences d'un enseignant, aux langues de cours, aux
remises ou au droit de lire la lettre : lire ce fichier.** Une ligne se ferme par une décision écrite
dans la source de vérité nommée, puis par le code ; on note alors la PR.

Légende de l'état : **contraire** (une règle écrite dit autre chose) ; **absent** (rien dans
l'application) ; **non vérifié** (peut exister, personne ne l'a lu dans le code le 20/11).

## Paie

| # | Ce que dit la lettre | État | Source à changer |
| --- | --- | --- | --- |
| P1 | Part de l'enseignant : 47 % pour les adultes, **environ 45 % pour les enfants** (suivi des enfants après le cours) | **tranché le 03/12/2026 : le guide a raison** (45 % enfant, 47 % adulte, `DECISION-TARIFS` §03/12) ; **codé le 11/12 sur `claude/paie-45-47` (politique `v2.3.0`, 190 centimes par élève présent et par heure, en vigueur le 01/01/2027) ; à fermer avec le numéro de PR, l'installation et la preuve du directeur** | `DECISION-TARIFS-2026-10-18.md`, `tarifs-2026-10-18.json`, politique commerciale en base |
| P2 | Élève absent : l'enseignant reçoit **la moitié de sa part** pour la séance | **tranché le 03/12/2026 : le guide a raison** (moitié pour une séance manquée, jamais pour un mois abandonné sans payer) ; **codé le 11/12 sur `claude/paie-45-47` (moitié si le mois est payé, rien sinon, motif par séance) ; à fermer avec le numéro de PR, l'installation et la preuve du directeur** | mêmes sources, calcul de la paie |
| P3 | Les **montants** en dollars sont donnés aux candidats inscrits | contraire : pourcentages seulement (décision du 22/10) | `DECISION-TARIFS` (§22/10), `savoir-rewayah` §4 |
| P4 | Le remplaçant reçoit **100 %** de la paie de la séance | non vérifié | calcul de la paie, remplacements |
| P5 | Les gains d'un remplaçant sont versés à partir d'un **montant minimum** fixé par la direction | absent ; montant non fixé | décision à prendre |
| P6 | Une classe reçue **en cours de mois** : payée sur les séances restantes | non vérifié | calcul de la paie |
| P7 | La paie du mois **attend** tant que le point de fin de séance manque | codé par POINT-DE-SEANCE (11/12/2026, migration `20261211294000`, non installée) : le versement du mois attend, le calcul non | paie, `programme-rewayah` §5 |
| P8 | Remise aux **nouveaux convertis**, jamais imputée à l'enseignant | absent du fichier des tarifs | `tarifs-2026-10-18.json` |
| P9 | Versement au plus tard le **5** du mois suivant ; fermetures (Ramadan, Aïd) et mois de pause d'un élève non payés | conforme aux textes ; non vérifié dans le calcul | paie |

## Langues et classes

| # | Ce que dit la lettre | État | Source à changer |
| --- | --- | --- | --- |
| L1 | **L'arabe est une langue de cours** ; une classe d'élèves arabophones reçoit un enseignant arabophone | contraire : décision du 22/10 (`savoir-rewayah` §5, `langues_cours`) | décision à écrire, `langues_cours`, compétences |
| L2 | Une classe s'ouvre à **3 élèves** | contradiction déjà connue : 3 (tarifs) contre 4 (programme) | `programme-rewayah` §5, base |
| L3 | L'académie **étudie des cours individuels**, sans date | absent (annonce seulement) | aucune, tant que rien n'est décidé |

## Assiduité, remplacement, absences

| # | Ce que dit la lettre | État | Source à changer |
| --- | --- | --- | --- |
| A1 | Salle ouverte 20 min avant ; avertissement à 3 min ; alerte à 8 min ; remplaçant à 11 min au plus | conforme aux réglages `remplacement.*` (lus le 20/11) ; salle de l'enseignant à 20 min : codé par SALLE-20-ENSEIGNANT, PR #885 (11/12/2026) | si un réglage change, la lettre change |
| A2 | Un enseignant remplacé souvent reçoit des **avertissements**, puis perd la classe | absent ; nombre d'avertissements non fixé | décision à prendre, puis code |
| A3 | Une **absence prévenue** à l'avance (date de départ et de retour) : remplaçant temporaire ; non-retour à la date = perte de la classe | non vérifié | remplacements |
| A4 | Perdre une classe **ne fait pas perdre l'accès** : l'enseignant se déclare disponible pour d'autres classes | non vérifié | attribution des classes |
| A5 | **Enseigner ailleurs est permis**, sauf aux mêmes heures | absent (règle nouvelle) | à écrire (code de conduite ou contrat) |
| A6 | Hors de la salle **plus de 30 secondes** pendant son cours : l'enseignant est sorti et la **direction prévenue** | absent pour l'enseignant (la règle des 30 s existe pour les élèves, retirée de l'entretien) | salle |
| A7 | Visite de contrôle sans prévenir ; une enseignante est **toujours visitée par une femme** | visite : existe ; choix d'une visiteuse : non vérifié | contrôle |

## Parcours du candidat

| # | Ce que dit la lettre | État | Source à changer |
| --- | --- | --- | --- |
| C1 | Une **formation à l'application** avant la première classe | non vérifié | parcours enseignant |
| C2 | Un **matricule officiel** (le directeur veut le format « #xxxxxx@ra », la lettre ne donne pas de format) | contraire : `RA-26-4817` (`DECISION-IMMATRICULATION-2026-10-12.md`) ; lot à part, « pas urgent » | décision et lot à part |
| C3 | Retrait de la candidature, suppression des données par **support@rewayahacademy.com** ; reprise possible pendant 7 jours | reprise : en production (#662) ; suppression sur demande : non vérifié | |
| C4 | Praxis **en pause**, en réglage avant relance | conforme au 20/11 | |

## Qui peut lire la lettre

| # | Règle du directeur (20/11) | État |
| --- | --- | --- |
| D1 | **Seulement les enseignants, et les candidats enseignants qui ont accepté leurs accords** | dans `main` (PR 665), non prouvé par le directeur |
| D2 | **Le serveur doit décider aussi** | dans `main` (PR 665) ; `lire_lettre_candidats` installée en production le 21/11/2026 et vérifiée par empreinte ; non prouvé par le directeur |

## Interactions du guide (directeur, 20/11/2026, 23 h)

| # | Règle | État |
| --- | --- | --- |
| I1 | La page ne s'appelle plus « lettre » | en cours : « Guide de l'enseignant » (choix de l'agent, à confirmer) |
| I2 | Les lecteurs commentent ; la direction et Praxis lisent et répondent ; les autres lecteurs ne voient pas les commentaires | serveur et page de la direction écrits le 21/11/2026 (GUIDE-COMMENTAIRES, migration `20261130972000`, page « Commentaires du guide » sous Opérations, `/admin/operations/guide`). **Circuit à part, hors de la messagerie** (directeur, 21/11). Reste : Praxis qui répond (en pause), un badge des fils en attente |
| I3 | « J'aime » et « Pas clair » par partie, nombres visibles de tous | serveur écrit le 21/11/2026 (GUIDE-AVIS, migration `20261130971000`, `lire_interactions_guide`, `donner_avis_guide`) ; « Commenter » masqué tant que I2 n'existe pas |
| I4 | Praxis reste en haut et suit la lecture | fait sur la branche : la tête de page (titre court « Guide de l'enseignant » et bande de Praxis) reste fixe, le corps défile seul. **Écart daté à `DECISION-DEFILEMENT-2026-11-01.md`** (« rien de gros collé au-dessus du contenu »), **confirmé par le directeur le 21/11/2026 (« Oui, tête fixe »)**, pour cette page seulement ; la tête reste sous les 160 points de WEB-BUREAU B6 (garde verte) |
