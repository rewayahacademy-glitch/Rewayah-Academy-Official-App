# H13 : une paie juste, sans litige (directeur, 18/12/2026)

Ordre du directeur, 18/12/2026 : « Il faut aussi revoir la logique de paie. Quand est-ce que le prof mérite un tarif
de cours ? Actuellement, je pense que c'est 45 minutes. Il faut que ce réglage soit fonctionnel pour qu'on puisse
changer cela. Et éviter tout litige. Il faut éviter que le prof se plaigne qu'il a enseigné, mais qu'il n'a pas été
payé. Ou bien, il faut éviter aussi qu'il soit payé alors qu'il n'a pas bien enseigné. »

Sources qui restent la loi : `docs/current/DECISION-TARIFS-2026-10-18.md` (points 7 et 8), la politique `v2.3.0`
(migration `20261211143000`), `docs/current/paie/COMPTAGE-DES-MINUTES.md`, H1-SUITE (`H1-SUITE.md`, la file
« Séances à décider »), H2 (`H2-SEANCES-REMPLACEMENT.md`, la présence réelle).

## 0. En bref, pour le directeur

- **Aujourd'hui, le réglage « Durée minimale payée » (45 minutes) de votre page des réglages ne sert à rien.** La paie
  lit une autre valeur, écrite dans la politique tarifaire (45 minutes pour un cours d'enfants, 70 pour un cours
  d'adultes), que vous ne pouvez pas changer. Après ce lot, la ligne de vos réglages est la vraie : changer 45 en 40,
  c'est payer en entier tout cours d'enfants tenu au moins 40 minutes, dès le cours suivant.
- **La règle d'un cours, en une phrase** : l'enseignant présent au moins la durée réglée (45 minutes pour un cours
  d'enfants de 60) est payé le cours entier ; en dessous, il est payé les minutes où il était vraiment là. Chaque
  minute est mesurée par la salle, pas déclarée.
- **Chaque cours porte sa phrase**, sur la page « Mes revenus » de l'enseignant : « Payé en entier : vous étiez là 52
  minutes sur 60, il en faut 45. » ou « Payé 30 minutes : vous étiez là 30 minutes sur 60, il en faut 45 pour le cours
  entier. » L'enseignant voit la règle et sa mesure, il n'a pas à deviner.
- **Un remplacement pendant le cours se partage** : si le titulaire a fait 20 minutes et le remplaçant 40, chacun est
  payé ses minutes. Avant ce lot, tout allait au dernier arrivé, et le titulaire qui avait enseigné 20 minutes ne
  recevait rien.
- **L'enseignant peut contester** un cours, avec une phrase, jusqu'à 30 jours après la fin du mois payé (réglable).
  La contestation arrive dans votre file « Séances à décider » avec les heures d'entrée et de sortie mesurées ; vous
  maintenez (avec une phrase) ou vous fixez un montant. Votre décision s'écrit sur le cours ; l'enseignant est prévenu
  par la cloche et le push, jamais par un courriel.
- **Un cours signalé par une famille** : vous pouvez retenir la paie de ce cours seul, avec la raison. Le reste du mois
  est payé normalement ; ce cours n'entre pas dans l'export Wise tant que vous n'avez pas décidé, et l'enseignant lit
  pourquoi il attend.
- **La faille « entrer quelques secondes et ressortir »** est fermée par H2 (installé) : un enseignant n'est présent que
  si sa connexion est ouverte, ou fermée depuis moins de 60 secondes (`salle.sorties.delai_secondes`) ; au-delà, la
  classe redevient « sans enseignant » et l'alerte de remplacement repart. H13 ferme le versant argent de la même
  faille : la paie compte les minutes réellement passées dans la salle, pas « il est entré une fois ». Quelqu'un qui
  entre 5 secondes est payé 0 minute.

## 1. Ce qui existe, relu en production le 18/12/2026 (lecture seule)

| Fait | Preuve |
| :- | :- |
| La durée qui donne droit au cours entier est lue dans `politiques_commerciales.duree_due_enfant_minutes` (45) et `duree_due_adulte_minutes` (70), toutes versions depuis `v2.0.0` | corps de `private.pai_due_seance`, md5 `02bfb896…` |
| `app_config.session_paid_minimum_minutes` = 45 n'est lu par aucune fonction de paie (seulement par `public.demander()`, demande de changement de règle) | recherche dans `pg_proc` |
| `app_config.absence_threshold_minutes` = 10 n'est lu par aucune fonction du serveur | recherche dans `pg_proc` |
| Présence minimale d'un élève (10 min) et preuve d'une classe vide (15 min) : table `politique_regles_paie` (`v2.3.0`), immuable | migration `20261211143000` |
| La paie d'un cours va entière à l'« enseignant effectif » (`c29_enseignant_effectif_session` : le remplaçant de la dernière prise, ou le premier entré des deux après la prise) | `pai_releve_seances`, `bf1_prestations` |
| Les minutes tenues sont celles de l'enseignant effectif seul : un titulaire qui a fait 20 minutes avant d'être remplacé reçoit 0 ; un remplaçant qui a pris mais n'est jamais venu fait partir le cours à la direction (« durée non mesurée ») même si le titulaire a enseigné, sauf quand le titulaire a reçu le premier jeton de la salle après la prise (A3-bis) | `pai_minutes_enseignant`, `a3bis_premier_entre` |
| Aucun « relevé mensuel envoyé à l'enseignant » n'existe : l'enseignant lit « Mes revenus » à tout moment | code |
| Aucun moyen pour une famille de signaler un cours : `student_concern` va de l'enseignant à la direction | `deposer_student_concern` |
| Les fonctions remplacées ont, sur une base nue rejouée, exactement le même corps qu'en production (md5 identiques) | voir §9 |

## 2. Les réglages (page des réglages de la direction, section « Paie des enseignants »)

| Réglage | Clé `app_config` | Départ | Bornes | D'où vient la valeur de départ |
| :- | :- | :- | :- | :- |
| Durée payée en entier, cours d'enfants | `session_paid_minimum_minutes` (existante) | 45 | 1 à 240 | la valeur déjà réglée, égale à `duree_due_enfant_minutes` de la politique en vigueur |
| Durée payée en entier, cours d'adultes | `paie.duree_due_adulte_minutes` | 70 | 1 à 240 | `duree_due_adulte_minutes` de la politique en vigueur, recopiée par la migration |
| Présence minimale d'un élève | `paie.presence_eleve_minutes` | 10 | 1 à 120 | `politique_regles_paie.presence_minutes_min` de la politique en vigueur |
| Présence de l'enseignant pour une classe vide | `paie.classe_vide_minutes` | 15 | 1 à 120 | `politique_regles_paie.classe_vide_preuve_minutes` |
| Délai pour contester un cours (PR 2) | `paie.contestation_jours` | 30 | 1 à 365 | `DECISION-TARIFS` point 7 |

- **Règle 1 du dépôt** : `session_paid_minimum_minutes` existait (« Durée minimale payée », 45) et ne servait à rien :
  elle devient la vraie valeur, plutôt qu'une clé neuve à côté. Les autres clés n'avaient pas d'équivalent.
  `absence_threshold_minutes` (« Seuil d'absence », 10) ne veut pas dire la même chose (un retard à l'arrivée, pas un
  temps de présence) : elle n'est pas reprise, et reste morte (signalé au pilote).
- Un déclencheur sur `app_config` refuse toute valeur qui n'est pas un entier dans ses bornes, quel que soit l'écran
  qui écrit (`private.h13_valider_reglage`).
- La paie lit ces réglages **au moment où elle compte le cours** (`private.h13_reglage`, sans aucune valeur par
  défaut) et **écrit sur le cours la valeur employée** (`paie_seances_motifs` : durée due, fenêtre, minutes mesurées,
  minutes payées, présence minimale, preuve de classe vide). Rien n'est rétroactif : un cours déjà compté garde ses
  valeurs ; un cours compté après le changement prend la nouvelle.
- **Réglage absent ou illisible** : le cours part à la direction (« Séances à décider », cause « réglage absent »),
  jamais une valeur inventée.
- Les cours des politiques d'avant décembre (`v1.0.0` à `v2.2.0`) gardent leur ancien calcul s'ils sont recomptés
  (rien de rétroactif).
- Les surcharges par profil (`rule_overrides`, « Règles individuelles ») ne sont pas lues par la paie : la durée payée
  est la même pour tous (0 surcharge en production).

## 3. Un cours, une règle

1. La **fenêtre payable** : du début prévu à la fin prévue, au plus la durée du public (`seance.duree_minutes_enfant`
   60, `seance.duree_minutes_adulte` 90) — inchangé (`private.pai_fenetre`).
2. Les **minutes mesurées** : la connexion réelle de l'enseignant à la salle dans la fenêtre (reconnexions
   additionnées, chevauchements comptés une fois) — inchangé (`private.presence_mesure`).
3. **Minutes payées** = la fenêtre entière si les minutes mesurées atteignent la durée réglée ; sinon les minutes
   mesurées (jamais plus que la fenêtre).
4. Montant = taux par élève et par heure × poids des élèves × minutes payées (politique `v2.3.0`, inchangé).

Exemples, cours d'enfants de 60 minutes, durée réglée 45 :

| Présent | Payé | Phrase |
| :- | :- | :- |
| 52 min | 60 min | « Payé en entier : vous étiez là 52 minutes sur 60, il en faut 45. » |
| 44 min | 44 min | « Payé 44 minutes : vous étiez là 44 minutes sur 60, il en faut 45 pour le cours entier. » |
| 30 min | 30 min | « Payé 30 minutes : vous étiez là 30 minutes sur 60, il en faut 45 pour le cours entier. » |
| 5 s | rien | le cours part à la direction (« durée non mesurée »), comme aujourd'hui |

« Payé alors qu'il n'a pas bien enseigné » : la mesure ne voit que la présence. Ce qui relève de la qualité passe par
la retenue d'un cours signalé (§6) et par la contestation (§5), qui laissent une trace écrite.

## 4. Remplacement pendant un cours (DECISION-TARIFS point 8)

Point 8 : « chaque enseignant est payé au prorata de ses minutes mesurées dans la salle. Le point de fin de séance
revient à l'enseignant présent à la fin. La preuve des 15 minutes, pour une classe entière absente, revient à
l'enseignant attendu à l'heure du début. »

- **Cours partagé** = un cours où au moins une prise de remplacement est écrite (`remplacement_pris` ou
  `remplacement_designe_admin`), pour une politique qui porte les réglages de paie (`v2.3.0` et après), sans durée ni
  montant décidés par la direction.
- Enseignants comptés : le titulaire du cours et chaque remplaçant pris. Chacun est mesuré dans la même fenêtre.
- **Minutes payées du cours** = la fenêtre si la **somme** des minutes atteint la durée réglée, sinon la somme (jamais
  plus que la fenêtre). Montant du cours calculé comme au §3 avec ces minutes.
- **Part de chacun** = montant du cours × ses minutes / la somme ; ses minutes payées = minutes payées du cours × ses
  minutes / la somme. Arrondis par le plus fort reste : les parts font toujours exactement le montant du cours.
- Somme nulle : le cours part à la direction, comme aujourd'hui.
- La preuve des 15 minutes d'une classe vide se mesure sur l'**enseignant attendu à l'heure du début** (le dernier
  remplaçant pris avant le début, sinon le titulaire) ; si elle est faite, le montant se partage comme ci-dessus.
