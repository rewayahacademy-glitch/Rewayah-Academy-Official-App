# H18-BIS : une séance dont aucun élève ne peut entrer ne lance ni alerte de remplacement ni report (18/12/2026)

Arbitrage 7 du pilote (18/12/2026, 16 h, `00-LIRE-D-ABORD.md` §5 de la copie du pilote) : « Une séance dont aucun élève
ne peut entrer (tous suspendus ou partis) ne lance ni alerte de remplacement ni report : sans élève, il n'y a pas de
cours à rattraper, et l'alerte à toute l'équipe est du bruit. La direction garde la ligne dans le planning. »

Branche `claude/h18bis-sans-eleve`, partie de `claude/h18-nouvelle-date` (H18, PR #1022, pas encore dans `main`), puis
fusionnée avec sa tête `b7cce36f78` (qui contient `main` et H21). Production lue en lecture seule (projet
`gggmtelinlpseweouyav`) ; rien n'y a été écrit, installé ni envoyé.

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé ni fusionné.** La migration `20261220100000_h18bis_sans_eleve.sql` attend le pilote. Elle exige
   H18 (`20261219400000`) installée : son préflight refuse sinon, et refuse aussi si l'un des corps lus ou remplacés a
   changé (empreintes au §4). Le 18/12 à 17 h UTC, H18 n'était pas encore installée en production.
2. **Ce soir (18/12, 18 h UTC, 21 h à La Mecque), la séance de la classe d'une vraie famille dont le seul élève est suspendu passera par
   l'ancien circuit** : pré-alerte à l'équipe, alerte à la direction, report à 18 h 30. H18-BIS ne peut pas être installée
   avant (H18 s'installe après cette séance). Cinquième report de cette classe.
3. **Le 19/12 à 16 h UTC (19 h à La Mecque), une classe active sans aucun élève a sa séance.** Si H18 est installée et pas H18-BIS, elle
   sera reportée avec une échéance de 48 h ; le 21/12 vers 16 h 30, l'application lui fixera une nouvelle date et
   préviendra l'enseignant (§6, point f). **Installer H18-BIS avant le 19/12 à 16 h UTC évite ce report et cette nouvelle
   date.** Si ce n'est pas possible, la direction peut fixer elle-même ou ignorer ce report ; rien n'est perdu.
4. **Non prouvé en production** : rien de ce lot n'a tourné chez une vraie personne. Preuves locales seulement :
   Postgres 16 nu (`stub_auth`, toutes les migrations, le scénario du lot : 33 vérifications), tests Flutter du planning.
5. **Le scénario `supabase/tests/scenarios_h18bis_sans_eleve.sql` n'est pas dans `.github/workflows/ci.yml`**
   (`.github/` interdit) : au pilote de l'ajouter.
6. **Quatre anciens scénarios ont reçu un élève qui peut entrer** dans leurs classes vides (§7) : sans cela, la règle
   nouvelle y supprimait exprès les alertes qu'ils vérifient. Ce qu'ils vérifient n'a pas changé ; chacun est vert avant
   et après la migration.
7. **Laissé tel quel, à savoir** (hors du circuit automatique ou hors de la zone du lot) :
   - les reports **déjà créés** (les 15 d'avant H18, et ceux qu'H18 créerait avant H18-BIS) ne sont pas retirés : ils
     restent à la direction comme avant (point f d'H18 inchangé) ;
   - la **sortie d'un enseignant de la salle** (plus de `salle.sorties.delai_secondes`) reste signalée à la direction
     même sans élève (`private.as_sorties_enseignant`, inchangé) : c'est un autre fait ;
   - une **absence déclarée à la main** (par l'enseignant ou la direction) suit son chemin habituel, messages compris ;
     à T + 30, la séance est quand même annulée sans report, et le planning montre « sans élève » à la place de
     l'absence ;
   - l'**enseignant** voit sa séance « annulée », sans la phrase : aucun écran de l'enseignant ne lit encore le motif
     d'une annulation (hors zone : la salle et la journée sont à d'autres lots) ;
   - sous l'ancienne politique `v1.0.0` (deux essais), une séance annulée ne compterait plus dans le prorata d'un premier
     mois ; aucune facture d'aujourd'hui n'y est soumise (politiques `v2.x`, sans essai, facture sur l'horaire de la
     classe) ;
   - un élève « en retard de paiement » sans suspension écrite compte, lui aussi, comme un élève qui ne peut pas entrer
     (c'est la porte de la salle) ; le relevé de production du §8 ne compte que les suspensions écrites.
8. **Mots à ajouter à `mots-rewayah`** (`.claude/` interdit hors de mon arbre) : aucun mot nouveau à l'écran hormis les
   deux phrases du planning, citées au §1.

## 1. Pour le directeur

**Ce qui change.** Quand aucun élève d'une classe ne peut entrer à une séance (tous suspendus pour un paiement en
retard, ou la classe n'a plus d'élève), l'application ne cherche plus de remplaçant :

- l'enseignant n'est pas averti qu'il va perdre sa séance, l'équipe ne reçoit pas d'appel à remplacer, et vous ne
  recevez plus d'alerte « personne dans la salle » pour cette séance ;
- la famille ne reçoit pas « un remplaçant est recherché » ;
- trente minutes après l'heure, si l'enseignant n'est pas dans la salle, la séance n'est **pas** reportée : aucune
  nouvelle date n'est cherchée, proposée ni annoncée. Elle est annulée, et personne n'est prévenu (la famille sait déjà
  que l'accès est suspendu) ;
- dans votre planning, la séance garde sa ligne, marquée « Séance annulée », avec cette phrase : « Aucun élève de la
  classe ne pouvait entrer (accès suspendu) : pas de remplacement ni de report. » Pour une classe sans aucun élève :
  « La classe n'avait aucun élève : pas de remplacement ni de report. » Vous ne recevez ni notification ni courriel.

**Ce qui ne change pas.** Si un seul élève peut entrer, tout se passe comme avant. Si l'élève paie avant la séance (ou
pendant), tout redevient normal à la minute suivante. Si un remplaçant a déjà pris la séance, elle suit son cours
habituel. Si l'enseignant fait cours, rien n'est annulé.

**L'argent.** L'enseignant n'est pas payé pour cette séance (elle n'a pas eu lieu). La facture de la famille ne change
pas : elle est mensuelle et suit l'horaire de la classe.

**Pourquoi.** Depuis le 20/11, 9 des 15 séances reportées l'ont été dans des classes où personne ne pouvait entrer : une
classe dont le seul élève est suspendu depuis la mi-novembre (4 reports), une classe sans aucun élève (4 reports), une
classe dont le seul élève est suspendu (1 report). Chacune a fait partir chaque semaine un appel à toute l'équipe et une
alerte vers vous.

**À essayer**, une fois installé : le samedi 19/12 à 19 h (heure de La Mecque) et le samedi 26/12 à la même heure, la
classe sans élève a sa séance ; si l'enseignant n'y entre pas, vous ne devez rien recevoir, et le planning de la semaine
doit montrer la séance annulée avec la phrase « La classe n'avait aucun élève ». Le jeudi 24/12 à 17 h et le vendredi
25/12 à 21 h (heure de La Mecque), même chose pour deux classes dont le seul élève est suspendu, avec la phrase « Aucun
élève de la classe ne pouvait entrer ».

**À décider** : rien. Une seule remarque : une classe active sans aucun élève a encore des séances prévues chaque
semaine ; la fermer ou la garder reste votre choix, ce lot ne la touche pas.

## 2. La chaîne du geste (écrite avant le code)

Le « geste » est celui de l'application, chaque minute (`private.remplacement_auto_passer`), sur une séance sans
enseignant dans la salle.

| Qui | Avant H18-BIS | Avec H18-BIS, quand aucun élève ne peut entrer et qu'aucun remplaçant n'est en route |
| :--- | :--- | :--- |
| Enseignant titulaire | avertissement à T + 3 (« vous allez perdre la séance ») | rien |
| Équipe (enseignants candidats) | pré-alerte à T + 3 | rien |
| Direction | alerte « personne dans la salle » à T + 3 (cloche, push, courriel de repli) ; à T + 30, « séance reportée » | rien ; la ligne du planning dit « sans élève » et sa phrase |
| Famille (tuteur, élève) | à l'échéance du titulaire, « un remplaçant est recherché » ; à T + 30, « séance reportée, nouvelle date à venir » ; plus tard « nouvelle date fixée » | rien (la suspension est déjà annoncée) |
| La séance | `teacher_absent` et une ligne dans `seances_reportees` | `canceled`, `motif_annulation` = la phrase, une ligne dans `seances_sans_eleve` (quand, pourquoi, combien d'élèves) |
| Nouvelle date | proposée à l'enseignant, fixée à l'échéance | aucune |
| Paie de l'enseignant | rien (seule une séance terminée se paie) | rien, idem |
| Facture de la famille | inchangée (mensuelle) | inchangée |
| Salle | « séance reportée » | « séance close » (jeton), « annulée » (motif lu par l'écran) |
| Planning de la direction | la ligne « Enseignant absent » | la ligne « Séance annulée » et la phrase |

Quand un élève retrouve l'accès (paiement, bourse entière, accès offert) : la règle est relue chaque minute, le
circuit ordinaire reprend à la minute suivante (preuve : K5 et K7 du scénario).

## 3. La règle, une seule définition

« Un élève qui peut entrer » est celui que la salle laisse entrer (`public.autoriser_jeton_video`) :

- les élèves de la séance : `private.acces_eleves_seance` (membres actifs de la classe et élèves inscrits à la séance) ;
- leur compte : non supprimé, accès non échu, compte actif ou provisoire (la première porte de la salle) ;
- leur paiement : `private.acces_paye` (pas de suspension ouverte, pas « en retard ») ; une bourse entière lève la
  suspension (`private.acces_lever_par_bourse`) et `private.fac_etat_paiement` la lit : prouvé (K7).

`private.seance_sans_eleve(session)` ne fait qu'assembler ces lectures ; elle rend `NULL` (quelqu'un peut entrer),
`acces_suspendu` (des élèves, aucun ne peut entrer) ou `aucun_eleve`. Elle n'est ouverte à aucun client.

« Un remplaçant en route » : une ligne `remplacement_pris` ou `remplacement_designe_admin` sur la séance (même lecture que
le report de SNT et H18).

## 4. La migration

`supabase/migrations/20261220100000_h18bis_sans_eleve.sql`, 815 lignes. Mots d'effacement : DROP 0, DELETE 0,
TRUNCATE 0. Sans `BEGIN` ni `COMMIT` de premier niveau. Rejouée deux fois de suite sans erreur.

- `public.seances_sans_eleve` (nouvelle) : `session_id` (clé, référence `sessions`), `constatee_le`, `motif`
  (`acces_suspendu` | `aucun_eleve`), `eleves` ; RLS active, aucun droit pour `anon`, `authenticated`, `agent_ro`.
- `private.seance_sans_eleve(uuid)` (nouvelle), fermée aux clients.
- `public.guard_session_state_transition()` : une clause de plus, `preflight` ou `in_progress` vers `canceled` seulement
  si la ligne `seances_sans_eleve` existe (écrite juste avant, dans la même transaction, comme le report de H2).
- `private.remplacement_auto_passer(timestamptz)` : étapes a (pas de cycle), c (pas de message à la famille), d (pas
  d'alerte, sauf remplaçant en route), e (annulation au lieu du report) ; le compteur `sans_eleve` s'ajoute au résultat
  (la sortie rapide garde sa forme d'H18).
- `public.remplacements_direction(timestamptz, timestamptz)` : l'état `sans_eleve`, son `motif` et `constatee_le` dans
  `seances`, à la place d'une ligne de remplacement de la même séance ; le bilan par enseignant ne change pas. Droits
  inchangés (`authenticated` oui, `anon` non).

Empreintes (md5 de `prosrc`) :

| Fonction | Avant (production après H18) | Après |
| :--- | :--- | :--- |
| `private.remplacement_auto_passer(timestamptz)` | `2ab819630d7e4b8265924f67c9833a5b` (H18 ; production du 18/12 avant H18 : `bced947c…`) | `3b5e3bb9053341deb00dfdedcf31c41e` |
| `private.remplacement_auto_a_faire(timestamptz,integer,integer,integer)` | `17175cb04a54944f6d413745cef417a9` (H18) | inchangée, lue au préflight et au postflight |
| `public.guard_session_state_transition()` | `c1e707755ea2a14cada81f2cd9dbe3b1` (production) | `f467629029961d767b3d9e613f56c6e1` |
| `public.remplacements_direction(timestamptz,timestamptz)` | `2389e25d41836241c042b541f3caaa84` (production) | `8ff1c1669fdb67622dad41e20dc9326b` |
| `private.acces_eleves_seance(uuid)` | `6ef8c50c7c1443bb6e7acdb6be8520af` (production) | inchangée, lue |
| `private.acces_paye(uuid)` | `9988580ee963fe2108f1f9796e10cb0e` (production) | inchangée, lue |
| `private.seance_sans_eleve(uuid)` | n'existe pas | `0c5be2c9ccbf0766ab19caef32255556` |

`public.lister_planning_direction` (la liste du planning) n'est pas touchée : elle rend déjà toutes les séances, annulées
comprises ; sa forme (`RETURNS TABLE`) ne pourrait changer qu'avec un DROP.

### Pourquoi l'état `canceled` (avec sa phrase) et pas `teacher_absent`

- **Vrai** : la séance n'a pas eu lieu et ne sera pas rattrapée ; l'enseignant n'est pas compté absent d'une séance où
  personne ne pouvait venir.
- **Paie** : `private.pai_due_seance` et le déclencheur de clôture ne comptent que `ended` et `tech_failure` ; aucune
  ligne de paie, aucun mouvement d'argent (prouvé, F du scénario).
- **Facture** : `private.fac_mensualite` des politiques en vigueur (`v2.0.0` à `v2.3.0`, sans essai) suit l'horaire de la
  classe (`private.rch_seances_mois`), pas le statut des séances ; les factures émises sont figées. Le calcul du mois de
  l'élève de K1 est identique avant et après (prouvé). Réserve : §0, point 7, ancienne politique `v1.0.0`.
- **Silence** : le déclencheur des séances annulées (`private.notifier_classe_seances`) ne prévient que pour une séance
  à venir ; à T + 30 elle est commencée, personne n'est prévenu (prouvé, E).
- **Salle** : fermée à tous (« séance close »), comme une séance reportée.
- **Jamais avant T + 30** : jusque-là, l'enseignant peut encore faire cours, et un élève qui paie rétablit le circuit.

## 5. Les preuves locales

Postgres 16 nu : `stub_auth.sql` sans ses `create role`, toutes les migrations dans l'ordre (dont H18, H19-D, H21), puis
les scénarios.

`supabase/tests/scenarios_h18bis_sans_eleve.sql`, 33 vérifications, toutes vertes. Classes : K1 un seul élève suspendu ;
K2 deux élèves dont un suspendu ; K3 un élève suspendu et un remplaçant en route ; K4 sans élève, séance ouverte par un
passage de quelques secondes du titulaire ; K5 un élève suspendu qui paie avant la séance ; K6 un élève qui peut entrer
à T + 3 puis est suspendu, et une absence déclarée à la main ; K7 un élève suspendu puis une bourse entière.

- A. la règle (comptes, suspension, paiement, bourse) ;
- B. T + 3 : rien pour K1 et K4 (ni avertissement, ni pré-alerte, ni alerte, aucun message) ; le circuit ordinaire pour
  K2, K5, K3, K6 ;
- C. échéance du titulaire : K2 prévenue une fois, K6 rien ;
- D. T + 30 : K1, K4 (depuis `in_progress`), K6 annulées avec la phrase et la trace, aucun report ; K2, K3, K5
  reportées avec une date proposée ; rien de plus aux passages suivants ni trois jours plus tard ;
- E. aucune notification ni aucun courriel ne porte K1 ou K4, du début à la fin ; la salle refuse et dit « annulée » ;
- F. aucune ligne de paie, aucune écriture d'argent, facture et calcul du mois identiques ;
- G. le planning de la direction lit « sans élève » et son motif, une seule ligne pour K6 ; un enseignant ne le lit pas ;
- H. droits fermés aux clients.

Contre-épreuves : sans la migration, ROUGE à A (la règle n'existe pas) ; avec la migration mais le corps H18 de
`remplacement_auto_passer` remis, ROUGE à B (la pré-alerte et l'alerte partent pour K1).

Scénarios rejoués après la migration, tous verts : les 36 du
remplacement, des séances, de la paie, de la facture et du planning (`a3bis_remplacement`, `af_l2_01_jeton_remplacant_retrait`,
`alertes_serveur`, `annonces_simples`, `b09_remplacements`, `cahier_remplacant`, `calendrier_pauses`,
`contrats_remplacements`, `h17_bout_en_bout`, `h18_nouvelle_date`, `h2_presence`, `harmonisation_a_fuseau_sortie`,
`harmonisation_a_pret_par_rang`, `regles_a3_ordre`, `remplacement_auto`, `remplacement_temps_reel`,
`remplacements_direction`, `roster_remplacant`, `seance_ouverte_jeton`, `snt_seance_non_tenue`,
`af_liste_blanche_volatiles`, `x2_16_planning`, `cloture_annule_seances`, `k4_seance_ouverte`, `h13_paie_juste`,
`h1_suite`, `paie_direction`, `notifications_classes`, `fn025_motif_refus_salle`, `fac_f_relances_suspension`,
`priere_serveur`, `chiffres_academie`, `h1ter_facturation`, `cl_s3`, `fn_serveur`, `h10bis_tableau`) et les 23 autres
scénarios qui lisent les séances annulées ou les reports.

**Toute la suite, sur deux bases neuves** (toutes les migrations, l'une avec H18-BIS, l'autre sans), les 494 scénarios
dans le même ordre : 485 verts avec, 484 sans. Rouges des deux côtés, avec exactement la même erreur, donc sans lien avec
ce lot : `fuseaux_connus`, `ge_famille_gestes`, `ge_socle`, `mix_s1`, `photo_candidature_figee`,
`photo_lecture_courante`, `reglages_classes`, `x2_15_incidents`. Écarts, tous expliqués :

- `h18bis_sans_eleve` rouge sans la migration (attendu) ;
- `cy_s1` rouge sans la migration seulement, sur sa mesure de temps (« K-mesure », vitrine à 7 s au lieu de 1 s) : les
  deux suites tournaient en même temps sur la même machine ; il ne lit aucun objet du lot ;
- `cl_s2` (500 classes, mesures de temps) a tourné plus de 17 minutes sur la base avec la migration pendant la suite
  parallèle, et je l'ai arrêté. Non reproduit : sur une base neuve, vert en 21 s sans la migration et 23 s avec ; puis,
  avec la migration, vert en 38 s après les 121 scénarios qui le précèdent dans le même ordre. Il n'appelle aucune
  fonction du lot (ses mesures portent sur les listes de classes, le pilotage et les élèves conseillés). Cause probable :
  la charge des deux suites et le disque de la machine, plein à 98 % pendant la reprise (« No space left on device » lu
  dans une reconstruction lancée en même temps).

Flutter : `dart analyze --fatal-infos` sans remarque ; `flutter test test/features/admin_planning/` et `test/i18n/` verts
(dont un test nouveau : la séance annulée faute d'élève garde sa ligne et sa phrase, sans menu) ; `verifier_jetons`,
`verifier_branchement`, `verifier_conversations`, `trier_libelles_sources --verifier` verts ; aucun fichier nouveau dans
`lib/`.

## 6. Le circuit, étape par étape (pour les agents)

- **a** (T + avertissement) : `CONTINUE` si `private.seance_sans_eleve` n'est pas `NULL` (après les tests moins chers).
  Aucune pré-alerte, donc ni c ni b pour cette séance.
- **b** : inchangé.
- **c** (échéance du cycle, personne de prêt) : `private.seance_attente_prevenir` seulement si quelqu'un peut entrer. Un
  cycle ouvert avant la perte d'accès et un enseignant prêt : la prise se fait comme avant (remplaçant en route).
- **d** (alerte à la direction) : la séance est écartée si personne ne peut entrer et qu'aucun remplaçant n'est en route.
- **e** (T + `remplacement.seance_non_tenue_minutes`, séance non tenue) : si personne ne peut entrer et qu'aucun
  remplaçant n'est en route, la trace, puis `canceled` et la phrase, une ligne d'audit `seance_sans_eleve` ; sinon le
  report de H2 et H18, inchangé.
- **f** (échéance d'un report, H18) : inchangé.

## 7. Les scénarios anciens modifiés

Chacun reçoit, dans ses classes vides, un élève (un foyer à part, sans tuteur) qui peut entrer ; aucune vérification
n'est changée ; chacun est vert sur la base sans H18-BIS et sur la base avec :

- `scenarios_remplacement_auto.sql` : classes 2, 3 et 4 ;
- `scenarios_a3bis_remplacement.sql` : les six classes ;
- `scenarios_harmonisation_a_fuseau_sortie.sql` : la classe d'essai (s7) ;
- `scenarios_snt_seance_non_tenue.sql` : K4 (« ouverte par un élève »).

## 8. Le relevé de production (18/12, 17 h UTC, lecture seule)

- 15 séances reportées depuis le 20/11 ; 9 l'auraient été pour rien sous cette règle (trois classes : une classe d'une
  vraie famille dont le seul élève est suspendu, 4 ; une classe active sans aucun élève, 4 ; une classe dont le seul
  élève est suspendu, 1).
- Séances à venir où personne ne pourrait entrer (suspensions écrites seulement) : 18/12 18 h UTC, 19/12 16 h, 24/12
  14 h, 25/12 18 h, 26/12 16 h.
- En production, `private.remplacement_auto_passer` a encore son corps d'avant H18 (`bced947c…`) ; les autres empreintes
  du §4 sont celles de la production.

## 9. Fichiers

- `supabase/migrations/20261220100000_h18bis_sans_eleve.sql`
- `supabase/tests/scenarios_h18bis_sans_eleve.sql`
- `supabase/tests/scenarios_remplacement_auto.sql`, `scenarios_a3bis_remplacement.sql`,
  `scenarios_harmonisation_a_fuseau_sortie.sql`, `scenarios_snt_seance_non_tenue.sql` (fixtures)
- `lib/core/admin/port_remplacements_direction.dart`, `lib/core/admin/remplacements_direction_supabase.dart`,
  `lib/features/admin_planning/planning_libelles.dart`
- `assets/i18n/{fr,en,ar}.i18n.json` (`admin.planning.remplacement.sansEleveAccesSuspendu`, `…sansEleveAucun`),
  `tool/libelles_sources.json`, `lib/core/i18n/strings_*.g.dart` (régénérés)
- `test/features/admin_planning/remplacements_direction_test.dart`