- Le point de fin de séance reste à l'enseignant effectif (inchangé) ; un titulaire remplacé n'est jamais en retard de
  point pour ce cours.
- Le minimum de versement des remplacements (P5) s'applique comme aujourd'hui aux montants de remplacement du mois :
  la part d'un remplaçant est un montant de remplacement, la part du titulaire n'en est pas un.
- **Écriture** : un seul mouvement `remuneration_due` par cours, inchangé (la trésorerie ne bouge pas) ; la part de
  chacun s'écrit dans `public.paie_seance_enseignants` (une ligne par enseignant compté), en même temps et une seule
  fois, comme les motifs.
- **Limite connue** : si le titulaire reste connecté pendant que le remplaçant enseigne (cas rare : un titulaire
  remplacé est refusé à l'entrée), leurs minutes se chevauchent et le cours se partage entre les deux, mais le total ne
  dépasse jamais la fenêtre.

Exemple, cours d'enfants de 60 minutes : titulaire 20 min, remplaçant 40 min → somme 60 ≥ 45 → cours entier ;
titulaire 20 min payées, remplaçant 40. Titulaire 10, remplaçant 30 → somme 40 < 45 → 40 minutes payées : 10 et 30.

## 5. Contester un cours (PR 2, DECISION-TARIFS point 7)

- **Qui** : un enseignant compté pour ce cours (titulaire ou remplaçant). **Quand** : jusqu'à la fin du mois payé plus
  `paie.contestation_jours` jours (le mois payé est celui où la paie du cours est écrite, sinon celui de la fin du
  cours ; aucun « relevé mensuel » n'existe, la fin du mois payé en tient lieu). Réglage absent : la contestation est
  acceptée (jamais un droit perdu à cause d'un réglage manquant).
- **Comment** : « Je conteste » sur le cours, une phrase obligatoire. Une contestation par enseignant et par cours.
- **Où elle arrive** : la file « Séances à décider » de la direction, cause « contestée », avec la phrase, les minutes
  et les heures d'entrée et de sortie mesurées de chaque enseignant compté.
- **Décisions** : « Maintenir » (avec une phrase) ou « Fixer un montant » pour cet enseignant (avec une phrase,
  plafond `paie.seance_montant_max_mineur`). Un montant fixé sur un cours déjà payé s'écrit en correction
  (`source_type` `correction`, `regle` `remuneration_contestation`, `source_id` = la contestation), jamais en modifiant
  l'écriture d'origine.
- **Trace** : la décision s'écrit sur la contestation (qui, quoi, quand, la phrase). L'enseignant est prévenu par la
  cloche et le push (`paie_contestation_decidee`), jamais par un courriel ; la direction par la cloche et le push
  (`paie_contestation_deposee`).

## 6. Cours signalé par une famille (PR 2)

- Aucune famille ne peut aujourd'hui signaler un cours dans l'application. La direction, quand une famille lui signale
  un cours (message, appel), **retient la paie de ce cours** depuis la file ou le relevé, avec la raison écrite.
- Tant que la retenue est ouverte : la paie de ce cours seul attend (montant nul et « en attente » dans le relevé, donc
  hors de l'export Wise et du versement) ; le reste du mois est payé normalement. L'enseignant lit : « La paie de ce
  cours attend une décision de la direction : … » (la raison).
- Décisions : « Payer comme prévu » (la retenue se lève, avec une phrase) ou « Fixer un montant » (correction, comme
  au §5).

## 7. La chaîne des conséquences (règle 2)

| Geste | Enseignant | Remplaçant | Direction | Famille | Argent écrit | Relevés, versement, Wise |
| :- | :- | :- | :- | :- | :- | :- |
| La direction change une durée réglée | rien sur les cours déjà comptés ; la phrase du cours suivant cite la nouvelle durée | idem | la ligne montre la nouvelle valeur ; refus en une phrase hors bornes | rien | rien | rien de rétroactif |
| Un réglage manque | le cours dit « attend la direction » | idem | le cours entre dans la file, cause « réglage absent » ; « Reprendre » après avoir remis le réglage | rien | rien tant qu'il n'est pas repris | hors relevé payable |
| Un cours se clôt (non partagé) | la phrase du §3 sur « Mes revenus » | — | relevé inchangé | rien | 2 mouvements, comme avant ; motifs + valeurs employées | inchangé |
| Un cours partagé se clôt | sa part et sa phrase (« Vous avez fait 20 minutes de ce cours… ») | sa part, comptée en remplacement | une ligne par enseignant dans le relevé ; chacun a sa part | rien | 2 mouvements pour le cours ; une ligne par enseignant dans `paie_seance_enseignants` | chacun dans son relevé ; le remplaçant suit le minimum P5 |
| L'enseignant conteste | « Contestée le … » sur le cours, sa phrase | idem pour sa part | une ligne « contestée » dans la file ; cloche et push | rien | rien | le cours reste payé comme calculé jusqu'à la décision |
| La direction maintient | la décision et sa phrase ; cloche et push | — | la ligne quitte la file | rien | rien | inchangé |
| La direction fixe un montant | le nouveau montant et la phrase ; cloche et push | — | la ligne quitte la file | rien | une correction (2 mouvements) | le relevé et Wise prennent le nouveau montant |
| La direction retient un cours signalé | « attend une décision de la direction : … » | idem | la ligne « retenue » dans la file | rien (aucun écran famille) | rien | ce cours sort du montant du relevé et de Wise |
| La direction lève la retenue | le montant revient | idem | la ligne quitte la file | rien | rien | le cours rentre dans le relevé et Wise |

## 8. Ce qui bouge par rapport à l'application actuelle

| Ce qui bouge | Où | Phrase du directeur |
| :- | :- | :- |
| La ligne « Durée minimale payée » quitte la liste générale des réglages et entre dans la section « Paie des enseignants », renommée « Durée payée en entier, cours d'enfants » avec une description vraie (l'ancienne disait le contraire de la règle) | page des réglages | « Il faut que ce réglage soit fonctionnel pour qu'on puisse changer cela » |
| Trois lignes neuves dans la même section (adultes, présence d'un élève, classe vide), puis une quatrième en PR 2 (délai de contestation) | page des réglages | idem |
| Une phrase sous chaque cours de « Mes revenus » | page de l'enseignant | « éviter que le prof se plaigne qu'il a enseigné, mais qu'il n'a pas été payé » |
| « Je conteste » sur chaque cours (PR 2) | page de l'enseignant | idem, et DECISION-TARIFS point 7 |
| Les causes « contestée » et « retenue » dans la file « Séances à décider » (PR 2) | Finance, paie des enseignants | « éviter aussi qu'il soit payé alors qu'il n'a pas bien enseigné » |

## 9. Valeurs et choix pris par l'agent (à confirmer ou corriger par le directeur)

1. `session_paid_minimum_minutes` devient la durée des cours d'enfants (règle 1) ; les adultes ont leur clé.
2. Bornes : durées 1 à 240 minutes, présences 1 à 120, contestation 1 à 365 jours.
3. Prorata pur des minutes mesurées (point 8 à la lettre), total plafonné à la fenêtre ; le chevauchement éventuel se
   partage (§4, limite).
4. Les écarts de correction de décembre (`remuneration_correction`, PAIE-SUITE) restent à l'enseignant effectif.
5. Délai de contestation compté depuis la fin du mois payé (aucun relevé mensuel n'existe).
6. Réglage du délai absent : la contestation est acceptée.
7. Une contestation par enseignant et par cours ; la décision est définitive.
8. La retenue d'un cours signalé est posée par la direction (aucun bouton côté famille dans ce lot).

## 10. Ce qui n'est pas fait

- Aucun bouton « signaler ce cours » pour les familles : il faudrait un écran famille, hors du brief.
- `absence_threshold_minutes` reste un réglage mort de la page (à supprimer ou à brancher : question au pilote).
- Le guide de l'enseignant (`LETTRE-fr.md`) ne cite aucune durée de 45 minutes : rien à brancher ; les lignes P10 à
  P12 (durée réglée, partage au prorata, phrase par séance) sont ajoutées à
  `CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md` ; la contestation y sera ajoutée par la PR 2.
- **Le scénario `supabase/tests/scenarios_h13_paie_juste.sql` n'est pas dans `.github/workflows/ci.yml`** : le
  garde-fou interdit `.github/` aux agents. Au pilote de l'y ajouter, après `scenarios_paie_suite_minimum.sql`.
- La « durée minimale payée » existe aussi **par élève** (Opérations, règles individuelles d'un élève,
  `rule_overrides`, `CleRegle.minimumPayable`) : la paie ne l'a jamais lue et ne la lit toujours pas (0 ligne en
  production le 18/12). La paie se compte par enseignant et par séance, pas par élève : cette surcharge n'a pas de
  sens pour la paie ; à retirer de la feuille d'un élève (question au pilote, pas au directeur).

## 11. Preuves locales (PR 1)

- Base nue : `stub_auth.sql`, puis les 751 migrations (celles de `main` du 18/12 au matin, après #994, #998 et la paie
  d'octobre, plus H13), puis la migration H13 rejouée une seconde fois : sans erreur.
- `scenarios_h13_paie_juste.sql` : 32 contrôles verts (52, 30 et 44 minutes ; réglage changé entre deux séances ;
  réglage illisible puis remis ; remplacements 20 + 40, 10 + 30, remplaçant absent, classe vide ; relevé, prestations,
  phrases ; droits ; écriture d'un réglage par la direction en `authenticated`, refus hors bornes).
- Les 481 scénarios de `supabase/tests/` rejoués avec et sans la migration H13 (après la fusion de `main` du 18/12) : les mêmes 9 échecs anciens des deux
  côtés (`fuseaux_connus`, `ge_socle`, `h9_publication`, `mix_s1`, `pe_a4_comptes_egares`, `photo_candidature_figee`,
  `photo_lecture_courante`, `reglages_classes`, `x2_15_incidents` : aucun de la paie), aucun échec nouveau ; tous
  les scénarios de la paie passent (`paie_*`, `h1_suite`, `point_de_seance_paie`, `guide_prime_paie`, `a3bis_*`).
- Captures R3, vraies polices, dans `docs/current/captures/E2E/h13-paie-juste/` : la section « Paie des enseignants »
  de la page Règles (1280 et 1440 en français et en arabe, 390 en français ; `test/capture/h13_paie_juste_capture_test.dart`),
  la feuille d'un réglage ouverte (1280 et 1440), et la phrase de paie sous chaque séance de « Mes revenus » (390, 1280 et
  1440, en français, en arabe et en anglais ; groupe « Captures H13 » de `h13_paie_juste_test.dart`). Données de
  démonstration ; elles prouvent le rendu, pas un parcours en production.
- Le déclencheur des réglages est `SECURITY DEFINER` : la direction écrit en `authenticated` et n'a pas l'usage du
  schéma privé où vivent les bornes (trouvé par la relecture des scénarios : sans cela, toute écriture de la page des
  réglages échouait, même sur une autre clé).
